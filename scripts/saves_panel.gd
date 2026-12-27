class_name SavesPanel
extends ColorRect
## The page for saving to a slot, or loading a saved game or a ready-made start. Opened from the title and the pause menu.

const KINDS := {"slot": "Save", "morning": "Morning", "left": "Game you left"}

var _title: Label
var _columns: HBoxContainer
var _sure := 0 # The used slot that was pressed once already.
var _back_to: Control


func _init() -> void:
	color = Color(0.03, 0.02, 0.08, 0.94)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_title = Ui.label("", 48, Ui.PARCHMENT, true)
	box.add_child(_title)
	_columns = HBoxContainer.new()
	_columns.add_theme_constant_override("separation", 40)
	box.add_child(_columns)
	var back := Ui.button("Back", close)
	back.name = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(box)
	add_child(center)


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()


func open_to_save() -> void:
	_open("Save game")
	var list := _column("")
	for n in range(1, Saves.MOST.slot + 1):
		var used := Saves.exists("slot", n)
		_row(list, "Save %d" % n, Saves.describe(Saves.path("slot", n)) if used else "Empty\n", _save.bind(n))
	_focus_first()


func open_to_load() -> void:
	_open("Load game")
	var list := _column("Saved games")
	for kind: String in KINDS:
		for n in range(1, Saves.MOST[kind] + 1):
			if Saves.exists(kind, n):
				_row(list, KINDS[kind] + (" %d" % n if kind == "slot" else ""), Saves.describe(Saves.path(kind, n)), _load.bind(Saves.path(kind, n)))
	if list.get_child_count() == 0:
		list.add_child(Ui.label("None yet. Save from the pause menu.\nThe game also saves every morning.", 20))
	list = _column("Starting points")
	for i in StoryStarts.ALL.size():
		var start := StoryStarts.ALL[i]
		_row(list, start.name, "Day %d, level %d\n%s" % [start.day, start.level, start.does], Game.start_from.bind(i))
	_focus_first()


func close() -> void:
	visible = false
	if is_instance_valid(_back_to) and _back_to.is_visible_in_tree():
		_back_to.grab_focus()


func _open(title: String) -> void:
	if not visible:
		_back_to = get_viewport().gui_get_focus_owner()
	visible = true
	_sure = 0
	_title.text = title
	for c in _columns.get_children():
		_columns.remove_child(c)
		c.queue_free()


func _column(heading: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	if heading != "":
		column.add_child(Ui.label(heading, 28, Ui.GOLD, true))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	_columns.add_child(column)
	return list


func _row(list: VBoxContainer, title: String, about: String, action: Callable) -> void:
	var b := Ui.button("%s\n%s" % [title, about.replace("\n", "   ")], action)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 19)
	list.add_child(b)


func _focus_first() -> void:
	var first := find_children("*", "Button", true, false).filter(func(b: Button): return b.name != "Back")
	first[0].grab_focus()


func _save(number: int) -> void:
	if Saves.exists("slot", number) and _sure != number:
		open_to_save()
		_sure = number
		var used := _slot_button(number)
		used.text = "Replace save %d?\nPress again to save over it." % number
		used.grab_focus()
		return
	var saved := Saves.save_to_slot(number)
	open_to_save()
	var b := _slot_button(number)
	b.text = b.text.replace("Save %d" % number, "Save %d: saved" % number) if saved else "Could not save here."
	b.grab_focus()


func _slot_button(number: int) -> Button:
	return _columns.find_children("*", "Button", true, false)[number - 1]


func _load(file: String) -> void:
	if not Game.load_from(file):
		_title.text = "That save can't be read"
