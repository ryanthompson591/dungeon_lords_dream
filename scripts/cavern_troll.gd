class_name CavernTroll
extends Brute
## Too big to run from. The floor bursts in rings around it, it throws rocks as big as the hero, and it swings its club so wide
## that only those right beside it are safe. Its wounds close when nobody hits it for a while.

const RINGS := 3
const RING_STEP := 2.7 # Metres from one ring to the next.
const SWEEP_FROM := 2.6 # Nearer than this the club goes overhead.
const SWEEP_TO := 7.2
const ROCKS := 3
const ROCKS_ANGRY := 5
const ROCK_EVERY := 0.55
const ROCK_FLIGHT := 0.95
const ROCK_REACH := 2.1
const REGROWS_AFTER := 4.0 # Seconds without a blow.

@export var regrows := 0.012 ## The share of its health that comes back each second while nobody hits it.

var _left := 0
var _next := 0.0
var _unhurt := 0.0 # Seconds since the last blow.
var _regrown := 0.0 # Parts of a hitpoint.


func _ready() -> void:
	super()
	# The dream-bloom, which grows nowhere else.
	for i in 6:
		var bloom := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = randf_range(0.05, 0.09)
		ball.height = ball.radius * 2.0
		bloom.mesh = ball
		bloom.material_override = Fx.flat(Color("6fe0ff"))
		bloom.position = Vector3(lerpf(-0.42, 0.42, i / 5.0), randf_range(1.25, 1.5), randf_range(-0.38, -0.2))
		_model.add_child(bloom)


func _physics_process(delta: float) -> void:
	if not state in [State.DORMANT, State.RISING, State.DEAD]:
		_regrow(delta)
	super(delta)


func _regrow(delta: float) -> void:
	_unhurt += delta
	if _unhurt < REGROWS_AFTER or health >= full_health:
		return
	_regrown += regrows * full_health * delta
	health = mini(health + int(_regrown), full_health)
	_regrown -= int(_regrown)


func take_hit(from: Vector3, amount: int, push_by: float) -> void:
	_unhurt = 0.0
	super(from, amount, push_by)


func _begin(special: String) -> void:
	super(special)
	match special:
		"sweep": _warning.mesh = _band(SWEEP_FROM, SWEEP_TO)
		"quake": _warning.mesh = _wedge(2.0, 180.0)


func _strike(hero: Hero) -> void:
	match _move:
		"quake": _quake()
		"sweep": _sweep()
		"boulders":
			state = State.SPECIAL
			_warning.visible = false
			_left = ROCKS_ANGRY if _enraged() else ROCKS
			_next = 0.0
		_: super(hero)


func _special(hero: Hero, delta: float) -> Vector3:
	if _move != "boulders":
		return super(hero, delta)
	_facing = _way_to_hero()
	_next -= delta
	if _next > 0.0:
		return Vector3.ZERO
	if _left <= 0:
		_rest(recover_time)
		return Vector3.ZERO
	_left -= 1
	_next = ROCK_EVERY
	_throw_rock(hero.global_position + Hero._flat(hero.velocity).limit_length(hero.top_speed()) * ROCK_FLIGHT * 0.4)
	return Vector3.ZERO


func _throw_rock(to: Vector3) -> void:
	_anim.stop(true)
	_anim.play("1H_Melee_Attack_Chop", 0.05, 2.0)
	Sfx.play_at("swing_heavy", global_position)
	_blast(to, ROCK_REACH, ROCK_FLIGHT).color = Color("9a9488")
	var rock := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.95
	ball.height = 1.7
	ball.radial_segments = 7
	ball.rings = 4
	rock.mesh = ball
	rock.material_override = StandardMaterial3D.new()
	rock.material_override.albedo_color = Color("7d776c")
	rock.material_override.roughness = 1.0
	get_parent().add_child(rock)
	var from := global_position + Vector3.UP * 3.0
	rock.global_position = from
	var flight := rock.create_tween()
	flight.tween_method(func(part: float) -> void:
		rock.global_position = from.lerp(Hero._flat(to), part) + Vector3.UP * sin(part * PI) * 4.0
		rock.rotation = Vector3(part * 7.0, part * 3.0, 0), 0.0, 1.0, ROCK_FLIGHT)
	flight.tween_callback(rock.queue_free)


## Rings of bursting floor, one after another. Between two of them there is time to roll inward.
func _quake() -> void:
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.5)
	for ring in range(1, RINGS + 1):
		var count := ring * 6
		for i in count:
			var at := Hero._flat(global_position) + Vector3(ring * RING_STEP, 0, 0).rotated(Vector3.UP, TAU * i / count)
			if get_parent().layout.is_floor(DungeonView.tile_at(at)):
				_blast(at, Eruption.RADIUS, 0.1 + ring * 0.42).quiet = i > 0
	_rest(recover_time + 0.8)


func _sweep() -> void:
	Sfx.play_at("whirl", global_position)
	Fx.ring(get_parent(), global_position + Vector3.UP * 0.9, Color("ffe0a0"), SWEEP_TO, 0.35)
	get_tree().call_group("camera", "shake", 0.4)
	for target: Node3D in _caught(global_position, SWEEP_TO):
		if Hero._flat(target.global_position - global_position).length() > SWEEP_FROM:
			target.take_hit(global_position, damage)
	_rest(recover_time * 1.6)


## A ring with a hole in it.
static func _band(inner: float, outer: float) -> ArrayMesh:
	var points := PackedVector3Array()
	const PARTS := 40
	for i in PARTS:
		var a := Vector3(sin(TAU * i / PARTS), 0, cos(TAU * i / PARTS))
		var b := Vector3(sin(TAU * (i + 1) / PARTS), 0, cos(TAU * (i + 1) / PARTS))
		points.append_array([a * inner, b * outer, a * outer, a * inner, b * inner, b * outer])
	return _shape(points)
