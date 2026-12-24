class_name FollowCamera
extends Camera3D
## Fixed-angle camera that glides after its target, with a little shake on hits.

@export var offset := Vector3(0, 13.5, 9.5)
@export var smoothing := 7.0

var target: Node3D
var _shake := 0.0
var _at := Vector3.ZERO


func _ready() -> void:
	add_to_group("camera")
	fov = 42.0
	aim()
	snap()


## Call after changing the offset, to point the camera at its target again.
func aim() -> void:
	look_at_from_position(_at + offset, _at + Vector3(0, 0.8, 0))


func snap() -> void:
	if target:
		_at = target.global_position
		position = _at + offset


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if target:
		_at = _at.lerp(target.global_position, 1.0 - exp(-smoothing * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.2)
	position = _at + offset + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
