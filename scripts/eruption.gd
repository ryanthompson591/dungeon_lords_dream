class_name Eruption
extends Node3D
## A patch of floor that reddens, then bursts. Get off it, or dodge through the blast. With a length it is a lane, which runs
## that far from its place the way it points.

const RADIUS := 1.7

var radius := RADIUS
var length := 0.0
var way := Vector3.BACK
var color := Color("ff7a3a")
var quiet := false # One of many at once.
var damage := 40
var delay := 0.8

var _age := 0.0
var _paint := Fx.flat(Color(1, 0.12, 0.08, 0.2))


func _ready() -> void:
	var patch := MeshInstance3D.new()
	patch.mesh = Monster._lane(length, radius) if length > 0.0 else Monster._wedge(radius, 180.0)
	patch.rotation.y = atan2(way.x, way.z)
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	patch.material_override = _paint
	patch.position.y = 0.13
	add_child(patch)


func _physics_process(delta: float) -> void:
	_age += delta
	_paint.albedo_color.a = lerpf(0.15, 0.65, clampf(_age / delay, 0.0, 1.0))
	if _age < delay:
		return
	if length > 0.0:
		for i in ceili(length / 1.6):
			Fx.burst(get_parent(), global_position + way * (i + 0.5) * 1.6 + Vector3.UP * 0.3, color, 7, 7.0, 0.18)
	else:
		Fx.burst(get_parent(), global_position + Vector3.UP * 0.3, color, 24, 9.0, 0.2)
	if not quiet:
		Sfx.play_at("slam", global_position, -3)
	for target: Node3D in [get_tree().get_first_node_in_group("hero")] + get_tree().get_nodes_in_group("allies"):
		if _covers(Hero._flat(target.global_position - global_position)):
			target.take_hit(global_position, damage)
	queue_free()


func _covers(gap: Vector3) -> bool:
	if length <= 0.0:
		return gap.length() < radius
	var along := gap.dot(way)
	return along > 0.0 and along < length and (gap - way * along).length() < radius
