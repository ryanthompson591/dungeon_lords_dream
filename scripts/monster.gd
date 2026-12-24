class_name Monster
extends CharacterBody3D
## A monster that lies dormant until the hero enters its room, then hunts him. Skeletons, warriors
## and mages are this script with different numbers: see the scenes in scenes/monsters.
## Every attack is telegraphed by a red patch on the floor, so it can always be dodged.

signal died(monster: Monster)

enum State { DORMANT, RISING, CHASE, WINDUP, RECOVER, STAGGER, DEAD }

@export var kind := "skeleton" # A key of DungeonLayout.MONSTERS.
@export var weapon := "Skeleton_Blade"
@export var health := 5
@export var damage := 1
@export var speed := 3.6
@export var attack_range := 2.1
@export var attack_half_angle := 65.0
@export var windup_time := 0.62
@export var recover_time := 0.75
@export var stagger_time := 0.32
## After this many hits in a row it stops flinching and swings back.
@export var hits_before_retaliating := 2
@export_group("Ranged")
## Above zero, it throws bolts from this far away instead of swinging.
@export var bolt_range := 0.0
@export var bolt_speed := 8.5
@export var keep_away := 4.0

const MOST_ATTACKING := 2 # Others hold back while this many are mid-swing.

var layout: DungeonLayout
var paths := {} # Tile -> next tile toward the hero, shared by the whole crawl.
var room := 0
var state := State.DORMANT

var _timer := 0.0
var _hits_taken := 0
var _stuck := 0.0
var _sidestep := 0.0
var _sidestep_turn := 1.0
var _push := Vector3.ZERO
var _facing := Vector3.BACK
var _warning: MeshInstance3D
var _warning_paint: StandardMaterial3D

@onready var _model: Node3D = $Model
@onready var _anim: AnimationPlayer = $Model.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	add_to_group("enemies")
	var blade: Node3D = load("res://assets/weapons/%s.gltf" % weapon).instantiate()
	var hand := BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	_model.find_child("Skeleton3D", true, false).add_child(hand)
	hand.add_child(blade)
	Fx.loop(_anim, ["Running_C", "Idle_Combat", "Walking_Backwards"])
	_anim.play("Skeletons_Inactive_Floor_Pose")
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
	_timer -= delta
	_push = _push.move_toward(Vector3.ZERO, 40.0 * delta)
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	var move := Vector3.ZERO
	match state:
		State.DORMANT:
			if hero.state != Hero.State.DEAD and _hero_in_room(hero):
				state = State.RISING
				_timer = 1.25
				_anim.play("Skeletons_Awaken_Floor", 0.1, 2.3 / 1.25)
				Sfx.play("bones", -3)
		State.RISING:
			if _timer <= 0.0:
				state = State.CHASE
		State.CHASE:
			if hero.state == Hero.State.DEAD:
				_anim.play("Idle_Combat", 0.2)
			else:
				move = _hunt(hero)
		State.WINDUP:
			_warning_paint.albedo_color.a = lerpf(0.65, 0.2, clampf(_timer / windup_time, 0.0, 1.0)) # Reddens as the blow nears.
			if _timer <= 0.0:
				_strike(hero)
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
	velocity = move + _push
	velocity.y = 0.0 if is_on_floor() else -12.0
	if state != State.DORMANT:
		var before := global_position
		move_and_slide()
		_notice_stuck(move, before, delta)
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(_facing.x, _facing.z), 1.0 - exp(-14.0 * delta))


func take_hit(from: Vector3, amount: int, push: float) -> void:
	if state == State.DEAD:
		return
	health -= amount
	_push = Hero._flat(global_position - from).normalized() * push
	Sfx.play("hit")
	# Damage number: bigger and warmer for the finishing blow of a combo.
	var big := push > 7.0
	Fx.float_text(get_parent(), global_position + Vector3(randf_range(-0.5, 0.5), 2.2, 0), str(amount), Color("ff9a3c") if big else Color.WHITE, 1.35 if big else 1.0)
	Fx.flash(_model)
	Fx.burst(get_parent(), global_position + Vector3.UP * 1.2, Color("efe6cf"), mini(6 + 4 * amount, 26))
	if health <= 0:
		_die()
		return
	# Once it has started swinging, a hit won't stop it: dodge!
	if state in [State.WINDUP, State.RISING]:
		return
	_hits_taken += 1
	state = State.STAGGER
	_timer = stagger_time
	_anim.stop(true)
	_anim.play("Hit_A", 0.05, 2.0)


