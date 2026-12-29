class_name Fighter
extends Monster
## A monster that knows several attacks and picks one that suits how far away the hero is. Goblins, kobolds and orcs
## are fighters: "moves" in their scenes in scenes/monsters says which of these each can do.

## Windup is the warning in seconds, and nearest and furthest how far away the hero may be. After a move it only does
## ordinary attacks for "rest" seconds.
const MOVES := {
	"flurry": {"windup": 0.45, "nearest": 0.0, "furthest": 2.4, "rest": 4.0, "anim": "1H_Melee_Attack_Slice_Diagonal"},
	"pounce": {"windup": 0.5, "nearest": 3.0, "furthest": 6.0, "rest": 4.5, "anim": "Jump_Start", "speed": 13.0, "height": 1.3, "flying": "Jump_Idle"},
	"lunge": {"windup": 0.55, "nearest": 2.2, "furthest": 5.0, "rest": 4.0, "anim": "1H_Melee_Attack_Stab", "speed": 15.0, "height": 0.0, "flying": ""},
	"spin": {"windup": 0.95, "nearest": 0.0, "furthest": 3.2, "rest": 4.5, "anim": "2H_Melee_Attack_Spin"},
	"volley": {"windup": 0.9, "nearest": 3.5, "furthest": 12.0, "rest": 4.0, "anim": "2H_Ranged_Shoot"},
	"hop": {"windup": 0.0, "nearest": 0.0, "furthest": 3.2, "rest": 2.0, "speed": 9.0, "height": 1.0},
}
const FLURRY_BLOWS := 3
const FLURRY_BETWEEN := 0.38 # Seconds of warning before each blow after the first. A hero who stays put is hit by the first and the last.
const FLURRY_DAMAGE := 0.6 # Each blow's share of the usual damage.
const FLURRY_STEP := 5.0 # How hard it presses forward with each.
const RUSH_LENGTH := 5.5 # Of a pounce or a lunge, in metres.
const RUSH_DAMAGE := 0.8 # Its share of the usual damage.
const RUSH_TOUCHES := 1.1
const HOP_LENGTH := 3.6
const HOP_NEEDS := 2.5 # Room behind it, in metres.
const SPIN_REACH := 3.3
const VOLLEY := 3
const VOLLEY_SPREAD := 0.36 # Radians between arrows: wide enough to stand between them.

@export var moves: Array[String] = []

var _move := "" # The one it is doing, or "" for an ordinary attack.
var _wait := randf_range(0.5, 2.0) # Until it does another. Different for each, so that a pack doesn't act as one.
var _blows := 0 # Left in a flurry.
var _way := Vector3.ZERO # Where a rush or a hop goes.
var _gone := 0.0 # Metres of it so far.
var _touched: Array[Node3D] = []
var _usual_warning: Mesh


func _ready() -> void:
	super()
	_usual_warning = _warning.mesh


func _physics_process(delta: float) -> void:
	if state in [State.CHASE, State.RECOVER]:
		_wait -= delta * _pace()
	super(delta)


func _hunt(hero: Hero) -> Vector3:
	if _wait <= 0.0 and _can_see(hero) and _may_attack():
		var away := Hero._flat(hero.global_position - global_position)
		var usable := moves.filter(func(m: String): return away.length() >= MOVES[m].nearest and away.length() <= MOVES[m].furthest \
				and (m != "hop" or _room_behind(away.normalized()) != Vector3.ZERO))
		if not usable.is_empty():
			_facing = away.normalized()
			_begin(usable.pick_random())
			return Vector3.ZERO
	return super(hero)


func _begin(move: String) -> void:
	_wait = MOVES[move].rest
	if move == "hop":
		_move = move
		_way = _room_behind(_facing)
		_leave_ground("Jump_Idle")
		return
	match move:
		"pounce", "lunge": _warning.mesh = _lane(RUSH_LENGTH + 0.6, 0.7)
		"spin": _warning.mesh = _wedge(SPIN_REACH, 180.0)
		"volley": _warning.mesh = _lanes()
		_: _warning.mesh = _usual_warning
	_blows = FLURRY_BLOWS
	_move = move
	super._wind_up(MOVES[move].windup)
	_swing(MOVES[move].anim)


