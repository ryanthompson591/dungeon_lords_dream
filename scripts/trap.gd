class_name Trap
extends Node3D
## A trap in the floor of a tunnel. It lies hidden until the hero finds it or steps on it. Once sprung or disarmed it is
## done for the day. Monsters know where it is and never set it off, but it hurts them like anyone else in its way.
## What each kind does is in traps.gd.

signal sprung
signal hurt_hero

enum State { ARMED, GOING_OFF, LASTING, DONE }

const STONE := Color("6d675f")
const IRON := Color("5b5a60")
const STEEL := Color("b4bac8")
const RUST := Color("7c4c34")
const PLATE := 2.1 # Metres across.
const LOW := 0.13 # How high the plate stands, over the tunnel's uneven floor.
const MONSTERS_PUSHED := 5.0

var kind := ""
var about: Dictionary
var damage := 0
var burns := 0
var state := State.ARMED
var found := false

var _timer := 0.0
var _next_burn := 0.0
var _taught := false # The hero has learned from it. Once each time it goes off is enough.
var _only_shown := false
var _bright := 1.0 # For the dream, where everything is seen from far above.
var _works := Node3D.new() # What can be seen once it is found.
var _rim := Node3D.new()
var _rim_paint: StandardMaterial3D
var _moving: Array[Node3D] = [] # The parts that move when it goes off.
var _glow: OmniLight3D


## Call before adding it to the scene. The dream only shows it.
func setup(which: String, depth := 1, for_dream := false) -> void:
	kind = which
	about = Traps.ALL[kind]
	var stronger := 1.0 + Monster.DAMAGE_PER_DEPTH * (depth - 1)
	damage = roundi(about.damage * stronger)
	burns = roundi(about.get("burns", 0) * stronger)
	_bright = 2.2 if for_dream else 1.0
	add_child(_works)
	_box(self, Vector3(PLATE, 0.08, PLATE), Vector3(0, LOW - 0.04, 0), _paint(STONE.darkened(0.25)))
	_rim_paint = Fx.flat(Color(1, 1, 1, 0.8))
	add_child(_rim)
	for s: float in [-1.0, 1.0]:
		_box(_rim, Vector3(PLATE + 0.12, 0.03, 0.07), Vector3(0, LOW, s * PLATE / 2), _rim_paint)
		_box(_rim, Vector3(0.07, 0.03, PLATE + 0.12), Vector3(s * PLATE / 2, LOW, 0), _rim_paint)
	_only_shown = for_dream
	call("_build_" + kind)
	_works.visible = for_dream
	_rim.visible = false


func _ready() -> void:
	set_physics_process(not _only_shown)


func _physics_process(delta: float) -> void:
	_timer -= delta
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	match state:
		State.ARMED:
			var away := Hero._flat(hero.global_position - global_position).length()
			if not found and away < Game.trap_sight() and _can_see(hero):
				find()
			if found:
				_rim_paint.albedo_color.a = 0.55 + 0.3 * sin(Time.get_ticks_msec() * 0.005)
			if away < Traps.STEPS_ON and not hero.state in [Hero.State.LOCKED, Hero.State.DEAD]:
				state = State.GOING_OFF
				_timer = about.delay
				_works.visible = true
				_rim.visible = false
				Sfx.play_at("click", global_position, 4.0)
				if kind == "rockfall":
					_drop_rocks()
				sprung.emit()
		State.GOING_OFF:
			if _timer <= 0.0:
				_go_off()
		State.LASTING:
			_next_burn -= delta
			if _next_burn <= 0.0:
				_next_burn += Traps.EVERY
				_hurt_all(burns, 0.0)
			if _timer <= 0.0:
				_finish()


## Brings it to light, with a rim around it: gold if he could disarm it, and red if not.
func find(quietly := false) -> void:
	found = true
	_works.visible = true
	_rim.visible = state == State.ARMED
	_show_rim()
	if not quietly:
		Sfx.play("learn", -8.0)
		Fx.float_text(get_parent(), global_position + Vector3.UP * 1.2, about.name, about.color, 0.8)


func can_disarm() -> bool:
	return Game.skill("disarm") >= about.tier


func _show_rim() -> void:
	_rim_paint.albedo_color = Color(Ui.GOLD if can_disarm() else Color("ff4a38"), _rim_paint.albedo_color.a)


