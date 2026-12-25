class_name Burster
extends Monster
## Runs at the hero and blows itself up. Get out of the circle, or let it catch other monsters.

const HURTS_MONSTERS := 60


func _may_attack() -> bool:
	return true


## Once the fuse is lit nothing stops it but killing it.
func _strike(hero: Hero) -> void:
	_warning.visible = false
	Fx.burst(get_parent(), global_position + Vector3.UP, Color("ff7a3a"), 46, 12.0, 0.24)
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.4)
	var reach := attack_range + 0.2
	for target: Node3D in [hero] + get_tree().get_nodes_in_group("allies"):
		if Hero._flat(target.global_position - global_position).length() <= reach and _can_see(target):
			target.take_hit(global_position, damage)
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m != self and m.global_position.distance_to(global_position) <= reach and _can_see(m):
			m.take_hit(global_position, HURTS_MONSTERS, 9.0)
	_die()
	_model.visible = false
