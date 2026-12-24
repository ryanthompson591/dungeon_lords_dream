extends Node3D
## Day. It begins as a campfire in a clearing; everything else is up to the player. The cave to the north
## leads into the dungeon, as often as he likes until he sleeps.
## Press B to build: the view rises and gold turns into roads and buildings.

const CAVE := Vector3(0, 0, -33.5)
const REACH := 5.4
const PAVED_SPEED := 1.3
const ROAD := "road"
const ERASE := "erase"
const GOOD := Color(1.0, 0.85, 0.35, 0.55)
const BAD := Color(1.0, 0.3, 0.3, 0.45)
const WALK_VIEW := Vector3(0, 14.8, 16.2)
const BUILD_TILT := Vector3(0, 1, 0.62)
const ZOOM_NEAR := 30.0
const ZOOM_FAR := 125.0

var hero: Hero
var building := false
var cursor := TownLayout.CAMPFIRE + Vector2i(0, 2)
var tool := ROAD

var _busy := false
var _built: Node3D
var _panel := BuildPanel.new()
var _screen := TownScreen.new()
var _corner := HBoxContainer.new() # Buttons for building and the town screen.
var _crowd := TownCrowd.new()
var _hero_speed := 0.0
var _overhead := Node3D.new() # What the camera looks at while building.
var _zoom := 58.0

@onready var _hud: Hud = $Hud
@onready var _camera: FollowCamera = $Camera
@onready var land: TownScenery = $Land


func _ready() -> void:
	_build_scenery()
	_built = Node3D.new()
	add_child(_built)
	add_child(_overhead)
	hero = preload("res://scenes/hero.tscn").instantiate()
	hero.can_fight = false
	hero.position = Vector3(2.4, 0, 1.6) if Game.hero_died else (CAVE + Vector3(0, 0, 5) if Game.from_cave else Vector3(3.5, 0, 3.5))
	add_child(hero)
	_hero_speed = hero.speed
	_crowd.land = land
	_crowd.hero = hero
	add_child(_crowd)
	_show_town()
	hero.floor_snap_length = 0.6 # Keeps his feet on the ground when running downhill.
	_free_hero()
	hero.face(hero.position + Vector3.BACK)
	_camera.offset = WALK_VIEW
	_camera.target = hero
	_camera.snap()
	_camera.aim()
	_build_ui()
	Music.play("town")
	add_child(Sfx.loop_at("campfire", Vector3.UP))
	_show_gold()
	if Game.town.roads.is_empty() and Game.town.buildings.is_empty():
		Game.town_message += "\nThere is only a campfire here. Press B to build, or sleep by the fire."
	if not Game.town.arrived.is_empty():
		Game.town_message += "\n" + _welcome(Game.town.arrived)
		Game.town.arrived = []
	if Game.town_message != "":
		_hud.say(Game.town_message, 6.0)
		Game.town_message = ""
	if Game.hero_died:
		_wake_up_sore()


func _process(_delta: float) -> void:
	land.keep_in_sight(_overhead.position if building else hero.position)
	var paved: bool = Game.town.knows("paving") and Game.town.is_road(TownLayout.tile_at(hero.position))
	hero.speed = _hero_speed * (PAVED_SPEED if paved else 1.0)
	_hud.set_prompt("" if _busy or building else _prompt())


# --- Walking around ----------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if Game.is_changing() or _busy:
		return
	if building:
		_build_input(event)
	elif event.is_action_pressed("build"):
		start_building()
	elif event.is_action_pressed("town_screen"):
		_screen.open()
	elif event.is_action_pressed("interact"):
		_interact(_spot())


func _interact(spot: String) -> void:
	match spot:
		"fire":
			_busy = true
			hero.lock()
			Game.sleep()
		"cave":
			var why := Game.why_not_enter()
			if why != "":
				_refuse(why)
				return
			_busy = true
			hero.lock()
			Game.enter_dungeon()
		"blacksmith":
			_sharpen()
		"tavern":
			_buy_potion()
		"":
			pass
		_:
			_hud.say("%s\n%s" % [TownLayout.BUILDINGS[TownLayout.kind_of(spot)].name, TownLayout.BUILDINGS[TownLayout.kind_of(spot)].does])


