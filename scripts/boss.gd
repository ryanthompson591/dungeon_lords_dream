class_name Boss
extends Monster
## A big monster with special attacks on top of its ordinary one. It never flinches, and gets
## faster below half health. See scenes/monsters/captain.tscn, archmage.tscn and king.tscn.

signal called_for_help(boss: Boss, how_many: int)

const MOVES := {
	"charge": {"windup": 0.8, "nearest": 4.0, "furthest": 13.0, "anim": "1H_Melee_Attack_Chop"},
	"summon": {"windup": 0.9, "nearest": 0.0, "furthest": 14.0, "anim": "Spellcast_Shoot"},
	"fan": {"windup": 0.75, "nearest": 0.0, "furthest": 13.0, "anim": "Spellcast_Shoot"},
	"ring": {"windup": 0.9, "nearest": 0.0, "furthest": 8.0, "anim": "Spellcast_Shoot"},
	"blink": {"windup": 0.35, "nearest": 0.0, "furthest": 5.0, "anim": "Spellcast_Shoot"},
	"eruption": {"windup": 0.7, "nearest": 0.0, "furthest": 14.0, "anim": "Spellcast_Shoot"},
	"leap": {"windup": 0.5, "nearest": 3.5, "furthest": 12.0, "anim": "2H_Melee_Attack_Chop"},
	"quake": {"windup": 0.9, "nearest": 0.0, "furthest": 9.0, "anim": "2H_Melee_Attack_Chop"},
}
const CHARGE_LENGTH := 13.0
const CHARGE_SPEED := 17.0
const FAN_BOLTS := 5
const FAN_SPREAD := 0.24 # Radians between bolts.
const RING_BOLTS := 14
const HELPERS := 2
const ERUPTIONS := 5
const LEAP_TIME := 0.8 # In the air. The floor reddens where it will come down.
const LEAP_HEIGHT := 3.2
const LEAP_REACH := 2.7
const QUAKE_RINGS := 3
const QUAKE_STEP := 2.7 # Metres from one ring to the next.
const REGROWS_AFTER := 4.0 # Seconds without a blow.

@export var specials: Array[String] = []
@export var special_every := 4.0
@export var helper := "skeleton" ## Whom it calls.
@export var helper_health := 1.0 ## The share of their usual health they come with.

@export var regrows := 0.0 ## The share of its health that comes back each second while nobody hits it.

var full_health := 1
var helpers: Array[Monster] = []

var _move := "" # The special being used, or "" for an ordinary attack.
var _wait := 1.5 # Until the next special.
var _leap_to := Vector3.ZERO
var _unhurt := 0.0 # Seconds since the last blow.
var _regrown := 0.0 # Part of a hitpoint.
var _charge_left := 0.0
var _charge_hit := false
var _usual_warning: Mesh


func _ready() -> void:
	super()
	full_health = health
	_usual_warning = _warning.mesh


func _physics_process(delta: float) -> void:
	if not state in [State.DORMANT, State.RISING]:
		_wait -= delta
		_regrow(delta)
	super(delta)


func _regrow(delta: float) -> void:
	_unhurt += delta
	if regrows <= 0.0 or _unhurt < REGROWS_AFTER or health >= full_health or state == State.DEAD:
		return
	_regrown += regrows * full_health * delta
	health = mini(health + int(_regrown), full_health)
	_regrown -= int(_regrown)


func wake() -> void:
	super()
	Sfx.play_at("roar", global_position)


func take_hit(from: Vector3, amount: int, _push_by: float) -> void:
	# Too heavy to shove around, and it finishes what it started.
	_unhurt = 0.0
	var before := state
	var time_left := _timer
	super(from, amount, 0.0)
	if state != State.STAGGER:
		return
	if before == State.DORMANT:
		wake()
	else:
		state = before
		_timer = time_left
		_anim.play("Idle_Combat", 0.2)


## Bosses are only slowed a little, and never stunned.
func _pace() -> float:
	return lerpf(super(), 1.0, 0.6)


func stun(_seconds: float) -> void:
	pass


func _enraged() -> bool:
	return health * 2 < full_health


func _may_attack() -> bool:
	return true


func _hunt(hero: Hero) -> Vector3:
	if _wait <= 0.0 and _can_see(hero):
		var gap := Hero._flat(hero.global_position - global_position)
		var usable := specials.filter(func(s: String): return gap.length() >= MOVES[s].nearest and gap.length() <= MOVES[s].furthest and _is_ready_for(s))
		if not usable.is_empty():
			_facing = gap.normalized()
			_begin(usable.pick_random())
			return Vector3.ZERO
	return super(hero)


func _is_ready_for(special: String) -> bool:
	if special != "summon":
		return true
	return helpers.all(func(m): return not is_instance_valid(m) or m.state == State.DEAD)


func _begin(special: String) -> void:
	_wait = special_every * (0.65 if _enraged() else 1.0)
	match special:
		"charge": _warning.mesh = _lane(CHARGE_LENGTH, 0.9)
		"ring": _warning.mesh = _wedge(2.6, 180.0)
		"fan": _warning.mesh = _wedge(5.0, rad_to_deg(FAN_SPREAD * FAN_BOLTS / 2))
		_: _warning.mesh = _wedge(1.4, 180.0)
	_move = special
	super._wind_up(MOVES[special].windup)
	var anim: String = MOVES[special].anim
	_anim.stop(true)
	_anim.play(anim, 0.1, _anim.get_animation(anim).length * 0.45 / _windup)


