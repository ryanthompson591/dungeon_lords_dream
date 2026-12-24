extends Node3D
## Night: the hero is the dungeon. Shape it by placing rooms on a big map and digging tunnels.
## Works with the mouse, keyboard or a gamepad.

const TUNNEL := "tunnel"
const ERASE := "erase"
const TOOLS := {
	"skeleton": "1  Skeletons", "warrior": "2  Warriors", "mage": "3  Mages", "treasure": "4  Treasure",
	TUNNEL: "5  Tunnel", ERASE: "6  Erase",
}
const SIZES := {3: "3×3", 4: "4×4", 5: "5×5", 6: "6×6"}

const GOOD := Color(1.0, 0.82, 0.35, 0.55)
const BAD := Color(1.0, 0.3, 0.3, 0.45)
const LOST := Color(1.0, 0.25, 0.25, 0.35)
const CAMERA_TILT := Vector3(0, 1, 0.52)
const ZOOM_NEAR := 45.0
const ZOOM_FAR := 128.0

var cursor := Vector2i(15, 13)
var tool := "skeleton"
var size := 3

var _tunnel_from := Vector2i(-1, -1)
var _plan := {}
var _look := Vector3.ZERO
var _zoom := 100.0
var _content: Node3D
var _tool_buttons := {}
var _size_buttons := {}
var _info := Ui.label("", 21)
var _hint := Ui.label("", 24, Color("ffb3a8"))
var _tip := Ui.label("", 20, Color("c9c4e8"))
var _grow: Button
var _wake: Button

@onready var _view: DungeonView = $DungeonView
@onready var _camera: Camera3D = $Camera
@onready var _grid: GridOverlay = $Grid


