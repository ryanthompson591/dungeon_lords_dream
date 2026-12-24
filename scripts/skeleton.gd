class_name Skeleton
extends CharacterBody3D
## A skeleton that lies dormant until the hero enters its room, then chases him.
## Every attack is telegraphed by a red patch on the floor, so it can always be dodged.

signal died(at: Vector3)

enum State { DORMANT, RISING, CHASE, WINDUP, RECOVER, STAGGER, DEAD }

@export var health := 5
@export var speed := 3.6
@export var attack_range := 2.1
@export var attack_half_angle := 65.0
@export var windup_time := 0.62
@export var recover_time := 0.75
@export var stagger_time := 0.32
## After this many hits in a row it stops flinching and swings back.
@export var hits_before_retaliating := 2

var layout: DungeonLayout
var state := State.DORMANT

var _timer := 0.0
var _hits_taken := 0
var _push := Vector3.ZERO
var _facing := Vector3.BACK
var _warning: MeshInstance3D
var _warning_paint: StandardMaterial3D

@onready var _model: Node3D = $Model
@onready var _anim: AnimationPlayer = $Model.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	add_to_group("enemies")
	var blade: Node3D = load("res://assets/weapons/Skeleton_Blade.gltf").instantiate()
	var hand := BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	_model.find_child("Skeleton3D", true, false).add_child(hand)
	hand.add_child(blade)
	Fx.loop(_anim, ["Running_C", "Idle_Combat"])
	_anim.play("Skeletons_Inactive_Floor_Pose")
	_warning = MeshInstance3D.new()
	_warning.mesh = _wedge(attack_range + 0.2, attack_half_angle)
	_warning_paint = Fx.flat(Color(1, 0.12, 0.08, 0.3))
	_warning_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_warning.material_override = _warning_paint
	_warning.position.y = 0.12
	_warning.visible = false
	_model.add_child(_warning)


func _physics_process(delta: float) -> void:
	_timer -= delta
	_push = _push.move_toward(Vector3.ZERO, 40.0 * delta)
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	var move := Vector3.ZERO
	match state:
		State.DORMANT:
			if hero.state != Hero.State.DEAD and DungeonView.cell_at(hero.global_position) == DungeonView.cell_at(global_position):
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
				var gap := Hero._flat(hero.global_position - global_position)
				var same_room := DungeonView.cell_at(hero.global_position) == DungeonView.cell_at(global_position)
				if gap.length() < attack_range * 0.85 and same_room:
					_facing = gap.normalized()
					_wind_up(windup_time)
				else:
					var way := Hero._flat(_next_point(hero.global_position) - global_position)
					_facing = way.normalized()
					move = _facing * speed
					_anim.play("Running_C", 0.15)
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
		move_and_slide()
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(_facing.x, _facing.z), 1.0 - exp(-14.0 * delta))


func take_hit(from: Vector3, damage: int, push: float) -> void:
	if state == State.DEAD:
		return
	health -= damage
	_push = Hero._flat(global_position - from).normalized() * push
	Sfx.play("hit")
	Fx.flash(_model)
	Fx.burst(get_parent(), global_position + Vector3.UP * 1.2, Color("efe6cf"), 6 + 5 * damage)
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


func _wind_up(time: float) -> void:
	state = State.WINDUP
	_timer = time
	_warning.visible = true
	Sfx.play("alert", -6)
	# The blade falls about 45% of the way through this animation.
	var anim := "1H_Melee_Attack_Chop"
	_anim.stop(true)
	_anim.play(anim, 0.1, _anim.get_animation(anim).length * 0.45 / time)


func _strike(hero: Hero) -> void:
	state = State.RECOVER
	_timer = recover_time
	_hits_taken = 0
	_warning.visible = false
	_anim.speed_scale = 1.0
	Sfx.play("swing", -4)
	var gap := Hero._flat(hero.global_position - global_position)
	if gap.length() <= attack_range + 0.2 and _facing.angle_to(gap) <= deg_to_rad(attack_half_angle):
		hero.take_hit(global_position)


func _die() -> void:
	state = State.DEAD
	_warning.visible = false
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	_anim.stop(true)
	_anim.play("Death_C_Skeletons", 0.05, 1.6)
	Sfx.play("bones")
	died.emit(global_position)


## Walks straight at the hero in the same room, otherwise lines up with the next doorway.
func _next_point(goal: Vector3) -> Vector3:
	var here := DungeonView.cell_at(global_position)
	var there := DungeonView.cell_at(goal)
	if here == there:
		return goal
	var step := layout.next_step(here, there)
	var out := DungeonView.cell_center(step) - DungeonView.cell_center(here)
	var dir := out.normalized()
	var door := DungeonView.cell_center(here) + out / 2
	var from_door := global_position - door
	var sideways := Hero._flat(from_door - dir * from_door.dot(dir))
	if sideways.length() > 0.4 and from_door.dot(dir) < -0.9:
		return door - dir * 1.4
	return door + dir * 1.6


static func _wedge(radius: float, half_angle: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var steps := 16
	for i in steps:
		var a := deg_to_rad(lerpf(-half_angle, half_angle, float(i) / steps))
		var b := deg_to_rad(lerpf(-half_angle, half_angle, float(i + 1) / steps))
		points.append_array([Vector3.ZERO, Vector3(sin(b), 0, cos(b)) * radius, Vector3(sin(a), 0, cos(a)) * radius])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
