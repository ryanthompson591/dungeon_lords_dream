extends Node3D
## Day, after the crawl: the start of a town. Spend gold on a house, then sleep to dream again.

const PIECES := "res://assets/town/%s.gltf"
const PLOT := Vector3(6, 0, -1)
const CAMP := Vector3(-6, 0, 1)
const CAVE := Vector3(0, 0, -14)
const REACH := 3.6
const HOUSE_SCALE := 7.0

var hero: Hero
var _busy := false
var _house: Node3D
var _plot_clutter: Array[Node3D] = []

@onready var _hud: Hud = $Hud
@onready var _camera: FollowCamera = $Camera


func _ready() -> void:
	_build_scenery()
	hero = preload("res://scenes/hero.tscn").instantiate()
	hero.can_fight = false
	hero.position = CAMP + Vector3(2.4, 0, 1.6) if Game.hero_died else Vector3(0, 0, -7)
	add_child(hero)
	hero.face(hero.position + Vector3.BACK)
	_camera.offset = Vector3(0, 16.5, 12.5)
	_camera.target = hero
	_camera.snap()
	_show_gold()
	if Game.town_message != "":
		_hud.say(Game.town_message, 5.0)
		Game.town_message = ""
	if Game.hero_died:
		_wake_up_sore()


func _process(_delta: float) -> void:
	_hud.set_prompt("" if _busy else _prompt())


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or _busy:
		return
	match _spot():
		"plot":
			if Game.gold >= Game.HOUSE_COST:
				_build_house()
			else:
				Sfx.play("deny")
				_hud.say("Timber and stone cost %d gold. You have %d." % [Game.HOUSE_COST, Game.gold])
		"camp", "house":
			_busy = true
			hero.lock()
			Game.sleep()
		"cave":
			Sfx.play("deny")
			_hud.say("The dungeon is quiet. It changes only when you dream.")


func _spot() -> String:
	if _near(PLOT):
		return "house" if Game.house_built else "plot"
	if _near(CAMP) and not Game.house_built:
		return "camp"
	if _near(CAVE):
		return "cave"
	return ""


func _prompt() -> String:
	match _spot():
		"plot": return "E   Build a house (%d gold)" % Game.HOUSE_COST
		"house": return "E   Sleep in your own bed"
		"camp": return "E   Sleep by the fire"
		"cave": return "E   Look into the cave"
	return ""


func _near(point: Vector3) -> bool:
	return Hero._flat(hero.global_position - point).length() < REACH + (0.8 if point != CAMP else 0.0)


func _show_gold() -> void:
	_hud.set_gold("Day %d      %d gold" % [Game.day, Game.gold])


func _wake_up_sore() -> void:
	_busy = true
	hero.lock("Lie_StandUp")
	await get_tree().create_timer(2.2).timeout
	hero.unlock()
	_busy = false


