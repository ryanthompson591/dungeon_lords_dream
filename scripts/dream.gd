extends Node3D
## Night: the hero is the dungeon. Dig tunnels and place monsters and chests, all paid for in reverie.
## Works with the mouse, keyboard or a gamepad.

const DIG := DreamPanel.DIG
const ERASE := DreamPanel.ERASE

const GOOD := Color(1.0, 0.82, 0.35, 0.55)
const BAD := Color(1.0, 0.3, 0.3, 0.45)
const LOST := Color(1.0, 0.25, 0.25, 0.35)
const ABOVE := Color(0.4, 0.6, 1.0, 0.28) # Where the level above is dug, while choosing a place for stairs up.
const CAMERA_TILT := Vector3(0, 1, 0.52)
const ZOOM_NEAR := 45.0
const ZOOM_FAR := 250.0

var cursor := DungeonLayout.ENTRANCE.get_center() + Vector2i(0, -5)
var tool := DIG
var level := 1 # Which level of the dungeon is being dreamed.

var _look := Vector3.ZERO
var _zoom := 100.0
var _steps: Array[Dictionary] = [] # For each level: tile -> how many tiles from the cave mouth.
var _undrawn: Array[Vector2i] = [] # Tiles changed by the drag in progress.
var _content: Node3D
var _panel := DreamPanel.new()
var _info := Ui.label("", 21)
var _hint := Ui.label("", 24, Color("ffb3a8"))
var _wake: Button
var _other_level: Button # Goes to the other level.
var _news := NewsCard.new()

@onready var _view: DungeonView = $DungeonView
@onready var _camera: Camera3D = $Camera
@onready var _grid: GridOverlay = $Grid


func _ready() -> void:
	_grid.setup(DungeonLayout.SIZE, DungeonView.TILE, DungeonView.tile_center(Vector2i.ZERO), Color(0.55, 0.55, 1.0, 0.3))
	_look = DungeonView.tile_center(DungeonLayout.ENTRANCE.get_center() + Vector2i(0, -5))
	_content = Node3D.new()
	add_child(_content)
	_build_ui()
	_refresh()
	choose_tool(DIG)
	_aim_camera()
	Music.play("dream")
	Music.sting("asleep")
	_announce()


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_changing():
		return
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_pan(-event.relative * _zoom * 0.0011)
			return
		var from := cursor
		_move_cursor(_grid.tile_at(event.position))
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and tool in [DIG, ERASE] and cursor != from:
			_drag(from)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if not _undrawn.is_empty():
			_refresh()
	elif event is InputEventMouseButton and event.pressed:
		_move_cursor(_grid.tile_at(event.position))
		match event.button_index:
			MOUSE_BUTTON_LEFT: use_tool()
			MOUSE_BUTTON_RIGHT: _erase()
			MOUSE_BUTTON_WHEEL_UP: _zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom_by(1.1)
	elif event.is_action_pressed("grid_place"):
		use_tool()
	elif event.is_action_pressed("grid_remove"):
		_erase()
	elif event.is_action_pressed("grid_done"):
		wake()
	elif event.is_action_pressed("other_level"):
		_turn_level()
	elif event.is_action_pressed("tool_next") or event.is_action_pressed("tool_prev"):
		choose_tool(_panel.after(tool, 1 if event.is_action_pressed("tool_next") else -1))
	elif event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		_panel.press_number(event.physical_keycode - KEY_0, event.shift_pressed)
	else:
		var steps := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT, "move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
		for action: String in steps:
			if event.is_action_pressed(action, true):
				_move_cursor((cursor + steps[action]).clamp(Vector2i.ZERO, DungeonLayout.SIZE - Vector2i.ONE))
				_keep_cursor_in_view()
				# Holding the place key while moving keeps digging.
				if tool == DIG and Input.is_action_pressed("grid_place") and _layout().why_not_dig(cursor, Game.reverie) == "":
					use_tool()