func _spot() -> String:
	if _near(Vector3.ZERO, 3.2):
		return "fire"
	var closest := ""
	var gap := REACH
	for kind: String in Game.town.buildings:
		var d := Hero._flat(hero.global_position - TownLayout.building_center(Game.town.buildings[kind])).length()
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
		"cave": return "E   Enter the dungeon with %d of %d hitpoints" % [Game.hitpoints_now(), Game.max_hitpoints()]
		"blacksmith":
			var extra: int = Game.sharpened.get(Game.equipped.weapon, 0)
			var name_: String = Game.item("weapon").name
			return "%s can't get any sharper" % name_ if extra >= Game.MOST_SHARPENED else "E   Sharpen %s: +%d damage (%d gold)" % [name_, Game.SHARPEN_DAMAGE, _sharpen_cost()]
		"tavern":
			return "You can't carry any more potions" if Game.potions >= Game.MOST_POTIONS else "E   Buy a potion (%d gold), carrying %d" % [Game.POTION_COST, Game.potions]
	return "E   " + TownLayout.BUILDINGS[TownLayout.kind_of(spot)].name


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
	# From the cave, look far enough south to see the campfire.
	_overhead.position = land.on_ground(Vector3(hero.position.x, 0, maxf(hero.position.z, -9.0)))
	cursor = TownLayout.tile_at(_overhead.position + Vector3(0, 0, TownLand.TILE)).clamp(Vector2i.ZERO, TownLayout.SIZE - Vector2i.ONE)
	_camera.target = _overhead
	_zoom_by(1.0)
	land.show_grid(true)
	_panel.visible = true
	_corner.visible = false
	_crowd.names_shown = false
	choose_tool(tool)


func stop_building() -> void:
	building = false
	land.show_grid(false)
	_panel.visible = false
	_corner.visible = true
	_crowd.names_shown = true
	_camera.offset = WALK_VIEW
	_camera.v_offset = 0.0
	_camera.target = hero
	_camera.aim()
	_free_hero()
	hero.unlock()
	var before: int = Game.town.people.size()
	var newcomers: Array = Game.town.settle()
	var left: int = before + newcomers.size() - Game.town.people.size()
	var news := PackedStringArray()
	if not newcomers.is_empty():
		news.append(_welcome(newcomers))
	if left > 0:
		news.append("%d %s left, with nowhere to live." % [left, "person" if left == 1 else "people"])
	if not news.is_empty():
		_hud.say("\n".join(news), 5.0)
		_crowd.refresh(Game.town)
	Game.save_game()


func _welcome(people: Array) -> String:
	return "New in town: " + ", ".join(people.map(func(p: Dictionary): return "%s the %s" % [p.name, Townsfolk.JOBS[p.job].one]))


func _build_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_pan(-event.relative * _zoom * 0.0011)
		else:
			var from := cursor
			_move_cursor(_tile_under(event.position))
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT and tool in [ROAD, ERASE] and cursor != from:
				_drag(from)
	elif event is InputEventMouseButton and event.pressed:
		_move_cursor(_tile_under(event.position))
		match event.button_index:
			MOUSE_BUTTON_LEFT: use_tool()
			MOUSE_BUTTON_RIGHT: _erase()
			MOUSE_BUTTON_WHEEL_UP: _zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom_by(1.1)
	elif event.is_action_pressed("grid_place"):
		use_tool()
	elif event.is_action_pressed("grid_remove"):
		_erase()
	elif event.is_action_pressed("tool_next") or event.is_action_pressed("tool_prev"):
		var keys := _panel.buttons.keys()
		choose_tool(keys[posmod(keys.find(tool) + (1 if event.is_action_pressed("tool_next") else -1), keys.size())])
	elif event.is_action_pressed("build") or event.is_action_pressed("pause") or event.is_action_pressed("grid_done"):
		stop_building()
	elif event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + _panel.buttons.size():
		choose_tool(_panel.buttons.keys()[event.physical_keycode - KEY_1])
	else:
		var steps := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT, "move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
		for action: String in steps:
			if event.is_action_pressed(action, true):
				_move_cursor((cursor + steps[action]).clamp(Vector2i.ZERO, TownLayout.SIZE - Vector2i.ONE))
				_keep_cursor_in_view()
				# Holding the place key while moving keeps laying road.
				if tool == ROAD and Input.is_action_pressed("grid_place"):
					use_tool(false)
	get_viewport().set_input_as_handled()


