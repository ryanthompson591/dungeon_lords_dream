class_name TradePanel
extends CanvasLayer
## A panel over a dark screen where gold is spent: a title, the hero's gold, whatever the trade shows, a line
## of talk and a Done button. See smithy.gd and guild_panel.gd.

signal closed

var _title := ""
var _gold := Ui.label("", 26, Ui.GOLD)
var _body := VBoxContainer.new()
var _said := Ui.label("", 22)


func _ready() -> void:
	layer = 6
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := Ui.panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var top := HBoxContainer.new()
	var title := Ui.label(_title, 38, Ui.PARCHMENT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(title)
	top.add_child(_gold)
	column.add_child(top)
	_body.add_theme_constant_override("separation", 10)
	column.add_child(_body)
	column.add_child(_said)
	var done := Ui.button("Done", close)
	done.name = "Done"
	column.add_child(done)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


## Selects the button of this name, or the first that can be pressed.
func _select(keep := "") -> void:
	var focus := find_child(keep, true, false) as Button if keep != "" else null
	if focus == null or focus.disabled:
		for b: Button in find_children("*", "Button", true, false):
			if not b.disabled:
				focus = b
				break
	focus.grab_focus()


func _button(called: String, text: String, action: Callable, width: int) -> Button:
	var b := Ui.button(text, action)
	b.name = called
	b.custom_minimum_size.x = width
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("disabled", Ui.box(Color("201c2ccc"), Color("3d3650")))
	b.add_theme_color_override("font_disabled_color", Color("8a829e"))
	return b


static func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
