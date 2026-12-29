class_name Hero
extends CharacterBody3D
## The player: movement, a three-hit combo and a dodge roll. Tune the feel here.
## Damage, reach and pace come from the equipped weapon (see items.gd). What he can learn is in skills.gd.

signal hitpoints_changed
signal died
signal guard_changed
signal drank_potion
signal mana_changed

enum State { MOVE, ATTACK, DODGE, HURT, LOCKED, DEAD, BLOCK, WHIRL, CAST }

@export var speed := 5.8
@export var run_speed := 8.7 ## While Shift is held.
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
const BLOCK_SPEED := 0.35 # Of his walking speed.
const BLOCK_ANGLE := 80.0 # Degrees to either side that a raised guard covers.
const SHIELD_HELPS := 0.1 # A shield in his hand stops this much more.
const LAST_MOMENT := 0.22 # A guard raised this long before the blow stops all of it, from rank 2.
const GUARD_REST := 0.4 # Raised again sooner than this, it is never the last moment.
const ATTACKER_REACH := 3.0
const BLOCK_STUN := 1.4
const ROLL_STUN := 0.7
const WHIRL_TIME := 0.55
const WHIRL_REACH := 0.4 # Added to the weapon's reach.
const CAST_TIME := 0.42
const CAST_POINT := 0.5 # How far through a cast the spell comes.
const SPELL_RANGE := 11.0
const STRIDE := 1.75 # Metres between footsteps.
const RUN_STRIDE := 2.3

var can_fight := true
var on_grass := false
var max_hitpoints := 100
var hitpoints := 100
var guard_used := 0
var blessed := false # The church: death lets go once per day.
var mana_used := 0
var state := State.MOVE
var chosen_spell := "bolt" # What the gamepad casts.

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
var _blocked_for := 0.0
var _guard_rest := 0.0
var _whirl_wait := 0.0
var _out_of_roll := 0.0 # Time left to strike harder after a roll.
var _held := 0.0 # Time left in the teeth of a trap.
var _rolled_into: Array[Monster] = []
var _spell := ""
var _spell_buffer := 0.0
var _whirl_buffer := 0.0

@onready var _model: Node3D = $Model
@onready var _anim: AnimationPlayer = $Model.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	add_to_group("hero")
	max_hitpoints = Game.max_hitpoints()
	hitpoints = max_hitpoints
	HeroGear.dress(_model, can_fight)
	Game.gear_changed.connect(_on_gear_changed)
	HeroRoll.add_to(_anim, _model.find_children("*", "Skeleton3D", true, false)[0])
	Fx.loop(_anim, ["Idle", "Running_A", "Running_B", "Blocking"])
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
		var heals := Potions.for_wounds(max_hitpoints - hitpoints) if hitpoints < max_hitpoints else ""
		_drink(heals if heals != "" or mana_used == 0 else "mana_potion")
	elif event.is_action_pressed("mana_potion"):
		_drink("mana_potion" if mana_used > 0 else "")
	elif event.is_action_pressed("whirl"):
		_whirl_buffer = INPUT_BUFFER
	elif event.is_action_pressed("next_spell"):
		_choose_next_spell()
	elif event.is_action_pressed("cast"):
		_want_spell(chosen_spell)
	else:
		for id: String in Skills.ALL:
			if Skills.is_spell(id) and event.is_action_pressed(Skills.ALL[id].action):
				_want_spell(id)


