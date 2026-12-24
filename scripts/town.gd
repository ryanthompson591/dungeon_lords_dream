extends Node3D
## Day, after the crawl. It begins as a campfire in a clearing; everything else is up to the player.
## Press B to build: the view rises and gold turns into roads and buildings.

const PIECES := "res://assets/town/%s.gltf"
const TILE := 3.0
const CAVE := Vector3(0, 0, -18.5)
const REACH := 5.4
const ROAD := "road"
const ERASE := "erase"
const GOOD := Color(1.0, 0.85, 0.35, 0.55)
const BAD := Color(1.0, 0.3, 0.3, 0.45)
const WALK_VIEW := Vector3(0, 16.5, 12.5)
const BUILD_VIEW := Vector3(0, 40, 21)

var hero: Hero
var building := false
var cursor := Vector2i(7, 6)
var tool := ROAD

var _busy := false
var _built: Node3D
var _tool_buttons := {}
var _build_bar: Control
var _hint := Ui.label("", 24, Color("ffb3a8"))
var _tip := Ui.label("", 20)
var _overhead := Node3D.new()

@onready var _hud: Hud = $Hud
@onready var _camera: FollowCamera = $Camera
@onready var _grid: GridOverlay = $Grid


static func tile_center(tile: Vector2i) -> Vector3:
	return Vector3(tile.x - TownLayout.CAMPFIRE.x, 0, tile.y - TownLayout.CAMPFIRE.y) * TILE


static func building_center(corner: Vector2i) -> Vector3:
	return tile_center(corner) + Vector3(0.5, 0, 0.5) * TILE


func _ready() -> void:
	_build_scenery()
	_built = Node3D.new()
	add_child(_built)
	_show_town()
	_grid.setup(TownLayout.SIZE, TILE, tile_center(Vector2i.ZERO), Color(1, 1, 0.85, 0.3))
	_grid.visible = false
	add_child(_overhead)
	_overhead.position = tile_center(TownLayout.SIZE / 2) + Vector3(0, 0, 1.0)
	hero = preload("res://scenes/hero.tscn").instantiate()
	hero.can_fight = false
	hero.position = Vector3(2.4, 0, 1.6) if Game.hero_died else CAVE + Vector3(0, 0, 5)
	add_child(hero)
	_free_hero()
	hero.face(hero.position + Vector3.BACK)
	_camera.offset = WALK_VIEW
	_camera.target = hero
	_camera.snap()
	_build_ui()
	Music.play("town")
	add_child(Sfx.loop_at("campfire", Vector3.UP))
	_show_gold()
	if Game.town.roads.is_empty() and Game.town.buildings.is_empty():
		Game.town_message += "\nThere is only a campfire here. Press B to build, or sleep by the fire."
	if Game.town_message != "":
		_hud.say(Game.town_message, 6.0)
		Game.town_message = ""
	if Game.hero_died:
		_wake_up_sore()


func _process(_delta: float) -> void:
	_hud.set_prompt("" if _busy or building else _prompt())


# --- Walking around ----------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if Game.is_changing() or _busy:
		return
	if building:
		_build_input(event)
	elif event.is_action_pressed("build"):
		start_building()
	elif event.is_action_pressed("interact"):
		_interact(_spot())


func _interact(spot: String) -> void:
	match spot:
		"fire":
			_busy = true
			hero.lock()
			Game.sleep()
		"cave":
			_refuse("The dungeon is quiet. It changes only when you dream.")
		"blacksmith":
			_sharpen()
		"tavern":
			_buy_potion()
		"":
			pass
		_:
			_hud.say("%s\n%s" % [TownLayout.BUILDINGS[spot].name, TownLayout.BUILDINGS[spot].does])


func _spot() -> String:
	if _near(Vector3.ZERO, 3.2):
		return "fire"
	var closest := ""
	var gap := REACH
	for kind: String in Game.town.buildings:
		var d := Hero._flat(hero.global_position - building_center(Game.town.buildings[kind])).length()
		if d < gap and Game.town.is_working(kind):
			gap = d
			closest = kind
	if closest != "":
		return closest
	return "cave" if _near(CAVE, 4.8) else ""


