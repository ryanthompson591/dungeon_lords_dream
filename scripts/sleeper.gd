class_name Sleeper
extends Node3D
## Someone asleep on their back under a blanket, breathing slowly. Place it where the bed is; the head is towards -z.

const TOP := 0.65 # The top of the mattress.
const BREATH := 4.6 # Seconds from one breath to the next.
## Which way each arm bone points, seen from the sleeper: x to their left, y to the head, z up from the bed.
const ARMS := {
	"upperarm.l": Vector3(0.14, -0.97, -0.2), "lowerarm.l": Vector3(-0.05, -1, 0), "wrist.l": Vector3(0, -1, 0),
	"upperarm.r": Vector3(-0.14, -0.97, -0.2), "lowerarm.r": Vector3(0.05, -1, 0), "wrist.r": Vector3(0, -1, 0),
}
const NEXT := {"upperarm": "lowerarm", "lowerarm": "wrist", "wrist": "hand"}

var _skeleton: Skeleton3D
var _blanket: Node3D
var _chest := Quaternion.IDENTITY
var _time := 0.0


## Leaves out the parts of the model named in taken_off: a skirt or shawl that would push through the blanket.
func _init(model: Node3D, taken_off: Array[String] = []) -> void:
	for part in taken_off:
		model.find_child(part, true, false).visible = false
	var tilt := Node3D.new()
	tilt.rotation.x = -PI / 2
	tilt.position = Vector3(0, TOP + 0.12, 1.02)
	tilt.add_child(model)
	add_child(tilt)
	_blanket = load("res://assets/props/bedding.glb").instantiate()
	add_child(_blanket)
	_skeleton = model.find_child("Skeleton3D", true, false)
	_skeleton.reset_bone_poses()
	for bone: String in ARMS:
		_point(bone, ARMS[bone].normalized())
	_turn("head", Basis(Vector3.UP, 0.55) * Basis(Vector3.RIGHT, 0.12))
	_chest = _skeleton.get_bone_pose_rotation(_bone("chest"))


func _process(delta: float) -> void:
	_time += delta
	# In, out, and a rest before the next one.
	var full := pow(0.5 + 0.5 * sin(TAU * _time / BREATH), 1.6)
	_skeleton.set_bone_pose_rotation(_bone("chest"), _chest * Quaternion(Vector3.RIGHT, -0.035 * full))
	_blanket.get_node("blanket").scale.y = 1.0 + 0.014 * full


func _bone(title: String) -> int:
	var i := _skeleton.find_bone(title)
	return i if i >= 0 else _skeleton.find_bone(title.replace(".", "_"))


func _point(title: String, way: Vector3) -> void:
	var bone := _bone(title)
	var side := title.right(2)
	var now := _skeleton.get_bone_global_pose(bone)
	var end := _skeleton.get_bone_global_pose(_bone(NEXT[title.left(-2)] + side)).origin
	_turn(title, Basis(Quaternion((end - now.origin).normalized(), way)))


## Turns a bone about its own joint, with everything beyond it.
func _turn(title: String, by: Basis) -> void:
	var bone := _bone(title)
	var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis
	var turned := by * _skeleton.get_bone_global_pose(bone).basis
	_skeleton.set_bone_pose_rotation(bone, (above.inverse() * turned).get_rotation_quaternion())
