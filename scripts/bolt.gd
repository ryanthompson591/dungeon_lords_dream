class_name Bolt
extends Node3D
## A mage's slow, glowing bolt. Dodge through it or step aside; walls stop it.

const HIT_RADIUS := 0.75

var velocity := Vector3.ZERO
var damage := 20
var distance := 16.0
var color := Color("b98cff")


func _ready() -> void:
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.mesh.radius = 0.28
	ball.mesh.height = 0.56
	ball.material_override = Fx.flat(color)
	add_child(ball)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 1.5
	glow.omni_range = 4.0
	add_child(glow)


func _physics_process(delta: float) -> void:
	var step := velocity * delta
	var ray := PhysicsRayQueryParameters3D.create(global_position, global_position + step * 1.5, 1)
	distance -= step.length()
	if distance <= 0.0 or not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_pop()
		return
	global_position += step
	if _touch():
		_pop()


## Hurts whatever it has reached. Returns whether that uses it up.
func _touch() -> bool:
	for a: Ally in get_tree().get_nodes_in_group("allies"):
		if Hero._flat(a.global_position - global_position).length() < HIT_RADIUS:
			a.take_hit(global_position - velocity.normalized(), damage)
			return true
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	if hero.state in [Hero.State.DODGE, Hero.State.DEAD]:
		return false
	if Hero._flat(hero.global_position - global_position).length() < HIT_RADIUS:
		hero.take_hit(global_position - velocity.normalized(), damage)
		return true
	return false


func _pop() -> void:
	Sfx.play_at("bolt_hit", global_position)
	Fx.burst(get_parent(), global_position, color, 10, 4.0)
	queue_free()
