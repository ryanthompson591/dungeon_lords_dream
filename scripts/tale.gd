extends Control
## Stands in for a comic that isn't drawn yet: tells the story that opens the next quest in a few lines, one at a time.
## The words are in valley.gd. Once scenes/<tale>.tscn exists, that plays instead.

const FADE := 0.6

var _lines: Array[Label] = []
var _shown := 0
var _done := false


func _ready() -> void:
	Music.play("town")
	var tale: Dictionary = Valley.TALES[Valley.QUESTS[Valley.next_tale()].tale]
	var back := ColorRect.new()
	back.color = Color("14101c")
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 50)
	center.add_child(row)
	row.add_child(ModelIcon.make(Townsfolk.model_of(tale.who), 300, Vector3(0.3, 0.1, 1), Rect2(0, 1.45, 0, 1.1)))
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 680
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 24)
	row.add_child(words)
	words.add_child(Ui.label(tale.title, 46, Ui.GOLD, true))
	for text: String in tale.words:
		var line := Ui.label(text, 26)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.modulate.a = 0.0
		words.add_child(line)
		_lines.append(line)
	add_child(Ui.pin(Ui.label("Next: Space, click or gamepad A      Skip: Esc or Start", 18), PRESET_CENTER_BOTTOM, 24))
	_next()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or _done or Game.is_changing():
		return
	if event.is_action_pressed("pause"):
		_finish()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_next()
	else:
		return
	get_viewport().set_input_as_handled()


func _next() -> void:
	if _shown == _lines.size():
		_finish()
		return
	create_tween().tween_property(_lines[_shown], "modulate:a", 1.0, FADE)
	_shown += 1


func _finish() -> void:
	_done = true
	Game.hear_tale()
