class_name UnlockBanner
extends PanelContainer
## Announces new buildings near the top of the screen, one after another, without stopping play.

const SECONDS := 4.0

var _waiting: Array[String] = []
var _row := HBoxContainer.new()
var _showing := false


func _ready() -> void:
	add_theme_stylebox_override("panel", Ui.box(Color("1c1826f0"), Ui.GOLD, 3))
	mouse_filter = MOUSE_FILTER_IGNORE
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 18)
	add_child(_row)
	visible = false


func announce(kinds: Array[String]) -> void:
	_waiting.append_array(kinds)
	if not _showing:
		_show_all()


func _show_all() -> void:
	_showing = true
	while not _waiting.is_empty():
		_fill(_waiting.pop_front())
		visible = true
		Music.sting("built")
		reset_size()
		Ui.pin(self, PRESET_CENTER_TOP, 120)
		modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, 0.35)
		tween.tween_interval(SECONDS)
		tween.tween_property(self, "modulate:a", 0.0, 0.5)
		await tween.finished
	visible = false
	_showing = false


func _fill(kind: String) -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_row.add_child(ModelIcon.of_building(kind, 110))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_child(words)
	words.add_child(Ui.label("New building unlocked", 34, Ui.GOLD, true))
	words.add_child(Ui.label(TownLayout.BUILDINGS[kind].name, 28, Ui.PARCHMENT, true))
	words.add_child(Ui.label(TownLayout.BUILDINGS[kind].does, 20))
