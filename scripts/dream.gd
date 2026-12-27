extends Node3D
## Night: the hero is the dungeon. Dig tunnels and place monsters and chests, all paid for in reverie.
## Works with the mouse, keyboard or a gamepad.

const DIG := "dig"
const ERASE := "erase"
const TOOLS := [DIG, "skeleton", "mage", "warrior", DungeonLayout.CHEST, ERASE, "captain", "archmage", "king", "boneling", "burster", "ghoul", "guard", "gravecaller", DungeonLayout.DOOR, "cinderbone"]

const GOOD := Color(1.0, 0.82, 0.35, 0.55)
const BAD := Color(1.0, 0.3, 0.3, 0.45)
const LOST := Color(1.0, 0.25, 0.25, 0.35)
const CAMERA_TILT := Vector3(0, 1, 0.52)
const ZOOM_NEAR := 45.0
const ZOOM_FAR := 250.0

var cursor := DungeonLayout.ENTRANCE.get_center() + Vector2i(0, -5)
var tool := DIG

var _look := Vector3.ZERO
var _zoom := 100.0
var _steps := {} # Tile -> how many tiles from the cave mouth.
var _undrawn: Array[Vector2i] = [] # Tiles changed by the drag in progress.
var _content: Node3D
var _tool_buttons := {}
var _info := Ui.label("", 21)
var _hint := Ui.label("", 24, Color("ffb3a8"))
var _tip := Ui.label("", 20, Color("c9c4e8"))
var _wake: Button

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
	elif event.is_action_pressed("tool_next") or event.is_action_pressed("tool_prev"):
		choose_tool(TOOLS[posmod(TOOLS.find(tool) + (1 if event.is_action_pressed("tool_next") else -1), TOOLS.size())])
	elif event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + (TOOLS.size() - 9 if event.shift_pressed else 9):
		choose_tool(TOOLS[event.physical_keycode - KEY_1 + (9 if event.shift_pressed else 0)])
	else:
		var steps := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT, "move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
		for action: String in steps:
			if event.is_action_pressed(action, true):
				_move_cursor((cursor + steps[action]).clamp(Vector2i.ZERO, DungeonLayout.SIZE - Vector2i.ONE))
				_keep_cursor_in_view()
				# Holding the place key while moving keeps digging.
				if tool == DIG and Input.is_action_pressed("grid_place") and Game.layout.why_not_dig(cursor, Game.reverie) == "":
					use_tool()


func choose_tool(which: String) -> void:
	tool = which
	Ui.show_choice(_tool_buttons, tool)
	match tool:
		DIG: _tip.text = "Click or drag to dig. Dig side by side for wider halls.   Right-click: erase   Wheel: zoom   Middle-drag: move"
		ERASE: _tip.text = "Click or drag to erase. You get all the %s back." % Game.REVERIE
		DungeonLayout.CHEST: _tip.text = "Kills fill every chest with coins. Opening one empties them all, so each is a chance to cash in."
		DungeonLayout.DOOR: _tip.text = "Only the hero can open a door. Monsters behind it wait until he does, and then it stays open."
		_: _show_monster_tip()
	_paint()


func _locked_words() -> String:
	return "%s is locked. Beat the burning town first: the path south opens at level 5, once you have a house." % DungeonLayout.MONSTERS[tool].name


## What the chosen monster is worth, which depends on how deep the cursor is.
func _show_monster_tip() -> void:
	if DungeonLayout.is_locked(tool, Game.laura_home):
		_tip.text = _locked_words()
		return
	var it: Dictionary = DungeonLayout.MONSTERS[tool]
	var depth := DungeonLayout.depth_at(_steps.get(cursor, 0))
	var worth := DungeonLayout.worth_at(depth)
	var where := "Depth %d: " % depth if _steps.has(cursor) else ""
	var pack: int = it.get("pack", 1)
	var need := "  Needs a 3 by 3 hall." if DungeonLayout.is_boss(tool) else ""
	_tip.text = "%s%s. %s  Adds %s to the chests, %d experience.%s" % [where, it.name, it.does, Money.text(roundi(it.coins * worth) * pack), roundi(it.xp * worth) * pack, need]