func _wind_up(time: float) -> void:
	_move = ""
	_warning.mesh = _usual_warning
	super(time)


## Plays an attack so that its blow falls as the wind-up ends.
func _swing(anim: String) -> void:
	_anim.stop(true)
	_anim.play(anim, 0.1, _anim.get_animation(anim).length * 0.45 / _windup)


func _strike(hero: Hero) -> void:
	match _move:
		"":
			super(hero)
			return
		"pounce", "lunge":
			_warning.visible = false
			_way = _facing
			_leave_ground(MOVES[_move].flying)
			Sfx.play_at("swing_heavy", global_position)
			return
		"flurry":
			_blows -= 1
			_hit_around(hero, attack_range + 0.2, attack_half_angle, roundi(damage * FLURRY_DAMAGE))
			Sfx.play_at("swing", global_position, -2)
			if _blows > 0:
				_push = _facing * FLURRY_STEP
				_timer = FLURRY_BETWEEN
				_windup = FLURRY_BETWEEN
				_swing("1H_Melee_Attack_Slice_Horizontal" if _blows % 2 == 0 else "1H_Melee_Attack_Slice_Diagonal")
				return
		"spin":
			_hit_around(hero, SPIN_REACH, 180.0, damage)
			Sfx.play_at("swing_heavy", global_position)
		"volley":
			for i in VOLLEY:
				_throw(_facing.rotated(Vector3.UP, (i - (VOLLEY - 1) / 2.0) * VOLLEY_SPREAD))
			Sfx.play_at("swing", global_position)
	_rest(1.3)


func _rest(longer: float) -> void:
	state = State.RECOVER
	_timer = recover_time * longer
	_hits_taken = 0
	_warning.visible = false


func _leave_ground(anim: String) -> void:
	state = State.SPECIAL
	_hits_taken = 0
	_gone = 0.0
	_touched.clear()
	if anim != "":
		_anim.play(anim, 0.08)


## Rushing at the hero, or hopping away from him.
func _special(hero: Hero, delta: float) -> Vector3:
	var length := HOP_LENGTH if _move == "hop" else RUSH_LENGTH
	var speed_now: float = MOVES[_move].speed
	_gone += speed_now * delta
	_model.position.y = sin(clampf(_gone / length, 0.0, 1.0) * PI) * MOVES[_move].height
	if _move != "hop":
		for target: Node3D in [hero] + get_tree().get_nodes_in_group("allies"):
			if not target in _touched and Hero._flat(target.global_position - global_position).length() < RUSH_TOUCHES:
				_touched.append(target)
				target.take_hit(global_position, roundi(damage * RUSH_DAMAGE))
	if _gone < length and not (is_on_wall() and _gone > 0.5):
		return _way * speed_now
	_model.position.y = 0.0
	_anim.play("Idle_Combat", 0.15)
	_rest(0.3 if _move == "hop" else 1.4) # After a rush comes the moment to hit back.
	return Vector3.ZERO


## Which way it can hop to get away from the hero, straight back if possible, or zero if there are walls all round.
func _room_behind(toward_hero: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	for turn: float in [0.0, 0.7, -0.7]:
		var way := -toward_hero.rotated(Vector3.UP, turn)
		var from := global_position + Vector3.UP * 0.6
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * HOP_NEEDS, 1)).is_empty():
			return way
	return Vector3.ZERO


func _lanes() -> ArrayMesh:
	var lane := _lane(bolt_range, 0.35)
	var all := SurfaceTool.new()
	for i in VOLLEY:
		all.append_from(lane, 0, Transform3D(Basis(Vector3.UP, (i - (VOLLEY - 1) / 2.0) * VOLLEY_SPREAD), Vector3.ZERO))
	return all.commit()


## It can't be knocked out of the air.
func take_hit(from: Vector3, amount: int, push: float) -> void:
	super(from, amount, 0.0 if state == State.SPECIAL else push)


func _die() -> void:
	_model.position.y = 0.0
	super()