## For when he has just got better at it.
func look_again() -> void:
	_show_rim()


func is_armed() -> bool:
	return state == State.ARMED


## Harmless from now on. Suddenly is for one that was dealt with earlier today.
func disarm(suddenly := false) -> void:
	state = State.DONE
	found = true
	_works.visible = true
	_rim.visible = false
	for m: MeshInstance3D in Fx.meshes(_works):
		if m.material_override is StandardMaterial3D:
			m.material_override = m.material_override.duplicate()
			m.material_override.albedo_color = m.material_override.albedo_color.darkened(0.45)
			m.material_override.emission_enabled = false
	if _glow:
		_glow.visible = false
	set_physics_process(false)
	if not suddenly:
		Fx.burst(get_parent(), global_position + Vector3.UP * 0.3, STEEL, 14, 4.0, 0.08)


# --- Going off ---------------------------------------------------------------

func _go_off() -> void:
	Sfx.play_at(about.sound, global_position, 2.0)
	get_tree().call_group("camera", "shake", 0.1 + 0.12 * about.tier)
	call("_play_" + kind)
	_hurt_all(damage, MONSTERS_PUSHED)
	if about.has("lasts"):
		state = State.LASTING
		_timer = about.lasts
		_next_burn = Traps.EVERY
	else:
		_finish()


func _finish() -> void:
	state = State.DONE
	set_physics_process(false)
	if _glow:
		create_tween().tween_property(_glow, "light_energy", 0.0, 0.5)


## Everyone within its reach, except behind rock.
func _hurt_all(amount: int, push: float) -> void:
	var first: Node3D = null
	var hit := []
	for target: Node3D in get_tree().get_nodes_in_group("hero") + get_tree().get_nodes_in_group("allies") + get_tree().get_nodes_in_group("enemies"):
		if Hero._flat(target.global_position - global_position).length() <= about.reach and _can_see(target):
			hit.append(target)
			if first == null:
				first = target
	for target: Node3D in hit:
		_hurt(target, amount, push)
	if about.has("jumps") and first != null:
		_leap_from(first, hit)


## Lightning goes on from body to body.
func _leap_from(from: Node3D, struck: Array) -> void:
	var share := damage
	while true:
		var next: Node3D = null
		for target: Node3D in get_tree().get_nodes_in_group("allies") + get_tree().get_nodes_in_group("enemies"):
			var away := from.global_position.distance_to(target.global_position)
			if not target in struck and away < about.jumps and (next == null or away < from.global_position.distance_to(next.global_position)) and _clear(from.global_position, target.global_position):
				next = target
		if next == null:
			return
		share = roundi(share * 0.7)
		_bolt(from.global_position + Vector3.UP * 1.1, next.global_position + Vector3.UP * 1.1)
		_hurt(next, share, MONSTERS_PUSHED)
		struck.append(next)
		from = next


func _hurt(target: Node3D, amount: int, push: float) -> void:
	if target is Monster:
		target.take_hit(global_position, amount, push)
	elif target is Ally:
		target.take_hit(global_position, amount)
	elif target.fall_for_trap(global_position, amount, push > 0.0, about.get("holds", 0.0)) and not _taught:
		_taught = true
		hurt_hero.emit()


func _can_see(who: Node3D) -> bool:
	return _clear(global_position, who.global_position)


func _clear(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.3, to + Vector3.UP * 1.3, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# --- What each one looks like, and does --------------------------------------

func _build_darts() -> void:
	_disc(0.55, 0.05, Vector3(0, LOW + 0.02, 0), _paint(IRON, 0.5))
	_disc(0.4, 0.05, Vector3(0, LOW + 0.05, 0), _paint(RUST))
	for s: float in [-1.0, 1.0]:
		var post := Node3D.new()
		post.position = Vector3(s * 1.32, 0, 0)
		_works.add_child(post)
		_box(post, Vector3(0.34, 0.95, 0.9), Vector3(0, 0.47, 0), _paint(STONE))
		_box(post, Vector3(0.42, 0.12, 1.0), Vector3(0, 0.98, 0), _paint(STONE.darkened(0.3)))
		for z: float in [-0.26, 0.0, 0.26]:
			var hole := _disc(0.075, 0.04, Vector3(-s * 0.18, 0.68, z), _paint(Color("0c0a0e")), post)
			hole.rotation.z = PI / 2


func _play_darts() -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.26, 0.0, 0.26]:
			var dart := _cone(0.045, 0.55, Vector3(s * 1.1, 0.68, z), _paint(STEEL, 0.6), _works)
			dart.rotation.z = s * PI / 2
			var tween := dart.create_tween()
			tween.tween_property(dart, "position:x", -s * 1.1, 0.14)
			tween.tween_callback(dart.queue_free)


