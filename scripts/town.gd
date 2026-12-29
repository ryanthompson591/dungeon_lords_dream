extends Node3D
## Day. It begins as a campfire in a clearing; everything else is up to the player. The cave to the north
## leads into the dungeon, as often as he likes until he sleeps. Later a path opens to the burning town in the south.
## Across the bridge in the east, raiders wait once the lord has been. Press B to build: the view rises and money turns into roads and buildings. G goes straight to the dungeon, and V to
## the quests of the valley.

const CAVE := TownLand.CAVE
const PATH_END := TownLand.PATH_END
const REACH := 5.4
const RAIDERS_TORCHES := 5
const BATTLE := "You hear the sounds of battle to the south."
const PAVED_SPEED := 1.3
const ROAD := "road"
const ERASE := "erase"
const UPGRADE := "upgrade"
const GOOD := Color(1.0, 0.85, 0.35, 0.55)
const BAD := Color(1.0, 0.3, 0.3, 0.45)
const WALK_VIEW := Vector3(0, 14.8, 16.2)
const BUILD_TILT := Vector3(0, 1, 0.62)
const LEVEL_GROWS := 0.05 # How much bigger a building looks with each level.
const ZOOM_NEAR := 30.0
const ZOOM_FAR := 125.0

var hero: Hero
var building := false
var cursor := TownLayout.CAMPFIRE + Vector2i(0, 2)
var tool := ROAD

var _busy := false
var _path_open := false
var _at_path := false
var _crossing := false # He has come onto the bridge from the town's side.
var _works_before := 0 # How much was being built when building began.
var _built: Node3D
var _panel := BuildPanel.new()
var _screen := TownScreen.new()
var _valley := ValleyPanel.new()
var _banner := UnlockBanner.new()
var _news := NewsCard.new()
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
	hero.on_grass = true
	hero.position = Vector3(2.4, 0, 1.6) if Game.hero_died else (CAVE + Vector3(0, 0, 5) if Game.from_cave else Vector3(3.5, 0, 3.5))
	if Game.from_south:
		hero.position = PATH_END + Vector3(0, 0, -5)
	if Game.from_bridge:
		hero.position = _bridge_foot() + Vector3(-2, 0, 0)
	if Game.town.buildings.has(Game.inside):
		hero.position = _doorstep(Game.inside)
	add_child(hero)
	_hero_speed = hero.speed
	_crowd.land = land
	_crowd.hero = hero
	add_child(_crowd)
	_show_town()
	hero.floor_snap_length = 0.6 # Keeps his feet on the ground when running downhill.
	_free_hero()
	hero.face(hero.position + (Vector3.FORWARD if Game.from_south else (Vector3.LEFT if Game.from_bridge else Vector3.BACK)))
	_camera.offset = WALK_VIEW
	_camera.target = hero
	_camera.snap()
	_camera.aim()
	_build_ui()
	Music.play("town")
	add_child(Sfx.loop_at("campfire", Vector3.UP))
	_show_money()
	if Game.town.roads.is_empty() and Game.town.buildings.is_empty():
		Game.town_message += "\nThere is only a campfire here. Press B to build, or sleep by the fire."
	_tell_news()
	if _open_path() and Game.inside == "" and not Game.from_south:
		Game.town_message += "\n" + BATTLE
	if Game.town_message != "":
		_hud.say(Game.town_message.strip_edges(), 6.0)
		Game.town_message = ""
	_unlock()
	if Game.hero_died:
		_wake_up_sore()


func _process(_delta: float) -> void:
	land.keep_in_sight(_overhead.position if building else hero.position)
	var paved: bool = Game.town.knows("paving") and Game.town.is_road(TownLayout.tile_at(hero.position))
	hero.speed = _hero_speed * (PAVED_SPEED if paved else 1.0)
	_hud.set_prompt("" if _busy or building or _valley.visible else _prompt())
	_pass_path()
	_cross_bridge()


# --- Walking around ----------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if Game.is_changing() or _busy or _valley.visible:
		return
	if building:
		_build_input(event)
	elif event.is_action_pressed("build"):
		start_building()
	elif event.is_action_pressed("town_screen"):
		_screen.open()
	elif event.is_action_pressed("enter_dungeon"):
		_interact("cave")
	elif event.is_action_pressed("valley"):
		_go_to_valley()
	elif event.is_action_pressed("interact"):
		_interact(_spot())


