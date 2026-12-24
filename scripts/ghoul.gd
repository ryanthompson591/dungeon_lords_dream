class_name Ghoul
extends Monster
## Leaps onto the hero from a distance. A red circle shows where it will land.

const NEAREST := 3.2
const FURTHEST := 8.5
const FLIGHT := 0.45
const HEIGHT := 2.2
const LEAP_EVERY := 2.2

var _wait := 0.0
var _flight := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _landing: Eruption


func _physics_process(delta: float) -> void:
	_wait -= delta
	super(delta)


func _hunt(hero: Hero) -> Vector3:
	var gap := Hero._flat(hero.global_position - global_position)
	if _wait <= 0.0 and gap.length() > NEAREST and gap.length() < FURTHEST and _can_see(hero) and _may_attack():
		_wait = LEAP_EVERY
		_facing = gap.normalized()
		_to = hero.global_position
		_landing = Eruption.new()
		_landing.delay = windup_time + FLIGHT
		_landing.damage = damage
		_landing.position = Hero._flat(_to)
		get_parent().add_child(_landing)
		state = State.SPECIAL
		_timer = windup_time
		_flight = -1.0
		Sfx.play_at("alert", global_position)
		_anim.play("Jump_Start", 0.1, 0.8)
	return super(hero) if state == State.CHASE else Vector3.ZERO


## Crouches, then flies. The Eruption where it lands does the damage.
func _special(_hero: Hero, delta: float) -> Vector3:
	if _timer > 0.0:
		return Vector3.ZERO
	if _flight < 0.0:
		_flight = 0.0
		_from = global_position
		_anim.play("Jump_Idle", 0.1)
	_flight += delta
	_model.position.y = sin(clampf(_flight / FLIGHT, 0.0, 1.0) * PI) * HEIGHT
	if _flight >= FLIGHT:
		_model.position.y = 0.0
		_landing = null
		state = State.RECOVER
		_timer = recover_time
		_anim.play("Idle_Combat", 0.2)
		return Vector3.ZERO
	return Hero._flat(_to - _from) / FLIGHT


func take_hit(from: Vector3, amount: int, push: float) -> void:
	var leaping := state == State.SPECIAL
	var left := _timer
	super(from, amount, 0.0 if leaping else push)
	if leaping and state == State.STAGGER: # A leap can't be knocked out of the air.
		state = State.SPECIAL
		_timer = left
		_anim.play("Jump_Idle", 0.1)


func _die() -> void:
	if is_instance_valid(_landing):
		_landing.queue_free()
	_model.position.y = 0.0
	super()