func _build_jaws() -> void:
	var iron := _paint(IRON, 0.7)
	_disc(0.34, 0.06, Vector3(0, LOW + 0.04, 0), _paint(RUST))
	for s: float in [-1.0, 1.0]:
		var jaw := Node3D.new()
		jaw.position.y = LOW + 0.05
		jaw.rotation.x = s * 0.12
		_works.add_child(jaw)
		_moving.append(jaw)
		for i in 9:
			var turn := PI * i / 8
			var at := Vector3(cos(turn) * 0.85, 0, s * sin(turn) * 0.85)
			var bar := _box(jaw, Vector3(0.1, 0.1, 0.36), at, iron)
			bar.rotation.y = -s * turn
			_cone(0.07, 0.3, at + Vector3.UP * 0.16, _paint(STEEL, 0.6), jaw)
		_box(_works, Vector3(0.24, 0.14, 0.24), Vector3(s * 0.88, LOW + 0.06, 0), iron)


func _play_jaws() -> void:
	for i in 2:
		_moving[i].create_tween().tween_property(_moving[i], "rotation:x", (-1.0 if i == 1 else 1.0) * deg_to_rad(72), 0.08)
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.5, STEEL, 12, 5.0, 0.07)


func _build_spikes() -> void:
	_box(_works, Vector3(1.8, 0.05, 1.8), Vector3(0, LOW + 0.02, 0), _paint(IRON, 0.5))
	var bed := Node3D.new()
	bed.position.y = LOW + 0.05 if _only_shown else LOW - 0.95
	_works.add_child(bed)
	_moving.append(bed)
	for x in range(-2, 3):
		for z in range(-2, 3):
			var at := Vector3(x, 0, z) * 0.38
			_disc(0.1, 0.02, at + Vector3.UP * (LOW + 0.05), _paint(Color("0c0a0e")))
			_cone(0.075, 1.05, at + Vector3.UP * 0.5, _paint(STEEL, 0.6), bed)


func _play_spikes() -> void:
	var bed := _moving[0]
	var tween := bed.create_tween()
	tween.tween_property(bed, "position:y", LOW + 0.05, 0.06).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.9)
	tween.tween_property(bed, "position:y", LOW - 0.55, 0.5)


func _build_rockfall() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	for i in 12: # Grit that has already come down.
		var way := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU) * luck.randf_range(0.35, 1.0)
		_rock(luck.randf_range(0.06, 0.15), way + Vector3.UP * (LOW + 0.04), luck, _works)
	_box(_works, Vector3(1.9, 0.03, 0.05), Vector3(0, LOW + 0.14, 0), _paint(Color("d8c8a0"))) # The trip line.
	for s: float in [-1.0, 1.0]:
		_box(_works, Vector3(0.12, 0.34, 0.12), Vector3(s * 0.98, LOW + 0.12, 0), _paint(RUST))


## They are on their way down before the blow lands.
func _drop_rocks() -> void:
	var luck := RandomNumberGenerator.new()
	for i in 9:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8) * (luck.randf_range(0.7, 1.5) if i < 8 else 0.0)
		var size := luck.randf_range(0.26, 0.5)
		var rock := _rock(size, way + Vector3.UP * (6.0 + luck.randf()), luck, _works)
		var tween := rock.create_tween()
		tween.tween_property(rock, "position:y", LOW + size * 0.45, about.delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _play_rockfall() -> void:
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.4, Color("a08a74"), 40, 7.0, 0.2)


func _build_gas() -> void:
	_grate(Color("4d5a3a"))
	for at: Vector3 in [Vector3(-0.6, 0, -0.6), Vector3(0.6, 0, 0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, 0.6)]:
		_disc(0.16, 0.12, at + Vector3.UP * (LOW + 0.06), _paint(Color("7d8a42"), 0.4))
		_disc(0.09, 0.13, at + Vector3.UP * (LOW + 0.07), _paint(Color("0c0a0e")))