## Opens the choice of where to go, once he knows the way.
func _go_to_valley() -> void:
	if not Game.valley_is_open():
		_refuse("Take the path south first." if _path_open else "You know of nothing in the valley yet.")
		return
	hero.lock()
	_valley.open()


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
		"path":
			if Game.laura_home:
				_go_to_valley()
				return
			_busy = true
			hero.lock()
			Game.go_to_burning_town()
		"":
			pass
		_:
			_busy = true
			hero.lock()
			Game.go_inside(spot)


func _spot() -> String:
	if _near(Vector3.ZERO, 3.2):
		return "fire"
	if _path_open and (not Game.laura_home or not Valley.open_quests().is_empty()) and _near(PATH_END, 4.0):
		return "path"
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
		"" when Game.raid_is_on() and _near(_bridge_foot(), 7.0): return "Cross the bridge to fight the raiders with %d of %d hitpoints" % [Game.hitpoints_now(), Game.max_hitpoints()]
		"": return "B   Build"
		"fire": return "E   Sleep%s      B   Build" % (" in your own bed" if Game.town.is_working("house") else " by the fire")
		"cave": return "E   Enter the dungeon with %d of %d hitpoints" % [Game.hitpoints_now(), Game.max_hitpoints()]
		"path" when Game.laura_home: return "E   Go to the valley"
		"path": return "E   Take the path south with %d of %d hitpoints" % [Game.hitpoints_now(), Game.max_hitpoints()]
	return "E   Enter %s      B   Build" % (TownLayout.at_level("house", Game.town.level_of("house"), "name").to_lower() if spot == "house" else "the " + TownLayout.BUILDINGS[TownLayout.kind_of(spot)].name.to_lower())


func _near(point: Vector3, reach: float) -> bool:
	return Hero._flat(hero.global_position - point).length() < reach


## In front of a building's door, or beside the building if something is in the way there.
func _doorstep(kind: String) -> Vector3:
	var corner: Vector2i = Game.town.buildings[kind]
	for side: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		var at := TownLayout.building_center(corner) + Vector3(side.x, 0, side.y) * (TownLand.TILE + 0.9)
		var tile := TownLayout.tile_at(at)
		if (Game.town.is_road(tile) or not Game.town.is_taken(tile)) and not TownLand.is_water(tile):
			return at
	return TownLayout.building_center(corner)


## Shows the path to the south if it is open. True if there is still a battle at the end of it.
func _open_path() -> bool:
	_path_open = Game.south_path_is_open()
	land.show_path(_path_open)
	return _path_open and not Game.burning_town_is_beaten()


## Once he has brought Laura home from the burning town, he turns back at the end of the path if no quest waits.
func _pass_path() -> void:
	var here := _path_open and not building and _near(PATH_END, 4.0)
	if here and not _at_path and Game.laura_home and Valley.open_quests().is_empty():
		_hud.say("You don't feel like revisiting your old town.")
	_at_path = here


## Where the bridge begins on the town's side.
func _bridge_foot() -> Vector3:
	var area := TownLand.bridge_rect()
	return Vector3(area.position.x, 0, area.get_center().y)


## While the raiders hold the far bank, whoever crosses to it has a fight on his hands.
func _cross_bridge() -> void:
	var area := TownLand.bridge_rect()
	var at := Vector2(hero.position.x, hero.position.z)
	if area.grow_individual(0, 1, 0, 1).has_point(at):
		_crossing = _crossing or at.x < area.get_center().x
		return
	if _crossing and at.x >= area.end.x and Game.raid_is_on() and not building and not _busy and not Game.is_changing():
		_busy = true
		hero.lock()
		Game.go_to_valley("raid")
	_crossing = false


func _refuse(why: String) -> void:
	Sfx.play("deny")
	_hud.say(why)


func _show_money() -> void:
	_hud.show_money(Game.money, "", "Day %d" % Game.day)


func _wake_up_sore() -> void:
	_busy = true
	hero.lock("Lie_StandUp")
	await get_tree().create_timer(2.2).timeout
	hero.unlock()
	_busy = false


# --- Building ----------------------------------------------------------------

