class_name NewsCard
extends Control
## A card that tells the player what is new: a title, and a line with a picture for each thing.
## ask() puts it in the middle of the screen until a key or button is pressed. tell() puts it at the left for a while,
## without stopping play.

const PICTURE := 56
const MOST_LINES := 5 # At the left. The rest are only counted.
const TWO_COLUMNS := 5 # In the middle, this many lines or more stand side by side in pairs.
const SECONDS := 5.0 # How long it stays at the left,
const SECONDS_EACH := 1.5 # and longer for each line.
const TOP := 84 # Under the buttons in the town's corner.
const FIRST_WAIT := 0.5 # So that a key pressed as the screen changes doesn't close it unread.

var waiting := false # In the middle, until it is closed.

var _shown_for := 0.0
var _shade := ColorRect.new()
var _center := CenterContainer.new()
var _panel := PanelContainer.new()
var _tween: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.color = Color(0.02, 0.02, 0.05, 0.55)
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_shade)
	_center.set_anchors_preset(PRESET_FULL_RECT)
	_center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_center)
	_panel.add_theme_stylebox_override("panel", Ui.box(Color("1c1826f0"), Ui.GOLD, 3))
	_panel.get_theme_stylebox("panel").set_content_margin_all(18)
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_center.add_child(_panel)


## One line of the card. picture makes what stands beside the words.
static func line(picture: Callable, title: String, words: String) -> Dictionary:
	return {"picture": picture, "title": title, "words": words}


func ask(title: String, lines: Array) -> void:
	_open(title, lines, 2 if lines.size() >= TWO_COLUMNS else 1, "Press any key to begin")
	_shade.visible = true
	_place(_center)
	_shown_for = 0.0
	waiting = true


func tell(title: String, lines: Array) -> void:
	var more := lines.size() - MOST_LINES
	_open(title, lines.slice(0, MOST_LINES), 1, "And %d more." % more if more > 0 else "")
	_shade.visible = false
	_place(self)
	_panel.position = Vector2(16, TOP)
	_panel.reset_size()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.35)
	_tween.tween_interval(SECONDS + SECONDS_EACH * mini(lines.size(), MOST_LINES))
	_tween.tween_property(self, "modulate:a", 0.0, 0.6)
	_tween.tween_callback(close)


func close() -> void:
	waiting = false
	visible = false
	if _tween:
		_tween.kill()


func _place(where: Control) -> void:
	if _panel.get_parent() != where:
		_panel.reparent(where, false)


func _open(title: String, lines: Array, columns: int, under: String) -> void:
	close()
	modulate.a = 1.0
	visible = true
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()
	var all := VBoxContainer.new()
	all.mouse_filter = MOUSE_FILTER_IGNORE
	all.add_theme_constant_override("separation", 12)
	_panel.add_child(all)
	all.add_child(Ui.label(title, 34, Ui.GOLD, true))
	var grid := GridContainer.new()
	grid.columns = columns
	grid.mouse_filter = MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 12)
	all.add_child(grid)
	for l: Dictionary in lines:
		grid.add_child(_row(l))
	if under != "":
		all.add_child(Ui.label(under, 19, Color("c9c4e8")))


func _row(l: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	var picture: Control = l.picture.call()
	picture.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	for part: Label in [Ui.label(l.title, 24, Ui.PARCHMENT, true), Ui.label(l.words, 19, Color("d9cfb8"))]:
		part.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(part)
	return row


func _process(delta: float) -> void:
	if waiting and not Game.is_changing():
		_shown_for += delta


## While it waits, nothing under it hears a key or a click. A click closes it when the button is let go, so that moving on
## with the button down doesn't dig.
func _input(event: InputEvent) -> void:
	if not waiting or not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	var wheel: bool = event is InputEventMouseButton and event.button_index > MOUSE_BUTTON_MIDDLE
	var done: bool = event.is_released() if event is InputEventMouseButton else event.is_pressed() and not event.is_echo()
	if done and not wheel and _shown_for >= FIRST_WAIT:
		Sfx.play("click")
		close()