func _prompt() -> String:
	var spot := _spot()
	match spot:
		"": return "B   Build"
		"fire": return "E   Sleep%s      B   Build" % (" in your own bed" if Game.town.is_working("house") else " by the fire")
		"cave": return "E   Look into the cave"
		"blacksmith":
			var extra: int = Game.sharpened.get(Game.equipped.weapon, 0)
			var name_: String = Game.item("weapon").name
			return "%s can't get any sharper" % name_ if extra >= Game.MOST_SHARPENED else "E   Sharpen %s: +%d damage (%d gold)" % [name_, Game.SHARPEN_DAMAGE, _sharpen_cost()]
		"tavern":
			return "You can't carry any more potions" if Game.potions >= Game.MOST_POTIONS else "E   Buy a potion (%d gold), carrying %d" % [Game.POTION_COST, Game.potions]
	return "E   " + TownLayout.BUILDINGS[spot].name


func _near(point: Vector3, reach: float) -> bool:
	return Hero._flat(hero.global_position - point).length() < reach


func _sharpen_cost() -> int:
	return 40 * (Game.sharpened.get(Game.equipped.weapon, 0) + 1)


func _sharpen() -> void:
	var extra: int = Game.sharpened.get(Game.equipped.weapon, 0)
	if extra >= Game.MOST_SHARPENED:
		return
	if _pay(_sharpen_cost()):
		Game.sharpened[Game.equipped.weapon] = extra + 1
		Game.save_game()
		Sfx.play("sharpen")
		_hud.say("%s now does %d damage." % [Game.item("weapon").name, Game.weapon_damage()])


func _buy_potion() -> void:
	if Game.potions < Game.MOST_POTIONS and _pay(Game.POTION_COST):
		Game.potions += 1
		Game.save_game()
		_hud.say("One potion. Drink it in the dungeon with Q.")


func _pay(cost: int) -> bool:
	if Game.gold < cost:
		_refuse("That costs %d gold. You have %d." % [cost, Game.gold])
		return false
	Game.gold -= cost
	Sfx.play("coin")
	_show_gold()
	return true


func _refuse(why: String) -> void:
	Sfx.play("deny")
	_hud.say(why)


func _show_gold() -> void:
	_hud.set_gold("Day %d\n%d gold" % [Game.day, Game.gold])


func _wake_up_sore() -> void:
	_busy = true
	hero.lock("Lie_StandUp")
	await get_tree().create_timer(2.2).timeout
	hero.unlock()
	_busy = false


# --- Building ----------------------------------------------------------------

func start_building() -> void:
	building = true
	hero.lock()
	_camera.offset = BUILD_VIEW
	_camera.target = _overhead
	_camera.aim()
	_grid.visible = true
	_build_bar.visible = true
	choose_tool(tool)


func stop_building() -> void:
	building = false
	_grid.visible = false
	_build_bar.visible = false
	_hint.text = ""
	_camera.offset = WALK_VIEW
	_camera.target = hero
	_camera.aim()
	_free_hero()
	hero.unlock()
	Game.save_game()


func _build_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_move_cursor(_grid.tile_at(event.position))
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and tool in [ROAD, ERASE]:
			use_tool(false)
	elif event is InputEventMouseButton and event.pressed:
		_move_cursor(_grid.tile_at(event.position))
		if event.button_index == MOUSE_BUTTON_LEFT:
			use_tool()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_erase()
	elif event.is_action_pressed("grid_place"):
		use_tool()
	elif event.is_action_pressed("grid_remove"):
		_erase()
	elif event.is_action_pressed("tool_next") or event.is_action_pressed("tool_prev"):
		var keys := _tool_buttons.keys()
		choose_tool(keys[posmod(keys.find(tool) + (1 if event.is_action_pressed("tool_next") else -1), keys.size())])
	elif event.is_action_pressed("build") or event.is_action_pressed("pause") or event.is_action_pressed("grid_done"):
		stop_building()
	elif event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + _tool_buttons.size():
		choose_tool(_tool_buttons.keys()[event.physical_keycode - KEY_1])
	else:
		var steps := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT, "move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
		for action: String in steps:
			if event.is_action_pressed(action, true):
				_move_cursor((cursor + steps[action]).clamp(Vector2i.ZERO, TownLayout.SIZE - Vector2i.ONE))
	get_viewport().set_input_as_handled()


