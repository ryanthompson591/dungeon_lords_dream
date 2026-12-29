class_name Pumpkin
extends Node3D
## A pumpkin the Goblin Lord has bowled. It bounces off walls, and bursts on whoever it hits.

const SPEED := 9.5
const SIZE := 0.75
const REACH := 1.15
const BOUNCES := 2
const LASTS := 4.5

var velocity := Vector3.ZERO
var damage := 60

var _bounces := BOUNCES
var _age := 0.0
var _ball := MeshInstance3D.new()


func _ready() -> void:
	_ball.mesh = QuestView._vegetable()
	_ball.material_override = StandardMaterial3D.new()
	_ball.material_override.albedo_color = Color("e87820")
	_ball.material_override.emission_enabled = true
	_ball.material_override.emission = Color("7a2c06")
	_ball.scale = Vector3.ONE * SIZE
	_ball.position.y = SIZE * 0.9
	add_child(_ball)
	var shadow := MeshInstance3D.new()
	shadow.mesh = Monster._wedge(REACH, 180.0)
	shadow.material_override = Fx.flat(Color(1, 0.12, 0.08, 0.35))
	shadow.position.y = 0.12
	add_child(shadow)


func _physics_process(delta: float) -> void:
	_age += delta
	var step := velocity * delta
	var from := global_position + Vector3.UP * 0.8
	var ray := PhysicsRayQueryParameters3D.create(from, from + velocity.normalized() * (step.length() + SIZE), 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		if _bounces <= 0:
			_burst()
			return
		_bounces -= 1
		velocity = Hero._flat(velocity.bounce(Hero._flat(wall.normal).normalized())).normalized() * SPEED
		Sfx.play_at("hit", global_position)
		return
	global_position += step
	_ball.rotate(velocity.normalized().cross(Vector3.DOWN), -step.length() / SIZE)
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	for target: Node3D in [hero] + get_tree().get_nodes_in_group("allies"):
		if target is Hero and target.state in [Hero.State.DODGE, Hero.State.DEAD]:
			continue
		if Hero._flat(target.global_position - global_position).length() < REACH:
			target.take_hit(global_position - velocity.normalized(), damage)
			_burst()
			return
	if _age > LASTS:
		_burst()


func _burst() -> void:
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.6, Color("ff8a2a"), 22, 7.0, 0.2)
	Sfx.play_at("slam", global_position, -5)
	queue_free()
