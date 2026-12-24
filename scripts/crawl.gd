extends Node3D
## Day: the hero fights through the dungeon he dreamed. Leave alive to keep what he finds.

const INTERACT_RANGE := 2.4
const MONSTER_SCENES := {
	"skeleton": preload("res://scenes/monsters/skeleton.tscn"),
	"warrior": preload("res://scenes/monsters/warrior.tscn"),
	"mage": preload("res://scenes/monsters/mage.tscn"),
	"captain": preload("res://scenes/monsters/captain.tscn"),
	"archmage": preload("res://scenes/monsters/archmage.tscn"),
	"king": preload("res://scenes/monsters/king.tscn"),
}

var carried := 0
var chest_gold := 0 # In every chest. Kills add to it; opening any chest empties them all.
var danger_slain := 0 # Since a chest was last opened. Improves the gear inside.
var hero: Hero
var chests: Array[Dictionary] = []
var paths := {} # Tile -> next tile toward the hero.
var steps := {} # Tile -> how many tiles from the hero.
var _hero_tile := Vector2i(-1, -1)
var _ending := false
var _rng := RandomNumberGenerator.new()

@onready var _view: DungeonView = $DungeonView
@onready var _hud: Hud = $Hud
@onready var _camera: FollowCamera = $Camera


func _ready() -> void:
	var layout: DungeonLayout = Game.layout
	_view.build(layout)
	hero = preload("res://scenes/hero.tscn").instantiate()
	hero.position = Vector3(0, 0, 2)
	add_child(hero)
	hero.blessed = Game.town.is_working("church")
	hero.hitpoints_changed.connect(_show_hero)
	hero.guard_changed.connect(_show_hero)
	hero.drank_potion.connect(_show_hero)
	hero.died.connect(_on_hero_died)
	_camera.target = hero
	_camera.snap()
	var from_mouth := {}
	layout.paths_to(DungeonLayout.ENTRANCE.get_center(), from_mouth)
	for tile: Vector2i in layout.things:
		_add_thing(tile, layout.things[tile], DungeonLayout.depth_at(from_mouth.get(tile, 0)))
	_add_exit_glow()
	_add_lantern()
	add_child(CaveSounds.new())
	_show_hero()
	_show_gold()
	_track_hero()
	_hud.say("Your dream was real. \nKills fill the chests with gold. Open one, and get out alive.")


func _add_thing(tile: Vector2i, kind: String, depth: int) -> void:
	if kind == DungeonLayout.CHEST:
		var spot := _view.chest_spot(tile)
		var node := _view.piece("chest", spot[0], spot[1])
		node.scale = Vector3.ONE * 1.25
		_view._solid(spot[0] + Vector3(0, 0.6, 0), Vector3(1.7, 1.2, 1.1), spot[1])
		chests.append({"node": node, "open": false})
		return
	var m: Monster = MONSTER_SCENES[kind].instantiate()
	m.position = DungeonView.tile_center(tile)
	m.deepen(depth)
	m.worth = DungeonLayout.MONSTERS[kind].duplicate()
	m.worth.chest_gold = roundi(m.worth.chest_gold * DungeonLayout.worth_at(depth))
	m.worth.xp = roundi(m.worth.xp * DungeonLayout.worth_at(depth))
	m.died.connect(_on_monster_died)
	add_child(m)
	if m is Boss:
		m.called_for_help.connect(_on_boss_called)


## Skeletons rise beside a boss that calls them. They are worth nothing.
func _on_boss_called(boss: Boss, how_many: int) -> void:
	var at := DungeonView.tile_at(boss.global_position)
	var spots := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].filter(func(side: Vector2i): return Game.layout.is_floor(at + side) and not Game.layout.things.has(at + side))
	for side: Vector2i in spots.slice(0, how_many):
		var m: Monster = MONSTER_SCENES.skeleton.instantiate()
		m.position = DungeonView.tile_center(at + side)
		m.paths = paths
		m.steps = steps
		m.died.connect(_on_monster_died)
		add_child(m)
		m.wake()
		boss.helpers.append(m)


