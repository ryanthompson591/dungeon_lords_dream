class_name Hero
extends CharacterBody3D
## The player: movement, a three-hit combo and a dodge roll. Tune the feel here.
## Damage, reach and pace come from the equipped weapon (see items.gd).

signal hitpoints_changed
signal died
signal guard_changed
signal drank_potion

enum State { MOVE, ATTACK, DODGE, HURT, LOCKED, DEAD }

@export var speed := 5.8
@export var dodge_speed := 12.5
@export var dodge_time := 0.36
@export var dodge_cooldown := 0.25
@export_range(10, 180) var attack_half_angle := 75.0
## Swings turn to face the closest enemy within this range.
@export var aim_range := 6.0
@export var hurt_time := 0.3
@export var invincible_after_hit := 0.7

const COMBO: Array[Dictionary] = [
	{"anim": "1H_Melee_Attack_Slice_Diagonal", "heavy_anim": "2H_Melee_Attack_Slice", "time": 0.42, "damage": 1.0, "push": 5.0, "lunge": 4.0},
	{"anim": "1H_Melee_Attack_Slice_Horizontal", "heavy_anim": "2H_Melee_Attack_Slice", "time": 0.42, "damage": 1.0, "push": 5.0, "lunge": 4.0},
	{"anim": "1H_Melee_Attack_Chop", "heavy_anim": "2H_Melee_Attack_Chop", "time": 0.58, "damage": 2.0, "push": 10.0, "lunge": 6.0},
]
const HIT_POINT := 0.4 # How far through a swing the sword connects.
const COMBO_WINDOW := 0.35
const DAMAGE_SPREAD := 0.15 # Hits vary by this much either way.
const LEVEL_UP_HEALS := 30
const BLESSED_HITPOINTS := 30
const INPUT_BUFFER := 0.18
const STRIDE := 1.75 # Metres between footsteps.

var can_fight := true
var max_hitpoints := 100
var hitpoints := 100
var guard_used := 0
var blessed := false # The church: death lets go once per crawl.
var state := State.MOVE

var _facing := Vector3.FORWARD
var _timer := 0.0
var _combo := 0
var _combo_left := 0.0
var _hit_done := false
var _dodge_wait := 0.0
var _invincible := 0.0
var _push := Vector3.ZERO
var _attack_buffer := 0.0
var _dodge_buffer := 0.0
var _walked := 0.0

@onready var _model: Node3D = $Model
@onready var _anim: AnimationPlayer = $Model.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	add_to_group("hero")
	max_hitpoints = Game.max_hitpoints()
	hitpoints = max_hitpoints
	HeroGear.dress(_model, can_fight)
	Game.gear_changed.connect(_on_gear_changed)
	Fx.loop(_anim, ["Idle", "Running_A"])
	_play("Idle")
	# Sounds come from where they are around the hero, not around the camera high above.
	var ears := AudioListener3D.new()
	add_child(ears)
	ears.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		_attack_buffer = INPUT_BUFFER
	elif event.is_action_pressed("dodge"):
		_dodge_buffer = INPUT_BUFFER
	elif event.is_action_pressed("potion"):
		_drink()


func _physics_process(delta: float) -> void:
	_timer -= delta
	_combo_left -= delta
	_dodge_wait -= delta
	_attack_buffer -= delta
	_dodge_buffer -= delta
	_invincible -= delta
	_push = _push.move_toward(Vector3.ZERO, 40.0 * delta)
	# Blink while hits can't land.
	_model.visible = state == State.DEAD or state == State.DODGE or _invincible <= 0.0 or fmod(_invincible, 0.16) < 0.1

	var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var wish := Vector3(stick.x, 0, stick.y)
	var move := Vector3.ZERO
	match state:
		State.MOVE:
			move = wish * speed * (1.0 + Game.item("charm").get("speed_bonus", 0.0))
			if wish.length() > 0.1:
				_facing = wish.normalized()
				_play("Running_A", clampf(wish.length(), 0.5, 1.0) * 1.15)
			else:
				_play("Idle")
			if can_fight:
				_try_dodge(wish) or _try_attack()
		State.ATTACK:
			var step := COMBO[_combo]
			if not _hit_done:
				move = _facing * step.lunge * 0.5
				if _timer <= _swing_time(step) * (1.0 - HIT_POINT):
					_hit_done = true
					_swing_connects(step)
			else:
				_try_dodge(wish) # The end of a swing can be cancelled into a dodge.
			if state == State.ATTACK and _timer <= 0.0:
				state = State.MOVE
				_combo_left = COMBO_WINDOW
				_try_attack()
		State.DODGE:
			move = _facing * dodge_speed * clampf(_timer / dodge_time + 0.35, 0.0, 1.0)
			if _timer <= 0.0:
				state = State.MOVE
				_dodge_wait = dodge_cooldown
		State.HURT:
			if _timer <= 0.0:
				state = State.MOVE

	velocity = move + _push
	velocity.y = 0.0 if is_on_floor() else -12.0
	move_and_slide()
	if state == State.MOVE:
		_walked += _flat(get_real_velocity()).length() * delta
		if _walked > STRIDE:
			_walked = 0.0
			Sfx.play("step" if can_fight else "step_grass")
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(_facing.x, _facing.z), 1.0 - exp(-22.0 * delta))