func _build_house() -> void:
	_busy = true
	hero.lock()
	hero.face(PLOT)
	Game.build_house()
	for n in _plot_clutter:
		n.queue_free()
	_show_gold()
	for stage: String in ["building_stage_A", "building_stage_B", "building_home_A_red"]:
		for i in 3:
			Sfx.play("hammer", 0.0, 0.12)
			Fx.burst(self, PLOT + Vector3(randf_range(-2, 2), 1, 2), Color("d9c7a0"), 10, 5.0, 0.22)
			await get_tree().create_timer(0.28).timeout
		_set_house(stage)
		_house.scale = Vector3.ONE * HOUSE_SCALE * 0.85
		create_tween().tween_property(_house, "scale", Vector3.ONE * HOUSE_SCALE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("fanfare", 0.0, 0.0)
	Fx.burst(self, PLOT + Vector3(0, 5, 2), Ui.GOLD, 40, 9.0, 0.2)
	hero.lock("Cheer")
	_hud.say("A home of your own. The first house in town.\nA proper bed gives you one more heart in the dungeon.", 7.0)
	await get_tree().create_timer(1.6).timeout
	hero.unlock()
	_busy = false


func _set_house(piece_name: String) -> void:
	if _house:
		_house.queue_free()
	_house = _piece(piece_name, PLOT, HOUSE_SCALE)


# --- Scenery -----------------------------------------------------------------

func _build_scenery() -> void:
	_ground(Vector3.ZERO, Vector2(90, 90), Color("5d7d3c"), 0.0)
	var dirt := Color("8a6a4a")
	_ground(Vector3(0, 0, -5), Vector2(2.6, 14), dirt, 0.02)
	_ground(Vector3(0, 0, 3), Vector2(13, 2.6), dirt, 0.03)
	_ground(PLOT + Vector3(0, 0, 0.4), Vector2(7, 7.4), dirt.darkened(0.12), 0.025)
	_solid(Vector3(0, -0.5, 0), Vector3(90, 1, 90))

	_piece("building_mine_red", CAVE + Vector3(0, 0, -4.5), 6.0)
	_solid(CAVE + Vector3(0, 2, -4), Vector3(10, 4, 9))
	var ridge := ["mountain_B_grass", "mountain_A", "mountain_C_grass_trees", "mountain_A_grass", "mountain_B"]
	for i in 9:
		if i != 4:
			_piece(ridge[i % ridge.size()], Vector3((i - 4) * 9.0, 0, -21 - (i % 2) * 3), 7.0, i * PI / 3)
	for at: Vector3 in [Vector3(-9.5, 0, -14), Vector3(9.5, 0, -14)]:
		_piece("rock_single_E", at, 9.0, at.x)
		_solid(at + Vector3.UP, Vector3(4, 2, 3))
	for i in 7:
		for s: float in [-1.0, 1.0]:
			_piece(["trees_A_medium", "trees_B_medium", "trees_A_large"][i % 3], Vector3(s * (17 + (i % 2) * 3), 0, -13 + i * 5), 5.0, i * PI / 3)
	for i in 6:
		_piece("trees_A_large" if i % 2 else "trees_B_medium", Vector3((i - 2.5) * 7.5, 0, 16), 4.0, i)
	for at: Vector3 in [Vector3(-11, 0, -7), Vector3(-9, 0, 7), Vector3(11.5, 0, 6.5), Vector3(12, 0, -8), Vector3(4.5, 0, 8)]:
		_piece("tree_single_A" if at.x > 0 else "tree_single_B", at, 4.0, at.z)
		_solid(at + Vector3.UP, Vector3(0.9, 2, 0.9))
	# Invisible edge of the clearing.
	_solid(Vector3(-14.5, 2, 0), Vector3(1, 4, 60))
	_solid(Vector3(14.5, 2, 0), Vector3(1, 4, 60))
	_solid(Vector3(0, 2, 12), Vector3(60, 4, 1))
	_solid(Vector3(0, 2, -15), Vector3(60, 4, 1))

	_build_camp()
	if Game.house_built:
		_set_house("building_home_A_red")
	else:
		_plot_clutter.append(_piece("resource_lumber", PLOT + Vector3(-1.6, 0, -1), 4.0, 0.3))
		_plot_clutter.append(_piece("wheelbarrow", PLOT + Vector3(1.6, 0, 0.8), 6.0, -0.6))
		var sign_text := Label3D.new()
		sign_text.text = "House plot"
		sign_text.font = Ui.TITLE_FONT
		sign_text.font_size = 110
		sign_text.outline_size = 28
		sign_text.position = PLOT + Vector3(0, 2.6, 0)
		sign_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(sign_text)
		_plot_clutter.append(sign_text)
	_solid(PLOT + Vector3(0, 2, 0), Vector3(5.4, 4, 5.4))


func _build_camp() -> void:
	_piece("tent", CAMP + Vector3(-1.4, 0, -2.2), 6.0)
	_solid(CAMP + Vector3(-1.4, 1, -2.2), Vector3(3.1, 2, 3.1))
	for turn: float in [0.4, 1.6, 2.7]:
		_piece("resource_lumber", CAMP, 1.3, turn)
	var fire := Fx.flame(2.4)
	fire.position = CAMP + Vector3(0, 0.35, 0)
	add_child(fire)
	var light := OmniLight3D.new()
	light.position = CAMP + Vector3(0, 1.2, 0)
	light.light_color = Color("ff9d4a")
	light.light_energy = 0.8
	light.omni_range = 5.0
	add_child(light)
	_solid(CAMP + Vector3(0, 0.5, 0), Vector3(0.9, 1, 0.9))


func _piece(piece_name: String, at: Vector3, size: float, turn := 0.0) -> Node3D:
	var n: Node3D = load(PIECES % piece_name).instantiate()
	n.position = at
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	add_child(n)
	return n


func _ground(at: Vector3, size: Vector2, color: Color, height: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	m.mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	m.material_override = mat
	m.position = at + Vector3(0, height, 0)
	add_child(m)


func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	add_child(body)
