class_name OutdoorView
extends DungeonView
## Draws a place to fight under the sky from an OutdoorMap, and makes it solid: the ground, the woods around it, fires and
## sparks. burning_view.gd and raid_view.gd add what stands there.

const WOODS := 7 # Tiles of trees and grass around the map, further than the camera can see.
const CHUNK := 4 # Tiles. The ground is in pieces, as each piece takes light from only a few fires.
const JUNK: Array[String] = ["res://assets/dungeon/barrel_large.glb", "res://assets/dungeon/crates_stacked.glb", "res://assets/dungeon/barrel_small.glb"]

var paved := true
var kinds_of_tree: Array[String] = ["pine_a", "pine_b", "pine_c", "oak", "dead_a", "dead_b", "dead_a"]
var _rng := RandomNumberGenerator.new()
var _see_through: Array[ShaderMaterial] = [] # Everything that must not hide the hero.
var _flames: Array[Transform3D] = []
var _embers: CPUParticles3D


func focus(point: Vector3) -> void:
	for l in _lights:
		l.visible = l.position.distance_to(point) < LIGHT_REACH


func keep_in_sight(point: Vector3) -> void:
	for m in _see_through:
		m.set_shader_parameter("hero", point + Vector3.UP)
	_embers.position = point + Vector3(0, 0.5, -2)


## Where he can't walk, he is stopped at the edge of the last tile.
func _fence_in() -> void:
	for tile: Vector2i in layout.floor_tiles():
		for side in DungeonLayout.SIDES:
			if not layout.is_floor(tile + side):
				_solid(tile_center(tile) + Vector3(side.x, 2.0 / TILE, side.y) * TILE / 2 + Vector3.UP, Vector3(TILE, 4, 1), 0.0 if side.x == 0 else PI / 2)


# --- Ground and woods --------------------------------------------------------

func _lay_ground(map: OutdoorMap) -> void:
	var area := map.area
	var tiles := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGB8)
	for x in area.size.x:
		for y in area.size.y:
			var tile := area.position + Vector2i(x, y)
			tiles.set_pixel(x, y, Color(float(map.is_road(tile)), float(not tile in map.trees and (map.is_road(tile) or not map.is_floor(tile))), 0))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/ground.gdshader")
	for texture: String in ["grass", "dirt", "rock"]:
		paint.set_shader_parameter(texture, load("res://assets/ground/%s.png" % texture))
	var start := tile_center(area.position) - Vector3(TILE, 0, TILE) / 2
	paint.set_shader_parameter("tiles", ImageTexture.create_from_image(tiles))
	paint.set_shader_parameter("map_start", Vector2(start.x, start.z))
	paint.set_shader_parameter("map_size", Vector2(area.size))
	paint.set_shader_parameter("tile_size", TILE)
	paint.set_shader_parameter("river_edges", _river_edges())
	paint.set_shader_parameter("paved", float(paved))
	var wide := area.grow(WOODS)
	for x in range(wide.position.x, wide.end.x, CHUNK):
		for y in range(wide.position.y, wide.end.y, CHUNK):
			var piece_ := MeshInstance3D.new()
			piece_.mesh = _ground_piece(Vector2i(x, y))
			piece_.material_override = paint
			piece_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(piece_)
	var middle := tile_center(area.get_center())
	_solid(middle + Vector3.DOWN * 0.5, Vector3(wide.size.x * TILE, 1, wide.size.y * TILE))


## The ground's shader goes by where the points of the mesh are, so the mesh is moved and not the node.
func _ground_piece(first: Vector2i) -> Mesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * CHUNK * TILE
	mesh.center_offset = tile_center(first) + Vector3(1, 0, 1) * (CHUNK - 1) * TILE / 2
	return mesh


## As the ground's shader wants them. Zero if there is no river.
func _river_edges() -> Vector2:
	return Vector2.ZERO


func _plant_woods(map: OutdoorMap) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/scenery.gdshader")
	paint.set_shader_parameter("grass", preload("res://assets/ground/grass.png"))
	paint.set_shader_parameter("rock", preload("res://assets/ground/rock.png"))
	_see_through.append(paint)
	var spots := map.trees.duplicate()
	var wide := map.area.grow(WOODS)
	for x in range(wide.position.x, wide.end.x):
		for y in range(wide.position.y, wide.end.y):
			if not map.area.has_point(Vector2i(x, y)) and map.is_wooded(Vector2i(x, y)):
				spots.append(Vector2i(x, y))
	var by_kind := {}
	for tile: Vector2i in spots:
		for i in 1 if _rng.randf() < 0.6 else 2:
			var at := tile_center(tile) + Vector3(_rng.randf_range(-1.6, 1.6), -0.2, _rng.randf_range(-1.6, 1.6))
			var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(4.4, 7.2))
			by_kind.get_or_add(kinds_of_tree[_rng.randi() % kinds_of_tree.size()], []).append(Transform3D(turned, at))
	for kind: String in by_kind:
		var model: Node = load("res://assets/town/%s.glb" % kind).instantiate()
		var many := _multimesh(Fx.meshes(model)[0].mesh, by_kind[kind])
		many.material_override = paint
		add_child(many)
		model.free()


# --- Junk, fire and embers ---------------------------------------------------

## Barrels and crates in a heap.
func _add_junk(tile: Vector2i, color := Color.WHITE) -> void:
	var at := tile_center(tile)
	for i in _rng.randi_range(2, 3):
		var n: Node3D = load(JUNK[_rng.randi() % JUNK.size()]).instantiate()
		n.position = at + Vector3(1.1, 0, 0).rotated(Vector3.UP, TAU * i / 3 + _rng.randf())
		n.rotation.y = _rng.randf() * TAU
		n.scale = Vector3.ONE * _rng.randf_range(0.75, 0.95)
		if color != Color.WHITE:
			Fx.tint(n, color)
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
