class_name PackView
extends VBoxContainer
## The hero's pack: its slots, and a bar for how much of what he can carry is in it.

const BAR := Vector2(200, 16)

var grid := StashGrid.new(Game.pack)
var _words := Ui.label("", 19)
var _bar := Control.new()


func _init() -> void:
	add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var title := Ui.label("Your pack", 23, Ui.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_words)
	_bar.custom_minimum_size = BAR
	_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_weight)
	top.add_child(_bar)
	add_child(top)
	add_child(grid)


func refresh() -> void:
	grid.refresh()
	_words.text = "Weight %d of %d" % [Game.pack.weight(), Game.pack_weight()]
	_bar.queue_redraw()


func _draw_weight() -> void:
	var part := minf(float(Game.pack.weight()) / Game.pack_weight(), 1.0)
	_bar.draw_rect(Rect2(Vector2.ZERO, BAR), Ui.INK)
	_bar.draw_rect(Rect2(Vector2.ONE * 2, BAR - Vector2.ONE * 4), Color("33402f"))
	_bar.draw_rect(Rect2(Vector2.ONE * 2, Vector2((BAR.x - 4) * part, BAR.y - 4)), Color("c93a40") if part > 0.95 else (Color("d99a3a") if part > 0.7 else Color("6fbf5a")))
