class_name RaidCaptain
extends Boss
## Lord Goldworth's captain. He whirls across the camp with his great sword out and is dizzy after it, leaps at the hero,
## and cuts three times in a row. Below half health he whirls for longer and leaps twice.

const WHIRL_REACH := 3.0
const WHIRL_FOR := 2.4 # Seconds,
const WHIRL_FOR_ANGRY := 3.2
const WHIRL_SPEED := 4.8 # A little slower than the hero walks.
const WHIRL_TURNING := 2.2 # Radians a second, so he can be sidestepped.
const WHIRL_DAMAGE := 0.6 # Of his ordinary blow, every time the sword comes round:
const ROUND := 0.42
const DIZZY := 2.4 # The moment to hit back.
const LEAP_FOR := 0.75
const LEAP_HEIGHT := 3.2
const LEAP_REACH := 2.8
const LEAP_AGAIN := 0.45 # Seconds he crouches before the second leap.
const CUT_WINDUPS: Array[float] = [0.6, 0.45, 0.7]
const CUT_DAMAGE: Array[float] = [0.6, 0.6, 1.1]
const CUT_ANIMS: Array[String] = ["2H_Melee_Attack_Slice", "1H_Melee_Attack_Slice_Horizontal", "2H_Melee_Attack_Chop"]
const CUT_STEP := 9.0 # How hard he pushes forward with each.
const LAST_CUT := 5.0 # The third splits the ground this far ahead of him.
const LAST_CUT_WIDTH := 1.1 # To either side.

var _last := "" # The special before this one. He doesn't do the same twice running.
var _whirl_left := 0.0
var _round_left := 0.0
var _way := Vector3.ZERO # Where the whirl is heading.
var _spin := 0.0
var _ally_hit := false # An ally is only caught once by each whirl.
var _air := 0.0 # How long he has been in the air.
var _leaps := 0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _mark: MeshInstance3D # Where he will land.
var _cut := 0


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.SPECIAL and _move == "whirl":
		_spin += TAU / ROUND * delta
		_model.rotation.y = _spin


func _is_ready_for(special: String) -> bool:
	return special != _last and super(special)


func _begin(special: String) -> void:
	_last = special
	super(special)
	match special:
		"whirl": _warning.mesh = _wedge(WHIRL_REACH, 180.0)
		"leap": _leaps = 2 if _enraged() else 1
		"cuts":
			_cut = 0
			_ready_cut()


func _strike(hero: Hero) -> void:
	match _move:
		"whirl": _start_whirl(hero)
		"leap": _start_leap(hero)
		"cuts": _make_cut(hero)
		_: super(hero)


func _special(hero: Hero, delta: float) -> Vector3:
	return _whirl(hero, delta) if _move == "whirl" else _fly(delta)


func _die() -> void:
	super()
	_model.position.y = 0.0
	if is_instance_valid(_mark):
		_mark.queue_free()


## Everyone he could hurt who is this close to a point.
func _caught(at: Vector3, reach: float) -> Array:
	var all: Array = [get_tree().get_first_node_in_group("hero")] + get_tree().get_nodes_in_group("allies")
	return all.filter(func(t: Node3D): return Hero._flat(t.global_position - at).length() <= reach)


# --- The whirlwind -----------------------------------------------------------

func _start_whirl(hero: Hero) -> void:
	state = State.SPECIAL
	_whirl_left = WHIRL_FOR_ANGRY if _enraged() else WHIRL_FOR
	_round_left = 0.0
	_ally_hit = false
	_spin = _model.rotation.y
	_way = Hero._flat(hero.global_position - global_position).normalized()
	# Held in the middle of the swing, with the sword straight out. The model itself is turned.
	_anim.play("2H_Melee_Attack_Slice", 0.1, 0.0)
	_anim.seek(_anim.current_animation_length * 0.45, true)
	Sfx.play_at("roar", global_position, 0.0, 0.1)


func _whirl(hero: Hero, delta: float) -> Vector3:
	_whirl_left -= delta
	_round_left -= delta
	if _whirl_left <= 0.0:
		state = State.RECOVER
		_timer = DIZZY
		_warning.visible = false
		_facing = Vector3(sin(_spin), 0, cos(_spin))
		_anim.play("Hit_A", 0.15, 0.4)
		_anim.queue("Idle_Combat")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 3.8, "Dizzy", Ui.GOLD, 1.2)
		return Vector3.ZERO
	var gap := Hero._flat(hero.global_position - global_position)
	if gap.length() > 0.5:
		_way = _way.rotated(Vector3.UP, clampf(_way.signed_angle_to(gap, Vector3.UP), -WHIRL_TURNING * delta, WHIRL_TURNING * delta))
	if _round_left <= 0.0:
		_round_left = ROUND
		Sfx.play_at("whirl", global_position)
		Fx.ring(get_parent(), global_position + Vector3.UP * 0.9, Color("ffe0a0"), WHIRL_REACH, 0.35)
		Fx.burst(get_parent(), global_position + Vector3.UP * 0.2, Color("8a7a5c"), 8, 5.0)
	for target: Node3D in _caught(global_position, WHIRL_REACH):
		if target is Hero:
			target.take_hit(global_position, roundi(damage * WHIRL_DAMAGE))
		elif not _ally_hit:
			_ally_hit = true
			target.take_hit(global_position, roundi(damage * WHIRL_DAMAGE))
	return _way * WHIRL_SPEED


