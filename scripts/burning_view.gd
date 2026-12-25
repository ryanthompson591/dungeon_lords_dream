class_name BurningView
extends DungeonView
## Draws the burning town from a BurningMap and makes it solid: streets, buildings in every state of burning,
## flames, smoke, embers and the woods around it.

enum { WHOLE, ALIGHT, FALLEN } # What the fire has done to a building so far.

const SIZE := 1.36 # Buildings are this much bigger than in the hero's own town.
const WOODS := 7 # Tiles of trees and grass around the map, further than the camera can see.
const CHUNK := 4 # Tiles. The ground is in pieces, as each piece takes light from only a few fires.
const JUNK: Array[String] = ["res://assets/dungeon/barrel_large.glb", "res://assets/dungeon/crates_stacked.glb", "res://assets/dungeon/barrel_small.glb"]
const TREES: Array[String] = ["pine_a", "pine_b", "pine_c", "oak", "dead_a", "dead_b", "dead_a"]

var _rng := RandomNumberGenerator.new()
var _burning: Array[ShaderMaterial] = [] # Everything that must not hide the hero.
var _flames: Array[Transform3D] = []
var _smoke: Array[Transform3D] = []
var _embers: CPUParticles3D


func build(new_layout: DungeonLayout) -> void:
	layout = new_layout
	var map := layout as BurningMap
	_rng.seed = 7
	_lay_ground(map)
	for tile: Vector2i in map.floor_tiles():
		for side in DungeonLayout.SIDES:
			if not map.is_floor(tile + side):
				_solid(tile_center(tile) + Vector3(side.x, 2.0 / TILE, side.y) * TILE / 2 + Vector3.UP, Vector3(TILE, 4, 1), 0.0 if side.x == 0 else PI / 2)
	for corner: Vector2i in map.buildings:
		_add_building(corner, map.buildings[corner], map.front_of(corner))
	for tile in map.junk:
		_add_junk(tile)
	_plant_woods(map)
	_draw_many(_flames, preload("res://scripts/fire.gdshader"))
	_draw_many(_smoke, preload("res://scripts/smoke.gdshader"))
	_add_embers()


func focus(point: Vector3) -> void:
	for l in _lights:
		l.visible = l.position.distance_to(point) < LIGHT_REACH


func keep_in_sight(point: Vector3) -> void:
	for m in _burning:
		m.set_shader_parameter("hero", point + Vector3.UP)
	_embers.position = point + Vector3(0, 0.5, -2)


# --- Ground and woods --------------------------------------------------------

func _lay_ground(map: BurningMap) -> void:
	var area := Rect2i(BurningMap.corner(), Vector2i(BurningMap.WIDTH, BurningMap.MAP.size()))
	var tiles := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGB8)
	for x in area.size.x:
		for y in area.size.y:
			var tile := area.position + Vector2i(x, y)
			tiles.set_pixel(x, y, Color(float(map.is_floor(tile)), float(not tile in map.trees), 0))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/ground.gdshader")
	for texture: String in ["grass", "dirt", "rock"]:
		paint.set_shader_parameter(texture, load("res://assets/ground/%s.png" % texture))
	var start := tile_center(area.position) - Vector3(TILE, 0, TILE) / 2
	paint.set_shader_parameter("tiles", ImageTexture.create_from_image(tiles))
	paint.set_shader_parameter("map_start", Vector2(start.x, start.z))
	paint.set_shader_parameter("map_size", Vector2(area.size))
	paint.set_shader_parameter("tile_size", TILE)
	paint.set_shader_parameter("river_edges", Vector2.ZERO)
	paint.set_shader_parameter("paved", 1.0)
	var wide := area.grow(WOODS)
	for x in range(wide.position.x, wide.end.x, CHUNK):
		for y in range(wide.position.y, wide.end.y, CHUNK):
			var piece_ := MeshInstance3D.new()
			piece_.mesh = PlaneMesh.new()
			piece_.mesh.size = Vector2.ONE * CHUNK * TILE
			# The ground's shader goes by where the points of the mesh are, so the mesh is moved and not the node.
			piece_.mesh.center_offset = tile_center(Vector2i(x, y)) + Vector3(1, 0, 1) * (CHUNK - 1) * TILE / 2
			piece_.material_override = paint
			piece_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(piece_)
	var middle := tile_center(area.get_center())
	_solid(middle + Vector3.DOWN * 0.5, Vector3(wide.size.x * TILE, 1, wide.size.y * TILE))


