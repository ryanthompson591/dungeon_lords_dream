class_name Hud
extends CanvasLayer
## Hitpoint and experience bars, shield, potions, gold, the "press E" prompt and short messages, used in the crawl and in town.

const BAR := Vector2(380, 28)
const BOSS_BAR := Vector2(560, 16)

var _bar: Control
var _hp := 0
var _hp_max := 0
var _guard := 0
var _potions := 0
var _boss := ""
var _boss_hp := 0
var _boss_hp_max := 1
var _gold := Ui.label("", 26, Ui.GOLD)
var _prompt := Ui.label("", 26)
var _message := Ui.label("", 30, Ui.PARCHMENT, true)
var _message_tween: Tween


func _ready() -> void:
	_bar = Control.new()
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(Ui.pin(_gold, Control.PRESET_TOP_RIGHT, 20))
	add_child(Ui.pin(_prompt, Control.PRESET_CENTER_BOTTOM, 70))
	add_child(Ui.pin(_message, Control.PRESET_CENTER_BOTTOM, 116))


func set_hero(now: int, most: int, guard: int, potions: int) -> void:
	_hp = now
	_hp_max = most
	_guard = guard
	_potions = potions
	_bar.queue_redraw()


## An empty name hides the boss's bar.
func set_boss(boss_name: String, now: int, most: int) -> void:
	if boss_name == _boss and now == _boss_hp:
		return
	_boss = boss_name
	_boss_hp = now
	_boss_hp_max = most
	_bar.queue_redraw()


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


## Everything is drawn around the top middle of the screen.
func _draw_bar() -> void:
	if _hp_max == 0:
		return
	var font := _message.get_theme_default_font()
	var bar := Rect2(-BAR.x / 2, 16, BAR.x, BAR.y)
	_bar.draw_rect(bar.grow(4), Ui.INK)
	_bar.draw_rect(bar, Color("4a2430"))
	_bar.draw_rect(Rect2(bar.position, Vector2(BAR.x * _hp / _hp_max, BAR.y)), Color("c93a40"))
	_bar.draw_string_outline(font, bar.position + Vector2(0, 21), "%d / %d" % [_hp, _hp_max], HORIZONTAL_ALIGNMENT_CENTER, BAR.x, 21, 6, Ui.INK)
	_bar.draw_string(font, bar.position + Vector2(0, 21), "%d / %d" % [_hp, _hp_max], HORIZONTAL_ALIGNMENT_CENTER, BAR.x, 21, Ui.PARCHMENT)
	var xp := Rect2(-BAR.x / 2, 16 + BAR.y + 8, BAR.x, 8)
	_bar.draw_rect(xp.grow(3), Ui.INK)
	_bar.draw_rect(Rect2(xp.position, Vector2(BAR.x * Game.xp / Game.xp_needed(), 8)), Ui.GOLD)
	var name_ := "Level %d" % Game.level
	_bar.draw_string_outline(font, Vector2(-BAR.x / 2 - 122, 42), name_, HORIZONTAL_ALIGNMENT_RIGHT, 108, 24, 6, Ui.INK)
	_bar.draw_string(font, Vector2(-BAR.x / 2 - 122, 42), name_, HORIZONTAL_ALIGNMENT_RIGHT, 108, 24, Ui.PARCHMENT)
	if _boss != "":
		_draw_boss()
	for i in _guard:
		var at := Vector2(BAR.x / 2 + 32 + i * 36, 30)
		_shield(at, 17.0, Ui.INK)
		_shield(at, 13.0, Color("7db8f0"))
	for i in _potions:
		var at := Vector2(BAR.x / 2 + 34 + _guard * 36 + i * 30, 34)
		_bar.draw_rect(Rect2(at + Vector2(-5, -17), Vector2(10, 12)), Ui.INK)
		_bar.draw_circle(at, 12, Ui.INK)
		_bar.draw_circle(at, 9, Color("5fe08a"))


func _draw_boss() -> void:
	var bar := Rect2(-BOSS_BAR.x / 2, 100, BOSS_BAR.x, BOSS_BAR.y)
	_bar.draw_rect(bar.grow(4), Ui.INK)
	_bar.draw_rect(bar, Color("2b2140"))
	_bar.draw_rect(Rect2(bar.position, Vector2(bar.size.x * maxi(_boss_hp, 0) / _boss_hp_max, bar.size.y)), Color("8d46c9"))
	var at := bar.position + Vector2(0, -10)
	_bar.draw_string_outline(Ui.TITLE_FONT, at, _boss, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 24, 6, Ui.INK)
	_bar.draw_string(Ui.TITLE_FONT, at, _boss, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 24, Ui.PARCHMENT)


func _shield(at: Vector2, size: float, color: Color) -> void:
	_bar.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.85, -0.9) * size, at + Vector2(0.85, -0.9) * size, at + Vector2(0.8, 0.2) * size, at + Vector2(0, size), at + Vector2(-0.8, 0.2) * size]), color)