func choose_tool(which: String) -> void:
	tool = which
	Ui.show_choice(_tool_buttons, tool)
	match tool:
		ROAD: _tip.text = "Click or drag to lay road, %d gold a tile. Buildings open once a road joins them to the campfire." % TownLayout.ROAD_COST
		ERASE: _tip.text = "Click or drag to clear. You get the full price back."
		_: _tip.text = "%s, %d gold. %s" % [TownLayout.BUILDINGS[tool].name, TownLayout.BUILDINGS[tool].cost, TownLayout.BUILDINGS[tool].does]
	_paint()


func use_tool(complain := true) -> void:
	if tool == ERASE:
		_erase(complain)
		return
	var town: TownLayout = Game.town
	var why := town.why_not_road(cursor, Game.gold) if tool == ROAD else town.why_not_building(tool, cursor, Game.gold)
	if why != "":
		if complain:
			_hint.text = why
			Sfx.play("deny")
		return
	if tool == ROAD:
		town.roads[cursor] = true
		Game.gold -= TownLayout.ROAD_COST
		Sfx.play("place")
	else:
		town.buildings[tool] = cursor
		Game.gold -= TownLayout.BUILDINGS[tool].cost
		Sfx.play("hammer")
		Music.sting("built")
		Fx.burst(self, building_center(cursor) + Vector3.UP * 2, Color("d9c7a0"), 40, 9.0, 0.3)
	_changed()


func _erase(complain := true) -> void:
	var town: TownLayout = Game.town
	var kind := town.building_at(cursor)
	if kind != "":
		town.buildings.erase(kind)
		Game.gold += TownLayout.BUILDINGS[kind].cost
	elif town.roads.erase(cursor):
		Game.gold += TownLayout.ROAD_COST
	else:
		if complain:
			_hint.text = "There is nothing here to clear."
		return
	Sfx.play("erase")
	_changed()


func _changed() -> void:
	_hint.text = ""
	Game.save_game()
	_show_gold()
	_show_town()
	_paint()


func _move_cursor(tile: Vector2i) -> void:
	if tile != cursor and Rect2i(Vector2i.ZERO, TownLayout.SIZE).has_point(tile):
		cursor = tile
		_paint()


func _paint() -> void:
	var rect := Rect2i(cursor, Vector2i.ONE)
	var ok := true
	if tool == ERASE:
		var kind: String = Game.town.building_at(cursor)
		if kind != "":
			rect = TownLayout.rect_of(Game.town.buildings[kind])
		ok = false
	elif tool == ROAD:
		ok = Game.town.why_not_road(cursor, Game.gold) == ""
	else:
		rect = TownLayout.rect_of(cursor)
		ok = Game.town.why_not_building(tool, cursor, Game.gold) == ""
	_grid.mark([[rect, GOOD if ok else BAD]])


## If something was built on top of the hero, move him to the nearest clear spot.
func _free_hero() -> void:
	var tile := TownLayout.CAMPFIRE + Vector2i(roundi(hero.position.x / TILE), roundi(hero.position.z / TILE))
	if Game.town.building_at(tile) == "":
		return
	var best := Vector3.INF
	for x in TownLayout.SIZE.x:
		for y in TownLayout.SIZE.y:
			var t := Vector2i(x, y)
			var at := tile_center(t)
			if t != TownLayout.CAMPFIRE and Game.town.building_at(t) == "" and at.distance_to(hero.position) < best.distance_to(hero.position):
				best = at
	hero.position = best


func _show_town() -> void:
	for c in _built.get_children():
		_built.remove_child(c)
		c.queue_free()
	for t: Vector2i in Game.town.roads:
		var road: Node3D = load("res://assets/dungeon/floor_dirt_large.glb").instantiate()
		road.scale = Vector3(TILE / 4.0, 0.5, TILE / 4.0)
		road.rotation.y = (hash(t) % 4) * PI / 2
		road.position = tile_center(t)
		_built.add_child(road)
	for kind: String in Game.town.buildings:
		var info: Dictionary = TownLayout.BUILDINGS[kind]
		var at := building_center(Game.town.buildings[kind])
		_piece(info.model, at, info.scale, 0.0, _built)
		_solid(at + Vector3.UP * 2, Vector3(4.9, 4, 4.9), _built)
		var working: bool = Game.town.is_working(kind)
		_sign(info.name if working else info.name + "\nneeds a road to the fire", at + Vector3(0, 1.45 * info.scale + 0.8, 0), Ui.PARCHMENT if working else Color("ffb3a8"))