func _plant_woods(map: BurningMap) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/scenery.gdshader")
	paint.set_shader_parameter("grass", preload("res://assets/ground/grass.png"))
	paint.set_shader_parameter("rock", preload("res://assets/ground/rock.png"))
	_burning.append(paint)
	var spots := map.trees.duplicate()
	var area := Rect2i(BurningMap.corner(), Vector2i(BurningMap.WIDTH, BurningMap.MAP.size()))
	var wide := area.grow(WOODS)
	for x in range(wide.position.x, wide.end.x):
		for y in range(wide.position.y, wide.end.y):
			if not area.has_point(Vector2i(x, y)):
				spots.append(Vector2i(x, y))
	var by_kind := {}
	for tile: Vector2i in spots:
		for i in 1 if _rng.randf() < 0.6 else 2:
			var at := tile_center(tile) + Vector3(_rng.randf_range(-1.6, 1.6), -0.2, _rng.randf_range(-1.6, 1.6))
			var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(4.4, 7.2))
			by_kind.get_or_add(TREES[_rng.randi() % TREES.size()], []).append(Transform3D(turned, at))
	for kind: String in by_kind:
		var model: Node = load("res://assets/town/%s.glb" % kind).instantiate()
		var many := _multimesh(Fx.meshes(model)[0].mesh, by_kind[kind])
		many.material_override = paint
		add_child(many)
		model.free()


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
	_burning.append(m)
	return m


# --- Junk, fire and embers ---------------------------------------------------

func _add_junk(tile: Vector2i) -> void:
	var at := tile_center(tile)
	if _rng.randf() < 0.45:
		_add_flame(at + Vector3(0, 0.5, 0), _rng.randf_range(2.2, 3.4))
		_add_firelight(at + Vector3.UP * 2.0, 4.0, 9.0)
	for i in _rng.randi_range(2, 3):
		var n: Node3D = load(JUNK[_rng.randi() % JUNK.size()]).instantiate()
		n.position = at + Vector3(1.1, 0, 0).rotated(Vector3.UP, TAU * i / 3 + _rng.randf())
		n.rotation.y = _rng.randf() * TAU
		n.scale = Vector3.ONE * _rng.randf_range(0.75, 0.95)
		Fx.tint(n, Color(0.42, 0.42, 0.42))
		add_child(n)


func _add_flame(at: Vector3, size: float) -> void:
	_flames.append(Transform3D(Basis.from_scale(Vector3(size * 0.72, size, size)), at))


func _add_firelight(at: Vector3, strength: float, reach: float) -> void:
	var light := TorchLight.new()
	light.position = at
	light.strength = strength
	light.omni_range = reach
	light.light_color = Color("ff8a3c")
	add_child(light)
	_lights.append(light)
	if _lights.size() % 3 == 1:
		add_child(Sfx.loop_at("campfire", at))


func _draw_many(places: Array[Transform3D], shader: Shader) -> void:
	var many := _multimesh(QuadMesh.new(), places)
	var paint := ShaderMaterial.new()
	paint.shader = shader
	many.material_override = paint
	many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	many.extra_cull_margin = 12.0
	add_child(many)


func _multimesh(mesh: Mesh, places: Array) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = places.size()
	for i in places.size():
		node.multimesh.set_instance_transform(i, places[i])
	return node


## Sparks on the wind, wherever the hero is.
func _add_embers() -> void:
	_embers = CPUParticles3D.new()
	var spark := QuadMesh.new()
	spark.size = Vector2.ONE * 0.09
	var glow := Fx.flat(Color(2.4, 1.0, 0.25))
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark.material = glow
	_embers.mesh = spark
	_embers.amount = 70
	_embers.lifetime = 4.5
	_embers.preprocess = 4.5
	_embers.local_coords = false
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(15, 0.5, 11)
	_embers.direction = Vector3(0.4, 1, -0.2)
	_embers.spread = 25.0
	_embers.gravity = Vector3(0.5, 0.3, -0.2)
	_embers.initial_velocity_min = 0.6
	_embers.initial_velocity_max = 2.0
	_embers.scale_amount_curve = Fx._shrink()
	add_child(_embers)
