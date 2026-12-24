extends Node3D
## Day: the hero fights through the dungeon he dreamed. Leave alive to keep what he finds.

const INTERACT_RANGE := 2.4
const MONSTER_SCENES := {
	"skeleton": preload("res://scenes/monsters/skeleton.tscn"),
	"warrior": preload("res://scenes/monsters/warrior.tscn"),
	"mage": preload("res://scenes/monsters/mage.tscn"),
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
	for tile: Vector2i in layout.things:
		_add_thing(tile, layout.things[tile])
	_add_exit_glow()
	_add_lantern()
	_show_hero()
	_show_gold()
	_track_hero()
	_hud.say("Your dream was real. \nKills fill the chests with gold. Open one, and get out alive.")


func _add_thing(tile: Vector2i, kind: String) -> void:
	if kind == DungeonLayout.CHEST:
		var spot := _view.chest_spot(tile)
		var node := _view.piece("chest", spot[0], spot[1])
		node.scale = Vector3.ONE * 1.25
		_view._solid(spot[0] + Vector3(0, 0.6, 0), Vector3(1.7, 1.2, 1.1), spot[1])
		chests.append({"node": node, "open": false})
		return
	var m: Monster = MONSTER_SCENES[kind].instantiate()
	m.position = DungeonView.tile_center(tile)
	m.died.connect(_on_monster_died)
	add_child(m)


func _process(_delta: float) -> void:
	_track_hero()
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
	Sfx.play("chest")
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


func _on_monster_died(m: Monster) -> void:
	var worth: Dictionary = DungeonLayout.MONSTERS[m.kind]
	_camera.shake(0.3)
	Game.slain += 1
	danger_slain += worth.danger
	chest_gold += worth.chest_gold
	var at := m.global_position
	if not chests.is_empty():
		Fx.float_text(self, at + Vector3.UP * 2, "+%d to chests" % worth.chest_gold)
	_gain_reverie(Game.REVERIE_PER_KILL + int(Game.town.is_working("guild")), at)
	if Game.gain_xp(worth.xp) > 0:
		hero.on_level_up()
		Sfx.play("fanfare")
		Fx.burst(self, hero.global_position + Vector3.UP, Ui.GOLD, 40, 9.0)
		_hud.say("Level %d!\nMore hitpoints, and you hit harder." % Game.level)
	_show_hero()


func _on_hero_died() -> void:
	_ending = true
	_camera.shake(0.4)
	Sfx.play("death")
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