func start_building() -> void:
	building = true
	_works_before = Game.town.works.size()
	hero.lock()
	# From the cave, look far enough south to see the campfire.
	_overhead.position = land.on_ground(Vector3(hero.position.x, 0, maxf(hero.position.z, -9.0)))
	cursor = TownLayout.tile_at(_overhead.position + Vector3(0, 0, TownLand.TILE)).clamp(Vector2i.ZERO, TownLayout.SIZE - Vector2i.ONE)
	_camera.target = _overhead
	_zoom_by(1.0)
	land.show_grid(true)
	_panel.visible = true
	_corner.visible = false
	_news.close()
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
		_welcome(newcomers)
		_crowd.refresh(Game.town)
	if left > 0:
		news.append("%d %s left, with nowhere to live." % [left, "person" if left == 1 else "people"])
	if Game.town.works.size() > _works_before:
		var last: String = Game.town.works[-1].key
		news.append("%s will be ready in %s. Work is done while you sleep." % [Game.town.called(last), TownLayout.days(Game.town.days_left(last))])
	var was_open := _path_open
	if _open_path() and not was_open:
		news.append(BATTLE)
	if not news.is_empty():
		_hud.say("\n".join(news), 5.0)
		_crowd.refresh(Game.town)
	_unlock()
	Game.save_game()


## Unlocks whatever the town has grown enough for, and says so.
func _unlock() -> void:
	var new: Array[String] = Game.town.unlock()
	if not new.is_empty():
		Game.save_game()
		_banner.announce(new)


## The night's news, at the left of the screen.
func _tell_news() -> void:
	var lines := []
	for n: Dictionary in Game.news:
		lines.append(NewsCard.line(_picture_of.bind(n), n.title, n.words))
	Game.news = []
	if not lines.is_empty():
		_news.tell("Morning news", lines)


func _picture_of(n: Dictionary) -> Control:
	if n.picture == "building":
		return ModelIcon.of_building(n.id, NewsCard.PICTURE)
	var who: Array = Game.town.people.filter(func(p: Dictionary): return p.id == int(n.id))
	return Control.new() if who.is_empty() else ModelIcon.of_person(who[0], NewsCard.PICTURE)


## Those who move in while he is up, because their building has opened.
func _welcome(people: Array) -> void:
	_news.tell("New in town", people.map(func(p: Dictionary): return NewsCard.line(ModelIcon.of_person.bind(p, NewsCard.PICTURE), "A new townsperson has arrived", Townsfolk.introduction(p))))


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
		choose_tool(_panel.after(tool, 1 if event.is_action_pressed("tool_next") else -1))
	elif event.is_action_pressed("build") or event.is_action_pressed("pause") or event.is_action_pressed("grid_done"):
		stop_building()
	elif event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + _panel.tools().size():
		choose_tool(_panel.tools()[event.physical_keycode - KEY_1])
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
		_ when _is_decoration(): tip = "%s: %s Put it beside a road and people will stop at it." % [TownLayout.DECORATIONS[tool].name, TownLayout.DECORATIONS[tool].does]
		UPGRADE: tip = "Click a building to raise it a level."
		_: tip = "%s: %s Ready in %s." % [TownLayout.BUILDINGS[tool].name, TownLayout.BUILDINGS[tool].does, TownLayout.days(Game.town.days_for(TownLayout.BUILDINGS[tool].work))]
	_panel.choose(tool, tip)
	_panel.refresh(Game.town, Game.money)
	_paint()


func use_tool(complain := true) -> void:
	if tool == ERASE:
		_erase(complain)
		return
	var town: TownLayout = Game.town
	var why := _why_not(cursor)
	if why != "":
		if complain:
			_panel.complain(why)
			Sfx.play("deny")
		return
	if tool == ROAD:
		town.roads[cursor] = true
		Game.money -= TownLayout.ROAD_COST
		Sfx.play("place")
	elif tool == UPGRADE:
		var key := town.building_at(cursor)
		Game.money += town.raise(key)
		Sfx.play("hammer")
		Fx.burst(self, land.on_ground(TownLayout.building_center(town.buildings[key])) + Vector3.UP * 2, Color("d9c7a0"), 40, 9.0, 0.3)
	elif _is_decoration():
		town.decorations[cursor] = tool
		Game.money -= TownLayout.DECORATIONS[tool].cost
		Sfx.play("put")
		Fx.burst(self, land.on_ground(TownLayout.tile_center(cursor)) + Vector3.UP, Color("d9c7a0"), 14, 5.0, 0.18)
	else:
		Game.money += town.build(tool, cursor)
		Sfx.play("hammer")
		Fx.burst(self, land.on_ground(TownLayout.building_center(cursor)) + Vector3.UP * 2, Color("d9c7a0"), 40, 9.0, 0.3)
	_changed()