func _ready() -> void:
	_grid.setup(DungeonLayout.SIZE, DungeonView.TILE, DungeonView.tile_center(Vector2i.ZERO), Color(0.55, 0.55, 1.0, 0.3))
	_look = DungeonView.tile_center(Vector2i(15, 11)) + Vector3(0, 0, 1)
	_content = Node3D.new()
	add_child(_content)
	_build_ui()
	choose_tool("skeleton")
	choose_size(3)
	_refresh()
	_aim_camera()
	Sfx.play("dream", -4, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_changing():
		return
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_pan(-event.relative * _zoom * 0.0011)
		else:
			_move_cursor(_grid.tile_at(event.position))
			if tool == ERASE and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_erase(false)
	elif event is InputEventMouseButton:
		_move_cursor(_grid.tile_at(event.position))
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					use_tool()
				elif tool == TUNNEL and _tunnel_from.x >= 0 and cursor != _tunnel_from and _plan.get("why", "-") == "":
					use_tool() # Dragging from one room to another digs on release.
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					_cancel_or_erase()
			MOUSE_BUTTON_WHEEL_UP:
				_zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_by(1.1)
	elif event.is_action_pressed("grid_place"):
		use_tool()
	elif event.is_action_pressed("grid_remove"):
		_cancel_or_erase()
	elif event.is_action_pressed("grid_done"):
		wake()
	elif event.is_action_pressed("size_next"):
		choose_size(size + 1 if size < DungeonLayout.MAX_ROOM else DungeonLayout.MIN_ROOM)
	elif event.is_action_pressed("tool_next") or event.is_action_pressed("tool_prev"):
		var keys := TOOLS.keys()
		choose_tool(keys[posmod(keys.find(tool) + (1 if event.is_action_pressed("tool_next") else -1), keys.size())])
	elif event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + TOOLS.size():
		choose_tool(TOOLS.keys()[event.physical_keycode - KEY_1])
	else:
		var steps := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT, "move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
		for action: String in steps:
			if event.is_action_pressed(action, true):
				_move_cursor((cursor + steps[action]).clamp(Vector2i.ZERO, DungeonLayout.SIZE - Vector2i.ONE))
				_keep_cursor_in_view()


func choose_tool(which: String) -> void:
	tool = which
	_tunnel_from = Vector2i(-1, -1)
	Ui.show_choice(_tool_buttons, tool)
	_tip.text = {
		TUNNEL: "Click a room, then another room, tunnel or empty spot. Tunnels are free.",
		ERASE: "Click or drag over rooms and tunnels to forget them.",
	}.get(tool, "Click to place. Bigger rooms hold more.   R: size   Right-click: erase   Wheel: zoom   Middle-drag: move")
	_paint()


func choose_size(tiles: int) -> void:
	size = tiles
	Ui.show_choice(_size_buttons, size)
	_paint()


func use_tool() -> void:
	match tool:
		TUNNEL: _use_tunnel()
		ERASE: _erase()
		_: _use_room()


func _use_room() -> void:
	var here := Game.layout.region_at(cursor)
	if here > 0: # Clicking a room changes what it holds.
		Game.layout.rooms[here].kind = tool
	else:
		var rect := DungeonLayout.room_rect(cursor, size)
		var why := Game.layout.why_not_room(rect, Game.room_limit)
		if why != "":
			_complain(why)
			return
		Game.layout.add_room(rect, tool, Game.room_limit)
	Sfx.play("place")
	_refresh()


func _use_tunnel() -> void:
	if _tunnel_from.x < 0:
		if not Game.layout.is_floor(cursor):
			_complain("Start the tunnel from a room or another tunnel.")
			return
		_tunnel_from = cursor
		_hint.text = ""
		_paint()
		return
	var plan := Game.layout.plan_tunnel(_tunnel_from, cursor)
	if plan.why != "":
		_complain(plan.why)
		return
	Game.layout.dig(plan)
	_tunnel_from = Vector2i(-1, -1)
	Sfx.play("place")
	_refresh()


func _erase(complain := true) -> void:
	if Game.layout.erase(cursor):
		Sfx.play("place", -4)
		_refresh()
	elif complain:
		_complain("The cave mouth can't be forgotten." if Game.layout.region_at(cursor) == 0 else "There is nothing here to forget.")


func _cancel_or_erase() -> void:
	if _tunnel_from.x >= 0:
		_tunnel_from = Vector2i(-1, -1)
		_paint()
	else:
		_erase()


func grow() -> void:
	if Game.buy_room():
		Sfx.play("fanfare", -4)
		_refresh()
	else:
		_complain("You need %d %s to hold another room." % [Game.next_room_cost(), Game.REVERIE])


func wake() -> void:
	if Game.layout.room_count() == 0:
		_complain("Dream at least one room before you wake.")
	elif not Game.layout.unreachable_rooms().is_empty():
		_complain("Dig tunnels to join the rooms marked in red to the cave mouth.")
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
	_view.build(layout)
	_view.lower_all_walls()
	for c in _content.get_children():
		c.queue_free()
	_label("Cave mouth", DungeonView.rect_center(DungeonLayout.ENTRANCE))
	for i in range(1, layout.rooms.size()):
		_show_contents(layout.rooms[i])
	_info.text = "Rooms %d of %d     %d %s     Most gold %d" % [layout.room_count(), Game.room_limit, Game.reverie, Game.REVERIE, layout.total_gold()]
	_grow.text = "+1 room  (%d %s)" % [Game.next_room_cost(), Game.REVERIE]
	_grow.modulate.a = 1.0 if Game.reverie >= Game.next_room_cost() else 0.55
	_paint()


func _paint() -> void:
	var layout: DungeonLayout = Game.layout
	var marks := []
	for i in layout.unreachable_rooms():
		marks.append([layout.rooms[i].rect, LOST])
	var here := Rect2i(cursor, Vector2i.ONE)
	match tool:
		TUNNEL:
			_plan = {}
			if _tunnel_from.x < 0:
				marks.append([_whole(cursor), GOOD if layout.is_floor(cursor) else BAD])
			else:
				marks.append([_whole(_tunnel_from), GOOD])
				_plan = layout.plan_tunnel(_tunnel_from, cursor)
				if _plan.why == "":
					for t: Vector2i in _plan.tiles:
						marks.append([Rect2i(t, Vector2i.ONE), GOOD])
					if layout.is_floor(cursor):
						marks.append([_whole(cursor), GOOD])
				else:
					marks.append([here, BAD])
		ERASE:
			marks.append([_whole(cursor), BAD])
		_:
			if layout.region_at(cursor) > 0:
				marks.append([_whole(cursor), GOOD])
			else:
				var rect := DungeonLayout.room_rect(cursor, size)
				marks.append([rect, GOOD if layout.why_not_room(rect, Game.room_limit) == "" else BAD])
	_grid.mark(marks)


## The room under a tile, or just the tile.
func _whole(tile: Vector2i) -> Rect2i:
	var region: int = Game.layout.region_at(tile)
	return Game.layout.rooms[region].rect if region >= 0 else Rect2i(tile, Vector2i.ONE)


func _show_contents(room: Dictionary) -> void:
	var center := DungeonView.rect_center(room.rect)
	var monsters: int = Game.layout.monster_count(room)
	var count: int = maxi(monsters, Game.layout.chest_count(room))
	var model := "res://assets/dungeon/chest_gold.glb"
	if monsters > 0:
		model = "res://assets/characters/%s.glb" % {"skeleton": "Skeleton_Minion", "warrior": "Skeleton_Warrior", "mage": "Skeleton_Mage"}[room.kind]
	var spread: float = room.rect.size.x * DungeonView.TILE * 0.24
	for n in count:
		var m: Node3D = load(model).instantiate()
		m.scale = Vector3.ONE * (2.6 if monsters > 0 else 3.0)
		m.position = center + (Vector3.ZERO if count == 1 else Vector3(spread, 0, 0).rotated(Vector3.UP, TAU * n / count + (0.0 if count == 2 else PI / 6)))
		_content.add_child(m)
		var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		if anim:
			Fx.loop(anim, ["Idle_Combat"])
			anim.play("Idle_Combat")


func _label(text: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.TITLE_FONT
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.022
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
		strip.custom_minimum_size.y = 64 if edge == Control.PRESET_TOP_WIDE else 98
		strip.set_anchors_and_offsets_preset(edge, Control.PRESET_MODE_MINSIZE)
		strip.grow_vertical = Control.GROW_DIRECTION_END if edge == Control.PRESET_TOP_WIDE else Control.GROW_DIRECTION_BEGIN
		ui.add_child(strip)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 22)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(Ui.label("Night %d" % Game.day, 30, Ui.PARCHMENT, true))
	top.add_child(_info)
	_grow = Ui.button("", grow)
	_wake = Ui.button("Wake up  (Enter)", wake)
	for b: Button in [_grow, _wake]:
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.x = 190
		b.add_theme_font_size_override("font_size", 19)
		top.add_child(b)
	ui.add_child(Ui.pin(top, Control.PRESET_CENTER_TOP, 10))
	ui.add_child(Ui.pin(_hint, Control.PRESET_CENTER_TOP, 72))

	var bottom := VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(_tip)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 6)
	_tool_buttons = Ui.choices(bar, TOOLS, choose_tool, 130)
	var gap := Control.new()
	gap.custom_minimum_size.x = 14
	bar.add_child(gap)
	_size_buttons = Ui.choices(bar, SIZES, choose_size, 62)
	bottom.add_child(bar)
	ui.add_child(Ui.pin(bottom, Control.PRESET_CENTER_BOTTOM, 10))