func use_tool() -> void:
	if tool == ERASE:
		_erase()
		return
	var why := _why_not()
	if why != "":
		_complain(why)
		return
	Game.reverie += Game.layout.dig(cursor) if tool == DIG else Game.layout.place(tool, cursor)
	Sfx.play("dig" if tool == DIG else "put" if tool in [DungeonLayout.CHEST, DungeonLayout.DOOR] else "summon")
	_refresh()


func _why_not() -> String:
	if DungeonLayout.is_locked(tool, Game.laura_home):
		return _locked_words()
	if tool == DIG:
		return Game.layout.why_not_dig(cursor, Game.reverie)
	return Game.layout.why_not_place(tool, cursor, Game.reverie)


## Digs or erases every tile between two points, so quick drags leave no gaps. Until the button is
## let go these are only painted, because rebuilding a big dungeon for every tile would stutter.
func _drag(from: Vector2i) -> void:
	var to := cursor
	var changed := false
	while from != to:
		var d := to - from
		from += Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		if tool == ERASE:
			var back := Game.layout.erase(from)
			Game.reverie += back
			if back > 0:
				changed = true
				_undrawn.append(from)
		elif Game.layout.why_not_dig(from, Game.reverie) == "":
			Game.reverie += Game.layout.dig(from)
			changed = true
			_undrawn.append(from)
	if changed:
		Sfx.play("erase" if tool == ERASE else "dig")
		_show_counts()
		_paint()


func _erase() -> void:
	var back := Game.layout.erase(cursor)
	if back == 0:
		_complain("The cave mouth can't be forgotten." if Game.layout.is_floor(cursor) else "There is nothing here to forget.")
		return
	Game.reverie += back
	Sfx.play("erase")
	_refresh()


func wake() -> void:
	if Game.layout.monster_count() == 0:
		_complain("Place at least one monster before you wake.")
	elif not Game.layout.cut_off_tiles().is_empty():
		_complain("The tunnels marked in red don't join up with the cave mouth.")
	elif not Game.layout.cramped_bosses().is_empty():
		_complain("The boss marked in red needs its 3 by 3 hall back.")
	elif not Game.layout.loose_doors().is_empty():
		_complain("The door marked in red needs a tunnel with rock on both sides.")
	else:
		Game.wake_up()


func _complain(why: String) -> void:
	_hint.text = why
	Sfx.play("deny")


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
	var layout: DungeonLayout = Game.layout
	_hint.text = ""
	_undrawn.clear()
	_steps = {}
	layout.paths_to(DungeonLayout.ENTRANCE.get_center(), _steps)
	_view.build(layout)
	_view.lower_all_walls()
	for c in _content.get_children():
		c.queue_free()
	_label("Cave mouth", Vector3.ZERO)
	for tile: Vector2i in layout.things:
		_show_thing(tile, layout.things[tile])
	_show_counts()
	_paint()


func _show_counts() -> void:
	var layout: DungeonLayout = Game.layout
	_info.text = "%d %s     Tunnels %d     Monsters %d     Chests %d" % [Game.reverie, Game.REVERIE, layout.tunnels.size(), layout.monster_count(), layout.chest_count()]


func _paint() -> void:
	var marks := []
	if DungeonLayout.MONSTERS.has(tool):
		_show_monster_tip()
	for t in Game.layout.cut_off_tiles() + Game.layout.cramped_bosses() + Game.layout.loose_doors():
		marks.append([Rect2i(t, Vector2i.ONE), LOST])
	for t in _undrawn:
		marks.append([Rect2i(t, Vector2i.ONE), GOOD if tool == DIG else LOST])
	marks.append([Rect2i(cursor, Vector2i.ONE), GOOD if tool != ERASE and _why_not() == "" else BAD])
	_grid.mark(marks)


