extends Node3D
## Night: the hero is the dungeon. Place up to three rooms and choose what each holds.
## Works with the mouse, keyboard or a gamepad.

const OPEN := Color(0.55, 0.6, 1.0, 0.16)
const VALID := Color(0.55, 0.65, 1.0, 0.42)
const CURSOR_OK := Color(1.0, 0.82, 0.35, 0.6)
const CURSOR_BAD := Color(1.0, 0.3, 0.3, 0.5)

var cursor := Vector2i(2, 2)
var brush := DungeonLayout.SKELETON

var _tiles := {}
var _content: Node3D
var _buttons := {}
var _info := Ui.label("", 22)
var _hint := Ui.label("", 26, Color("ffb3a8"))
var _wake: Button

@onready var _view: DungeonView = $DungeonView
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	var middle := DungeonView.cell_center(Vector2i(2, 1)) + Vector3(0, 0, 7.5)
	_camera.look_at_from_position(middle + Vector3(0, 50, 46), middle)
	_content = Node3D.new()
	add_child(_content)
	for x in DungeonLayout.GRID.x:
		for y in DungeonLayout.GRID.y:
			_add_tile(Vector2i(x, y))
	_label_entrance()
	_build_ui()
	_refresh()
	Sfx.play("dream", -4, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_changing():
		return
	if event is InputEventMouseMotion:
		_point_at(event.position)
	elif event is InputEventMouseButton and event.pressed:
		_point_at(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			place()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			forget()
	elif event.is_action_pressed("dream_place"):
		place()
	elif event.is_action_pressed("dream_remove"):
		forget()
	elif event.is_action_pressed("dream_skeleton"):
		choose(DungeonLayout.SKELETON)
	elif event.is_action_pressed("dream_treasure"):
		choose(DungeonLayout.TREASURE)
	elif event.is_action_pressed("dream_wake"):
		wake()
	else:
		var steps := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT, "move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
		for action: String in steps:
			if event.is_action_pressed(action):
				cursor = (cursor + steps[action]).clamp(Vector2i.ZERO, DungeonLayout.GRID - Vector2i.ONE)
				_paint_tiles()


func choose(kind: String) -> void:
	brush = kind
	for k: String in _buttons:
		_buttons[k].button_pressed = k == kind


func place() -> void:
	var why := Game.layout.why_not_place(cursor)
	if why != "":
		_complain(why)
		return
	Game.layout.place(cursor, brush)
	Sfx.play("place")
	_refresh()


func forget() -> void:
	var why := Game.layout.why_not_remove(cursor)
	if why != "":
		_complain(why)
		return
	Game.layout.remove(cursor)
	Sfx.play("place", -4)
	_refresh()


func wake() -> void:
	if Game.layout.rooms.is_empty():
		_complain("Dream at least one room before you wake.")
		return
	Game.wake_up()


func _complain(why: String) -> void:
	_hint.text = why
	Sfx.play("deny")


func _point_at(screen: Vector2) -> void:
	var hit = Plane(Vector3.UP, 0).intersects_ray(_camera.project_ray_origin(screen), _camera.project_ray_normal(screen))
	if hit == null:
		return
	var cell := DungeonView.cell_at(hit)
	if cell != cursor and _tiles.has(cell):
		cursor = cell
		_paint_tiles()


func _refresh() -> void:
	var layout: DungeonLayout = Game.layout
	_hint.text = ""
	_view.build(layout)
	_view.cut_walls_below(-INF, false)
	for c in _content.get_children():
		c.queue_free()
	for cell: Vector2i in layout.rooms:
		_show_contents(cell, layout.rooms[cell])
	_paint_tiles()
	var lines := "Rooms: %d of %d" % [layout.rooms.size(), DungeonLayout.MAX_ROOMS]
	lines += "\nEach chest will hold %d gold" % layout.chest_gold()
	lines += "\nWhole dungeon: %d gold" % layout.total_gold()
	_info.text = lines
	_wake.disabled = layout.rooms.is_empty()
	_wake.modulate.a = 0.5 if _wake.disabled else 1.0


func _show_contents(cell: Vector2i, kind: String) -> void:
	var at := DungeonView.cell_center(cell) + Vector3(0, 0.1, 0.5)
	var model: Node3D
	if kind == DungeonLayout.SKELETON:
		model = load("res://assets/characters/Skeleton_Minion.glb").instantiate()
	else:
		model = load("res://assets/dungeon/chest_gold.glb").instantiate()
	model.scale = Vector3.ONE * (2.6 if kind == DungeonLayout.SKELETON else 3.4)
	model.position = at
	_content.add_child(model)
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if anim:
		Fx.loop(anim, ["Idle_Combat"])
		anim.play("Idle_Combat")


func _add_tile(cell: Vector2i) -> void:
	var tile := MeshInstance3D.new()
	tile.mesh = PlaneMesh.new()
	tile.mesh.size = Vector2.ONE * (DungeonView.CELL - 0.8)
	tile.material_override = Fx.flat(OPEN)
	tile.position = DungeonView.cell_center(cell) + Vector3(0, 0.3, 0)
	add_child(tile)
	_tiles[cell] = tile


func _label_entrance() -> void:
	var l := Label3D.new()
	l.text = "Cave mouth"
	l.font = Ui.TITLE_FONT
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.02
	l.modulate = Ui.PARCHMENT
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 1.5, 1)
	add_child(l)


func _paint_tiles() -> void:
	var layout: DungeonLayout = Game.layout
	for cell: Vector2i in _tiles:
		var mat: StandardMaterial3D = _tiles[cell].material_override
		var can := layout.why_not_place(cell) == ""
		if cell == cursor:
			mat.albedo_color = CURSOR_OK if can else CURSOR_BAD
		elif layout.has_cell(cell):
			mat.albedo_color = Color.TRANSPARENT
		else:
			mat.albedo_color = VALID if can else OPEN


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var top := VBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(Ui.label("Night %d: you are the dungeon" % Game.day, 40, Ui.PARCHMENT, true))
	top.add_child(Ui.label("Place up to %d rooms. Come morning, you must walk through them." % DungeonLayout.MAX_ROOMS, 22, Color("c9c4e8")))
	top.add_child(_hint)
	ui.add_child(Ui.pin(top, Control.PRESET_CENTER_TOP, 16))

	var left := Ui.panel()
	left.mouse_filter = Control.MOUSE_FILTER_STOP
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	left.add_child(list)
	for item: Array in [[DungeonLayout.SKELETON, "1   Skeleton room"], [DungeonLayout.TREASURE, "2   Treasure room"]]:
		var b := Ui.button(item[1], choose.bind(item[0]))
		b.toggle_mode = true
		b.button_pressed = item[0] == brush
		b.focus_mode = Control.FOCUS_NONE
		_buttons[item[0]] = b
		list.add_child(b)
	list.add_child(Ui.label("Click to place\nRight-click or X to remove", 18, Color("c9c4e8")))
	ui.add_child(Ui.pin(left, Control.PRESET_CENTER_LEFT, 20))

	var right := Ui.panel()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	right.add_child(column)
	column.add_child(_info)
	column.add_child(Ui.label("More skeletons make\nricher treasure", 18, Color("c9c4e8")))
	_wake = Ui.button("Wake up  (Enter)", wake)
	_wake.focus_mode = Control.FOCUS_NONE
	column.add_child(_wake)
	ui.add_child(Ui.pin(right, Control.PRESET_CENTER_RIGHT, 20))
