class_name TalkPanel
extends CanvasLayer
## A conversation: who is speaking, what they say, and what the hero can answer.

signal closed

var _panel: PanelContainer
var _name := Ui.label("", 32, Ui.GOLD, true)
var _calling := Ui.label("", 20, Color("b9b0d0"))
var _words := Ui.label("", 24)
var _answers := HFlowContainer.new()
var _view: SubViewport
var _model: Node3D
var _person := {}


func _ready() -> void:
	layer = 5
	visible = false
	_panel = Ui.panel()
	_panel.custom_minimum_size = Vector2(1080, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_panel.add_child(row)
	row.add_child(_portrait())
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
	if _model:
		_model.queue_free()
	_model = Townsfolk.make_model(_person)
	_view.add_child(_model)
	var anim: AnimationPlayer = _model.find_child("AnimationPlayer", true, false)
	Fx.loop(anim, ["Idle"])
	anim.play("Idle")


func _portrait() -> Control:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(190, 210)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	frame.add_child(_view)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.6, 0.6, 0)
	light.light_color = Color("ffe2b8")
	_view.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b9b4e0")
	env.environment.ambient_light_energy = 0.4
	_view.add_child(env)
	var camera := Camera3D.new()
	camera.fov = 30
	_view.add_child(camera)
	camera.look_at_from_position(Vector3(0.7, 1.85, 2.6), Vector3(0, 1.62, 0))
	return frame
