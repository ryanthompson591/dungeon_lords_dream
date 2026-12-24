class_name TalkPanel
extends CanvasLayer
## A conversation: who is speaking, what they say, and what the hero can answer.

signal closed

var _panel: PanelContainer
var _name := Ui.label("", 32, Ui.GOLD, true)
var _calling := Ui.label("", 20, Color("b9b0d0"))
var _words := Ui.label("", 24)
var _answers := HFlowContainer.new()
var _face := CenterContainer.new()
var _person := {}


func _ready() -> void:
	layer = 5
	visible = false
	_panel = Ui.panel()
	_panel.custom_minimum_size = Vector2(1080, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_panel.add_child(row)
	_face.custom_minimum_size = Vector2.ONE * 200
	row.add_child(_face)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	row.add_child(column)
	for l: Label in [_name, _calling, _words]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(l)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size.y = 76
	_words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_answers.add_theme_constant_override("h_separation", 10)
	_answers.add_theme_constant_override("v_separation", 8)
	column.add_child(_answers)
	add_child(Ui.pin(_panel, Control.PRESET_CENTER_BOTTOM, 24))


## Answers are [text, what to do]. The last one is usually a goodbye.
func say(person: Dictionary, calling: String, words: String, answers: Array) -> void:
	if person != _person:
		_person = person
		_show_face()
	_name.text = person.name
	_calling.text = calling
	_words.text = words
	for c in _answers.get_children():
		_answers.remove_child(c)
		c.queue_free()
	for a: Array in answers:
		var b := Ui.button(a[0], a[1])
		b.custom_minimum_size.x = 120
		b.add_theme_font_size_override("font_size", 20)
		_answers.add_child(b)
	visible = true
	_answers.get_child(0).grab_focus()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause") and not Game.is_changing():
		close()
		get_viewport().set_input_as_handled()


func _show_face() -> void:
	for c in _face.get_children():
		c.queue_free()
	_face.add_child(ModelIcon.of_person(_person, 200))
