class_name Hud
extends CanvasLayer
## Hearts, shield, potions, gold, the "press E" prompt and short messages, used in the crawl and in town.

var _hearts: Control
var _hearts_now := 0
var _hearts_max := 0
var _guard := 0
var _potions := 0
var _gold := Ui.label("", 26, Ui.GOLD)
var _prompt := Ui.label("", 26)
var _message := Ui.label("", 30, Ui.PARCHMENT, true)
var _message_tween: Tween


func _ready() -> void:
	_hearts = Control.new()
	_hearts.position = Vector2(24, 24)
	_hearts.draw.connect(_draw_hearts)
	add_child(_hearts)
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(Ui.pin(_gold, Control.PRESET_TOP_RIGHT, 20))
	add_child(Ui.pin(_prompt, Control.PRESET_CENTER_BOTTOM, 70))
	add_child(Ui.pin(_message, Control.PRESET_CENTER_TOP, 90))


func set_hero(now: int, most: int, guard: int, potions: int) -> void:
	_hearts_now = now
	_hearts_max = most
	_guard = guard
	_potions = potions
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


	for i in _guard:
		var at := Vector2(18 + (_hearts_max + i) * 44, 18)
		_shield(at, 19.0, Ui.INK)
		_shield(at, 15.0, Color("7db8f0"))
	for i in _potions:
		var at := Vector2(18 + i * 30, 62)
		_hearts.draw_rect(Rect2(at + Vector2(-5, -17), Vector2(10, 12)), Ui.INK)
		_hearts.draw_circle(at, 12, Ui.INK)
		_hearts.draw_circle(at, 9, Color("5fe08a"))


func _shield(at: Vector2, size: float, color: Color) -> void:
	_hearts.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.85, -0.9) * size, at + Vector2(0.85, -0.9) * size, at + Vector2(0.8, 0.2) * size, at + Vector2(0, size), at + Vector2(-0.8, 0.2) * size]), color)


func _heart(at: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		points.append(at + size / 16.0 * Vector2(16 * pow(sin(a), 3), -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a))))
	_hearts.draw_colored_polygon(points, color)
