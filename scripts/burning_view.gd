class_name BurningView
extends OutdoorView
## Draws the burning town from a BurningMap and makes it solid: streets, buildings in every state of burning,
## flames, smoke, embers and the woods around it.

enum { WHOLE, ALIGHT, FALLEN } # What the fire has done to a building so far.

const SIZE := 1.36 # Buildings are this much bigger than in the hero's own town.

var _smoke: Array[Transform3D] = []


func build(new_layout: DungeonLayout) -> void:
	layout = new_layout
	var map := layout as BurningMap
	_rng.seed = 7
	_lay_ground(map)
	_fence_in()
	for corner: Vector2i in map.buildings:
		_add_building(corner, map.buildings[corner], map.front_of(corner))
	for tile in map.junk:
		_add_burnt_junk(tile)
	_plant_woods(map)
	_draw_many(_flames, preload("res://scripts/fire.gdshader"))
	_draw_many(_smoke, preload("res://scripts/smoke.gdshader"))
	_add_embers()


# --- Buildings ---------------------------------------------------------------

func _add_building(corner: Vector2i, kind: String, front: Vector2i) -> void:
	var state: int = [ALIGHT, ALIGHT, FALLEN, WHOLE][_rng.randi() % 4]
	if kind == "church":
		state = ALIGHT
	var out := Vector3(front.x, 0, front.y)
	var model: Node3D = load("res://assets/town/%s.glb" % kind).instantiate()
	model.position = tile_center(corner) + Vector3(0.5, 0, 0.5) * TILE + out * 0.5
	model.rotation.y = atan2(out.x, out.z)
	model.scale = Vector3.ONE * SIZE
	add_child(model)
	var stands := _rng.randf_range(2.6, 4.2) if state == FALLEN else 100.0
	for m: MeshInstance3D in Fx.meshes(model):
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, _burnt(m.mesh.surface_get_material(i), state, stands))
	if state == WHOLE:
		return
	var tall: float = TownLayout.BUILDINGS[kind].tall * SIZE
	if state == ALIGHT:
		for i in 5: # Along the roof.
			var up := _rng.randf_range(0.5, 0.82)
			_add_flame(model.position + Vector3(_rng.randf_range(-2.6, 2.6), tall * up, _rng.randf_range(-1.4, 1.8)), _rng.randf_range(2.8, 4.6))
		_add_flame(model.position + out * 3.3 + out.cross(Vector3.UP) * _rng.randf_range(-1.6, 1.6) + Vector3.UP * 1.6, 2.4)
	else:
		for i in 4: # Out of the shell.
			_add_flame(model.position + Vector3(_rng.randf_range(-2.0, 2.0), _rng.randf_range(0.4, 1.8), _rng.randf_range(-1.8, 1.8)), _rng.randf_range(2.2, 3.4))
	for i in 5:
		_smoke.append(Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(4.0, 6.0)), model.position + Vector3(_rng.randf_range(-2, 2), (tall * 0.75 if state == ALIGHT else 3.0) + _rng.randf(), _rng.randf_range(-2, 2))))
	_add_firelight(model.position + out * 4.4 + Vector3.UP * 3.0, 6.0, 13.0)


func _burnt(was: BaseMaterial3D, state: int, stands: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/burnt.gdshader")
	m.set_shader_parameter("color", was.albedo_texture)
	m.set_shader_parameter("normal", was.normal_texture)
	m.set_shader_parameter("surface", was.roughness_texture)
	var window := was.emission_enabled
	m.set_shader_parameter("lit", 1.0 if window and state != FALLEN else 0.0)
	m.set_shader_parameter("burn", {WHOLE: 0.0, ALIGHT: _rng.randf_range(0.42, 0.62), FALLEN: 0.85}[state])
	m.set_shader_parameter("stands", stands)
	_see_through.append(m)
	return m


func _add_burnt_junk(tile: Vector2i) -> void:
	var at := tile_center(tile)
	if _rng.randf() < 0.45:
		_add_flame(at + Vector3(0, 0.5, 0), _rng.randf_range(2.2, 3.4))
		_add_firelight(at + Vector3.UP * 2.0, 4.0, 9.0)
	_add_junk(tile, Color(0.42, 0.42, 0.42))
