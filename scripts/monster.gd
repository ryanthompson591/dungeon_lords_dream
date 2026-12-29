class_name Monster
extends CharacterBody3D
## A monster that lies dormant until the hero comes near, then hunts him. Skeletons, warriors, mages, goblins
## and orcs are this script with different numbers: see the scenes in scenes/monsters.
## Every attack is telegraphed by a red patch on the floor, so it can always be dodged.

signal died(monster: Monster)

enum State { DORMANT, RISING, CHASE, WINDUP, SPECIAL, RECOVER, STAGGER, DEAD }

@export var kind := "skeleton" # A key of DungeonLayout.MONSTERS.
@export var weapon := "sword_old" # A model in assets/weapons, or nothing.
@export var tint := Color.WHITE
@export var health := 55
@export var damage := 20
## How many tiles away it notices the hero, if it can see him.
@export var notice_tiles := 3
@export var speed := 4.3
@export var attack_range := 2.1
@export var attack_half_angle := 65.0
@export var windup_time := 0.5
@export var recover_time := 0.6
@export var stagger_time := 0.32
## After this many hits in a row it stops flinching and swings back.
@export var hits_before_retaliating := 1
@export_group("Moves")
## Whether it lives and breathes. Then it sits until it notices the hero, and doesn't fall to bones when it dies.
@export var alive := false
## Whether it stands on watch instead of sitting.
@export var on_watch := false
@export var attack_anim := "1H_Melee_Attack_Chop"
@export var shoot_anim := "Spellcast_Shoot"
@export_group("Ranged")
## Above zero, it throws bolts from this far away instead of swinging.
@export var bolt_range := 0.0
@export var bolt_speed := 11.0
@export var keep_away := 4.0
@export var bolt_color := Color("b98cff")
## Whether they are arrows, and whether those burn.
@export var arrows := false
@export var burning := false

const MOST_ATTACKING := 2 # Others hold back while this many are mid-swing.

const TRACKS_FOR := 0.5 # How much of a wind-up it keeps turning to follow the hero.
const TRACKING := 4.0 # Radians a second.
const ALERT_RANGE := 7.0 # Waking up wakes others this close, if they can see it.
const LEADS_BY := 0.6 # How well bolts are aimed ahead of a running hero, from 0 to 1.
const CHILLED_PACE := 0.35 # How fast everything is for a monster slowed by frost.
const HEALTH_PER_DEPTH := 0.25
const ON_WATCH_WAKES := 0.5 # Seconds until one that was standing comes for him.
const DAMAGE_PER_DEPTH := 0.12

var key := "" # The dungeon tile it was placed on, for remembering that it is dead.
var risen := false # Called up during a fight: worth nothing, and can't be raised again.
## What killing it is worth, set by the crawl. Summoned monsters are worth nothing.
var worth := {"coins": 0, "xp": 0, "danger": 0, "reverie": 0}
var paths := {} # Tile -> next tile toward the hero, shared by the whole crawl.
var steps := {} # Tile -> how many tiles from the hero.
var state := State.DORMANT

var _timer := 0.0
var _windup := 1.0 # Length of the current wind-up.
var _hits_taken := 0
var _stuck := 0.0
var _sidestep := 0.0
var _sidestep_turn := 1.0
var _push := Vector3.ZERO
var _facing := Vector3.BACK
var _chill := 0.0 # Seconds left of being slowed by frost.
var _warning: MeshInstance3D
var _warning_paint: StandardMaterial3D