func _sign(text: String, at: Vector3, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.TITLE_FONT
	l.font_size = 90
	l.outline_size = 24
	l.modulate = color
	l.outline_modulate = Ui.INK
	l.position = at
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	_built.add_child(l)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_hint)
	box.add_child(_tip)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 6)
	box.add_child(bar)
	var tools := {ROAD: "1  Road"}
	for kind: String in TownLayout.BUILDINGS:
		var short: String = "Guild" if kind == "guild" else TownLayout.BUILDINGS[kind].name
		tools[kind] = "%d  %s (%d)" % [tools.size() + 1, short, TownLayout.BUILDINGS[kind].cost]
	tools[ERASE] = "%d  Clear" % (tools.size() + 1)
	_tool_buttons = Ui.choices(bar, tools, choose_tool, 90)
	var done := Ui.button("Done (B)", stop_building)
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size.x = 90
	done.add_theme_font_size_override("font_size", 19)
	bar.add_child(done)
	_build_bar = Ui.pin(box, Control.PRESET_CENTER_BOTTOM, 10)
	_build_bar.visible = false
	ui.add_child(_build_bar)


# --- Scenery -----------------------------------------------------------------

func _build_scenery() -> void:
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(160, 130)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("5d7d3c")
	grass.roughness = 1.0
	ground.material_override = grass
	add_child(ground)
	_solid(Vector3(0, -0.5, 0), Vector3(160, 1, 130))

	_piece("building_mine_red", CAVE + Vector3(0, 0, -4.5), 6.0)
	_solid(CAVE + Vector3(0, 2, -4), Vector3(10, 4, 9))
	var ridge := ["mountain_B_grass", "mountain_A", "mountain_C_grass_trees", "mountain_A_grass", "mountain_B"]
	for i in 11:
		if i != 5:
			_piece(ridge[i % ridge.size()], Vector3((i - 5) * 9.0, 0, -26 - (i % 2) * 3), 7.0, i * PI / 3)
	for at: Vector3 in [Vector3(-9.5, 0, -18.5), Vector3(9.5, 0, -18.5)]:
		_piece("rock_single_E", at, 9.0, at.x)
		_solid(at + Vector3.UP, Vector3(4, 2, 3))
	for i in 10:
		for s: float in [-1.0, 1.0]:
			_piece(["trees_A_medium", "trees_B_medium", "trees_A_large"][i % 3], Vector3(s * (28 + (i % 2) * 3), 0, -19 + i * 5), 5.0, i * PI / 3)
	for i in 9:
		_piece("trees_A_large" if i % 2 else "trees_B_medium", Vector3((i - 4) * 7.0, 0, 23), 4.0, i)
	# Invisible edge of the clearing.
	_solid(Vector3(-24.5, 2, 0), Vector3(1, 4, 90))
	_solid(Vector3(24.5, 2, 0), Vector3(1, 4, 90))
	_solid(Vector3(0, 2, 18.5), Vector3(90, 4, 1))
	_solid(Vector3(0, 2, -20), Vector3(90, 4, 1))

	for turn: float in [0.4, 1.6, 2.7]:
		_piece("resource_lumber", Vector3.ZERO, 1.6, turn)
	for i in 8:
		_piece("rock_single_A", Vector3(1.05, 0, 0).rotated(Vector3.UP, TAU * i / 8), 1.8, i)
	var fire := Fx.flame(3.0)
	fire.position = Vector3(0, 0.4, 0)
	add_child(fire)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.4, 0)
	light.light_color = Color("ff9d4a")
	light.light_energy = 0.8
	light.omni_range = 6.0
	add_child(light)
	_solid(Vector3(0, 0.5, 0), Vector3(1.6, 1, 1.6))


func _piece(piece_name: String, at: Vector3, size: float, turn := 0.0, parent: Node = self) -> Node3D:
	var n: Node3D = load(PIECES % piece_name).instantiate()
	n.position = at
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	parent.add_child(n)
	return n


func _solid(at: Vector3, size: Vector3, parent: Node = self) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	parent.add_child(body)
