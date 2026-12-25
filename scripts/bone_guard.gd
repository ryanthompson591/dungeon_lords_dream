class_name BoneGuard
extends Monster
## Hides behind a shield that stops every blow from the front, except while it swings and recovers.

const COVERS := 80.0 # Degrees to either side.


func _ready() -> void:
	super()
	var hand := BoneAttachment3D.new()
	hand.bone_name = "handslot.l"
	_model.find_child("Skeleton3D", true, false).add_child(hand)
	hand.add_child(load("res://assets/weapons/shield_old.glb").instantiate())


func is_guarding() -> bool:
	return state in [State.CHASE, State.STAGGER]


func take_hit(from: Vector3, amount: int, push: float) -> void:
	if not is_guarding() or _facing.angle_to(Hero._flat(from - global_position)) > deg_to_rad(COVERS):
		super(from, amount, push)
		return
	Sfx.play_at("block", global_position)
	Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Blocked", Color("9fd0ff"))
	_push = Hero._flat(global_position - from).normalized() * push * 0.4
	_anim.stop(true)
	_anim.play("Block_Hit", 0.05, 1.5)
	if state == State.CHASE and push > 0.0: # And answers.
		_facing = Hero._flat(from - global_position).normalized()
		_wind_up(windup_time)
