class_name Gravecaller
extends Monster
## Hangs back and raises fallen monsters, once each. Hitting it breaks the spell.

signal raising(corpse: Monster)

const REACH := 13.0
const SPELL := 1.5
const EVERY := 5.0

var _wait := 1.0
var _corpse: Monster


func _physics_process(delta: float) -> void:
	if state != State.DORMANT:
		_wait -= delta
	super(delta)


func _hunt(hero: Hero) -> Vector3:
	if _wait <= 0.0:
		_corpse = _find_corpse()
		_wait = EVERY if _corpse else 0.5
		if _corpse:
			_facing = Hero._flat(_corpse.global_position - global_position).normalized()
			state = State.SPECIAL
			_timer = SPELL
			Sfx.play_at("charge", global_position)
			_anim.play("Spellcast_Raise", 0.1, _anim.get_animation("Spellcast_Raise").length / SPELL)
			Fx.burst(get_parent(), _corpse.global_position + Vector3.UP * 0.3, Color("6fe0a0"), 20, 5.0)
			return Vector3.ZERO
	return super(hero)


func _special(_hero: Hero, _delta: float) -> Vector3:
	if _timer <= 0.0:
		state = State.CHASE
		if is_instance_valid(_corpse):
			Fx.burst(get_parent(), _corpse.global_position + Vector3.UP * 0.5, Color("6fe0a0"), 34, 7.0)
			Sfx.play_at("summon", _corpse.global_position)
			raising.emit(_corpse)
	return Vector3.ZERO


func _find_corpse() -> Monster:
	for m in get_parent().get_children():
		if m is Monster and m.state == State.DEAD and not m.risen and not m is Boss and not m is Burster and not m is Gravecaller and m.global_position.distance_to(global_position) < REACH:
			return m
	return null
