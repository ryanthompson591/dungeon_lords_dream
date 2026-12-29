class_name SkillIcon
extends Control
## A small drawn picture for each skill, used on the action bar and the skills page.

const COLORS := {"roll": Color("8fd0a0"), "block": Color("7db8f0"), "whirl": Color("f0a060"), "bolt": Color("ffe28a"), "frost": Color("9fe8ff"), "mend": Color("7fe8a2"), "star": Color("ffb0e0"), "disarm": Color("d8b46a")}

var id := ""
var known := true


static func of(skill: String, size: float, is_known := true) -> SkillIcon:
	var icon := SkillIcon.new()
	icon.id = skill
	icon.known = is_known
	icon.custom_minimum_size = Vector2(size, size)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon


func _draw() -> void:
	picture(self, id, Rect2(Vector2.ZERO, custom_minimum_size), known)


## Draws a skill's framed picture on any control.
static func picture(on: CanvasItem, skill: String, box: Rect2, bright := true) -> void:
	var c: Color = COLORS[skill] if bright else Color("6a6480")
	var r := box.size.x * 0.5
	var mid := box.get_center()
	on.draw_rect(box, Ui.INK)
	on.draw_rect(box.grow(-2), Color("2c2740"))
	on.draw_rect(box.grow(-2), c.darkened(0.35), false, 2.0)
	match skill:
		"roll":
			on.draw_arc(mid, r * 0.5, -PI * 0.35, PI * 1.25, 24, c, r * 0.16, true)
			var tip := mid + Vector2.from_angle(-PI * 0.35) * r * 0.5
			on.draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.42, -0.02) * r, tip + Vector2(0.1, -0.3) * r, tip + Vector2(0.14, 0.28) * r]), c)
		"block":
			on.draw_colored_polygon(_points(mid, r * 0.62, [[-0.85, -0.9], [0.85, -0.9], [0.8, 0.2], [0, 1], [-0.8, 0.2]]), c)
			on.draw_line(mid + Vector2(0, -0.5) * r, mid + Vector2(0, 0.55) * r, c.darkened(0.5), r * 0.1)
			on.draw_line(mid + Vector2(-0.48, -0.15) * r, mid + Vector2(0.48, -0.15) * r, c.darkened(0.5), r * 0.1)
		"whirl":
			for i in 3:
				var from := TAU * i / 3
				on.draw_arc(mid, r * 0.56, from, from + 1.5, 14, c, r * 0.13, true)
				var end := mid + Vector2.from_angle(from + 1.5) * r * 0.56
				var ahead := Vector2.from_angle(from + 1.5 + PI / 2)
				on.draw_colored_polygon(PackedVector2Array([end + ahead * r * 0.32, end + ahead.orthogonal() * r * 0.2, end - ahead.orthogonal() * r * 0.2]), c)
		"bolt":
			var head := mid + Vector2(0.22, -0.22) * r
			on.draw_colored_polygon(PackedVector2Array([head + Vector2(-0.2, -0.22) * r, mid + Vector2(-0.68, 0.68) * r, head + Vector2(0.22, 0.2) * r]), c.darkened(0.3))
			on.draw_circle(head, r * 0.32, c)
			on.draw_circle(head, r * 0.17, Color.WHITE if bright else c)
		"frost":
			for i in 6:
				var way := Vector2.from_angle(TAU * i / 6 - PI / 2)
				on.draw_line(mid, mid + way * r * 0.68, c, r * 0.1, true)
				for side: float in [-0.7, 0.7]:
					on.draw_line(mid + way * r * 0.4, mid + way * r * 0.4 + way.rotated(side) * r * 0.24, c, r * 0.08, true)
		"mend":
			on.draw_rect(Rect2(mid - Vector2(0.17, 0.58) * r, Vector2(0.34, 1.16) * r), c)
			on.draw_rect(Rect2(mid - Vector2(0.58, 0.17) * r, Vector2(1.16, 0.34) * r), c)
		"star":
			var points := PackedVector2Array()
			for i in 10:
				points.append(mid + Vector2.from_angle(TAU * i / 10 - PI / 2) * r * (0.7 if i % 2 == 0 else 0.3))
			on.draw_colored_polygon(points, c)
		"disarm": # Open jaws, with a pick between them.
			for side: float in [-1.0, 1.0]:
				on.draw_arc(mid + Vector2(0, 0.1) * r, r * 0.6, PI / 2 - side * 0.35, PI / 2 - side * 2.3, 16, c, r * 0.12, true)
				for i in 3:
					var way := Vector2.from_angle(PI / 2 - side * (0.85 + i * 0.6))
					var root := mid + Vector2(0, 0.1) * r + way * r * 0.6
					on.draw_colored_polygon(PackedVector2Array([root + way.orthogonal() * r * 0.11, root - way.orthogonal() * r * 0.11, root - way * r * 0.27]), c)
			on.draw_line(mid + Vector2(0, -0.75) * r, mid + Vector2(0, 0.5) * r, c.lightened(0.4), r * 0.1, true)


static func _points(mid: Vector2, size: float, corners: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in corners:
		out.append(mid + Vector2(p[0], p[1]) * size)
	return out
