class_name Hero
extends CharacterBody3D
## The player: movement, a three-hit combo and a dodge roll. Tune the feel here.
## Damage, reach and pace come from the equipped weapon (see items.gd).

signal hearts_changed(now: int)
signal died
signal guard_changed
signal drank_potion

enum State { MOVE, ATTACK, DODGE, HURT, LOCKED, DEAD }

@export var speed := 5.8
@export var dodge_speed := 12.5
@export var dodge_time := 0.36
@export var dodge_cooldown := 0.25
@export_range(10, 180) var attack_half_angle := 75.0
## How far a gamepad or keyboard swing will turn to face an enemy.
@export var aim_assist_range := 4.0
@export var hurt_time := 0.3
@export var invincible_after_hit := 0.9

const COMBO: Array[Dictionary] = [
	{"anim": "1H_Melee_Attack_Slice_Diagonal", "heavy_anim": "2H_Melee_Attack_Slice", "time": 0.42, "damage": 1.0, "push": 5.0, "lunge": 4.0},
	{"anim": "1H_Melee_Attack_Slice_Horizontal", "heavy_anim": "2H_Melee_Attack_Slice", "time": 0.42, "damage": 1.0, "push": 5.0, "lunge": 4.0},
	{"anim": "1H_Melee_Attack_Chop", "heavy_anim": "2H_Melee_Attack_Chop", "time": 0.58, "damage": 1.5, "push": 10.0, "lunge": 6.0},
]
const HIT_POINT := 0.4 # How far through a swing the sword connects.
const COMBO_WINDOW := 0.35
const INPUT_BUFFER := 0.18

var can_fight := true
var max_hearts := 3
var hearts := 3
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
var _mouse_attack := false
var _click_at := Vector2.ZERO

@onready var _model: Node3D = $Model
@onready var _anim: AnimationPlayer = $Model.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	add_to_group("hero")
	max_hearts = Game.max_hearts()
	hearts = max_hearts
	HeroGear.dress(_model, can_fight)
	Game.gear_changed.connect(_on_gear_changed)
	Fx.loop(_anim, ["Idle", "Running_A"])
	_play("Idle")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		_attack_buffer = INPUT_BUFFER
		_mouse_attack = event is InputEventMouseButton
		if _mouse_attack:
			_click_at = event.position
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
		Sfx.play("hammer")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Blocked", Color("9fd0ff"))
		return
	hearts = maxi(hearts - damage, 0)
	if hearts == 0 and blessed:
		blessed = false
		hearts = 1
		Sfx.play("fanfare")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Not yet", Color("fff3b0"))
		Fx.burst(get_parent(), global_position + Vector3.UP, Color("fff3b0"), 30, 8.0)
	hearts_changed.emit(hearts)
	Sfx.play("hurt")
	Fx.flash(_model, Color("ff5050"))
	Fx.burst(get_parent(), global_position + Vector3.UP, Color("d8434f"), 10)
	Fx.hit_stop(self, 0.09)
	if hearts == 0:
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
	Sfx.play("swing")
	var anim: String = step.heavy_anim if Game.item("weapon").get("two_handed", false) else step.anim
	_play(anim, _anim.get_animation(anim).length / _swing_time(step), true)
	return true


func _swing_time(step: Dictionary) -> float:
	return step.time * Game.item("weapon").time


func _drink() -> void:
	if not can_fight or not state in [State.MOVE, State.HURT] or Game.potions <= 0 or hearts >= max_hearts:
		return
	Game.potions -= 1
	hearts = mini(hearts + Game.POTION_HEALS, max_hearts)
	Sfx.play("chest", -4, 0.2)
	Fx.burst(get_parent(), global_position + Vector3.UP, Color("5fe08a"), 18)
	hearts_changed.emit(hearts)
	drank_potion.emit()


func _on_gear_changed() -> void:
	HeroGear.dress(_model, can_fight)
	max_hearts = Game.max_hearts()
	hearts = mini(hearts, max_hearts)
	hearts_changed.emit(hearts)
	guard_changed.emit()


func _aim() -> void:
	if _mouse_attack:
		var camera := get_viewport().get_camera_3d()
		var hit = Plane(Vector3.UP, global_position.y).intersects_ray(camera.project_ray_origin(_click_at), camera.project_ray_normal(_click_at))
		if hit != null:
			face(hit)
		return
	var best := aim_assist_range
	var target: Node3D = null
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var d := _flat(e.global_position - global_position)
		if d.length() < best and _facing.angle_to(d) < deg_to_rad(100):
			best = d.length()
			target = e
	if target:
		face(target.global_position)


func _swing_connects(step: Dictionary) -> void:
	var landed := false
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var d := _flat(e.global_position - global_position)
		if d.length() <= Game.item("weapon").reach and (d.length() < 0.6 or _facing.angle_to(d) <= deg_to_rad(attack_half_angle)) and _clear_line(e):
			e.take_hit(global_position, ceili(Game.weapon_damage() * step.damage), step.push)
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
