class_name HeroRoll
## The hero's roll: a tucked tumble, head over heels and back onto his feet. None of the bought animations has one, so
## it is posed here, bone by bone, and added to his others as "Roll".

const NAME := "Roll"
const SECONDS := 0.36
const KEYS := 24

## How far each joint bends forward, in degrees: crouched, as he goes in and comes out, and tucked in a ball.
const BENDS := {
	"spine": [14.0, 38.0], "chest": [10.0, 36.0], "head": [-8.0, 42.0],
	"upperleg.l": [-62.0, -112.0], "upperleg.r": [-28.0, -104.0],
	"lowerleg.l": [84.0, 128.0], "lowerleg.r": [66.0, 122.0],
	"foot.l": [-20.0, 24.0], "foot.r": [-22.0, 24.0],
}
## Where his left upper arm and forearm point, seen from his chest. The right ones mirror them.
const ARMS := {
	"upperarm": [Vector3(0.55, -0.75, 0.35), Vector3(0.45, -0.62, 0.64)],
	"lowerarm": [Vector3(0.1, -0.35, 0.93), Vector3(-0.5, -0.45, 0.74)],
}
## Bone, middle of the ball around it in the bone's own space, and radius. The lowest of them rests on the floor.
const BALLS := [
	["hips", Vector3(0, 0.16, 0), 0.21], ["chest", Vector3(0, 0.05, 0), 0.24], ["head", Vector3(0, 0.16, 0.02), 0.23],
	["lowerleg.l", Vector3.ZERO, 0.1], ["lowerleg.r", Vector3.ZERO, 0.1],
	["foot.l", Vector3(0, 0.02, 0), 0.12], ["foot.r", Vector3(0, 0.02, 0), 0.12],
	["toes.l", Vector3.ZERO, 0.05], ["toes.r", Vector3.ZERO, 0.05],
]


static func add_to(anim: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var library := anim.get_animation_library("")
	if not library.has_animation(NAME): # The library is shared by every hero made from the model.
		library.add_animation(NAME, _make(skeleton, String(anim.get_node(anim.root_node).get_path_to(skeleton))))


static func _make(skeleton: Skeleton3D, path: String) -> Animation:
	var roll := Animation.new()
	roll.length = SECONDS
	var tracks := {}
	for key in KEYS + 1:
		var t := float(key) / KEYS
		var pose := _pose(skeleton, t)
		for bone: String in pose:
			if not tracks.has(bone):
				tracks[bone] = roll.add_track(Animation.TYPE_ROTATION_3D)
				roll.track_set_path(tracks[bone], "%s:%s" % [path, bone])
			roll.rotation_track_insert_key(tracks[bone], t * SECONDS, pose[bone])
		if not tracks.has("place"):
			tracks.place = roll.add_track(Animation.TYPE_POSITION_3D)
			roll.track_set_path(tracks.place, "%s:hips" % path)
		roll.position_track_insert_key(tracks.place, t * SECONDS, _hips_place(skeleton, pose, _tuck(t)))
	return roll


## 0 is crouched and 1 is a tight ball.
static func _tuck(t: float) -> float:
	return smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.7, 1.0, t))


## How each bone is turned, from its parent.
static func _pose(skeleton: Skeleton3D, t: float) -> Dictionary:
	var tuck := _tuck(t)
	var pose := {"hips": Quaternion(Vector3.RIGHT, TAU * lerpf(t, smoothstep(0.0, 1.0, t), 0.5))}
	for bone: String in BENDS:
		pose[bone] = Quaternion(Vector3.RIGHT, deg_to_rad(lerpf(BENDS[bone][0], BENDS[bone][1], tuck))) * _rest(skeleton, bone)
	for side: String in [".l", ".r"]:
		var above := Quaternion.IDENTITY # From the chest to the parent of the bone being aimed.
		for part: String in ARMS:
			var to: Vector3 = ARMS[part][0].lerp(ARMS[part][1], tuck).normalized()
			if side == ".r":
				to.x = -to.x
			var rest := above * _rest(skeleton, part + side)
			var aimed := Quaternion(rest * Vector3.UP, to) * rest
			pose[part + side] = above.inverse() * aimed
			above = aimed
		pose["wrist" + side] = _rest(skeleton, "wrist" + side)
		pose["toes" + side] = _rest(skeleton, "toes" + side)
	return pose


## Keeps him on the floor, and the middle of the ball over the spot he is at.
static func _hips_place(skeleton: Skeleton3D, pose: Dictionary, tuck: float) -> Vector3:
	var lowest := INF
	var middle := 0.0
	for ball: Array in BALLS:
		var at: Vector3 = _from_hips(skeleton, pose, skeleton.find_bone(ball[0])) * ball[1]
		lowest = minf(lowest, at.y - ball[2])
		middle += at.z / BALLS.size()
	return Vector3(0, -lowest, -middle * tuck)


static func _from_hips(skeleton: Skeleton3D, pose: Dictionary, bone: int) -> Transform3D:
	var id := skeleton.get_bone_name(bone)
	var turn := Basis(pose.get(id, _rest(skeleton, id)))
	if id == "hips":
		return Transform3D(turn, Vector3.ZERO)
	return _from_hips(skeleton, pose, skeleton.get_bone_parent(bone)) * Transform3D(turn, skeleton.get_bone_rest(bone).origin)


static func _rest(skeleton: Skeleton3D, bone: String) -> Quaternion:
	return skeleton.get_bone_rest(skeleton.find_bone(bone)).basis.get_rotation_quaternion()
