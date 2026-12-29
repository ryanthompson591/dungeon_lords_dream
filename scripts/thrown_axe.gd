class_name ThrownAxe
extends Node3D
## The Orc Chief's axe in the air. It flies out, turns at a wall or at its furthest, and comes back to his hand.

const FAR := 10.0
const SPEED := 13.0
const REACH := 1.2

var thrower: Monster
var way := Vector3.BACK
var damage := 80

var _gone := 0.0
var _back := false
var _hit := {} # Each is hit once on the way out and once on the way back.


func _ready() -> void:
	HeroGear.hold(self, "axe_war")
	for c: Node3D in get_children():
		c.scale *= 1.9
		c.rotation.x = PI / 2
		c.position.y = 1.1
	var patch := MeshInstance3D.new()
	patch.mesh = Monster._wedge(REACH, 180.0)
	patch.material_override = Fx.flat(Color(1, 0.12, 0.08, 0.35))
	patch.position.y = 0.12
	add_child(patch)


func _physics_process(delta: float) -> void:
	rotation.y += 16.0 * delta
	if not is_instance_valid(thrower) or thrower.state == Monster.State.DEAD:
		queue_free()
		return
	if _back:
		way = Hero._flat(thrower.global_position - global_position)
		if way.length() < 1.2:
			queue_free()
			return
		way = way.normalized()
	else:
		var from := global_position + Vector3.UP * 0.8
		var ray := PhysicsRayQueryParameters3D.create(from, from + way * 0.9, 1)
		if _gone >= FAR or not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_back = true
			_hit.clear()
			Sfx.play_at("swing", global_position)
	global_position += way * SPEED * delta
	_gone += SPEED * delta
	for target: Node3D in [get_tree().get_first_node_in_group("hero")] + get_tree().get_nodes_in_group("allies"):
		if _hit.has(target) or (target is Hero and target.state in [Hero.State.DODGE, Hero.State.DEAD]):
			continue
		if Hero._flat(target.global_position - global_position).length() < REACH:
			_hit[target] = true
			target.take_hit(global_position - way, damage)
