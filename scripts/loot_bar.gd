class_name LootBar
extends Control
## Fills as monsters fall. The fuller it is, the likelier the next chest is to hold something from the altar, and the
## better that may be. The marks are where better things begin. See Items.roll.

const BAR := Vector2(250, 20)
const FILL_TIME := 0.5

var danger := 0:
	set(value):
		if value == danger:
			return
		var before := Items.fullness(danger)
		danger = value
		if _tween:
			_tween.kill()
		_tween = create_tween().set_parallel()
		_tween.tween_method(_show, _shown, Items.fullness(danger), FILL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if Items.fullness(danger) > before:
			_tween.tween_method(func(v: float): _flash = v, 1.0, 0.0, FILL_TIME * 1.6)
			if Items.fullness(danger) == 1.0:
				Sfx.play("learn", -4.0)
var _shown := 0.0
var _flash := 0.0
var _tween: Tween


func _init() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_SHRINK_END
	custom_minimum_size = BAR + Vector2(0, 34)


func _show(part: float) -> void:
	_shown = part
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var full := danger >= Items.TIER_3_DANGER
	var words := "Loot is full. Open a chest!" if full else "Loot"
	draw_string_outline(font, Vector2(0, 26), words, HORIZONTAL_ALIGNMENT_RIGHT, BAR.x, 20, 6, Ui.INK)
	draw_string(font, Vector2(0, 26), words, HORIZONTAL_ALIGNMENT_RIGHT, BAR.x, 20, Ui.GOLD if full else Ui.PARCHMENT)
	var bar := Rect2(Vector2(0, 34), BAR)
	draw_rect(bar, Ui.INK)
	var inside := bar.grow(-3)
	draw_rect(inside, Color("3a2f1c"))
	var gold := Color("e0a030").lerp(Color("fff0b0"), _flash)
	draw_rect(Rect2(inside.position, Vector2(inside.size.x * _shown, inside.size.y)), gold)
	draw_rect(Rect2(inside.position, Vector2(inside.size.x * _shown, inside.size.y * 0.35)), Color(1, 1, 1, 0.22))
	var mark := inside.position.x + inside.size.x * Items.fullness(Items.TIER_2_DANGER)
	draw_line(Vector2(mark, inside.position.y), Vector2(mark, inside.end.y), Ui.INK, 3.0)
	if full:
		draw_rect(bar.grow(1), Color("fff0b0"), false, 2.0)
