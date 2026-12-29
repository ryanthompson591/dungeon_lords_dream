class_name GoblinLord
extends Brute
## He fights the way he eats. He bowls stolen pumpkins that bounce off the walls, belches a cloud that hangs in the air, and
## bounces around the hall belly first. When he is hurt he sits down to eat, and heals: hit him hard and he chokes on it.

const PUMPKINS := 3
const PUMPKINS_ANGRY := 5
const BETWEEN_PUMPKINS := 0.42
const BURP_REACH := 5.6
const BURP_HALF_ANGLE := 48.0
const BOUNCES := 3 # Runs, each aimed anew.
const RUN_SPEED := 15.0
const RUN_FOR := 0.75 # Seconds, unless a wall stops him sooner.
const EATS_FOR := 3.0
const EATS_BELOW := 0.7 # Of his health.
const HEALS := 0.12 # Of his full health, if he is left to finish.
const CHOKES_AT := 0.05 # Of his full health, lost while he eats.
const CHOKING := 3.0

var _left := 0 # Pumpkins or bounces to come.
var _next := 0.0
var _eaten := 0.0 # Health he has yet to be given, in parts of a hitpoint.
var _hurt := 0 # Since he sat down.
var _hit := false


func _is_ready_for(special: String) -> bool:
	return super(special) and (special != "feast" or health < full_health * EATS_BELOW)


func _begin(special: String) -> void:
	super(special)
	match special:
		"bowl": _warning.mesh = _lane(12.0, 0.7)
		"burp": _warning.mesh = _wedge(BURP_REACH, BURP_HALF_ANGLE)
		"bounce":
			_left = BOUNCES
			_warning.mesh = _lane(RUN_SPEED * RUN_FOR, 1.1)


func _strike(hero: Hero) -> void:
	match _move:
		"bowl":
			state = State.SPECIAL
			_warning.visible = false
			_left = PUMPKINS_ANGRY if _enraged() else PUMPKINS
			_next = 0.0
		"burp": _burp()
		"bounce":
			state = State.SPECIAL
			_warning.visible = false
			_timer = RUN_FOR
			_left -= 1
			_hit = false
			_anim.play("Running_C", 0.05, 2.5)
			Sfx.play_at("roar", global_position, 0.0, 0.1)
		"feast":
			state = State.SPECIAL
			_warning.visible = false
			_timer = EATS_FOR
			_hurt = 0
			_next = 0.0
			_anim.play("Sit_Floor_Idle", 0.2)
		_: super(hero)


func _special(hero: Hero, delta: float) -> Vector3:
	match _move:
		"bowl": return _bowl(delta)
		"bounce": return _run(hero)
		"feast": return _eat(delta)
	return super(hero, delta)


func take_hit(from: Vector3, amount: int, push_by: float) -> void:
	super(from, amount, push_by)
	if state != State.SPECIAL or _move != "feast":
		return
	_hurt += amount
	_anim.play("Sit_Floor_Idle", 0.1)
	if _hurt >= full_health * CHOKES_AT:
		_rest(CHOKING, "Choking!")


func _bowl(delta: float) -> Vector3:
	_facing = _way_to_hero()
	_next -= delta
	if _next > 0.0:
		return Vector3.ZERO
	if _left <= 0:
		_rest(recover_time)
		return Vector3.ZERO
	_left -= 1
	_next = BETWEEN_PUMPKINS
	_anim.stop(true)
	_anim.play("1H_Melee_Attack_Chop", 0.05, 2.4)
	var p := Pumpkin.new()
	p.damage = roundi(damage * 0.7)
	p.velocity = _facing.rotated(Vector3.UP, randf_range(-0.12, 0.12)) * Pumpkin.SPEED
	get_parent().add_child(p)
	p.global_position = Hero._flat(global_position) + _facing * 1.4
	Sfx.play_at("swing_heavy", global_position)
	return Vector3.ZERO


func _burp() -> void:
	Sfx.play_at("roar", global_position, 0.0, 0.2)
	for i in 5:
		var c := Stink.new()
		c.damage = roundi(damage * 0.45)
		var out := _facing.rotated(Vector3.UP, deg_to_rad([-26.0, 26.0, -38.0, 0.0, 38.0][i])) * (2.0 if i < 2 else 4.3)
		c.position = Hero._flat(global_position) + out
		get_parent().add_child(c)
	_rest(recover_time * 1.3)


## Runs on until a wall or his breath stops him, then turns on the hero again.
func _run(_hero_seen: Hero) -> Vector3:
	for target: Node3D in _caught(global_position, 1.8):
		if not target is Hero:
			target.take_hit(global_position, damage)
		elif not _hit:
			_hit = true
			target.take_hit(global_position, damage)
	if _timer > 0.0 and not (is_on_wall() and _timer < RUN_FOR - 0.1):
		return _facing * RUN_SPEED
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.35)
	if _left <= 0:
		_rest(2.2, "Out of breath")
		return Vector3.ZERO
	_facing = _way_to_hero()
	state = State.WINDUP
	_windup = 0.5
	_timer = _windup
	_warning.visible = true
	_anim.play("Idle_Combat", 0.1)
	return Vector3.ZERO


func _eat(delta: float) -> Vector3:
	_eaten += full_health * HEALS * delta / EATS_FOR
	health = mini(health + int(_eaten), full_health)
	_eaten -= int(_eaten)
	_next -= delta
	if _next <= 0.0:
		_next = 0.4
		Fx.burst(get_parent(), global_position + Vector3.UP * 2.4 + _facing * 0.6, QuestView.CROP.pick_random(), 8, 3.5)
		Fx.float_text(get_parent(), global_position + Vector3.UP * 3.4, "+%d" % roundi(full_health * HEALS * 0.4 / EATS_FOR), Color("8fe07a"), 0.9)
	if _timer <= 0.0:
		_rest(0.3)
	return Vector3.ZERO
