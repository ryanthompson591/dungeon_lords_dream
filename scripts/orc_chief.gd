class_name OrcChief
extends Brute
## A robber. He throws his axe, which comes back to his hand, and pulls the hero to him with a hook on a chain.

const AXES_ANGRY := 2
const HOOK_LENGTH := 11.0
const HOOK_WIDTH := 0.75
const HOOK_DAMAGE := 0.35
const SMASH_AFTER := 0.75 # The time to roll away once he has been pulled in.
const MISSED := 1.7

var _out: Array[ThrownAxe] = []


func _begin(special: String) -> void:
	super(special)
	match special:
		"axes": _warning.mesh = _lane(ThrownAxe.FAR, 0.9)
		"hook": _warning.mesh = _lane(HOOK_LENGTH, HOOK_WIDTH)


func _strike(hero: Hero) -> void:
	match _move:
		"axes": _throw_axes()
		"hook": _throw_hook(hero)
		_: super(hero)


## Empty-handed until the axes are back.
func _special(hero: Hero, delta: float) -> Vector3:
	if _move != "axes":
		return super(hero, delta)
	_out = _out.filter(func(a): return is_instance_valid(a))
	if _out.is_empty():
		_rest(recover_time)
	return Vector3.ZERO


func _throw_axes() -> void:
	state = State.SPECIAL
	_warning.visible = false
	Sfx.play_at("swing_heavy", global_position)
	var turns := [-0.3, 0.3] if _enraged() else [0.0]
	for turn: float in turns:
		var axe := ThrownAxe.new()
		axe.thrower = self
		axe.way = _facing.rotated(Vector3.UP, turn)
		axe.damage = roundi(damage * 0.8)
		get_parent().add_child(axe)
		axe.global_position = global_position + axe.way
		_out.append(axe)


func _throw_hook(hero: Hero) -> void:
	_warning.visible = false
	Sfx.play_at("parry", global_position)
	var gap := Hero._flat(hero.global_position - global_position)
	var along := gap.dot(_facing)
	var hits := along > 0.0 and along < HOOK_LENGTH and (gap - _facing * along).length() < HOOK_WIDTH + 0.3 and _can_see(hero)
	hits = hits and not hero.state in [Hero.State.DODGE, Hero.State.DEAD, Hero.State.LOCKED, Hero.State.BLOCK]
	_draw_chain(along if hits else HOOK_LENGTH * 0.9)
	if not hits:
		_rest(MISSED, "Tangled")
		return
	hero.take_hit(global_position, roundi(damage * HOOK_DAMAGE))
	hero._push = -_facing * sqrt(2.0 * 40.0 * maxf(along - 1.9, 0.0)) # Which carries him just this far.
	_facing = gap.normalized()
	_wind_up(SMASH_AFTER)


func _draw_chain(length: float) -> void:
	var chain := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.12, 0.12, length)
	chain.mesh = bar
	chain.material_override = Fx.flat(Color("b8b0a0"))
	get_parent().add_child(chain)
	chain.global_position = global_position + _facing * length / 2 + Vector3.UP * 1.2
	chain.rotation.y = atan2(_facing.x, _facing.z)
	var fade := chain.create_tween()
	fade.tween_property(chain, "scale:z", 0.1, 0.35)
	fade.tween_callback(chain.queue_free)


func _die() -> void:
	super()
	get_tree().call_group("geese", "set_free")
