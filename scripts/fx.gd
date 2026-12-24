class_name Fx
## One-off visual effects and shared model helpers.


static func burst(parent: Node, at: Vector3, color: Color, amount := 14, speed := 5.0, size := 0.14) -> void:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	mesh.material = flat(color)
	p.mesh = mesh
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_curve = _shrink()
	p.emitting = false # Until it is in place.
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static func flame(size := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.13 * size
	mesh.height = 0.26 * size
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := flat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	p.amount = 12
	p.lifetime = 0.5
	p.preprocess = 0.5
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.8 * size
	p.initial_velocity_max = 1.5 * size
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.07 * size
	p.scale_amount_curve = _shrink()
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("fff0a0"), Color("ff9a2e"), Color("d93a1a")])
	ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	p.color_ramp = ramp
	return p


static func float_text(parent: Node, at: Vector3, text: String, color := Ui.GOLD, size := 1.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.TITLE_FONT
	l.font_size = 72
	l.outline_size = 18
	l.modulate = color
	l.outline_modulate = Ui.INK
	l.pixel_size = 0.009 * size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = at
	var tween := l.create_tween()
	tween.tween_property(l, "global_position:y", at.y + 1.6, 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.8)
	tween.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.4).set_delay(0.8)
	tween.tween_callback(l.queue_free)


## Freezes the action for a moment so hits feel heavy.
static func hit_stop(node: Node, seconds := 0.06) -> void:
	Engine.time_scale = 0.05
	await node.get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


static func flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func meshes(model: Node) -> Array[Node]:
	return model.find_children("*", "MeshInstance3D", true, false)


## Briefly paints a model one color, for taking damage.
static func flash(model: Node3D, color := Color.WHITE, seconds := 0.1) -> void:
	var mat := flat(color)
	for m: MeshInstance3D in meshes(model):
		m.material_overlay = mat
	await model.get_tree().create_timer(seconds).timeout
	if is_instance_valid(model):
		for m: MeshInstance3D in meshes(model):
			if m.material_overlay == mat:
				m.material_overlay = model.get_meta("ice") if model.has_meta("ice") else null


## Puts a sheen of ice on a model for a while.
static func frost(model: Node3D, seconds: float) -> void:
	var ice := flat(Color(0.55, 0.85, 1.0, 0.45))
	model.set_meta("ice", ice)
	for m: MeshInstance3D in meshes(model):
		m.material_overlay = ice
	await model.get_tree().create_timer(seconds, false).timeout
	if is_instance_valid(model) and model.has_meta("ice") and model.get_meta("ice") == ice:
		model.remove_meta("ice")
		for m: MeshInstance3D in meshes(model):
			m.material_overlay = null


## A flat ring that spreads over the floor and fades.
static func ring(parent: Node, at: Vector3, color: Color, reach: float, seconds := 0.4) -> void:
	var r := MeshInstance3D.new()
	r.mesh = TorusMesh.new()
	r.mesh.inner_radius = 0.82
	r.mesh.outer_radius = 1.0
	r.material_override = flat(Color(color, 0.85))
	parent.add_child(r)
	r.global_position = at + Vector3.UP * 0.25
	r.scale = Vector3(0.3, 0.4, 0.3)
	var tween := r.create_tween()
	tween.tween_property(r, "scale", Vector3(reach, 0.4, reach), seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(r.material_override, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.tween_callback(r.queue_free)


## Colours a model without touching others that share its materials.
static func tint(model: Node3D, color: Color) -> void:
	for m: MeshInstance3D in meshes(model):
		for i in m.get_surface_override_material_count():
			var mat := m.get_active_material(i)
			if mat is BaseMaterial3D:
				mat = mat.duplicate()
				mat.albedo_color = color
				m.set_surface_override_material(i, mat)


static func loop(anim: AnimationPlayer, names: Array[String]) -> void:
	for n in names:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR


static func _shrink() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c