func _physics_process(delta: float) -> void:
	_timer -= delta
	_combo_left -= delta
	_dodge_wait -= delta
	_attack_buffer -= delta
	_dodge_buffer -= delta
	_invincible -= delta
	_whirl_wait -= delta
	_guard_rest -= delta
	_whirl_buffer -= delta
	_spell_buffer -= delta
	_out_of_roll -= delta
	_held -= delta
	_push = _push.move_toward(Vector3.ZERO, 40.0 * delta)
	# Blink while hits can't land.
	_model.visible = state == State.DEAD or state == State.DODGE or _invincible <= 0.0 or fmod(_invincible, 0.16) < 0.1

	var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var wish := Vector3(stick.x, 0, stick.y)
	var move := Vector3.ZERO
	match state:
		State.MOVE:
			move = wish * top_speed() * (1.0 + Game.bonus("speed_bonus"))
			if wish.length() > 0.1:
				_facing = wish.normalized()
				_play("Running_B" if is_running() else "Running_A", clampf(wish.length(), 0.5, 1.0) * (1.4 if is_running() else 1.15))
			else:
				_play("Idle")
			if can_fight:
				_try_dodge(wish) or _try_attack() or _try_whirl() or _try_cast() or _try_block()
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
			if Game.skill("roll") >= 3:
				_bowl_over()
			move = _facing * dodge_speed * _roll("speed", 1.0) * clampf(_timer / dodge_time + 0.35, 0.0, 1.0)
			if _timer <= 0.0:
				state = State.MOVE
				collision_mask |= 4
				collision_layer = 2
				_dodge_wait = _roll("wait", dodge_cooldown)
				_out_of_roll = COMBO_WINDOW
		State.BLOCK:
			_blocked_for += delta
			_guard_rest = GUARD_REST
			move = wish * speed * BLOCK_SPEED
			if wish.length() > 0.1:
				_facing = wish.normalized()
			_aim()
			if not Input.is_action_pressed("block"):
				state = State.MOVE
			_try_dodge(wish) or _try_attack() or _try_whirl() or _try_cast()
		State.WHIRL:
			move = wish * speed * 0.6
			if not _hit_done and _timer <= WHIRL_TIME * 0.6:
				_hit_done = true
				_whirl_connects()
			if _timer <= 0.0:
				state = State.MOVE
		State.CAST:
			if not _hit_done and _timer <= CAST_TIME * (1.0 - CAST_POINT):
				_hit_done = true
				_release_spell()
			if _timer <= 0.0:
				state = State.MOVE
		State.HURT:
			if _timer <= 0.0:
				state = State.MOVE

	if _held > 0.0:
		move = Vector3.ZERO
		_push = Vector3.ZERO
	velocity = move + _push
	velocity.y = 0.0 if is_on_floor() else -12.0
	slide(self)
	if state == State.MOVE:
		_walked += _flat(get_real_velocity()).length() * delta
		if _walked > (RUN_STRIDE if is_running() else STRIDE):
			_walked = 0.0
			Sfx.play("step_grass" if on_grass else "step")
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(_facing.x, _facing.z), 1.0 - exp(-22.0 * delta))


func is_running() -> bool:
	return state == State.MOVE and Input.is_action_pressed("run")


## How fast his own legs take him just now. Enemies that aim ahead of him expect no more than this.
func top_speed() -> float:
	return run_speed if is_running() else speed


func take_hit(from: Vector3, damage := 1) -> void:
	if state in [State.DEAD, State.LOCKED, State.DODGE] or _invincible > 0.0:
		return
	var away := _flat(global_position - from).normalized()
	if state == State.BLOCK and _facing.angle_to(-away) <= deg_to_rad(BLOCK_ANGLE):
		_take_on_guard(from, away, damage)
		return
	_push = away * 9.0
	if guard_left() > 0:
		guard_used += 1
		guard_changed.emit()
		_invincible = invincible_after_hit
		Sfx.play("block")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Blocked", Color("9fd0ff"))
		return
	if _lose_hitpoints(damage):
		return
	state = State.HURT
	_timer = hurt_time
	_invincible = invincible_after_hit
	_play("Hit_A", 2.0, true)


## A trap goes off under him. No shield helps against it, but a roll does. A first blow may stagger and hold him; what goes
## on burning after it does neither, and hurts him however soon it comes. Returns whether he was hurt.
func fall_for_trap(from: Vector3, damage: int, first: bool, holds := 0.0) -> bool:
	if state in [State.DEAD, State.LOCKED, State.DODGE] or first and _invincible > 0.0:
		return false
	if _lose_hitpoints(damage) or not first:
		return true
	_held = holds
	if holds <= 0.0:
		_push = _flat(global_position - from).normalized() * 4.0
	state = State.HURT
	_timer = hurt_time
	_invincible = invincible_after_hit
	_play("Hit_A", 2.0, true)
	return true


## Returns whether that killed him.
func _lose_hitpoints(damage: int) -> bool:
	damage = maxi(roundi(damage * (1.0 - Game.protection())), 1)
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
		return true
	return false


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
	mana_changed.emit()


func mana() -> int:
	return maxi(Game.max_mana() - mana_used, 0)


## How long until the whirling cut is ready, from 1 (just used) to 0.
func whirl_wait() -> float:
	return clampf(_whirl_wait / Skills.number("whirl", "wait", Game.skill("whirl")), 0.0, 1.0)


func face(point: Vector3) -> void:
	var d := _flat(point - global_position)
	if d.length() > 0.05:
		_facing = d.normalized()


func _try_dodge(wish: Vector3) -> bool:
	if _dodge_buffer <= 0.0 or _dodge_wait > 0.0 or _held > 0.0:
		return false
	_dodge_buffer = 0.0
	if wish.length() > 0.1:
		_facing = wish.normalized()
	state = State.DODGE
	_timer = dodge_time
	_combo_left = 0.0
	_rolled_into.clear()
	if Game.skill("roll") >= 3:
		collision_mask &= ~4 # Neither side stops the other.
		collision_layer = 0
	Sfx.play("dodge")
	_play(HeroRoll.NAME, HeroRoll.SECONDS / dodge_time, true)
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
	return step.time * Game.item("weapon").time / (1.0 + Game.bonus("swing_bonus"))