func _erase(complain := true) -> void:
	var town: TownLayout = Game.town
	var kind := town.building_at(cursor)
	if kind != "":
		Game.money += town.demolish(kind)
		if kind == "bank": # His savings come back with it.
			Game.withdraw(Game.banked)
	elif town.roads.erase(cursor):
		Game.money += TownLayout.ROAD_COST
	elif town.decorations.has(cursor):
		Game.money += TownLayout.DECORATIONS[town.decorations[cursor]].cost
		town.decorations.erase(cursor)
	else:
		if complain:
			_panel.complain("There is nothing here to clear.")
		return
	Sfx.play("erase")
	_changed()


func _is_decoration() -> bool:
	return TownLayout.DECORATIONS.has(tool)


## Why the chosen thing can't be put on a tile, or "".
func _why_not(tile: Vector2i) -> String:
	if tool == ROAD:
		return Game.town.why_not_road(tile, Game.money)
	if tool == UPGRADE:
		return Game.town.why_not_raise(Game.town.building_at(tile), Game.money)
	if _is_decoration():
		return Game.town.why_not_decoration(tool, tile, Game.money)
	return Game.town.why_not_building(tool, tile, Game.money)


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
	_panel.refresh(Game.town, Game.money)
	Game.save_game()
	_show_money()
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
	if tool in [ERASE, UPGRADE]:
		var kind: String = Game.town.building_at(cursor)
		if kind != "":
			rect = TownLayout.rect_of(Game.town.buildings[kind])
		ok = tool == UPGRADE and _why_not(cursor) == ""
		if tool == UPGRADE:
			_panel.say(_about_raising(kind))
	else:
		if tool != ROAD and not _is_decoration():
			rect = TownLayout.rect_of(cursor)
		ok = _why_not(cursor) == ""
	land.mark(rect, GOOD if ok else BAD)


## What the next level of a building brings, or why it can't have one.
func _about_raising(key: String) -> String:
	var town: TownLayout = Game.town
	var why := town.why_not_raise(key, 1 << 30)
	if why != "":
		return why
	var kind := TownLayout.kind_of(key)
	var next := town.level_of(key) + 1
	var title: String = TownLayout.at_level(kind, next, "name")
	if title == TownLayout.BUILDINGS[kind].name:
		title += ", level %d" % next
	return "%s: %s %s, ready in %s." % [title, TownLayout.at_level(kind, next, "does"), Money.text(town.raise_cost(key)), TownLayout.days(town.days_for(TownLayout.at_level(kind, next, "work")))]


## Stands the hero on the ground. If something was built on top of him, he moves to the nearest clear spot.
func _free_hero() -> void:
	var under := TownLayout.tile_at(hero.position)
	if Game.town.building_at(under) != "" or Game.town.decorations.has(under):
		var best := Vector3.INF
		for x in TownLayout.SIZE.x:
			for y in TownLayout.SIZE.y:
				var t := Vector2i(x, y)
				var at := TownLayout.tile_center(t)
				if (Game.town.is_road(t) or not Game.town.is_taken(t)) and not TownLand.is_water(t) and Hero._flat(at - hero.position).length() < Hero._flat(best - hero.position).length():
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
		var sort := TownLayout.kind_of(kind)
		var info: Dictionary = TownLayout.BUILDINGS[sort]
		var at := land.on_ground(TownLayout.building_center(Game.town.buildings[kind]))
		var work: Dictionary = Game.town.work_on(kind)
		var size := 1.0 + LEVEL_GROWS * maxi(Game.town.level_of(kind) - 1, 0)
		var tall: float = TownLayout.at_level(sort, Game.town.level_of(kind), "tall")
		var piece := _piece(TownLayout.at_level(sort, Game.town.level_of(kind), "model", sort), at, size, 0.0, _built)
		if sort == "mill":
			Decoration.add_sails(piece, Game.town.is_working(kind) and work.is_empty())
		_solid(at + Vector3.UP * 2, Vector3(4.9, 4, 4.9), _built)
		if not work.is_empty():
			if work.new: # It rises out of the ground as the work gets done.
				piece.position.y -= tall * lerpf(0.8, 0.25, 1.0 - float(work.left) / work.of)
			_scaffold(at, tall * (0.6 if work.new else 0.85))
			_sign("%s\nready in %s" % [Game.town.called(kind), TownLayout.days(Game.town.days_left(kind))], at + Vector3(0, tall * size + 0.5, 0), Color("ffd98a"))
			continue
		var working: bool = Game.town.is_working(kind)
		if working and info.has("many"):
			continue # A sign on every cottage would be a crowd of signs.
		_sign(Game.town.called(kind) if working else info.name + "\nneeds a road to the fire", at + Vector3(0, tall * size + 0.5, 0), Ui.PARCHMENT if working else Color("ffb3a8"))
	for tile: Vector2i in Game.town.decorations:
		_built.add_child(Decoration.make(Game.town, tile, land, hero))


