class_name GridOverlay
extends Node3D
## Grid lines on the ground plus coloured tiles on top, for the dream and for building the town.

const LINES := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color;
uniform vec2 tiles;
varying vec2 at;
void vertex() { at = UV * tiles; }
void fragment() {
	vec2 near = min(fract(at), 1.0 - fract(at));
	vec2 width = max(fwidth(at), vec2(0.02));
	vec2 line = 1.0 - smoothstep(width * 0.6, width * 1.4, near);
	ALBEDO = color.rgb;
	ALPHA = max(max(line.x, line.y) * color.a, color.a * 0.12);
}
"""

var _tile := 1.0
var _origin := Vector3.ZERO # Centre of tile (0, 0).
var _marks: Array[MeshInstance3D] = []


func setup(size: Vector2i, tile: float, origin: Vector3, color: Color) -> void:
	_tile = tile
	_origin = origin
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(size) * tile
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = LINES
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("tiles", Vector2(size))
	plane.material_override = mat
	plane.position = origin + Vector3(size.x - 1, 0, size.y - 1) * tile / 2 + Vector3(0, 0.04, 0)
	add_child(plane)


## Replaces the coloured areas. Each mark is [Rect2i, Color].
func mark(areas: Array) -> void:
	for i in maxi(areas.size(), _marks.size()):
		if i >= _marks.size():
			var m := MeshInstance3D.new()
			m.mesh = PlaneMesh.new()
			m.material_override = Fx.flat(Color(1, 1, 1, 0.5))
			add_child(m)
			_marks.append(m)
		_marks[i].visible = i < areas.size()
		if i < areas.size():
			var rect: Rect2i = areas[i][0]
			_marks[i].mesh.size = Vector2(rect.size) * _tile - Vector2.ONE * _tile * 0.06
			_marks[i].position = _origin + Vector3(rect.position.x + (rect.size.x - 1) / 2.0, 0, rect.position.y + (rect.size.y - 1) / 2.0) * _tile + Vector3(0, 0.3, 0)
			_marks[i].material_override.albedo_color = areas[i][1]


## The tile under a point on the screen.
func tile_at(screen: Vector2) -> Vector2i:
	var camera := get_viewport().get_camera_3d()
	var hit = Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit == null:
		return Vector2i(-1000, -1000)
	var at: Vector3 = (hit - _origin) / _tile
	return Vector2i(roundi(at.x), roundi(at.z))
