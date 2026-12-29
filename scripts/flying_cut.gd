class_name FlyingCut
extends Node3D
## A cut that has left the blade. It is wide, but walls stop it, and it can be rolled through.

const SPEED := 11.0
const WIDTH := 1.7 # To either side.
const FAR := 17.0

var way := Vector3.BACK
var damage := 30

var _gone := 0.0
var _met := {}


func _ready() -> void:
	rotation.y = atan2(way.x, way.z)
	var arc := MeshInstance3D.new()
	var points := PackedVector3Array()
	const PARTS := 12
	for i in PARTS:
		var a := _bow(-1.0 + 2.0 * i / PARTS)
		var b := _bow(-1.0 + 2.0 * (i + 1) / PARTS)
		points.append_array([a[0], b[1], a[1], a[0], b[0], b[1]])
	arc.mesh = Monster._shape(points)
	var paint := Fx.flat(Color(1.0, 0.8, 0.35, 0.85))
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	arc.material_override = paint
	arc.position.y = 0.9
	add_child(arc)


## The back and the front of the crescent, from one tip at -1 to the other at 1.
func _bow(part: float) -> Array[Vector3]:
	var back := -part * part * 1.1
	return [Vector3(part * WIDTH, 0, back), Vector3(part * WIDTH, 0, back + 0.55 * (1.0 - part * part))]


func _physics_process(delta: float) -> void:
	var from := global_position + Vector3.UP * 0.8
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * (SPEED * delta + 0.4), 1)
	_gone += SPEED * delta
	if _gone > FAR or not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		Fx.burst(get_parent(), from, Color("ffcc60"), 10, 5.0)
		queue_free()
		return
	global_position += way * SPEED * delta
	for target: Node3D in [get_tree().get_first_node_in_group("hero")] + get_tree().get_nodes_in_group("allies"):
		var gap := Hero._flat(target.global_position - global_position)
		if _met.has(target) or absf(gap.dot(way)) > 0.6 or (gap - way * gap.dot(way)).length() > WIDTH:
			continue
		_met[target] = true
		target.take_hit(global_position - way, damage)