func choose_tool(which: String) -> void:
	tool = which
	_panel.choose(tool)
	_hint.text = ""
	match tool:
		_ when _is_locked(): _panel.say(_locked_words())
		DIG: _panel.say("Click or drag to dig. Dig side by side for wider halls.   Right-click: erase   Wheel: zoom   Middle-drag: move")
		ERASE: _panel.say("Click or drag to erase. You get all the %s back." % Game.REVERIE)
		DungeonLayout.CHEST: _panel.say("Chest. Kills fill every chest with coins. Opening one empties them all, so each is a chance to cash in.")
		DungeonLayout.DOOR: _panel.say("Door. Only the hero can open it. Monsters behind it wait until he does, and then it stays open.")
		DungeonLayout.STAIRS_DOWN: _panel.say("Stairs down to %s. The way back up comes with them." % Dungeon.name_of(level + 1))
		DungeonLayout.STAIRS_UP: _panel.say("Stairs up to %s. They come out right above this spot, even inside solid rock." % Dungeon.name_of(level - 1))
		_ when Traps.is_trap(tool): _show_trap_tip()
		_ when Rooms.is_room(tool): _panel.say("%s. %s  Needs a 3 by 3 hall." % [Rooms.ALL[tool].name, Rooms.ALL[tool].does])
		_: _show_monster_tip()
	_paint()


func _layout() -> DungeonLayout:
	return Game.dungeon.level(level)


## Turns to another level, and looks at the stairs there that are closest to where the cursor was.
func show_level(number: int) -> void:
	level = number
	_panel.show_level(level)
	var stairs := _layout().stairs()
	if not stairs.is_empty():
		stairs.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(cursor) < b.distance_squared_to(cursor))
		cursor = stairs[0]
		_look = DungeonView.tile_center(cursor)
		_aim_camera()
	_refresh()
	choose_tool(tool if DungeonLayout.fits_level(tool, level) else DIG)
	if stairs.is_empty() and level > 1:
		_complain("Nothing is dug on %s yet. Build stairs down to it first." % Dungeon.name_of(level))


func _turn_level() -> void:
	if _can_turn_level():
		Sfx.play("click")
		show_level(level % Dungeon.DEPTH + 1)


## There is nothing to see below until he can dream of stairs.
func _can_turn_level() -> bool:
	return level > 1 or Game.dungeon.has_stairs() or Game.is_unlocked(DungeonLayout.STAIRS_DOWN)


func _is_locked() -> bool:
	return not tool in [DIG, ERASE] and not Game.is_unlocked(tool)


func _locked_words() -> String:
	return "%s is locked. %s" % [_panel.name_of(tool), Valley.how_to_unlock(tool)]


## What the chosen monster is worth, which depends on how deep the cursor is.
func _show_monster_tip() -> void:
	var it: Dictionary = DungeonLayout.MONSTERS[tool]
	var steps := _steps[level - 1]
	var depth := DungeonLayout.depth_at(steps.get(cursor, 0))
	var worth := DungeonLayout.worth_at(depth)
	var where := "Depth %d: " % depth if steps.has(cursor) else ""
	var pack: int = it.get("pack", 1)
	var need := "  Needs a 3 by 3 hall." if DungeonLayout.is_boss(tool) else ""
	_panel.say("%s%s. %s  Adds %s to the chests, %d experience.%s" % [where, it.name, it.does, Money.text(roundi(it.coins * worth) * pack), roundi(it.xp * worth) * pack, need])


func _show_trap_tip() -> void:
	var it: Dictionary = Traps.ALL[tool]
	var steps := _steps[level - 1]
	var depth := DungeonLayout.depth_at(steps.get(cursor, 0))
	var pay: Dictionary = Traps.PAY[it.tier]
	var worth := DungeonLayout.worth_at(depth)
	_panel.say("%s%s, %s. %s  Disarming it adds %s to the chests, %d experience." % ["Depth %d: " % depth if steps.has(cursor) else "", it.name, Traps.TIERS[it.tier].to_lower(), it.does, Money.text(roundi(pay.coins * worth)), roundi(pay.xp * worth)])


