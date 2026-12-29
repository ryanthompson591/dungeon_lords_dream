class_name Bolt
extends Node3D
## A mage's slow, glowing bolt, or an arrow. Dodge through it or step aside; walls stop it.

const HIT_RADIUS := 0.75

var velocity := Vector3.ZERO
var damage := 20
var distance := 16.0
var color := Color("b98cff")
var is_arrow := false
var burns := false # For arrows.


func _ready() -> void:
	if is_arrow:
		_make_arrow()
		return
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


## Points along its own +z.
func _make_arrow() -> void:
	rotation.y = atan2(velocity.x, velocity.z)
	_add_piece(Vector3(0.05, 0.05, 0.95), Color("d9b27c"))
	var head := _add_piece(Vector3.ONE, Color("e8edf2"), 0.55)
	head.mesh = CylinderMesh.new()
	head.mesh.top_radius = 0.0
	head.mesh.bottom_radius = 0.08
	head.mesh.height = 0.26
	head.rotation.x = PI / 2
	for flat: Vector3 in [Vector3(0.18, 0.02, 0.2), Vector3(0.02, 0.18, 0.2)]:
		_add_piece(flat, color, -0.42)
	if not burns:
		return
	var fire := Fx.flame(0.45)
	fire.position.z = 0.45
	add_child(fire)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.omni_range = 4.0
	add_child(glow)


func _add_piece(size: Vector3, paint: Color, along := 0.0) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = BoxMesh.new()
	piece.mesh.size = size
	piece.material_override = Fx.flat(paint)
	piece.position.z = along
	add_child(piece)
	return piece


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
	if is_arrow:
		Fx.burst(get_parent(), global_position, Color("d9b27c"), 4, 2.5)
		queue_free()
		return
	Sfx.play_at("bolt_hit", global_position)
	Fx.burst(get_parent(), global_position, color, 10, 4.0)
	queue_free()