func _drink(id: String) -> void:
	if id == "" or not can_fight or not state in [State.MOVE, State.HURT, State.BLOCK] or not Game.take_potion(id):
		return
	if Potions.is_healing(id):
		heal(Potions.strength(id))
	else:
		mana_used = maxi(mana_used - Potions.strength(id), 0)
		mana_changed.emit()
	Sfx.play("potion")
	Fx.burst(get_parent(), global_position + Vector3.UP, Potions.ALL[id].color, 18)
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
	var strength: float = step.damage * (_roll("blow", 1.0) if _out_of_roll > 0.0 else 1.0)
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var d := _flat(e.global_position - global_position)
		if d.length() <= Game.item("weapon").reach and (d.length() < 0.6 or _facing.angle_to(d) <= deg_to_rad(attack_half_angle)) and _clear_line(e):
			e.take_hit(global_position, _damage(strength), step.push)
			landed = true
	if landed:
		mana_used = maxi(mana_used - Skills.MANA_PER_BLOW, 0)
		mana_changed.emit()
		Fx.hit_stop(self, 0.03 + 0.05 * step.damage)
		get_tree().call_group("camera", "shake", 0.12 * step.damage)


func _damage(times: float) -> int:
	return maxi(roundi(Game.weapon_damage() * times * randf_range(1.0 - DAMAGE_SPREAD, 1.0 + DAMAGE_SPREAD)), 1)


# --- Learned skills ----------------------------------------------------------

## One of the roll's numbers, or how an untrained roll does it.
func _roll(what: String, plain: float) -> float:
	return Skills.number("roll", what, Game.skill("roll")) if Game.skill("roll") > 0 else plain


func _bowl_over() -> void:
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if not m in _rolled_into and _flat(m.global_position - global_position).length() < 1.3:
			_rolled_into.append(m)
			m.stun(ROLL_STUN)


func _try_block() -> bool:
	if Game.skill("block") == 0 or not Input.is_action_pressed("block"):
		return false
	state = State.BLOCK
	_blocked_for = 0.0 if _guard_rest <= 0.0 else LAST_MOMENT + 1.0
	_aim()
	_play("Blocking")
	return true


## A blow lands on his raised guard. It costs none of the shield's own blocks.
func _take_on_guard(from: Vector3, away: Vector3, damage: int) -> void:
	var rank := Game.skill("block")
	_invincible = 0.25
	if rank >= 2 and _blocked_for <= LAST_MOMENT:
		Sfx.play("parry")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Perfect!", Color("fff3b0"), 1.2)
		Fx.burst(get_parent(), global_position + _facing * 0.7 + Vector3.UP * 1.2, Color("fff3b0"), 20, 7.0)
		Fx.hit_stop(self, 0.08)
		if rank >= 3:
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				if m.global_position.distance_to(from) < 0.3 and m.global_position.distance_to(global_position) < ATTACKER_REACH:
					m.stun(BLOCK_STUN)
		return
	_push = away * 4.0
	var stops := Skills.number("block", "stops", rank) + (SHIELD_HELPS if Game.guard() > 0 else 0.0)
	Sfx.play("block")
	if not _lose_hitpoints(roundi(damage * (1.0 - stops))):
		_play("Block_Hit", 1.5, true)
		_anim.queue("Blocking")


func _try_whirl() -> bool:
	if _whirl_buffer <= 0.0 or _whirl_wait > 0.0 or Game.skill("whirl") == 0:
		return false
	_whirl_buffer = 0.0
	state = State.WHIRL
	_timer = WHIRL_TIME
	_whirl_wait = Skills.number("whirl", "wait", Game.skill("whirl"))
	_hit_done = false
	Sfx.play("whirl")
	_play("2H_Melee_Attack_Spin", _anim.get_animation("2H_Melee_Attack_Spin").length / WHIRL_TIME, true)
	return true


func _whirl_connects() -> void:
	var reach: float = Game.item("weapon").reach + WHIRL_REACH
	Fx.ring(get_parent(), global_position + Vector3.UP * 0.7, SkillIcon.COLORS.whirl, reach, 0.3)
	var landed := false
	for m in _enemies_within(reach):
		m.take_hit(global_position, _damage(Skills.number("whirl", "damage", Game.skill("whirl"))), 9.0)
		landed = true
	if landed:
		Fx.hit_stop(self, 0.09)
		get_tree().call_group("camera", "shake", 0.3)


func _enemies_within(reach: float) -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D): return _flat(e.global_position - global_position).length() <= reach and _clear_line(e))


# --- Spells ------------------------------------------------------------------