func _show_thing(tile: Vector2i, kind: String) -> void:
	if kind == DungeonLayout.DOOR:
		var door := Door.new()
		door.setup(false)
		door.position = DungeonView.tile_center(tile)
		door.rotation.y = Game.layout.door_turn(tile)
		_content.add_child(door)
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


func _mark_monster(tile: Vector2i, it: Dictionary) -> void:
	var disc := MeshInstance3D.new()
	disc.mesh = CylinderMesh.new()
	disc.mesh.top_radius = 1.45
	disc.mesh.bottom_radius = 1.45
	disc.mesh.height = 0.05
	disc.material_override = Fx.flat(Color(it.color, 0.55))
	disc.position = DungeonView.tile_center(tile) + Vector3.UP * 0.15
	_content.add_child(disc)
	_label(it.name, DungeonView.tile_center(tile) + Vector3(0, 0, 1.9), 0.5)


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
		strip.custom_minimum_size.y = 64 if edge == Control.PRESET_TOP_WIDE else 156
		strip.set_anchors_and_offsets_preset(edge, Control.PRESET_MODE_MINSIZE)
		strip.grow_vertical = Control.GROW_DIRECTION_END if edge == Control.PRESET_TOP_WIDE else Control.GROW_DIRECTION_BEGIN
		ui.add_child(strip)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 22)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(Ui.label("Night %d" % Game.day, 30, Ui.PARCHMENT, true))
	top.add_child(_info)
	_wake = Ui.button("Wake up  (Enter)", wake)
	_wake.focus_mode = Control.FOCUS_NONE
	_wake.custom_minimum_size.x = 190
	_wake.add_theme_font_size_override("font_size", 19)
	top.add_child(_wake)
	ui.add_child(Ui.pin(top, Control.PRESET_CENTER_TOP, 10))
	ui.add_child(Ui.pin(_hint, Control.PRESET_CENTER_TOP, 72))

	var bottom := VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(_tip)
	# Two rows: the first nine tools on the number keys, the rest on Shift with a number.
	for row: Array in [TOOLS.slice(9), TOOLS.slice(0, 9)]:
		var bar := HBoxContainer.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_constant_override("separation", 6)
		bar.alignment = BoxContainer.ALIGNMENT_CENTER
		var names := {}
		for which: String in row:
			var n := TOOLS.find(which)
			names[which] = "%s  %s" % [n + 1 if n < 9 else "Shift+%d" % (n - 8), _tool_name(which)]
		_tool_buttons.merge(Ui.choices(bar, names, choose_tool, 112))
		bottom.add_child(bar)
	for which: String in _tool_buttons:
		var locked := DungeonLayout.is_locked(which, Game.laura_home)
		if locked:
			_tool_buttons[which].modulate = Color(1, 1, 1, 0.45)
		if TOOLS.find(which) >= 9: # Their names are longer, with Shift in front.
			_tool_buttons[which].add_theme_font_size_override("font_size", 16)
		elif locked: # Three of these share the wider row, which has to fit the screen.
			_tool_buttons[which].add_theme_font_size_override("font_size", 14)
	ui.add_child(Ui.pin(bottom, Control.PRESET_CENTER_BOTTOM, 10))


func _tool_name(which: String) -> String:
	match which:
		DIG: return "Tunnel (%d)" % DungeonLayout.TUNNEL_COST
		ERASE: return "Erase"
		DungeonLayout.DOOR: return "Door (%d)" % DungeonLayout.DOOR_COST
		DungeonLayout.CHEST: return "Chest (%d)" % DungeonLayout.CHEST_COST
	if DungeonLayout.is_locked(which, Game.laura_home):
		return "%s (locked)" % DungeonLayout.MONSTERS[which].name
	return "%s (%d)" % [DungeonLayout.MONSTERS[which].name, DungeonLayout.cost_of(which)]