func _play_gas() -> void:
	var cloud := _particles(70, 1.6, 0.42, [Color(0.75, 0.95, 0.35, 0.0), Color(0.6, 0.85, 0.3, 0.42), Color(0.4, 0.6, 0.25, 0.0)], 1.7)
	cloud.position.y = 0.6
	cloud.initial_velocity_min = 0.2
	cloud.initial_velocity_max = 0.8
	cloud.spread = 180.0
	_light(1.2)


func _build_flames() -> void:
	_grate(Color("3b302c"))
	for x: float in [-0.55, 0.0, 0.55]:
		for z: float in [-0.55, 0.0, 0.55]:
			_disc(0.13, 0.1, Vector3(x, LOW + 0.06, z), _paint(RUST, 0.3))
			_disc(0.08, 0.11, Vector3(x, LOW + 0.07, z), _lit(Color("ff7a20"), 1.6))


func _play_flames() -> void:
	var fire := _particles(220, 0.7, 0.2, [Color("ffc040"), Color("ff7a1e"), Color("c92a10")], 1.0)
	fire.position.y = LOW
	fire.direction = Vector3.UP
	fire.spread = 14.0
	fire.initial_velocity_min = 2.5
	fire.initial_velocity_max = 5.0
	_light(4.0)


func _build_acid() -> void:
	_disc(1.0, 0.06, Vector3(0, LOW + 0.02, 0), _paint(IRON, 0.4))
	_disc(0.84, 0.07, Vector3(0, LOW + 0.03, 0), _lit(Color("58c832"), 0.9))
	for i in 2: # The bars over it.
		_box(_works, Vector3(0.09, 0.05, 1.95), Vector3(0, LOW + 0.08, 0), _paint(IRON, 0.6)).rotation.y = PI / 4 + PI / 2 * i
	for i in 4:
		var at := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4) * 0.97
		_disc(0.14, 0.2, at + Vector3.UP * (LOW + 0.08), _paint(Color("4f7a3a"), 0.4))


func _play_acid() -> void:
	var pool := _disc(1.0, 0.03, Vector3(0, LOW + 0.05, 0), _lit(Color("6dea3a"), 1.0, 0.72))
	pool.scale = Vector3(0.4, 1, 0.4)
	var full := Vector3(about.reach, 1, about.reach)
	var tween := pool.create_tween()
	tween.tween_property(pool, "scale", full, 0.25).set_ease(Tween.EASE_OUT)
	tween.tween_interval(about.lasts - 0.75)
	tween.tween_property(pool, "scale", Vector3(0.4, 1, 0.4), 0.5)
	tween.tween_callback(pool.queue_free)
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.4, about.color, 46, 8.0, 0.16)
	var bubbles := _particles(36, 0.8, 0.09, [Color("d8ff9a"), Color("8dff5a"), Color("58c832")], 1.6)
	bubbles.position.y = LOW + 0.05
	bubbles.direction = Vector3.UP
	bubbles.initial_velocity_min = 0.5
	bubbles.initial_velocity_max = 1.4
	_light(1.8)


func _build_lightning() -> void:
	var copper := _paint(Color("b8683a"), 0.6)
	_disc(0.75, 0.05, Vector3(0, LOW + 0.02, 0), copper)
	_disc(0.6, 0.06, Vector3(0, LOW + 0.03, 0), _paint(Color("2c3448")))
	_disc(0.22, 0.09, Vector3(0, LOW + 0.05, 0), _lit(about.color, 1.6))
	for i in 4:
		var at := Vector3(1, 0, 1).rotated(Vector3.UP, TAU * i / 4) * 0.86
		_disc(0.09, 0.8, at + Vector3.UP * 0.45, _paint(IRON, 0.6))
		for y: float in [0.35, 0.5, 0.65]:
			_disc(0.15, 0.05, at + Vector3.UP * y, copper)
		var knob := MeshInstance3D.new()
		knob.mesh = SphereMesh.new()
		knob.mesh.radius = 0.13
		knob.mesh.height = 0.26
		knob.material_override = _lit(about.color, 1.8)
		knob.position = at + Vector3.UP * 0.94
		_works.add_child(knob)