@onready var _model: Node3D = $Model
@onready var _anim: AnimationPlayer = $Model.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	add_to_group("enemies")
	if weapon != "":
		var hand := BoneAttachment3D.new()
		hand.bone_name = "handslot.l" if weapon == "bow" else "handslot.r"
		_model.find_child("Skeleton3D", true, false).add_child(hand)
		HeroGear.hold(hand, weapon)
	if tint != Color.WHITE:
		Fx.tint(_model, tint)
	Fx.loop(_anim, ["Running_C", "Idle_Combat", "Walking_Backwards"])
	var rest := "Idle" if on_watch else ("Sit_Floor_Idle" if alive else "Skeletons_Inactive_Floor_Pose")
	if alive:
		Fx.loop(_anim, [rest])
	_anim.play(rest)
	if alive: # So that a group doesn't breathe as one.
		_anim.seek(randf() * _anim.current_animation_length)
	_warning = MeshInstance3D.new()
	_warning.mesh = _lane(bolt_range) if bolt_range > 0 else _wedge(attack_range + 0.2, attack_half_angle)
	_warning_paint = Fx.flat(Color(1, 0.12, 0.08, 0.3))
	_warning_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_warning.material_override = _warning_paint
	_warning.position.y = 0.12
	_warning.visible = false
	_warning.scale = Vector3.ONE / _model.scale.x # Bigger models still warn in true metres.
	_model.add_child(_warning)


func _physics_process(delta: float) -> void:
	var pace := _pace()
	_chill -= delta
	_timer -= delta * pace
	_anim.speed_scale = pace
	_push = _push.move_toward(Vector3.ZERO, 40.0 * delta)
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	var move := Vector3.ZERO
	match state:
		State.DORMANT:
			if hero.state != Hero.State.DEAD and _notices(hero):
				wake()
				_wake_others()
		State.RISING:
			if _timer <= 0.0:
				state = State.CHASE
		State.CHASE:
			if hero.state == Hero.State.DEAD:
				_anim.play("Idle_Combat", 0.2)
			else:
				move = _hunt(hero)
		State.WINDUP:
			_warning_paint.albedo_color.a = lerpf(0.65, 0.2, clampf(_timer / _windup, 0.0, 1.0)) # Reddens as the blow nears.
			if _timer > _windup * (1.0 - TRACKS_FOR):
				_turn_toward(_aim_point(hero), TRACKING * delta)
			if _timer <= 0.0:
				_strike(hero)
		State.SPECIAL:
			move = _special(hero, delta)
		State.RECOVER:
			if _timer <= 0.0:
				state = State.CHASE
		State.STAGGER:
			if _timer <= 0.0:
				if _hits_taken >= hits_before_retaliating:
					_facing = Hero._flat(hero.global_position - global_position).normalized()
					_wind_up(windup_time * 0.75)
				else:
					state = State.CHASE
	velocity = move * pace + _push
	velocity.y = 0.0 if is_on_floor() else -12.0
	if state != State.DORMANT:
		var before := global_position
		Hero.slide(self)
		_notice_stuck(move, before, delta)
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(_facing.x, _facing.z), 1.0 - exp(-14.0 * delta))


## Makes it stronger for how deep in the dungeon it lies. Call before adding it to the scene.
func deepen(depth: int) -> void:
	health = roundi(health * (1.0 + HEALTH_PER_DEPTH * (depth - 1)))
	damage = roundi(damage * (1.0 + DAMAGE_PER_DEPTH * (depth - 1)))


func wake() -> void:
	state = State.RISING
	_timer = 1.25
	if on_watch:
		_timer = ON_WATCH_WAKES
		_anim.play("Idle_Combat", 0.2)
		Sfx.play_at("alert", global_position)
		return
	if alive:
		_anim.play("Sit_Floor_StandUp", 0.1, _anim.get_animation("Sit_Floor_StandUp").length / 1.25)
		Sfx.play_at("alert", global_position)
		return
	_anim.play("Skeletons_Awaken_Floor", 0.1, 2.3 / 1.25)
	Sfx.play_at("bones", global_position)


func _wake_others() -> void:
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m.state == State.DORMANT and m.global_position.distance_to(global_position) < ALERT_RANGE and _can_see(m):
			m.wake()


