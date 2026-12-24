class_name Hud
extends CanvasLayer
## Hearts, gold, the "press E" prompt and short messages, used in the crawl and in town.

var _hearts: Control
var _hearts_now := 0
var _hearts_max := 0
var _gold := Ui.label("", 30, Ui.GOLD)
var _prompt := Ui.label("", 26)
var _message := Ui.label("", 30, Ui.PARCHMENT, true)
var _message_tween: Tween


func _ready() -> void:
	_hearts = Control.new()
	_hearts.position = Vector2(24, 24)
	_hearts.draw.connect(_draw_hearts)
	add_child(_hearts)
	add_child(Ui.pin(_gold, Control.PRESET_TOP_RIGHT, 20))
	add_child(Ui.pin(_prompt, Control.PRESET_CENTER_BOTTOM, 70))
	add_child(Ui.pin(_message, Control.PRESET_CENTER_TOP, 90))


func set_hearts(now: int, most: int) -> void:
	_hearts_now = now
	_hearts_max = most
	_hearts.queue_redraw()


func set_gold(text: String) -> void:
	_gold.text = text


func set_prompt(text: String) -> void:
	_prompt.text = text


func say(text: String, seconds := 3.5) -> void:
	if _message_tween:
		_message_tween.kill()
	_message.text = text
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.8)


func _draw_hearts() -> void:
	for i in _hearts_max:
		var at := Vector2(18 + i * 44, 18)
		_heart(at, 21.0, Ui.INK)
		_heart(at, 16.0, Color("e8434f") if i < _hearts_now else Color("4a4358"))


func _heart(at: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		points.append(at + size / 16.0 * Vector2(16 * pow(sin(a), 3), -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a))))
	_hearts.draw_colored_polygon(points, color)