func _play_lightning() -> void:
	for i in 4:
		var at := Vector3(1, 0, 1).rotated(Vector3.UP, TAU * i / 4 + rotation.y) * 0.86
		_bolt(global_position + at + Vector3.UP * 0.94, global_position + Vector3.UP * randf_range(0.5, 1.5))
		_bolt(global_position + at + Vector3.UP * 0.94, global_position + at.rotated(Vector3.UP, PI / 2) + Vector3.UP * 0.94)
	Fx.burst(get_parent(), global_position + Vector3.UP, about.color, 34, 9.0, 0.1)
	_light(6.0)


## A jagged line of light between two points, gone in a moment.
func _bolt(from: Vector3, to: Vector3) -> void:
	var line := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	var bends := maxi(int(from.distance_to(to) * 3), 3)
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in bends + 1:
		var at := from.lerp(to, float(i) / bends)
		if i > 0 and i < bends:
			at += side * randf_range(-0.25, 0.25) + side.cross(along) * randf_range(-0.25, 0.25)
		# Wide in both ways, so that it is seen from any side.
		var wide := (side + side.cross(along)).normalized() * 0.05
		mesh.surface_add_vertex(at - wide)
		mesh.surface_add_vertex(at + wide)
	mesh.surface_end()
	line.mesh = mesh
	var paint := Fx.flat(Color("e8f6ff"))
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.material_override = paint
	get_parent().add_child(line)
	line.global_transform = Transform3D.IDENTITY
	var tween := line.create_tween()
	tween.tween_interval(0.16)
	tween.tween_property(line, "transparency", 1.0, 0.18)
	tween.tween_callback(line.queue_free)


# --- Parts -------------------------------------------------------------------

func _paint(color: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r * _bright, color.g * _bright, color.b * _bright)
	m.metallic = metal * 0.5
	m.roughness = 0.85 - metal * 0.5
	return m


func _lit(color: Color, energy: float, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy * 0.6
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _grate(color: Color) -> void:
	_box(_works, Vector3(1.8, 0.04, 1.8), Vector3(0, LOW + 0.01, 0), _paint(Color("14100f")))
	for i in 7:
		var along := (i - 3) * 0.29
		_box(_works, Vector3(1.8, 0.05, 0.07), Vector3(0, LOW + 0.04, along), _paint(color, 0.5))
		_box(_works, Vector3(0.07, 0.05, 1.8), Vector3(along, LOW + 0.05, 0), _paint(color, 0.5))


func _box(parent: Node3D, size: Vector3, at: Vector3, paint: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(mesh, at, paint, parent)


func _disc(radius: float, height: float, at: Vector3, paint: Material, parent := _works) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	return _part(mesh, at, paint, parent)


func _cone(radius: float, height: float, at: Vector3, paint: Material, parent: Node3D) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	return _part(mesh, at, paint, parent)


func _rock(size: float, at: Vector3, luck: RandomNumberGenerator, parent: Node3D) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 1.7
	mesh.radial_segments = 6
	mesh.rings = 3
	var rock := _part(mesh, at, _paint(STONE.lerp(Color("8a6a50"), luck.randf())), parent)
	rock.rotation = Vector3(luck.randf(), luck.randf(), luck.randf()) * TAU
	return rock


func _part(mesh: Mesh, at: Vector3, paint: Material, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.material_override = paint
	parent.add_child(m)
	return m


## Something that pours out for as long as the trap lasts.
func _particles(amount: int, life: float, size: float, colors: Array, wide: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := Fx.flat(Color(1, 1, 1, 0.99) if colors[0].a < 1.0 else Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(wide, 0.05, wide)
	p.scale_amount_curve = Fx._shrink()
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(colors)
	ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	p.color_ramp = ramp
	add_child(p)
	var stop := p.create_tween()
	stop.tween_interval(maxf(about.lasts - life * 0.6, 0.1))
	stop.tween_callback(p.set_emitting.bind(false))
	stop.tween_interval(life + 0.2)
	stop.tween_callback(p.queue_free)
	return p


func _light(energy: float) -> void:
	_glow = OmniLight3D.new()
	_glow.light_color = about.color
	_glow.light_energy = energy
	_glow.omni_range = 7.0
	_glow.position.y = 1.4
	add_child(_glow)