func _process(_delta: float) -> void:
	_track_hero()
	_show_boss()
	var chest := _chest_in_reach()
	if _ending:
		_hud.set_prompt("")
	elif not chest.is_empty():
		_hud.set_prompt("E   Open the chest (%d gold)" % _chest_value() if chest_gold > 0 else "Empty. Kills fill the chests with gold.")
	elif _at_exit():
		_hud.set_prompt("E   Leave with %d gold" % carried if carried > 0 else "E   Leave with nothing")
	else:
		_hud.set_prompt("")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or _ending or hero.state != Hero.State.MOVE:
		return
	var chest := _chest_in_reach()
	if not chest.is_empty():
		if chest_gold > 0:
			_open(chest)
		else:
			Sfx.play("deny")
	elif _at_exit():
		_ending = true
		hero.lock()
		Game.return_with_gold(carried)


func _track_hero() -> void:
	var tile := DungeonView.tile_at(hero.global_position)
	if tile == _hero_tile or not Game.layout.is_floor(tile):
		return
	_hero_tile = tile
	_view.focus(hero.global_position)
	steps = {}
	paths = Game.layout.paths_to(tile, steps)
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		m.paths = paths
		m.steps = steps


func _chest_in_reach() -> Dictionary:
	for c in chests:
		if not c.open and _near(c.node.position):
			return c
	return {}


func _at_exit() -> bool:
	return _near(DungeonView.exit_point() + Vector3(0, 0, -0.9))


func _near(point: Vector3) -> bool:
	return Hero._flat(hero.global_position - point).length() < INTERACT_RANGE


func _chest_value() -> int:
	return roundi(chest_gold * (1.0 + Game.item("charm").get("gold_bonus", 0.0)))


func _open(chest: Dictionary) -> void:
	chest.open = true
	var at: Vector3 = chest.node.position
	hero.face(at)
	hero.lock("Interact")
	Sfx.play_at("chest", at)
	var lid: Node3D = chest.node.find_child("chest_lid", true, false)
	create_tween().tween_property(lid, "rotation:x", deg_to_rad(-105), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.4).timeout
	Fx.burst(self, at + Vector3.UP, Ui.GOLD, 26, 8.0, 0.2)
	var reverie: int = Game.REVERIE_PER_CHEST + Game.item("charm").get("chest_reverie", 0)
	var gold := _chest_value()
	var danger := danger_slain
	chest_gold = 0
	danger_slain = 0
	_gain(gold, at)
	_gain_reverie(reverie, at)
	_give(Items.roll(Game.gear, danger, _rng), at)
	await get_tree().create_timer(0.3).timeout
	hero.unlock()


func _give(find: String, at: Vector3) -> void:
	if find == "potion":
		if Game.gain_potion():
			Fx.float_text(self, at + Vector3.UP * 3.8, "Potion", Color("7fe8a2"))
			_show_hero()
	elif find != "":
		Game.gain_item(find)
		Fx.float_text(self, at + Vector3.UP * 3.8, Items.ALL[find].name, Color("9fd0ff"))
		_hud.say("%s: %s.\nPress C to see your gear." % [Items.ALL[find].name, Items.describe(find)], 5.0)


func _gain(amount: int, at: Vector3) -> void:
	carried += amount
	Sfx.play("coin")
	Fx.float_text(self, at + Vector3.UP * 2, "+%d" % amount)
	_show_gold()


## Reverie is kept even if the hero dies: the dungeon remembers.
func _gain_reverie(amount: int, at: Vector3) -> void:
	Game.reverie += amount
	Fx.float_text(self, at + Vector3(1.4, 1.2, 0), "+%d" % amount, Ui.REVERIE)
	_show_gold()