func choose_tool(which: String) -> void:
	tool = which
	var tip := ""
	match tool:
		ROAD: tip = "Drag to lay road. Buildings open once a road joins them to the campfire.   Wheel: zoom   Middle-drag: move"
		ERASE: tip = "Click or drag to clear. You get back what you paid."
		_: tip = "%s: %s" % [TownLayout.BUILDINGS[tool].name, TownLayout.BUILDINGS[tool].does]
	_panel.choose(tool, tip)
	_panel.refresh(Game.town, Game.gold)
	_paint()


func use_tool(complain := true) -> void:
	if tool == ERASE:
		_erase(complain)
		return
	var town: TownLayout = Game.town
	var why := town.why_not_road(cursor, Game.gold) if tool == ROAD else town.why_not_building(tool, cursor, Game.gold)
	if why != "":
		if complain:
			_panel.complain(why)
			Sfx.play("deny")
		return
	if tool == ROAD:
		town.roads[cursor] = true
		Game.gold -= TownLayout.ROAD_COST
		Sfx.play("place")
	else:
		Game.gold += town.build(tool, cursor)
		Sfx.play("hammer")
		Music.sting("built")
		Fx.burst(self, land.on_ground(TownLayout.building_center(cursor)) + Vector3.UP * 2, Color("d9c7a0"), 40, 9.0, 0.3)
	_changed()


func _erase(complain := true) -> void:
	var town: TownLayout = Game.town
	var kind := town.building_at(cursor)
	if kind != "":
		Game.gold += town.demolish(kind)
	elif town.roads.erase(cursor):
		Game.gold += TownLayout.ROAD_COST
	else:
		if complain:
			_panel.complain("There is nothing here to clear.")
		return
	Sfx.play("erase")
	_changed()


## Lays or clears every tile between two points, so quick drags leave no gaps.
func _drag(from: Vector2i) -> void:
	var to := cursor
	while from != to:
		var d := to - from
		from += Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		cursor = from
		use_tool(false)


func _changed() -> void:
	_panel.complain("")
	_panel.refresh(Game.town, Game.gold)
	Game.save_game()
	_show_gold()
	_show_town()
	_paint()


func _move_cursor(tile: Vector2i) -> void:
	if tile != cursor and Rect2i(Vector2i.ZERO, TownLayout.SIZE).has_point(tile):
		cursor = tile
		_paint()


## The tile under a point on the screen.
func _tile_under(screen: Vector2) -> Vector2i:
	var at := land.hit(_camera.project_ray_origin(screen), _camera.project_ray_normal(screen))
	return TownLayout.tile_at(at) if at.is_finite() else Vector2i(-1000, -1000)


func _pan(by: Vector2) -> void:
	var area := TownLayout.world_rect()
	var to := (Vector2(_overhead.position.x, _overhead.position.z) + by * Vector2(1, 1.15)).clamp(area.position, area.end)
	_overhead.position = land.on_ground(Vector3(to.x, 0, to.y))


func _zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, ZOOM_NEAR, ZOOM_FAR)
	_camera.offset = BUILD_TILT.normalized() * _zoom
	_camera.v_offset = -_zoom * 0.1 # The panel covers the bottom, so centre on what is above it.
	_camera.aim()