func use_tool() -> void:
	if tool == ERASE:
		_erase()
		return
	var why := _why_not()
	if why != "":
		_complain(why)
		return
	Game.reverie += _layout().dig(cursor) if tool == DIG else Game.dungeon.place(level, tool, cursor)
	Sfx.play("dig" if tool == DIG else "put" if tool in [DungeonLayout.CHEST, DungeonLayout.DOOR, DungeonLayout.STAIRS_DOWN, DungeonLayout.STAIRS_UP] or Traps.is_trap(tool) or Rooms.is_room(tool) else "summon")
	_refresh()
	if DungeonLayout.is_stairs(tool):
		_hint.text = "They come out on %s. Press %s to go there." % [Dungeon.name_of(Dungeon.beyond(tool, level)), Ui.key("other_level")]


func _why_not() -> String:
	if _is_locked():
		return _locked_words()
	if tool == DIG:
		return _layout().why_not_dig(cursor, Game.reverie)
	return Game.dungeon.why_not_place(level, tool, cursor, Game.reverie)


## Digs or erases every tile between two points, so quick drags leave no gaps. Until the button is
## let go these are only painted, because rebuilding a big dungeon for every tile would stutter.
func _drag(from: Vector2i) -> void:
	var to := cursor
	var changed := false
	while from != to:
		var d := to - from
		from += Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		if tool == ERASE:
			var back := Game.dungeon.erase(level, from)
			Game.reverie += back
			if back > 0:
				changed = true
				_undrawn.append(from)
		elif _layout().why_not_dig(from, Game.reverie) == "":
			Game.reverie += _layout().dig(from)
			changed = true
			_undrawn.append(from)
	if changed:
		Sfx.play("erase" if tool == ERASE else "dig")
		_show_counts()
		_paint()


func _erase() -> void:
	var back := Game.dungeon.erase(level, cursor)
	if back == 0:
		_complain("The cave mouth can't be forgotten." if _layout().is_floor(cursor) else "There is nothing here to forget.")
		return
	Game.reverie += back
	Sfx.play("erase")
	_refresh()


func wake() -> void:
	if Game.dungeon.monster_count() == 0:
		_complain("Place at least one monster before you wake.")
		return
	_steps = Game.dungeon.steps_from_mouth()
	for l in Game.dungeon.levels:
		var why := ""
		var where := []
		for wrong: Array in [
				[l.cut_off_tiles(_steps[l.number - 1]), "The tunnels marked in red don't join up with the cave mouth."],
				[l.cramped_bosses(), "The boss marked in red needs its 3 by 3 hall back."],
				[l.cramped_rooms(), "The room marked in red needs its 3 by 3 hall back."],
				[l.loose_doors(), "The door marked in red needs a tunnel with rock on both sides."]]:
			if why == "" and not wrong[0].is_empty():
				where = wrong[0]
				why = wrong[1]
		if why == "":
			continue
		if l.number != level:
			show_level(l.number)
			_move_cursor(where[0])
			_keep_cursor_in_view()
		_complain(why)
		return
	Game.wake_up()


func _complain(why: String) -> void:
	_hint.text = why
	Sfx.play("deny")


## Tells what can be placed, or turn up in the chests, that couldn't before.
func _announce() -> void:
	var first := Game.announced.is_empty()
	var lines := []
	for id: String in Game.new_to_dungeon():
		if Items.exists(id):
			lines.append(NewsCard.line(_item_picture.bind(id), Items.info(id).name, "Can turn up in your chests now."))
		else:
			lines.append(NewsCard.line(_panel._picture.bind(id), _panel.name_of(id), _about(id)))
	if not lines.is_empty():
		_news.ask("Your dungeon can hold" if first else "New for your dungeon", lines)