## Poles and planks around a building that is being worked on.
func _scaffold(at: Vector3, tall: float) -> void:
	const HALF := 2.65
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("54402c")
	wood.roughness = 1.0
	for x: int in [-1, 0, 1]:
		for z: int in [-1, 0, 1]:
			if x != 0 or z != 0:
				_beam(at + Vector3(x * HALF, tall / 2 - 0.3, z * HALF), Vector3(0.16, tall + 0.6, 0.16), wood)
	for floor_y: float in [tall * 0.45, tall * 0.9]:
		for side: int in [-1, 1]:
			_beam(at + Vector3(0, floor_y, side * HALF), Vector3(HALF * 2 + 0.5, 0.1, 0.55), wood)
			_beam(at + Vector3(side * HALF, floor_y, 0), Vector3(0.55, 0.1, HALF * 2 + 0.5), wood)


func _beam(at: Vector3, size: Vector3, material: Material) -> void:
	var beam := MeshInstance3D.new()
	beam.mesh = BoxMesh.new()
	beam.mesh.size = size
	beam.material_override = material
	beam.position = at
	_built.add_child(beam)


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
	var entries := [["Build", "build", start_building], ["Dungeon", "enter_dungeon", _interact.bind("cave")], ["Town", "town_screen", _screen.open]]
	if Game.valley_is_open():
		entries.insert(2, ["Valley", "valley", _go_to_valley])
	for entry: Array in entries:
		var b := Ui.button("%s (%s)" % [entry[0], Ui.key(entry[1])], entry[2])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.x = 110
		b.add_theme_font_size_override("font_size", 19)
		_corner.add_child(b)
	ui.add_child(Ui.pin(_corner, Control.PRESET_TOP_LEFT, 16))
	_screen.learned.connect(func(_tech: String) -> void:
		land.show_town(Game.town)
		_show_money())
	ui.add_child(_news)
	ui.add_child(_banner)
	ui.add_child(_screen)
	add_child(_valley)
	_valley.closed.connect(hero.unlock)


# --- Scenery -----------------------------------------------------------------

func _build_scenery() -> void:
	_piece("cave", land.on_ground(CAVE) + Vector3(0, 0, -2.3), 1.0)
	var dream := OmniLight3D.new() # The dream shines out of the cave.
	dream.position = land.on_ground(CAVE) + Vector3(0, 1.3, -1.6)
	dream.light_color = Color("7a4dff")
	dream.light_energy = 1.6
	dream.omni_range = 5.0
	add_child(dream)
	_solid(CAVE + Vector3(0, 2, -4), Vector3(10, 4, 9))
	for at: Vector3 in [CAVE + Vector3(-9.5, 0, 0), CAVE + Vector3(9.5, 0, 0)]:
		_wild_piece("rock_c", land.on_ground(at), 9.0, at.x)
		_solid(at + Vector3.UP, Vector3(4, 2, 3))

	_piece("campfire", Vector3.ZERO, 1.0)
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
	if Game.raid_is_on():
		_light_far_bank()


## The raiders' torches, in a line beyond the bridge.
func _light_far_bank() -> void:
	var end := TownLand.bridge_rect().end
	for i in RAIDERS_TORCHES:
		var at := land.on_ground(Vector3(end.x + 4.5 + 1.2 * (i % 2), 0, end.y - TownLand.TILE / 2 + (i - (RAIDERS_TORCHES - 1) / 2.0) * 3.4))
		_piece("torch", at, 1.0, i)
		var fire := Fx.flame(1.6)
		fire.position = at + Vector3.UP * 2.15
		add_child(fire)
		var light := TorchLight.new()
		light.position = at + Vector3.UP * 2.6
		light.strength = 1.6
		light.omni_range = 5.0
		add_child(light)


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
