class_name HollowKing
extends Brute
## The last of the dead kings. At his word a wave rolls out over the floor, to be rolled through as it passes, and his blade
## sends cuts flying across the hall. In anger he says it twice.

const WAVE_GAP := 0.9 # Seconds between two waves.
const CUTS := 3
const CUTS_ANGRY := 4
const CUT_EVERY := 0.55

var _left := 0
var _next := 0.0


func _begin(special: String) -> void:
	super(special)
	if special == "kneel":
		_warning.mesh = _wedge(2.4, 180.0)
		Fx.float_text(get_parent(), global_position + Vector3.UP * 4.0, "Kneel.", Color("ffd040"), 1.5)


func _strike(hero: Hero) -> void:
	match _move:
		"kneel", "reap":
			state = State.SPECIAL
			_warning.visible = false
			_next = 0.0
			_left = (CUTS_ANGRY if _enraged() else CUTS) if _move == "reap" else (2 if _enraged() else 1)
		_: super(hero)


func _special(hero: Hero, delta: float) -> Vector3:
	if not _move in ["kneel", "reap"]:
		return super(hero, delta)
	_next -= delta
	if _next > 0.0:
		return Vector3.ZERO
	if _left <= 0:
		_rest(recover_time * 1.8)
		return Vector3.ZERO
	_left -= 1
	if _move == "kneel":
		_next = WAVE_GAP
		_wave()
	else:
		_next = CUT_EVERY
		_cut()
	return Vector3.ZERO


func _wave() -> void:
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.5)
	var wave := Shockwave.new()
	wave.damage = damage
	wave.position = Hero._flat(global_position)
	get_parent().add_child(wave)


func _cut() -> void:
	_facing = _way_to_hero()
	_anim.stop(true)
	_anim.play("2H_Melee_Attack_Slice" if _left % 2 else "1H_Melee_Attack_Slice_Diagonal", 0.05, 2.2)
	Sfx.play_at("swing_heavy", global_position)
	var cut := FlyingCut.new()
	cut.damage = roundi(damage * 0.75)
	cut.way = _facing
	cut.position = Hero._flat(global_position) + _facing * 1.6
	get_parent().add_child(cut)
