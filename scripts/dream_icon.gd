class_name DreamIcon
extends Control
## The drawn pictures in the dream's building menu, for everything that has no 3D model to take a picture of.

const BONE := Color("f0e6cc")
const STEEL := Color("b9c4d8")
const WOOD := Color("a8713f")

var id := ""


## Which is one of DreamPanel's categories, or "dig", "erase" or "lock".
static func of(which: String, pixels: float) -> DreamIcon:
	var icon := DreamIcon.new()
	icon.id = which
	icon.custom_minimum_size = Vector2.ONE * pixels
	icon.size = icon.custom_minimum_size
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon


## Everything below is drawn on a square from (0, 0) to (1, 1).
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * custom_minimum_size.x)
	match id:
		DreamPanel.MONSTERS:
			_skull(Vector2(0.5, 0.46), 0.34, Color("30263f"))
		DreamPanel.BOSSES:
			_skull(Vector2(0.5, 0.58), 0.3, Color("d8301c"))
			_shape([[0.2, 0.38], [0.14, 0.06], [0.34, 0.2], [0.5, 0.02], [0.66, 0.2], [0.86, 0.06], [0.8, 0.38]], Ui.GOLD)
			for x: float in [0.32, 0.5, 0.68]:
				draw_circle(Vector2(x, 0.3), 0.035, Color("c03040"))
		DreamPanel.SPECIAL: # A key.
			_line(Vector2(0.42, 0.42), Vector2(0.86, 0.86), 0.11, Ui.GOLD)
			_line(Vector2(0.68, 0.68), Vector2(0.8, 0.56), 0.1, Ui.GOLD)
			_line(Vector2(0.82, 0.82), Vector2(0.93, 0.71), 0.1, Ui.GOLD)
			draw_arc(Vector2(0.32, 0.32), 0.18, 0, TAU, 32, Ui.INK, 0.17)
			draw_arc(Vector2(0.32, 0.32), 0.18, 0, TAU, 32, Ui.GOLD, 0.11)
		DreamPanel.TRAPS: # Toothed jaws.
			for side: float in [-1.0, 1.0]:
				var ring := func(turn: float, out: float) -> Vector2: return Vector2(0.5, 0.52) + Vector2.from_angle(PI / 2 - side * turn) * out
				for ink: Array in [[0.15, Ui.INK, 0.0], [0.09, STEEL, 0.05]]:
					draw_arc(Vector2(0.5, 0.52), 0.35, PI / 2 - side * (0.15 + ink[2]), PI / 2 - side * (2.75 - ink[2]), 24, ink[1], ink[0])
				for i in 4:
					var turn := 0.55 + i * 0.58
					_shape([ring.call(turn - 0.2, 0.31), ring.call(turn + 0.2, 0.31), ring.call(turn, 0.1)].map(func(p: Vector2): return [p.x, p.y]), BONE)
			_line(Vector2(0.36, 0.89), Vector2(0.64, 0.89), 0.1, Color("7c4c34"))
		DreamPanel.ROOMS: # An arched door, ajar on a lit room.
			_shape([[0.12, 0.94], [0.12, 0.42], [0.24, 0.18], [0.5, 0.06], [0.76, 0.18], [0.88, 0.42], [0.88, 0.94]], STEEL.darkened(0.25))
			_shape([[0.26, 0.94], [0.26, 0.46], [0.35, 0.29], [0.5, 0.21], [0.65, 0.29], [0.74, 0.46], [0.74, 0.94]], Color("ffc45a"))
			_shape([[0.26, 0.94], [0.26, 0.46], [0.35, 0.29], [0.47, 0.24], [0.47, 0.98]], WOOD)
			draw_circle(Vector2(0.41, 0.64), 0.035, Ui.INK)
		DreamPanel.DIGGING: # A pickaxe.
			_line(Vector2(0.18, 0.88), Vector2(0.68, 0.32), 0.1, WOOD)
			_shape([[0.24, 0.13], [0.5, 0.1], [0.74, 0.24], [0.89, 0.49], [0.88, 0.77], [0.75, 0.55], [0.62, 0.39], [0.45, 0.26]], STEEL)
		"dig": # The mouth of a tunnel.
			_shape([[0.06, 0.9], [0.06, 0.46], [0.2, 0.18], [0.5, 0.06], [0.8, 0.18], [0.94, 0.46], [0.94, 0.9]], Color("8a6250"))
			_shape([[0.24, 0.9], [0.24, 0.54], [0.34, 0.36], [0.5, 0.29], [0.66, 0.36], [0.76, 0.54], [0.76, 0.9]], Color("0e0a14"))
		"erase":
			for ink: Array in [[0.24, Ui.INK, 0.36], [0.15, Color("d04a36"), 0.32]]:
				for way: Vector2 in [Vector2.ONE, Vector2(1, -1)]:
					draw_line(Vector2.ONE * 0.5 - way * ink[2], Vector2.ONE * 0.5 + way * ink[2], ink[1], ink[0])
		"lock":
			draw_arc(Vector2(0.5, 0.44), 0.21, PI, TAU, 20, Ui.INK, 0.2)
			draw_arc(Vector2(0.5, 0.44), 0.21, PI, TAU, 20, STEEL, 0.1)
			_shape([[0.18, 0.44], [0.82, 0.44], [0.82, 0.92], [0.18, 0.92]], Ui.GOLD)
			draw_circle(Vector2(0.5, 0.67), 0.08, Ui.INK)


func _skull(mid: Vector2, r: float, eyes: Color) -> void:
	var jaw := Rect2(mid + Vector2(-0.55, 0.5) * r, Vector2(1.1, 0.95) * r)
	draw_rect(jaw.grow(0.035), Ui.INK)
	draw_circle(mid, r + 0.035, Ui.INK)
	draw_rect(jaw, BONE)
	draw_circle(mid, r, BONE)
	for side: float in [-1.0, 1.0]:
		draw_circle(mid + Vector2(side * 0.42, 0.15) * r, r * 0.29, Ui.INK)
		draw_circle(mid + Vector2(side * 0.42, 0.15) * r, r * 0.2, eyes)
		draw_line(mid + Vector2(side * 0.2, 1.05) * r, mid + Vector2(side * 0.2, 1.45) * r, Ui.INK, r * 0.09)
	draw_colored_polygon(PackedVector2Array([mid + Vector2(0, 0.42) * r, mid + Vector2(0.14, 0.72) * r, mid + Vector2(-0.14, 0.72) * r]), Ui.INK)


func _line(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var past := (to - from).normalized() * 0.03
	draw_line(from - past, to + past, Ui.INK, width + 0.06)
	draw_line(from, to, color, width)


func _shape(corners: Array, color: Color) -> void:
	var points := PackedVector2Array(corners.map(func(p: Array): return Vector2(p[0], p[1])))
	draw_colored_polygon(points, color)
	points.append_array([points[0], points[1]])
	draw_polyline(points, Ui.INK, 0.035)