func _keep_cursor_in_view() -> void:
	var off := TownLayout.tile_center(cursor) - _overhead.position
	var reach := Vector2(_zoom * 0.42, _zoom * 0.22)
	_pan(Vector2(off.x - clampf(off.x, -reach.x, reach.x), off.z - clampf(off.z, -reach.y, reach.y)))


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
	land.mark(rect, GOOD if ok else BAD)


## Stands the hero on the ground. If something was built on top of him, he moves to the nearest clear spot.
func _free_hero() -> void:
	if Game.town.building_at(TownLayout.tile_at(hero.position)) != "":
		var best := Vector3.INF
		for x in TownLayout.SIZE.x:
			for y in TownLayout.SIZE.y:
				var t := Vector2i(x, y)
				var at := TownLayout.tile_center(t)
				if t != TownLayout.CAMPFIRE and Game.town.building_at(t) == "" and not TownLand.is_water(t) and Hero._flat(at - hero.position).length() < Hero._flat(best - hero.position).length():
					best = at
		hero.position = best
	hero.position.y = maxf(hero.position.y, land.ground(hero.position.x, hero.position.z) + 0.05)


func _show_town() -> void:
	land.show_town(Game.town)
	_crowd.refresh(Game.town)
	for c in _built.get_children():
		_built.remove_child(c)
		c.queue_free()
	for kind: String in Game.town.buildings:
		var info: Dictionary = TownLayout.BUILDINGS[TownLayout.kind_of(kind)]
		var at := land.on_ground(TownLayout.building_center(Game.town.buildings[kind]))
		_piece(info.model, at, info.scale, 0.0, _built)
		_solid(at + Vector3.UP * 2, Vector3(4.9, 4, 4.9), _built)
		var working: bool = Game.town.is_working(kind)
		if working and info.has("many"):
			continue # A sign on every cottage would be a crowd of signs.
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
	_panel.chosen.connect(choose_tool)
	_panel.done.connect(stop_building)
	_panel.visible = false
	ui.add_child(_panel)
	_corner.add_theme_constant_override("separation", 8)
	for entry: Array in [["Build (B)", start_building], ["Town (T)", _screen.open]]:
		var b := Ui.button(entry[0], entry[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.x = 110
		b.add_theme_font_size_override("font_size", 19)
		_corner.add_child(b)
	ui.add_child(Ui.pin(_corner, Control.PRESET_TOP_LEFT, 16))
	_screen.learned.connect(func(_tech: String) -> void:
		land.show_town(Game.town)
		_show_gold())
	ui.add_child(_screen)


# --- Scenery -----------------------------------------------------------------

func _build_scenery() -> void:
	_wild_piece("building_mine_red", land.on_ground(CAVE) + Vector3(0, 0, -4.5), 6.0)
	_solid(CAVE + Vector3(0, 2, -4), Vector3(10, 4, 9))
	for at: Vector3 in [Vector3(-9.5, 0, -33.5), Vector3(9.5, 0, -33.5)]:
		_wild_piece("rock_single_E", land.on_ground(at), 9.0, at.x)
		_solid(at + Vector3.UP, Vector3(4, 2, 3))

	for turn: float in [0.4, 1.6, 2.7]:
		_piece("resource_lumber", Vector3.ZERO, 1.6, turn)
	for i in 8:
		_wild_piece("rock_single_A", Vector3(1.05, 0, 0).rotated(Vector3.UP, TAU * i / 8), 1.8, i)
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
	var n: Node3D = load(TownLayout.PIECES % piece_name).instantiate()
	n.position = at
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	parent.add_child(n)
	return n


## A piece painted to match the rocks and trees around the town.
func _wild_piece(piece_name: String, at: Vector3, size: float, turn := 0.0) -> void:
	for m: MeshInstance3D in Fx.meshes(_piece(piece_name, at, size, turn)):
		m.material_override = land.wild


func _solid(at: Vector3, size: Vector3, parent: Node = self) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	parent.add_child(body)
