class_name Purse
extends Control
## An amount of money drawn as coins: a gold, a silver and a copper one, each with how many there are.

const GAP := 12.0 # Between one kind of coin and the next.

var amount := 0:
	set(value):
		amount = value
		update_minimum_size()
		queue_redraw()
var _size: int


func _init(font_size := 26) -> void:
	_size = font_size
	mouse_filter = MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	var wide := -GAP
	for pile: Array in _piles():
		wide += _width(pile[0]) + GAP
	return Vector2(wide, _size * 1.4)


func _draw() -> void:
	var font := get_theme_default_font()
	var r := _size * 0.4
	var at := Vector2(size.x - get_minimum_size().x, size.y / 2) # Kept to the right.
	for pile: Array in _piles():
		var coin := at + Vector2(r + 1, 0)
		draw_circle(coin, r + 2, Ui.INK, true, -1, true)
		draw_circle(coin, r, pile[1], true, -1, true)
		draw_circle(coin, r * 0.62, (pile[1] as Color).darkened(0.35), false, 2.0, true)
		var words := Vector2(at.x + r * 2 + 7, at.y + _size * 0.36)
		draw_string_outline(font, words, pile[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 6, Ui.INK)
		draw_string(font, words, pile[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _size, Ui.PARCHMENT)
		at.x += _width(pile[0]) + GAP


## [how many, colour] for each kind of coin there is any of.
func _piles() -> Array:
	var out := []
	var counts := Money.split(amount)
	for i in counts.size():
		if counts[i] > 0 or (amount == 0 and i == counts.size() - 1):
			out.append([str(counts[i]), Money.COINS[i].color])
	return out


func _width(number: String) -> float:
	return _size * 0.8 + 7 + get_theme_default_font().get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
