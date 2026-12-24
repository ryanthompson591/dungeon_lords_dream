extends Node3D
## Day: the hero fights through the dungeon he dreamed. Leave alive to keep what he finds.

const INTERACT_RANGE := 2.4
const MONSTER_SCENES := {
	"skeleton": preload("res://scenes/monsters/skeleton.tscn"),
	"warrior": preload("res://scenes/monsters/warrior.tscn"),
	"mage": preload("res://scenes/monsters/mage.tscn"),
}

var carried := 0
var danger_slain := 0 # Raises what unopened chests are worth.
var hero: Hero
var chests: Array[Dictionary] = []
var paths := {} # Tile -> next tile toward the hero.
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
	hero.hearts_changed.connect(func(_now: int): _show_hero())
	hero.guard_changed.connect(_show_hero)
	hero.drank_potion.connect(_show_hero)
	hero.died.connect(_on_hero_died)
	_camera.target = hero
	_camera.snap()
	for i in range(1, layout.rooms.size()):
		_fill_room(i)
	_add_exit_glow()
	_add_lantern()
	_show_hero()
	_show_gold()
	_track_hero()
	_hud.say("Your dream was real. \nSlay what guards it, loot it, and get out alive.")


func _fill_room(index: int) -> void:
	var layout: DungeonLayout = Game.layout
	var room := layout.rooms[index]
	var center := DungeonView.rect_center(room.rect)
	var spread: float = (room.rect.size.x - 1) * DungeonView.TILE * 0.28
	var monsters := layout.monster_count(room)
	for n in monsters:
		var m: Monster = MONSTER_SCENES[room.kind].instantiate()
		m.layout = layout
		m.room = index
		m.position = center + (Vector3.ZERO if monsters == 1 else Vector3(spread, 0, 0).rotated(Vector3.UP, TAU * n / monsters + 0.5))
		m.died.connect(_on_monster_died)
		add_child(m)
	var count := layout.chest_count(room)
	for n in count:
		var at := center + Vector3((n - (count - 1) / 2.0) * 4.5, 0, -1)
		var node := _view.piece("chest_gold", at)
		node.scale = Vector3.ONE * 1.15
		_view._solid(at + Vector3(0, 0.6, 0), Vector3(2, 1.2, 1.4))
		chests.append({"node": node, "open": false})


func _process(_delta: float) -> void:
	_track_hero()
	var chest := _chest_in_reach()
	if _ending:
		_hud.set_prompt("")
	elif not chest.is_empty():
		_hud.set_prompt("E   Open the chest")
	elif _at_exit():
		_hud.set_prompt("E   Leave with %d gold" % carried if carried > 0 else "E   Leave with nothing")
	else:
		_hud.set_prompt("")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or _ending or hero.state != Hero.State.MOVE:
		return
	var chest := _chest_in_reach()
	if not chest.is_empty():
		_open(chest)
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
	paths = Game.layout.paths_to(tile)
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		m.paths = paths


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
	return roundi(DungeonLayout.chest_gold(danger_slain) * (1.0 + Game.item("charm").get("gold_bonus", 0.0)))


func _open(chest: Dictionary) -> void:
	chest.open = true
	var at: Vector3 = chest.node.position
	hero.face(at)
	hero.lock("Interact")
	Sfx.play("chest")
	var lid: Node3D = chest.node.find_child("chest_gold_lid", true, false)
	create_tween().tween_property(lid, "rotation:x", deg_to_rad(-105), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.4).timeout
	Fx.burst(self, at + Vector3.UP, Ui.GOLD, 26, 8.0, 0.2)
	var reverie: int = 2 + Game.item("charm").get("chest_reverie", 0)
	_gain(_chest_value(), at)
	_gain_reverie(reverie, at)
	_give(Items.roll(Game.gear, danger_slain, _rng), at)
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
	_hud.set_hero(hero.hearts, hero.max_hearts, hero.guard_left(), Game.potions)
	_show_gold()


func _on_monster_died(m: Monster) -> void:
	var worth: Dictionary = DungeonLayout.MONSTERS[m.kind]
	_camera.shake(0.3)
	Game.slain += 1
	danger_slain += worth.danger
	_gain(worth.gold, m.global_position)
	_gain_reverie(worth.reverie + int(Game.town.is_working("guild")), m.global_position)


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
	glow.mesh.size = Vector2(2, 1.6)
	glow.material_override = Fx.flat(Color(1.0, 0.95, 0.75, 0.75))
	glow.position = DungeonView.exit_point() + Vector3(0, 0.13, 0.1)
	add_child(glow)
	var light := OmniLight3D.new()
	light.position = DungeonView.exit_point() + Vector3(0, 1.6, -0.4)
	light.light_color = Color("fff0c8")
	light.light_energy = 2.0
	light.omni_range = 5.0
	add_child(light)


## Tunnels have no torches, so the hero brings a little light with him.
func _add_lantern() -> void:
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.6, 0.6)
	light.light_color = Color("ffcf9a")
	light.light_energy = 0.7
	light.omni_range = 9.0
	hero.add_child(light)
