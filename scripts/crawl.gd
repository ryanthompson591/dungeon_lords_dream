extends Node3D
## Day: the hero fights through the dungeon he dreamed. Leave alive to keep the gold.

const INTERACT_RANGE := 2.4

var carried := 0
var hero: Hero
var chests: Array[Dictionary] = []
var _exit_at := Vector3(0, 0, DungeonView.CELL / 2 - 0.9)
var _ending := false

@onready var _view: DungeonView = $DungeonView
@onready var _hud: Hud = $Hud
@onready var _camera: FollowCamera = $Camera


func _ready() -> void:
	var layout: DungeonLayout = Game.layout
	_view.build(layout)
	hero = preload("res://scenes/hero.tscn").instantiate()
	hero.max_hearts = Game.max_hearts()
	hero.hearts = hero.max_hearts
	hero.position = Vector3(0, 0, 2)
	add_child(hero)
	hero.hearts_changed.connect(func(now: int): _hud.set_hearts(now, hero.max_hearts))
	hero.died.connect(_on_hero_died)
	_camera.target = hero
	_camera.snap()
	for cell: Vector2i in layout.rooms:
		var center := DungeonView.cell_center(cell)
		if layout.rooms[cell] == DungeonLayout.SKELETON:
			var s: Skeleton = preload("res://scenes/skeleton.tscn").instantiate()
			s.layout = layout
			s.position = center + Vector3(0, 0, -1)
			s.died.connect(_on_skeleton_died)
			add_child(s)
		else:
			_add_chest(center + Vector3(0, 0, -1), layout.chest_gold())
	_add_exit_glow()
	_hud.set_hearts(hero.hearts, hero.max_hearts)
	_hud.set_gold("Carrying 0 gold")
	_hud.say("Your dream was real. Find the treasure and get back out alive.")


func _process(_delta: float) -> void:
	var cell := DungeonView.cell_at(hero.global_position)
	_view.cut_walls_below(DungeonView.cell_center(cell).z)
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


func _chest_in_reach() -> Dictionary:
	for c in chests:
		if not c.open and _near(c.node.position):
			return c
	return {}


func _at_exit() -> bool:
	return _near(_exit_at)


func _near(point: Vector3) -> bool:
	return Hero._flat(hero.global_position - point).length() < INTERACT_RANGE


func _open(chest: Dictionary) -> void:
	chest.open = true
	hero.face(chest.node.position)
	hero.lock("Interact")
	Sfx.play("chest")
	var lid: Node3D = chest.node.find_child("chest_gold_lid", true, false)
	create_tween().tween_property(lid, "rotation:x", deg_to_rad(-105), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.4).timeout
	Fx.burst(self, chest.node.position + Vector3.UP, Ui.GOLD, 26, 8.0, 0.2)
	_gain(chest.gold, chest.node.position)
	await get_tree().create_timer(0.3).timeout
	hero.unlock()


func _gain(amount: int, at: Vector3) -> void:
	carried += amount
	Sfx.play("coin")
	Fx.float_text(self, at + Vector3.UP * 2, "+%d" % amount)
	_hud.set_gold("Carrying %d gold" % carried)


func _on_skeleton_died(at: Vector3) -> void:
	_camera.shake(0.3)
	_gain(DungeonLayout.SKELETON_GOLD, at)


func _on_hero_died() -> void:
	_ending = true
	_camera.shake(0.4)
	Sfx.play("death")
	_hud.set_gold("")
	await get_tree().create_timer(1.6).timeout
	Game.die_in_dungeon(carried)


func _add_chest(at: Vector3, gold: int) -> void:
	var node := _view.piece("chest_gold", at)
	node.scale = Vector3.ONE * 1.15
	_view._solid(at + Vector3(0, 0.6, 0), Vector3(2, 1.2, 1.4))
	chests.append({"node": node, "gold": gold, "open": false})


func _add_exit_glow() -> void:
	var glow := MeshInstance3D.new()
	glow.mesh = PlaneMesh.new()
	glow.mesh.size = Vector2(2, 1.6)
	glow.material_override = Fx.flat(Color(1.0, 0.95, 0.75, 0.75))
	glow.position = Vector3(0, 0.13, DungeonView.CELL / 2 + 0.1)
	add_child(glow)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.6, DungeonView.CELL / 2 - 0.4)
	light.light_color = Color("fff0c8")
	light.light_energy = 2.0
	light.omni_range = 5.0
	add_child(light)
