class_name Eruption
extends Node3D
## A patch of floor that reddens, then bursts. Get off it, or dodge through the blast.

const RADIUS := 1.7

var radius := RADIUS
var quiet := false # One of many at once.
var damage := 40
var delay := 0.8

var _age := 0.0
var _paint := Fx.flat(Color(1, 0.12, 0.08, 0.2))


func _ready() -> void:
	var patch := MeshInstance3D.new()
	patch.mesh = Monster._wedge(radius, 180.0)
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	patch.material_override = _paint
	patch.position.y = 0.13
	add_child(patch)


func _physics_process(delta: float) -> void:
	_age += delta
	_paint.albedo_color.a = lerpf(0.15, 0.65, clampf(_age / delay, 0.0, 1.0))
	if _age < delay:
		return
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.3, Color("ff7a3a"), 24, 9.0, 0.2)
	if not quiet:
		Sfx.play_at("slam", global_position, -3)
	for target: Node3D in [get_tree().get_first_node_in_group("hero")] + get_tree().get_nodes_in_group("allies"):
		if Hero._flat(target.global_position - global_position).length() < radius:
			target.take_hit(global_position, damage)
	queue_free()
