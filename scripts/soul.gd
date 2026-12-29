class_name Soul
extends Bolt
## A lost soul, slow and patient. It turns after the hero until a wall stops it or it fades.

const SPEED := 5.2
const TURNS := 1.5 # Radians a second, so that a sharp turn shakes it off.


func _init() -> void:
	color = Color("6fe0a0")
	distance = 24.0


func _physics_process(delta: float) -> void:
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	var turn := velocity.signed_angle_to(Hero._flat(hero.global_position - global_position), Vector3.UP)
	velocity = velocity.rotated(Vector3.UP, clampf(turn, -TURNS * delta, TURNS * delta))
	super(delta)
