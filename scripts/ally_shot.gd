class_name AllyShot
extends DreamBolt
## An ally's arrow or spell. It hurts without making monsters flinch, so the hero sets the pace of the fight,
## and it passes over any that still sleep.

static var dealt := 0 # By all of them together, for tests that weigh them against the hero.

var spreads := 0.0 # Fire hurts everything this close to what it hits.
var chills := 0.0 # Seconds that frost slows for.


func _physics_process(delta: float) -> void:
	rotation.y = atan2(velocity.x, velocity.z)
	super(delta)


func _touch() -> bool:
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m.state == Monster.State.DORMANT or Hero._flat(m.global_position - global_position).length() > HIT_RADIUS * 1.2:
			continue
		var from := global_position - velocity.normalized()
		_hurt(m, from)
		if chills > 0.0 and m.state != Monster.State.DEAD:
			m.chill(chills)
		if spreads > 0.0:
			Fx.ring(get_parent(), Hero._flat(m.global_position), color, spreads, 0.3)
			for other: Monster in get_tree().get_nodes_in_group("enemies"):
				if other != m and other.state != Monster.State.DORMANT and other.global_position.distance_to(m.global_position) < spreads:
					_hurt(other, from)
		return true
	return false


func _hurt(m: Monster, from: Vector3) -> void:
	var before := m.health
	m.take_hit(from, damage, 0.0)
	dealt += before - maxi(m.health, 0)
