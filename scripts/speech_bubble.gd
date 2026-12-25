class_name SpeechBubble
extends PanelContainer
## Words that hang over someone's head for a moment. Add it to a CanvasLayer.

const PAPER := Color("f2e3c2f5")
const WIDEST := 340.0
const TAIL := 12.0
const EDGE := 8.0 # Kept clear at the edges of the screen.

var _over: Node3D
var _height: float
var _point := Vector2.ZERO # Where the tail points, on the screen.


## Seconds are worked out from how long the words take to read.
static func say(layer: Node, over: Node3D, words: String, height: float) -> SpeechBubble:
	var b := SpeechBubble.new()
	b._over = over
	b._height = height
	b.mouse_filter = MOUSE_FILTER_IGNORE
	var box := Ui.box(PAPER, Ui.INK)
	box.set_corner_radius_all(12)
	box.content_margin_top = 7
	box.content_margin_bottom = 8
	b.add_theme_stylebox_override("panel", box)
	var text := Ui.label(words, 20, Ui.INK)
	text.remove_theme_constant_override("outline_size")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font := text.get_theme_font("font")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	if wide > WIDEST:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = WIDEST
	b.add_child(text)
	b.modulate.a = 0.0
	layer.add_child(b)
	var tween := b.create_tween()
	tween.tween_property(b, "modulate:a", 1.0, 0.15)
	tween.tween_interval(1.8 + words.length() * 0.045)
	tween.tween_property(b, "modulate:a", 0.0, 0.4)
	tween.tween_callback(b.queue_free)
	return b


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(_over) or not camera or not _over.is_visible_in_tree():
		queue_free()
		return
	var head := _over.global_position + Vector3.UP * _height
	visible = not camera.is_position_behind(head)
	_point = camera.unproject_position(head)
	size = get_combined_minimum_size()
	var room := get_viewport_rect().size - size - Vector2.ONE * EDGE
	position = (_point - Vector2(size.x / 2, size.y + TAIL)).clamp(Vector2.ONE * EDGE, room)
	queue_redraw()


func _draw() -> void:
	var x := clampf(_point.x - position.x, 24.0, size.x - 24.0)
	var tail := PackedVector2Array([Vector2(x - 9, size.y - 2), Vector2(x, size.y + TAIL), Vector2(x + 9, size.y - 2)])
	draw_colored_polygon(tail, PAPER)
	draw_polyline(tail, Ui.INK, 2.0, true)