func _show_gold() -> void:
	_hud.set_gold("Carrying %d gold\n%d %s\nChests hold %d" % [carried, Game.reverie, Game.REVERIE, _chest_value()])


func _show_hero() -> void:
	_hud.set_hero(hero.hitpoints, hero.max_hitpoints, hero.guard_left(), Game.potions)
	_show_gold()


## The bar for whichever woken boss is closest.
func _show_boss() -> void:
	var closest: Boss = null
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m is Boss and m.state != Monster.State.DORMANT and (closest == null or m.global_position.distance_to(hero.global_position) < closest.global_position.distance_to(hero.global_position)):
			closest = m
	if closest == null:
		_hud.set_boss("", 0, 1)
	else:
		_hud.set_boss(DungeonLayout.MONSTERS[closest.kind].name, closest.health, closest.full_health)


func _on_monster_died(m: Monster) -> void:
	var worth := m.worth
	_camera.shake(0.7 if m is Boss else 0.3)
	Game.slain += 1
	danger_slain += worth.danger
	chest_gold += worth.chest_gold
	var at := m.global_position
	if m is Boss:
		_on_boss_beaten(m)
	if worth.xp == 0:
		return
	if not chests.is_empty():
		Fx.float_text(self, at + Vector3.UP * 2, "+%d to chests" % worth.chest_gold)
	_gain_reverie(worth.reverie + int(Game.town.is_working("guild")), at)
	if Game.gain_xp(worth.xp) > 0:
		hero.on_level_up()
		Music.sting("level_up")
		Fx.burst(self, hero.global_position + Vector3.UP, Ui.GOLD, 40, 9.0)
		if not m is Boss:
			_hud.say("Level %d!\nMore hitpoints, harder hits, and more %s each night." % [Game.level, Game.REVERIE])
	_show_hero()


func _on_boss_beaten(boss: Boss) -> void:
	Music.sting("level_up")
	var words := "The %s falls!" % DungeonLayout.MONSTERS[boss.kind].name
	if not boss.kind in Game.bosses_beaten:
		Game.bosses_beaten.append(boss.kind)
		words += "\nEvery night now brings %d more %s." % [Game.NIGHTLY_PER_BOSS, Game.REVERIE]
	_hud.say(words, 6.0)


func _on_hero_died() -> void:
	_ending = true
	_camera.shake(0.4)
	Music.play("")
	Music.sting("fallen")
	_hud.set_gold("")
	await get_tree().create_timer(1.6).timeout
	Game.die_in_dungeon(carried)


func _add_exit_glow() -> void:
	var glow := MeshInstance3D.new()
	glow.mesh = PlaneMesh.new()
	glow.mesh.size = Vector2(4.4, 4.4)
	var daylight := GradientTexture2D.new()
	daylight.fill = GradientTexture2D.FILL_RADIAL
	daylight.fill_from = Vector2(0.5, 0.5)
	daylight.fill_to = Vector2(0.5, 0.0)
	daylight.gradient = Gradient.new()
	daylight.gradient.colors = PackedColorArray([Color(1.0, 0.95, 0.75, 0.8), Color(1.0, 0.95, 0.75, 0.0)])
	var mat := Fx.flat(Color(1, 1, 1, 0.99))
	mat.albedo_texture = daylight
	glow.material_override = mat
	glow.position = DungeonView.exit_point() + Vector3(0, 0.13, 1.2)
	add_child(glow)
	var light := OmniLight3D.new()
	light.position = DungeonView.exit_point() + Vector3(0, 1.6, -0.4)
	light.light_color = Color("fff0c8")
	light.light_energy = 2.0
	light.omni_range = 5.0
	add_child(light)


## Most of a tunnel has no torch, so the hero brings a little light with him.
func _add_lantern() -> void:
	var light := TorchLight.new()
	light.position = Vector3(0, 2.6, 0.6)
	light.light_color = Color("ffc890")
	light.strength = 2.8
	light.omni_range = 7.5
	light.shadow_enabled = true
	hero.add_child(light)
