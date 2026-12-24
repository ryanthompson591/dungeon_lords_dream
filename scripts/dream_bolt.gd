class_name DreamBolt
extends Bolt
## The hero's own bolt. It bends toward the enemy it was thrown at.

const BENDS := 5.0 # Radians a second.

var target: Monster
var pierces := false # Flies on through the first enemy it hits.

var _struck: Array[Monster] = []


func _init() -> void:
	color = Color("ffe28a")


func _physics_process(delta: float) -> void:
	if is_instance_valid(target) and target.state != Monster.State.DEAD and not target in _struck:
		var turn := velocity.signed_angle_to(Hero._flat(target.global_position - global_position), Vector3.UP)
		velocity = velocity.rotated(Vector3.UP, clampf(turn, -BENDS * delta, BENDS * delta))
	super(delta)


func _touch() -> bool:
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m in _struck or Hero._flat(m.global_position - global_position).length() > HIT_RADIUS * 1.2:
			continue
		m.take_hit(global_position - velocity.normalized(), damage, 4.0)
		_struck.append(m)
		if not pierces or _struck.size() > 1:
			return true
		Fx.burst(get_parent(), global_position, color, 10, 4.0)
	return false