## Chooses to attack, close in or back off. Returns how to move.
func _hunt(hero: Hero) -> Vector3:
	var gap := Hero._flat(hero.global_position - global_position)
	var same_room := _hero_in_room(hero) or gap.length() < attack_range
	if bolt_range > 0:
		if gap.length() < bolt_range and _can_see(hero):
			_facing = gap.normalized()
			if gap.length() < keep_away and _timer > -1.2: # Backs off, but not for ever.
				_anim.play("Walking_Backwards", 0.15)
				return -_facing * speed * 0.8
			if _may_attack():
				_wind_up(windup_time)
			return Vector3.ZERO
	elif gap.length() < attack_range * 0.85 and same_room and _can_see(hero):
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


func _hero_in_room(hero: Hero) -> bool:
	return layout.region_at(DungeonView.tile_at(hero.global_position)) == room


func _can_see(hero: Hero) -> bool:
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


func _wind_up(time: float) -> void:
	state = State.WINDUP
	_timer = time
	_warning.visible = true
	Sfx.play("alert", -6)
	# The blade falls about 45% of the way through this animation.
	var anim := "Spellcast_Shoot" if bolt_range > 0 else "1H_Melee_Attack_Chop"
	_anim.stop(true)
	_anim.play(anim, 0.1, _anim.get_animation(anim).length * 0.45 / time)


func _strike(hero: Hero) -> void:
	state = State.RECOVER
	_timer = recover_time
	_hits_taken = 0
	_warning.visible = false
	_anim.speed_scale = 1.0
	if bolt_range > 0:
		var bolt := Bolt.new()
		bolt.velocity = _facing * bolt_speed
		bolt.damage = damage
		bolt.distance = bolt_range * 1.6
		get_parent().add_child(bolt)
		bolt.global_position = global_position + _facing * 0.8 + Vector3.UP * 1.1
		Sfx.play("dodge", 0.0, 0.2)
		return
	Sfx.play("swing", -4)
	var gap := Hero._flat(hero.global_position - global_position)
	if gap.length() <= attack_range + 0.2 and _facing.angle_to(gap) <= deg_to_rad(attack_half_angle):
		hero.take_hit(global_position, damage)


func _die() -> void:
	state = State.DEAD
	_warning.visible = false
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	_anim.stop(true)
	_anim.play("Death_C_Skeletons", 0.05, 1.6)
	Sfx.play("bones")
	died.emit(self)


## Walks straight at the hero in the same room or tunnel stretch, otherwise follows the paths.
func _next_point(goal: Vector3) -> Vector3:
	var here := DungeonView.tile_at(global_position)
	var region := layout.region_at(here)
	if here == DungeonView.tile_at(goal) or (region >= 0 and region == layout.region_at(DungeonView.tile_at(goal))):
		return goal
	# Look ahead along the path to the first doorway, or the next tile of a tunnel.
	var from := here
	var to: Vector2i = paths.get(from, from)
	while region >= 0 and to != from and layout.region_at(to) == region:
		from = to
		to = paths.get(from, from)
	var a := DungeonView.tile_center(from)
	var b := DungeonView.tile_center(to)
	if layout.region_at(from) == layout.region_at(to):
		return b
	var dir := (b - a).normalized()
	var door := (a + b) / 2.0
	var from_door := global_position - door
	var sideways := Hero._flat(from_door - dir * from_door.dot(dir))
	if sideways.length() > 0.4 and from_door.dot(dir) < -0.9:
		return door - dir * 1.4
	return door + dir * 1.6


static func _lane(length: float) -> ArrayMesh:
	return _shape([Vector3(-0.45, 0, 0.6), Vector3(0.45, 0, length), Vector3(0.45, 0, 0.6), Vector3(-0.45, 0, 0.6), Vector3(-0.45, 0, length), Vector3(0.45, 0, length)])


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
