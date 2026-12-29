class_name OrcGeneral
extends Brute
## He fights like an army. Rows of arrows fall at his word, his blade splits the floor in a cross, and he waits on guard: a
## blow to his front is turned and answered, and one from behind breaks his stance.

const ROWS := 4
const ROW_GAP := 3.0
const ROW_WIDTH := 1.15 # To either side.
const ROW_LENGTH := 18.0
const ROW_EVERY := 0.42
const ARM := 11.0 # Of the cross.
const ARM_WIDTH := 0.85
const GUARDS_FOR := 2.2
const GUARD_ANGLE := 80.0
const GUARD_TURNING := 1.5 # Radians a second, so he can be walked round.
const RIPOSTE := 5.5 # How far the answer reaches.
const BROKEN := 2.2
const STANCE := Color(0.3, 0.6, 1.0, 0.45)
const ANGER := Color(1, 0.12, 0.08, 0.3)

var _answering := false


func _begin(special: String) -> void:
	_answering = false
	super(special)
	match special:
		"guard": _show_stance()
		"cross": _warning.mesh = _wedge(2.0, 180.0)


func _wind_up(time: float) -> void:
	_warning_paint.albedo_color = ANGER
	super(time)


func _strike(hero: Hero) -> void:
	if _answering:
		_answer()
		return
	match _move:
		"volley": _call_volley()
		"cross": _split_floor()
		"guard":
			state = State.SPECIAL
			_timer = GUARDS_FOR
			_anim.play("Blocking", 0.1)
		_: super(hero)


func _special(hero: Hero, delta: float) -> Vector3:
	if _move != "guard":
		return super(hero, delta)
	_turn_toward(hero.global_position, GUARD_TURNING * delta)
	if _timer <= 0.0:
		_warning_paint.albedo_color = ANGER
		_rest(0.2)
	return Vector3.ZERO


func take_hit(from: Vector3, amount: int, push_by: float) -> void:
	if state != State.SPECIAL or _move != "guard":
		super(from, amount, push_by)
		return
	if _facing.angle_to(Hero._flat(from - global_position)) > deg_to_rad(GUARD_ANGLE):
		super(from, amount, push_by)
		if state != State.DEAD:
			_warning_paint.albedo_color = ANGER
			_rest(BROKEN, "Guard broken")
		return
	Sfx.play_at("parry", global_position)
	Fx.float_text(get_parent(), global_position + Vector3.UP * 3.6, "Turned", Color("9fd0ff"))
	if push_by <= 0.0:
		return # An ally's blow. He saves his answer for the hero.
	_answering = true
	_facing = _way_to_hero()
	state = State.WINDUP
	_windup = 0.5
	_timer = _windup
	_warning_paint.albedo_color = ANGER
	_warning.mesh = _lane(RIPOSTE, 1.1)
	_anim.stop(true)
	_anim.play("2H_Melee_Attack_Slice", 0.05, _anim.get_animation("2H_Melee_Attack_Slice").length * 0.45 / _windup)


func _answer() -> void:
	_answering = false
	Sfx.play_at("swing_heavy", global_position)
	for target: Node3D in _caught(global_position, RIPOSTE):
		var gap := Hero._flat(target.global_position - global_position)
		var along := gap.dot(_facing)
		if along > 0.0 and (gap - _facing * along).length() < 1.3:
			target.take_hit(global_position, damage)
	_push = _facing * 10.0
	_rest(recover_time)


func _show_stance() -> void:
	_warning_paint.albedo_color = STANCE
	_warning.mesh = _wedge(2.4, GUARD_ANGLE)


## Rows across the room, each further from him than the one before.
func _call_volley() -> void:
	Sfx.play_at("roar", global_position, 0.0, 0.1)
	var side := _facing.rotated(Vector3.UP, PI / 2)
	var rows := ROWS + 1 if _enraged() else ROWS
	for i in rows:
		var e := _blast(global_position + _facing * (1.2 + i * ROW_GAP) - side * ROW_LENGTH / 2, ROW_WIDTH, 0.55 + i * ROW_EVERY, ROW_LENGTH, side)
		e.color = Color("d8c8a0")
		e.damage = roundi(damage * 0.8)
		_rain(e.position, side, e.delay)
	_rest(recover_time + ROW_EVERY * 2)


## The arrows themselves. They land when the row bursts, and stand in the floor for a moment.
func _rain(from: Vector3, side: Vector3, lands_in: float) -> void:
	const FALL := 0.3
	for i in 14:
		var at := from + side * (i + randf_range(0.2, 0.8)) * ROW_LENGTH / 14 + side.rotated(Vector3.UP, PI / 2) * randf_range(-0.8, 0.8)
		if not get_parent().layout.is_floor(DungeonView.tile_at(at)):
			continue
		var arrow := MeshInstance3D.new()
		var shaft := BoxMesh.new()
		shaft.size = Vector3(0.07, 1.5, 0.07)
		arrow.mesh = shaft
		arrow.material_override = Fx.flat(Color("d9c08a"))
		arrow.visible = false
		get_parent().add_child(arrow)
		arrow.position = at + Vector3.UP * 11.0
		arrow.rotation = Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
		var fall := arrow.create_tween()
		fall.tween_interval(maxf(lands_in - FALL, 0.01))
		fall.tween_callback(arrow.show)
		fall.tween_property(arrow, "position", at + Vector3.UP * 0.6, FALL)
		fall.tween_interval(0.7)
		fall.tween_callback(arrow.queue_free)


## Straight, then slanting. In anger, straight once more.
func _split_floor() -> void:
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.4)
	for turn in (3 if _enraged() else 2):
		for i in 4:
			var way := _facing.rotated(Vector3.UP, PI / 2 * i + PI / 4 * (turn % 2))
			var e := _blast(global_position, ARM_WIDTH, 0.45 + turn * 0.6, ARM, way)
			e.quiet = i > 0
	_rest(recover_time + 1.0)