## A hit with no push behind it, like an ally's, hurts without making it flinch.
func take_hit(from: Vector3, amount: int, push: float) -> void:
	if state == State.DEAD:
		return
	if state == State.DORMANT:
		state = State.STAGGER
		_timer = stagger_time
		_wake_others()
	health -= amount
	_push = Hero._flat(global_position - from).normalized() * push
	Sfx.play_at("hit", global_position)
	# Damage number: bigger and warmer for the finishing blow of a combo.
	var big := push > 7.0
	Fx.float_text(get_parent(), global_position + Vector3(randf_range(-0.5, 0.5), 2.2, 0), str(amount), Color("ff9a3c") if big else Color.WHITE, 1.35 if big else 1.0)
	Fx.flash(_model)
	Fx.burst(get_parent(), global_position + Vector3.UP * 1.2, Color("efe6cf"), mini(6 + amount / 3, 26))
	if health <= 0:
		_die()
		return
	# Once it has started swinging, a hit won't stop it: dodge!
	if push <= 0.0 or state in [State.WINDUP, State.RISING]:
		return
	_hits_taken += 1
	state = State.STAGGER
	_timer = stagger_time
	_anim.stop(true)
	_anim.play("Hit_A", 0.05, 2.0)


## Slows it down for a while: walking, winding up and recovering.
func chill(seconds: float) -> void:
	_chill = maxf(_chill, seconds)
	Fx.frost(_model, seconds)


## Knocks it out of whatever it is doing.
func stun(seconds: float) -> void:
	if state in [State.DORMANT, State.DEAD, State.SPECIAL]:
		return
	_warning.visible = false
	_hits_taken = 0
	state = State.STAGGER
	_timer = seconds
	_anim.stop(true)
	_anim.play("Hit_A", 0.05, 1.0)


## How fast time passes for it. A leap or a charge can't be slowed halfway.
func _pace() -> float:
	return CHILLED_PACE if _chill > 0.0 and state != State.SPECIAL else 1.0


## Chooses to attack, close in or back off. Returns how to move.
func _hunt(hero: Hero) -> Vector3:
	var gap := Hero._flat(hero.global_position - global_position)
	if bolt_range > 0:
		if gap.length() < bolt_range and _can_see(hero):
			_facing = gap.normalized()
			if gap.length() < keep_away and _timer > -1.2: # Backs off, but not for ever.
				_anim.play("Walking_Backwards", 0.15)
				return -_facing * speed * 0.8
			if _may_attack():
				_wind_up(windup_time)
			return Vector3.ZERO
	elif gap.length() < attack_range * 0.85 and _can_see(hero):
		_facing = gap.normalized()
		if _may_attack():
			_wind_up(windup_time)
		else:
			_anim.play("Idle_Combat", 0.2)
		return Vector3.ZERO
	var way := Hero._flat(_next_point(hero.global_position) - global_position)
	if way.length() < 0.05:
		return Vector3.ZERO
	_facing = way.normalized()
	if _sidestep > 0.0:
		_facing = _facing.rotated(Vector3.UP, _sidestep_turn * 1.3)
	_anim.play("Running_C", 0.15, speed / 3.6)
	return _facing * speed


func _may_attack() -> bool:
	var busy := 0
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		busy += int(m.state == State.WINDUP)
	return busy < MOST_ATTACKING


func _notices(hero: Hero) -> bool:
	var away: int = steps.get(DungeonView.tile_at(global_position), 1000)
	return away <= notice_tiles and _can_see(hero)