func _wind_up(time: float) -> void:
	_move = ""
	_warning.mesh = _usual_warning
	super(time * (0.8 if _enraged() else 1.0))


func _strike(hero: Hero) -> void:
	if _move == "":
		super(hero)
		return
	state = State.RECOVER
	_timer = recover_time
	_warning.visible = false
	match _move:
		"charge":
			state = State.SPECIAL
			_charge_left = CHARGE_LENGTH / CHARGE_SPEED
			_charge_hit = false
			_anim.play("Running_C", 0.05, 2.5)
			Sfx.play_at("roar", global_position, 0.0, 0.1)
		"fan":
			for i in FAN_BOLTS:
				_throw(_facing.rotated(Vector3.UP, (i - (FAN_BOLTS - 1) / 2.0) * FAN_SPREAD))
			Sfx.play_at("bolt", global_position)
		"ring":
			for i in RING_BOLTS:
				_throw(_facing.rotated(Vector3.UP, TAU * i / RING_BOLTS))
			Sfx.play_at("bolt", global_position)
			get_tree().call_group("camera", "shake", 0.3)
		"summon":
			Sfx.play_at("summon", global_position)
			called_for_help.emit(self, HELPERS)
		"blink":
			_blink()
		"eruption":
			_erupt(hero)
		"leap":
			state = State.SPECIAL
			_timer = LEAP_TIME
			_leap_to = Hero._flat(hero.global_position)
			var e := Eruption.new()
			e.damage = damage
			e.delay = LEAP_TIME
			e.radius = LEAP_REACH
			e.position = _leap_to
			get_parent().add_child(e)
			_anim.play("Jump_Idle", 0.1)
		"quake":
			_quake()


func _special(hero: Hero, delta: float) -> Vector3:
	return _fly() if _move == "leap" else _run_down(hero, delta)


## Leaping: comes down where the hero was, just short of it so that it doesn't land on his head.
func _fly() -> Vector3:
	_model.position.y = sin(clampf(_timer / LEAP_TIME, 0.0, 1.0) * PI) * LEAP_HEIGHT
	if _timer <= 0.0:
		_model.position.y = 0.0
		state = State.RECOVER
		_timer = recover_time * 1.5
		_anim.play("Idle_Combat", 0.2)
		get_tree().call_group("camera", "shake", 0.45)
		return Vector3.ZERO
	var gap := Hero._flat(_leap_to - global_position)
	return gap.limit_length(maxf(gap.length() - 1.2, 0.0)) / maxf(_timer, 0.05)


## The floor bursts in rings, one after another. Between two bursts there is time to roll inward.
func _quake() -> void:
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.5)
	for ring in range(1, QUAKE_RINGS + 1):
		var count := ring * 6
		for i in count:
			var at := Hero._flat(global_position) + Vector3(ring * QUAKE_STEP, 0, 0).rotated(Vector3.UP, TAU * i / count)
			if not get_parent().layout.is_floor(DungeonView.tile_at(at)):
				continue
			var e := Eruption.new()
			e.damage = damage
			e.delay = 0.1 + ring * 0.42
			e.quiet = i > 0
			e.position = at
			get_parent().add_child(e)


## Charging: runs straight on until it hits a wall or runs out of breath.
func _run_down(hero: Hero, delta: float) -> Vector3:
	_charge_left -= delta
	if _charge_left <= 0.0 or is_on_wall():
		state = State.RECOVER
		_timer = recover_time * 1.5 # The moment to hit back.
		_anim.play("Idle_Combat", 0.2)
		Sfx.play_at("slam", global_position)
		get_tree().call_group("camera", "shake", 0.4)
		return Vector3.ZERO
	if not _charge_hit and Hero._flat(hero.global_position - global_position).length() < 1.7:
		_charge_hit = true
		hero.take_hit(global_position, damage)
	for a: Ally in get_tree().get_nodes_in_group("allies"):
		if Hero._flat(a.global_position - global_position).length() < 1.7:
			a.take_hit(global_position, damage)
	return _facing * CHARGE_SPEED


## Vanishes to another tile in the same stretch of dungeon.
func _blink() -> void:
	var here := DungeonView.tile_at(global_position)
	var spots := steps.keys().filter(func(t: Vector2i): return t != here and steps[t] >= 2 and steps[t] <= 4 and not get_parent().layout.things.has(t))
	if spots.is_empty():
		return
	Fx.burst(get_parent(), global_position + Vector3.UP * 1.5, Color("b98cff"), 30, 7.0)
	global_position = DungeonView.tile_center(spots.pick_random())
	Fx.burst(get_parent(), global_position + Vector3.UP * 1.5, Color("b98cff"), 30, 7.0)
	Sfx.play_at("bolt", global_position)


## The floor bursts under the hero, then where he is heading, then around him.
func _erupt(hero: Hero) -> void:
	for i in ERUPTIONS:
		var e := Eruption.new()
		e.damage = damage
		e.delay = 0.75 + i * 0.16
		var ahead := Hero._flat(hero.velocity).limit_length(hero.top_speed()) * 0.35 * i
		var aside := Vector3.ZERO if i == 0 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 1.4
		e.position = Hero._flat(hero.global_position) + ahead + aside
		get_parent().add_child(e)