func take_hit(from: Vector3, damage := 1) -> void:
	if state in [State.DEAD, State.LOCKED, State.DODGE] or _invincible > 0.0:
		return
	var away := _flat(global_position - from).normalized()
	_push = away * 9.0
	if guard_left() > 0:
		guard_used += 1
		guard_changed.emit()
		_invincible = invincible_after_hit
		Sfx.play("block")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Blocked", Color("9fd0ff"))
		return
	damage = maxi(roundi(damage * (1.0 - Game.item("armor").get("protection", 0.0))), 1)
	hitpoints = maxi(hitpoints - damage, 0)
	Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "-%d" % damage, Color("ff6a5e"))
	if hitpoints == 0 and blessed:
		blessed = false
		hitpoints = BLESSED_HITPOINTS
		Music.sting("level_up")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Not yet", Color("fff3b0"))
		Fx.burst(get_parent(), global_position + Vector3.UP, Color("fff3b0"), 30, 8.0)
	hitpoints_changed.emit()
	Sfx.play("hurt")
	Fx.flash(_model, Color("ff5050"))
	Fx.burst(get_parent(), global_position + Vector3.UP, Color("d8434f"), 10)
	Fx.hit_stop(self, 0.09)
	if hitpoints == 0:
		state = State.DEAD
		collision_layer = 0
		_play("Death_A", 1.0, true)
		died.emit()
		return
	state = State.HURT
	_timer = hurt_time
	_invincible = invincible_after_hit
	_play("Hit_A", 2.0, true)


func guard_left() -> int:
	return maxi(Game.guard() - guard_used, 0)


## Stops the player controlling the hero, optionally playing an animation.
func lock(anim := "Idle") -> void:
	if state != State.DEAD:
		state = State.LOCKED
		_play(anim, 1.0, true)


func unlock() -> void:
	if state == State.LOCKED:
		state = State.MOVE


func heal(amount: int) -> void:
	hitpoints = mini(hitpoints + amount, max_hitpoints)
	hitpoints_changed.emit()


func on_level_up() -> void:
	max_hitpoints = Game.max_hitpoints()
	heal(LEVEL_UP_HEALS)


func face(point: Vector3) -> void:
	var d := _flat(point - global_position)
	if d.length() > 0.05:
		_facing = d.normalized()


func _try_dodge(wish: Vector3) -> bool:
	if _dodge_buffer <= 0.0 or _dodge_wait > 0.0:
		return false
	_dodge_buffer = 0.0
	if wish.length() > 0.1:
		_facing = wish.normalized()
	state = State.DODGE
	_timer = dodge_time
	_combo_left = 0.0
	Sfx.play("dodge")
	_play("Dodge_Forward", 0.4 / dodge_time, true)
	return true


func _try_attack() -> bool:
	if _attack_buffer <= 0.0:
		return false
	_attack_buffer = 0.0
	_combo = (_combo + 1) % COMBO.size() if _combo_left > 0.0 else 0
	var step := COMBO[_combo]
	_aim()
	state = State.ATTACK
	_timer = _swing_time(step)
	_hit_done = false
	Sfx.play("swing_heavy" if Game.item("weapon").get("two_handed", false) else "swing")
	var anim: String = step.heavy_anim if Game.item("weapon").get("two_handed", false) else step.anim
	_play(anim, _anim.get_animation(anim).length / _swing_time(step), true)
	return true


func _swing_time(step: Dictionary) -> float:
	return step.time * Game.item("weapon").time


func _drink() -> void:
	if not can_fight or not state in [State.MOVE, State.HURT] or Game.potions <= 0 or hitpoints >= max_hitpoints:
		return
	Game.potions -= 1
	heal(Game.potion_heals())
	Sfx.play("potion")
	Fx.burst(get_parent(), global_position + Vector3.UP, Color("5fe08a"), 18)
	drank_potion.emit()


func _on_gear_changed() -> void:
	HeroGear.dress(_model, can_fight)
	max_hitpoints = Game.max_hitpoints()
	hitpoints = mini(hitpoints, max_hitpoints)
	hitpoints_changed.emit()
	guard_changed.emit()


## Turns to the closest enemy in reach of a step or two, or keeps facing the way he is going.
func _aim() -> void:
	var best := aim_range
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var d := _flat(e.global_position - global_position)
		if d.length() < best and _clear_line(e):
			best = d.length()
			face(e.global_position)


func _swing_connects(step: Dictionary) -> void:
	var landed := false
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var d := _flat(e.global_position - global_position)
		if d.length() <= Game.item("weapon").reach and (d.length() < 0.6 or _facing.angle_to(d) <= deg_to_rad(attack_half_angle)) and _clear_line(e):
			e.take_hit(global_position, maxi(roundi(Game.weapon_damage() * step.damage * randf_range(1.0 - DAMAGE_SPREAD, 1.0 + DAMAGE_SPREAD)), 1), step.push)
			landed = true
	if landed:
		Fx.hit_stop(self, 0.03 + 0.05 * step.damage)
		get_tree().call_group("camera", "shake", 0.12 * step.damage)


## No hitting things through walls.
func _clear_line(e: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, e.global_position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _play(anim: String, anim_speed := 1.0, restart := false) -> void:
	if restart:
		_anim.stop(true)
	_anim.play(anim, 0.1, anim_speed)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
