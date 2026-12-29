class_name Shockwave
extends Node3D
## A ring that rolls outward over the floor. Whoever it passes is hurt, unless they are rolling at that moment.

const SPEED := 8.5
const REACH := 14.0
const EDGE := 0.45

var damage := 40

var _out := 1.0
var _met := {}
var _ring := MeshInstance3D.new()
var _paint := Fx.flat(Color("ffc040"))


func _ready() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.material_override = _paint
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.position.y = 0.25
	add_child(_ring)


func _physics_process(delta: float) -> void:
	_out += SPEED * delta
	_ring.scale = Vector3(_out, 5.0, _out)
	_paint.albedo_color.a = 0.75 * clampf((REACH - _out) / 4.0, 0.15, 1.0)
	if _out > REACH:
		queue_free()
		return
	for target: Node3D in [get_tree().get_first_node_in_group("hero")] + get_tree().get_nodes_in_group("allies"):
		var gap := Hero._flat(target.global_position - global_position).length()
		if _met.has(target) or absf(gap - _out) > EDGE:
			continue
		_met[target] = true
		target.take_hit(global_position, damage)
