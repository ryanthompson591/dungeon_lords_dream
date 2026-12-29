class_name Stink
extends Node3D
## A green cloud that hangs over the floor for a while and hurts whoever stands in it.

const REACH := 1.6
const LASTS := 3.6

var damage := 40

var _age := 0.0
var _ally_wait := 0.0
var _puffs: Array[MeshInstance3D] = []
var _paint := Fx.flat(Color(0.45, 0.6, 0.16, 0.0))


func _ready() -> void:
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 7:
		var puff := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = randf_range(0.6, 1.0)
		ball.height = ball.radius * 1.5
		puff.mesh = ball
		puff.material_override = _paint
		puff.position = Vector3(randf_range(0.0, 0.9), 0, 0).rotated(Vector3.UP, TAU * i / 7) + Vector3.UP * randf_range(0.4, 1.1)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		_puffs.append(puff)


func _physics_process(delta: float) -> void:
	_age += delta
	_ally_wait -= delta
	_paint.albedo_color.a = 0.19 * clampf(_age / 0.2, 0.0, 1.0) * clampf((LASTS - _age) / 0.7, 0.0, 1.0)
	for i in _puffs.size():
		_puffs[i].position.y += sin(_age * 2.0 + i) * delta * 0.3
	if _age > LASTS:
		queue_free()
		return
	if _age > LASTS - 0.5:
		return
	for target: Node3D in [get_tree().get_first_node_in_group("hero")] + get_tree().get_nodes_in_group("allies"):
		if Hero._flat(target.global_position - global_position).length() > REACH:
			continue
		if target is Hero:
			target.take_hit(global_position, damage) # He is safe for a moment after each blow.
		elif _ally_wait <= 0.0:
			_ally_wait = 1.2
			target.take_hit(global_position, damage)