func _can_see(hero: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.3, hero.global_position + Vector3.UP * 1.3, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Slides around chests and clutter instead of running on the spot.
func _notice_stuck(move: Vector3, before: Vector3, delta: float) -> void:
	_sidestep -= delta
	if move.length() > 0.1 and Hero._flat(global_position - before).length() < speed * delta * 0.3:
		_stuck += delta
		if _stuck > 0.25:
			_stuck = 0.0
			_sidestep = 0.5
			_sidestep_turn = -_sidestep_turn
	else:
		_stuck = 0.0


## Where to aim: at the hero, or for bolts, some way ahead of him if he is moving.
func _aim_point(hero: Hero) -> Vector3:
	if bolt_range <= 0:
		return hero.global_position
	var flight := global_position.distance_to(hero.global_position) / bolt_speed
	return hero.global_position + Hero._flat(hero.velocity).limit_length(hero.top_speed()) * flight * LEADS_BY


func _turn_toward(point: Vector3, most: float) -> void:
	var turn := _facing.signed_angle_to(Hero._flat(point - global_position), Vector3.UP)
	_facing = _facing.rotated(Vector3.UP, clampf(turn, -most, most))


## What it does in the SPECIAL state. Returns how to move. Only bosses use this.
func _special(_hero: Hero, _delta: float) -> Vector3:
	return Vector3.ZERO


func _wind_up(time: float) -> void:
	state = State.WINDUP
	_timer = time
	_windup = time
	_warning.visible = true
	Sfx.play_at("charge" if bolt_range > 0 and not arrows else "alert", global_position)
	# The blade falls about 45% of the way through this animation.
	var anim := shoot_anim if bolt_range > 0 else attack_anim
	_anim.stop(true)
	_anim.play(anim, 0.1, _anim.get_animation(anim).length * 0.45 / time)


func _strike(hero: Hero) -> void:
	state = State.RECOVER
	_timer = recover_time
	_hits_taken = 0
	_warning.visible = false
	if bolt_range > 0:
		_throw(_facing)
		Sfx.play_at("swing" if arrows else "bolt", global_position)
		return
	Sfx.play_at("swing", global_position, -2)
	_hit_around(hero, attack_range + 0.2, attack_half_angle, damage)


func _hit_around(hero: Hero, reach: float, half_angle: float, amount: int) -> void:
	for target: Node3D in [hero] + get_tree().get_nodes_in_group("allies"):
		var gap := Hero._flat(target.global_position - global_position)
		if gap.length() <= reach and _facing.angle_to(gap) <= deg_to_rad(half_angle):
			target.take_hit(global_position, amount)


func _throw(way: Vector3) -> void:
	var bolt := Bolt.new()
	bolt.velocity = way * bolt_speed
	bolt.damage = damage
	bolt.color = bolt_color
	bolt.is_arrow = arrows
	bolt.burns = burning
	bolt.distance = bolt_range * 1.6
	get_parent().add_child(bolt)
	bolt.global_position = global_position + way * 0.8 + Vector3.UP * 1.1


func _die() -> void:
	state = State.DEAD
	_warning.visible = false
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	_anim.stop(true)
	_anim.play("Death_A" if alive else "Death_C_Skeletons", 0.05, 1.6)
	Sfx.play_at("slam" if alive else "shatter", global_position)
	died.emit(self)


## Walks straight at the hero when nothing is in the way, otherwise tile by tile along the path.
func _next_point(goal: Vector3) -> Vector3:
	return DungeonView.way_to(self, goal, paths)


static func _lane(length: float, half_width := 0.45) -> ArrayMesh:
	var w := half_width
	return _shape([Vector3(-w, 0, 0.6), Vector3(w, 0, length), Vector3(w, 0, 0.6), Vector3(-w, 0, 0.6), Vector3(-w, 0, length), Vector3(w, 0, length)])


static func _wedge(radius: float, half_angle: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var steps := 16
	for i in steps:
		var a := deg_to_rad(lerpf(-half_angle, half_angle, float(i) / steps))
		var b := deg_to_rad(lerpf(-half_angle, half_angle, float(i + 1) / steps))
		points.append_array([Vector3.ZERO, Vector3(sin(b), 0, cos(b)) * radius, Vector3(sin(a), 0, cos(a)) * radius])
	return _shape(points)


static func _shape(points: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