func _item_picture(id: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = Items.picture(id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2.ONE * NewsCard.PICTURE
	return picture


func _about(kind: String) -> String:
	match kind:
		DungeonLayout.CHEST: return "Every kill adds coins to it."
		DungeonLayout.DOOR: return "Only the hero can open it."
		DungeonLayout.STAIRS_DOWN: return "Dig a second level below the first."
		DungeonLayout.STAIRS_UP: return "Another way out of the second level."
	if Traps.is_trap(kind):
		return Traps.ALL[kind].does
	if Rooms.is_room(kind):
		return Rooms.ALL[kind].does
	return ("Boss. " if DungeonLayout.is_boss(kind) else "") + DungeonLayout.MONSTERS[kind].does


# --- Looking around ----------------------------------------------------------

func _move_cursor(tile: Vector2i) -> void:
	if tile != cursor and Rect2i(Vector2i.ZERO, DungeonLayout.SIZE).has_point(tile):
		cursor = tile
		_paint()


func _aim_camera() -> void:
	_camera.look_at_from_position(_look + CAMERA_TILT.normalized() * _zoom, _look)


func _pan(by: Vector2) -> void:
	var low := DungeonView.tile_center(Vector2i.ZERO)
	var high := DungeonView.tile_center(DungeonLayout.SIZE - Vector2i.ONE)
	_look = (_look + Vector3(by.x, 0, by.y * 1.15)).clamp(low, high)
	_aim_camera()


func _zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, ZOOM_NEAR, ZOOM_FAR)
	_aim_camera()


func _keep_cursor_in_view() -> void:
	var off := DungeonView.tile_center(cursor) - _look
	var reach := Vector2(_zoom * 0.42, _zoom * 0.24)
	_pan(Vector2(off.x - clampf(off.x, -reach.x, reach.x), off.z - clampf(off.z, -reach.y, reach.y)))


# --- Drawing -----------------------------------------------------------------

func _refresh() -> void:
	var layout := _layout()
	_hint.text = ""
	_undrawn.clear()
	_view.build(layout)
	_view.lower_all_walls()
	for c in _content.get_children():
		c.queue_free()
	if level == 1:
		_label("Cave mouth", Vector3.ZERO)
	for tile: Vector2i in layout.things:
		_show_thing(tile, layout.things[tile])
	_show_counts()
	_paint()


## Also finds what can be reached, which every change may alter.
func _show_counts() -> void:
	var layout := _layout()
	_steps = Game.dungeon.steps_from_mouth()
	_other_level.visible = _can_turn_level()
	_other_level.text = "Level %d of %d  (%s)" % [level, Dungeon.DEPTH, Ui.key("other_level")]
	_panel.refresh(Game.reverie)
	_info.text = "%d %s     Tunnels %d     Monsters %d     Chests %d" % [Game.reverie, Game.REVERIE, layout.tunnels.size(), layout.monster_count(), layout.chest_count()]


func _paint() -> void:
	var marks := []
	if DungeonLayout.MONSTERS.has(tool) and not _is_locked():
		_show_monster_tip()
	elif Traps.is_trap(tool) and not _is_locked():
		_show_trap_tip()
	var layout := _layout()
	if tool == DungeonLayout.STAIRS_UP and not _is_locked():
		for t: Vector2i in Game.dungeon.level(level - 1).floor_tiles():
			marks.append([Rect2i(t, Vector2i.ONE), ABOVE])
	for t in layout.cut_off_tiles(_steps[level - 1]) + layout.cramped_bosses() + layout.cramped_rooms() + layout.loose_doors():
		marks.append([Rect2i(t, Vector2i.ONE), LOST])
	for t in _undrawn:
		marks.append([Rect2i(t, Vector2i.ONE), GOOD if tool == DIG else LOST])
	marks.append([Rect2i(cursor - Vector2i.ONE, Vector2i.ONE * 3) if Rooms.is_room(tool) else Rect2i(cursor, Vector2i.ONE), GOOD if tool != ERASE and _why_not() == "" else BAD])
	_grid.mark(marks)


func _show_thing(tile: Vector2i, kind: String) -> void:
	if DungeonLayout.is_stairs(kind): # The view builds them.
		_label(_panel.name_of(kind), DungeonView.tile_center(tile) + Vector3(0, 0.4, 1.2), 0.6)
		return
	if kind == DungeonLayout.DOOR:
		var door := Door.new()
		door.setup(false)
		door.position = DungeonView.tile_center(tile)
		door.rotation.y = _layout().door_turn(tile)
		_content.add_child(door)
		return
	if Traps.is_trap(kind):
		var trap := Trap.new()
		trap.setup(kind, 1, true)
		trap.position = DungeonView.tile_center(tile)
		trap.rotation.y = _layout().trap_turn(tile)
		trap.scale = Vector3.ONE * 1.3
		_content.add_child(trap)
		_mark_monster(tile, Traps.ALL[kind], 0.36)
		return
	if Rooms.is_room(kind):
		var room := Chamber.new()
		room.setup(kind, _layout().free_corners(tile), true)
		room.position = DungeonView.tile_center(tile)
		_content.add_child(room)
		if kind == Rooms.TREASURY:
			room.show_gold(Game.hoard)
		elif kind == Rooms.PRISON:
			room.show_captives(Game.captives)
		_label(Rooms.ALL[kind].name, room.position + Vector3(0, 0, 3.6), 0.6)
		return
	var it: Dictionary = DungeonLayout.MONSTERS.get(kind, {})
	var is_chest := it.is_empty()
	var m: Node3D = load("res://assets/props/chest.glb" if is_chest else "res://assets/characters/%s.glb" % it.model).instantiate()
	# Brighter and bigger than life, on a glowing mark, so they can be told apart from up here.
	Fx.tint(m, Color(3.2, 2.7, 1.5) if is_chest else Color(3.2, 3.0, 2.8))
	m.scale = Vector3.ONE * (2.2 if is_chest else it.get("scale", 1.7) * 1.35)
	if not is_chest:
		_mark_monster(tile, it)
	m.position = DungeonView.tile_center(tile)
	_content.add_child(m)
	var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	if anim:
		Fx.loop(anim, ["Idle_Combat"])
		anim.play("Idle_Combat")


func _mark_monster(tile: Vector2i, it: Dictionary, words := 0.5) -> void:
	var disc := MeshInstance3D.new()
	disc.mesh = CylinderMesh.new()
	disc.mesh.top_radius = 1.45
	disc.mesh.bottom_radius = 1.45
	disc.mesh.height = 0.05
	disc.material_override = Fx.flat(Color(it.color, 0.55))
	disc.position = DungeonView.tile_center(tile) + Vector3.UP * 0.15
	_content.add_child(disc)
	_label(it.name, DungeonView.tile_center(tile) + Vector3(0, 0, 1.9), words)


func _label(text: String, at: Vector3, size := 1.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.TITLE_FONT
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.022 * size
	l.modulate = Ui.PARCHMENT
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = at + Vector3.UP
	_content.add_child(l)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	# Slim bars along the top and bottom, so the map gets the rest of the screen.
	for edge: Control.LayoutPreset in [Control.PRESET_TOP_WIDE, Control.PRESET_BOTTOM_WIDE]:
		var strip := ColorRect.new()
		strip.color = Color(0.05, 0.04, 0.11, 0.82)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.custom_minimum_size.y = 64 if edge == Control.PRESET_TOP_WIDE else 124
		strip.set_anchors_and_offsets_preset(edge, Control.PRESET_MODE_MINSIZE)
		strip.grow_vertical = Control.GROW_DIRECTION_END if edge == Control.PRESET_TOP_WIDE else Control.GROW_DIRECTION_BEGIN
		ui.add_child(strip)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 22)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(Ui.label("Night %d" % Game.day, 30, Ui.PARCHMENT, true))
	_other_level = Ui.button("", _turn_level)
	_other_level.focus_mode = Control.FOCUS_NONE
	_other_level.custom_minimum_size.x = 190
	_other_level.add_theme_font_size_override("font_size", 19)
	top.add_child(_other_level)
	top.add_child(_info)
	_wake = Ui.button("Wake up  (Enter)", wake)
	_wake.focus_mode = Control.FOCUS_NONE
	_wake.custom_minimum_size.x = 190
	_wake.add_theme_font_size_override("font_size", 19)
	top.add_child(_wake)
	ui.add_child(Ui.pin(top, Control.PRESET_CENTER_TOP, 10))
	ui.add_child(Ui.pin(_hint, Control.PRESET_CENTER_TOP, 72))

	_panel.chosen.connect(choose_tool)
	ui.add_child(_panel)
	Ui.pin(_panel, Control.PRESET_CENTER_BOTTOM, 10)
	ui.add_child(_news)