func _want_spell(id: String) -> void:
	if not can_fight or Game.skill(id) == 0:
		return
	chosen_spell = id
	mana_changed.emit()
	_spell = id if state != State.CAST else _spell
	_spell_buffer = INPUT_BUFFER


func _choose_next_spell() -> void:
	var known := Skills.ALL.keys().filter(func(id: String): return Skills.is_spell(id) and Game.skill(id) > 0)
	if not known.is_empty():
		chosen_spell = known[(known.find(chosen_spell) + 1) % known.size()]
		mana_changed.emit()


func _try_cast() -> bool:
	if _spell_buffer <= 0.0:
		return false
	_spell_buffer = 0.0
	var no := ""
	if mana() < Skills.ALL[_spell].mana:
		no = "Not enough mana"
	elif _spell == "mend" and hitpoints >= max_hitpoints:
		no = "Not hurt"
	elif _spell in ["bolt", "star"] and _closest_enemy(SPELL_RANGE) == null:
		no = "Nothing in sight"
	if no != "":
		Sfx.play("deny")
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, no, Color("b9b4e0"), 0.8)
		return false
	if _spell in ["bolt", "star"]:
		face(_closest_enemy(SPELL_RANGE).global_position)
	state = State.CAST
	_timer = CAST_TIME
	_hit_done = false
	var anim := "Spellcast_Shoot" if _spell == "bolt" else "Spellcast_Raise"
	_play(anim, _anim.get_animation(anim).length / CAST_TIME, true)
	return true


## The mana goes only when the spell comes, so being hit first costs nothing.
func _release_spell() -> void:
	var rank := Game.skill(_spell)
	var target := _closest_enemy(SPELL_RANGE + 2.0)
	if _spell in ["bolt", "star"] and target == null:
		return
	mana_used += Skills.ALL[_spell].mana
	mana_changed.emit()
	Sfx.play("spell_" + _spell, 0.0, 0.0 if _spell == "star" else 0.05) # The star's sound is timed to its landing.
	match _spell:
		"bolt":
			face(target.global_position)
			var bolt := DreamBolt.new()
			bolt.target = target
			bolt.velocity = _facing * 15.0
			bolt.damage = int(Skills.number("bolt", "damage", rank))
			bolt.pierces = rank >= 3
			get_parent().add_child(bolt)
			bolt.global_position = global_position + _facing * 0.6 + Vector3.UP * 1.1
		"frost":
			var reach := Skills.number("frost", "reach", rank)
			Fx.ring(get_parent(), global_position, SkillIcon.COLORS.frost, reach)
			Fx.burst(get_parent(), global_position + Vector3.UP * 0.5, SkillIcon.COLORS.frost, 40, 9.0)
			for m: Monster in _enemies_within(reach):
				m.take_hit(global_position, int(Skills.number("frost", "damage", rank)), 6.0)
				if m.state != Monster.State.DEAD:
					m.chill(Skills.number("frost", "seconds", rank))
		"mend":
			var before := hitpoints
			heal(int(Skills.number("mend", "heals", rank)))
			Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "+%d" % (hitpoints - before), SkillIcon.COLORS.mend)
			Fx.burst(get_parent(), global_position + Vector3.UP, SkillIcon.COLORS.mend, 26, 6.0)
		"star":
			var star := FallingStar.new()
			star.target = target
			star.damage = int(Skills.number("star", "damage", rank))
			star.reach = Skills.number("star", "reach", rank)
			star.position = _flat(target.global_position)
			get_parent().add_child(star)


## The closest woken enemy he can see, or else the closest sleeping one.
func _closest_enemy(reach: float) -> Monster:
	var best: Monster = null
	var best_away := INF
	for m: Monster in _enemies_within(reach):
		var away := _flat(m.global_position - global_position).length() + (100.0 if m.state == Monster.State.DORMANT else 0.0)
		if away < best_away:
			best = m
			best_away = away
	return best


## No hitting things through walls.
func _clear_line(e: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, e.global_position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _play(anim: String, anim_speed := 1.0, restart := false) -> void:
	if restart:
		_anim.stop(true)
	_anim.play(anim, 0.1, anim_speed)


## Moves someone, as move_and_slide does, but keeps him from sticking to the corner of a wall. There the engine now and then
## takes the corner for the floor, and stops him for good. A little higher up it knows them apart. He sinks back at once.
static func slide(body: CharacterBody3D) -> void:
	var from := body.global_position
	var wanted := _flat(body.velocity).length() * body.get_physics_process_delta_time()
	body.move_and_slide()
	if wanted < 0.001 or _flat(body.global_position - from).length() > wanted * 0.1:
		return
	for i in body.get_slide_collision_count():
		if body.get_slide_collision(i).get_normal().y < 0.5:
			return # Something is really in his way.
	body.position.y += 0.02


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
