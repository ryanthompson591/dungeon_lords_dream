class_name FallingStar
extends Node3D
## Falls on an enemy, following it until just before it lands. No shield stops it, but walls do.

const FALL := 0.6
const HEIGHT := 9.0
const FOLLOWS_UNTIL := 0.15 # Seconds before landing.

var target: Monster
var damage := 70
var reach := 3.0

var _age := 0.0
var _star := MeshInstance3D.new()


func _ready() -> void:
	var patch := MeshInstance3D.new()
	patch.mesh = Monster._wedge(reach, 180.0)
	patch.material_override = Fx.flat(Color(1.0, 0.75, 0.95, 0.3))
	patch.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	patch.position.y = 0.13
	add_child(patch)
	_star.mesh = SphereMesh.new()
	_star.mesh.radius = 0.55
	_star.mesh.height = 1.1
	_star.material_override = Fx.flat(Color("fff0fa"))
	_star.position.y = HEIGHT
	add_child(_star)
	var tail := MeshInstance3D.new()
	tail.mesh = CylinderMesh.new()
	tail.mesh.top_radius = 0.05
	tail.mesh.bottom_radius = 0.5
	tail.mesh.height = 3.0
	tail.material_override = Fx.flat(Color(1.0, 0.7, 0.92, 0.45))
	tail.position.y = 1.6
	_star.add_child(tail)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffb0e0")
	glow.light_energy = 3.0
	glow.omni_range = 8.0
	_star.add_child(glow)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age < FALL - FOLLOWS_UNTIL and is_instance_valid(target) and target.state != Monster.State.DEAD:
		position = Hero._flat(target.global_position)
	_star.position.y = HEIGHT * (1.0 - pow(_age / FALL, 2.0))
	if _age < FALL:
		return
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.4, Color("ffc8ea"), 50, 12.0, 0.22)
	get_tree().call_group("camera", "shake", 0.5)
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if Hero._flat(m.global_position - global_position).length() <= reach and _open_to(m):
			m.take_hit(m.global_position - m._facing, damage, 8.0) # From behind, so no shield stops it.
	queue_free()


func _open_to(m: Monster) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, m.global_position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