# --- The leap ----------------------------------------------------------------

func _start_leap(hero: Hero) -> void:
	state = State.SPECIAL
	_warning.visible = false
	_leaps -= 1
	_air = 0.0
	_from = global_position
	_to = Hero._flat(hero.global_position)
	_facing = Hero._flat(_to - _from).normalized() if Hero._flat(_to - _from).length() > 0.1 else _facing
	_mark = MeshInstance3D.new()
	_mark.mesh = _wedge(LEAP_REACH, 180.0)
	_mark.material_override = Fx.flat(Color(1, 0.12, 0.08, 0.2))
	get_parent().add_child(_mark)
	_mark.global_position = _to + Vector3.UP * 0.13
	collision_mask = 1 # Over everyone's heads.
	_anim.play("Jump_Idle", 0.1)
	Sfx.play_at("dodge", global_position)


func _fly(delta: float) -> Vector3:
	_air += delta
	var part := clampf(_air / LEAP_FOR, 0.0, 1.0)
	_model.position.y = sin(part * PI) * LEAP_HEIGHT
	_mark.material_override.albedo_color.a = lerpf(0.15, 0.65, part)
	if part < 1.0:
		return Hero._flat(_to - _from) / LEAP_FOR
	_land()
	return Vector3.ZERO


func _land() -> void:
	_model.position.y = 0.0
	collision_mask = 7
	_mark.queue_free()
	_anim.play("2H_Melee_Attack_Chop", 0.05, 1.5)
	_anim.seek(_anim.current_animation_length * 0.45)
	Fx.burst(get_parent(), _to + Vector3.UP * 0.3, Color("8a7a5c"), 30, 9.0, 0.2)
	Fx.ring(get_parent(), _to, Color("ffb060"), LEAP_REACH, 0.35)
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.5)
	for target: Node3D in _caught(_to, LEAP_REACH):
		target.take_hit(_to, damage)
	if _leaps > 0:
		_crouch()
		return
	state = State.RECOVER
	_timer = recover_time * 1.3


## Gathers himself for another leap.
func _crouch() -> void:
	state = State.WINDUP
	_timer = LEAP_AGAIN
	_windup = LEAP_AGAIN
	_warning.visible = true


# --- Three cuts --------------------------------------------------------------

func _ready_cut() -> void:
	state = State.WINDUP
	_windup = CUT_WINDUPS[_cut]
	_timer = _windup
	_warning.visible = true
	_warning.mesh = _lane(LAST_CUT, LAST_CUT_WIDTH) if _is_last_cut() else _usual_warning
	_anim.stop(true)
	_anim.play(CUT_ANIMS[_cut], 0.1, _anim.get_animation(CUT_ANIMS[_cut]).length * 0.45 / _windup)


func _is_last_cut() -> bool:
	return _cut == CUT_WINDUPS.size() - 1


func _make_cut(hero: Hero) -> void:
	var hurts := roundi(damage * CUT_DAMAGE[_cut])
	for target: Node3D in _caught(global_position, LAST_CUT if _is_last_cut() else attack_range + 0.2):
		var gap := Hero._flat(target.global_position - global_position)
		var beside := absf(gap.dot(_facing.rotated(Vector3.UP, PI / 2)))
		if (gap.dot(_facing) > 0.0 and beside <= LAST_CUT_WIDTH + 0.2) if _is_last_cut() else _facing.angle_to(gap) <= deg_to_rad(attack_half_angle):
			target.take_hit(global_position, hurts)
	if _is_last_cut():
		for i in 4:
			Fx.burst(get_parent(), global_position + _facing * (1.4 + i * 1.1) + Vector3.UP * 0.2, Color("8a7a5c"), 10, 6.0, 0.18)
		Sfx.play_at("slam", global_position)
		get_tree().call_group("camera", "shake", 0.35)
		_warning.visible = false
		state = State.RECOVER
		_timer = recover_time * 1.3
		return
	Sfx.play_at("swing_heavy", global_position)
	_cut += 1
	# He turns to where the hero went, and steps after him.
	_facing = Hero._flat(hero.global_position - global_position).normalized()
	if Hero._flat(hero.global_position - global_position).length() > 1.8:
		_push = _facing * CUT_STEP
	_ready_cut()
