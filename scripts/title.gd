extends Node3D

var _new: Button
var _sure := false


func _ready() -> void:
	var layout := DungeonLayout.new()
	layout.add_room(Rect2i(13, 11, 5, 5), "skeleton", 3)
	layout.add_room(Rect2i(8, 12, 3, 3), "treasure", 3)
	layout.add_room(Rect2i(20, 12, 4, 4), "treasure", 3)
	for goal: Vector2i in [Vector2i(15, 18), Vector2i(9, 13), Vector2i(21, 13)]:
		layout.dig(layout.plan_tunnel(Vector2i(15, 13), goal))
	$DungeonView.build(layout)
	$Camera.look_at_from_position(Vector3(4, 10, 6), Vector3(0, 1, -13))

	var ui := CanvasLayer.new()
	add_child(ui)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.08, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.add_child(Ui.label("Dungeon Game", 84, Ui.PARCHMENT, true))
	box.add_child(Ui.label("By night you dream the dungeon. By day you survive it.", 26))
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 10)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(menu)
	_new = Ui.button("New game", _start)
	if Game.has_save():
		menu.add_child(Ui.button("Continue", Game.continue_game))
	menu.add_child(_new)
	menu.add_child(Ui.button("Quit", get_tree().quit))
	box.add_child(Ui.label(Ui.CONTROLS, 18, Color("c9c4e8")))
	ui.add_child(Ui.pin(box, Control.PRESET_CENTER))
	menu.get_child(0).grab_focus()


func _process(delta: float) -> void:
	$DungeonView.rotate_y(delta * 0.03)


func _start() -> void:
	if Game.has_save() and not _sure:
		_sure = true
		_new.text = "Erase save and start?"
		return
	Game.new_game()
