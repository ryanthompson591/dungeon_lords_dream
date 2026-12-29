class_name TownScenery
extends Node3D
## Draws the country in TownLand and makes it solid: ground, river, bridge, trees, rocks and grass.
## Ground levels itself under buildings, roads are trodden into it, and plants make way for both.

const MARGIN := 40 # Metres of land drawn beyond the map.
const SKIRT := 3.5 # How far the ground takes to rise or fall to a building's level.
const EDGE_WALL := 5.0 # Height of the invisible wall around the map and the river.
const WALK_MARGIN := 5.0 # How far past the buildable land the hero can go.
const CHUNK := 24.0
const LEVELLED: Array[String] = ["fountain", "bench"] # Decorations that need level ground.

## The first map's area is a clearing: no trees or boulders, so there is always easy room to build.
const CLEARING := Rect2(-24, -21, 48, 40)

const GRASS_TINTS: Array[Color] = [Color("7f9a3f"), Color("8ea447"), Color("a5a854"), Color("6f8f3c")]
const REED_TINTS: Array[Color] = [Color("8d9c50"), Color("a8a35c"), Color("738f48")]
const CAVE_FLOOR := Rect2(-2, TownLand.CAVE.z - 4.5, 4, 5.2) # No grass grows in the mouth of the cave.
const PETALS: Array[Color] = [Color("e8e2d0"), Color("d9b84a"), Color("a98bc9"), Color("c96a5a")]

static var _natural := PackedFloat32Array() # Worked out once, as the land never changes.

var _corner: Vector2i # World position of the first grid point. Grid points are 1 m apart.
var _count: Vector2i
var _heights := PackedFloat32Array()
var _ground := MeshInstance3D.new()
var _solid_ground := HeightMapShape3D.new()
var _material := ShaderMaterial.new()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _tiles: Image
var _tiles_texture: ImageTexture
var _roads := {}
var _buildings := {}
var _decorations := {}
var _path_open := false
var _decor := {} # Tile -> what stands there, as [MultiMesh, index, Transform3D, CollisionShape3D or null]
var _rng := RandomNumberGenerator.new()
var _trunks := StaticBody3D.new()
var wild := ShaderMaterial.new() # Trees, rocks and mountains.


func _ready() -> void:
	var map := TownLayout.world_rect()
	_corner = Vector2i((map.position - Vector2.ONE * MARGIN).floor())
	_count = Vector2i(map.size.ceil()) + Vector2i.ONE * (MARGIN * 2 + 1)
	if _natural.is_empty():
		_natural.resize(_count.x * _count.y)
		for z in _count.y:
			for x in _count.x:
				_natural[z * _count.x + x] = TownLand.height(_corner.x + x, _corner.y + z)
	_heights = _natural.duplicate()
	_make_ground()
	_make_river()
	add_child(bridge())
	add_child(_trunks)
	_rng.seed = 21
	_plant_grass()
	_plant_trees_and_rocks()
	show_town(TownLayout.new(), true)


# --- Asking about the ground -------------------------------------------------

## Height of the ground as it is now, levelled under buildings.
func ground(x: float, z: float) -> float:
	var gx := clampf(x - _corner.x, 0, _count.x - 1.001)
	var gz := clampf(z - _corner.y, 0, _count.y - 1.001)
	var i := int(gz) * _count.x + int(gx)
	var fx := fmod(gx, 1.0)
	return lerpf(lerpf(_heights[i], _heights[i + 1], fx), lerpf(_heights[i + _count.x], _heights[i + _count.x + 1], fx), fmod(gz, 1.0))


func on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, ground(point.x, point.z), point.z)


## Where a line of sight meets the ground, or INF if it doesn't.
func hit(from: Vector3, direction: Vector3) -> Vector3:
	if direction.y > -0.01:
		return Vector3.INF
	var last := from
	for i in 400:
		var next := last + direction
		if next.y < ground(next.x, next.z):
			for j in 8:
				var middle := (last + next) / 2
				if middle.y < ground(middle.x, middle.z):
					next = middle
				else:
					last = middle
			return next
		last = next
	return Vector3.INF


# --- Building ----------------------------------------------------------------

func show_grid(on: bool) -> void:
	_material.set_shader_parameter("grid", 1.0 if on else 0.0)


## Trees that would hide this spot from the camera thin out.
func keep_in_sight(point: Vector3) -> void:
	wild.set_shader_parameter("hero", point + Vector3.UP)


func mark(rect: Rect2i, color: Color) -> void:
	_material.set_shader_parameter("marked", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	_material.set_shader_parameter("mark_color", color)


func show_town(town: TownLayout, everything := false) -> void:
	var changed := {}
	for tile: Vector2i in _roads.keys() + town.roads.keys():
		if _roads.has(tile) != town.roads.has(tile):
			changed[tile] = true
	_roads = town.roads.duplicate()
	for tile: Vector2i in _decorations.keys() + town.decorations.keys():
		if _decorations.get(tile, "") != town.decorations.get(tile, ""):
			changed[tile] = true
			var kinds := [_decorations.get(tile, ""), town.decorations.get(tile, "")]
			everything = everything or kinds.any(func(k: String): return k in LEVELLED)
	var level := everything
	_decorations = town.decorations.duplicate()
	_material.set_shader_parameter("paved", 1.0 if town.knows("paving") else 0.0)
	if town.buildings != _buildings or level:
		_buildings = town.buildings.duplicate()
		_level_ground()
		everything = true
	for tile: Vector2i in changed:
		_paint_tile(tile, town)
	if everything:
		for x in TownLayout.SIZE.x:
			for y in TownLayout.SIZE.y:
				_paint_tile(Vector2i(x, y), town)
	_tiles_texture.update(_tiles)
	for tile: Vector2i in (_decor if everything else changed):
		_place_decor(tile, town)


## Treads the path to the south into the ground, and clears what grew on it.
func show_path(open: bool) -> void:
	if open == _path_open:
		return
	_path_open = open
	_material.set_shader_parameter("path", 1.0 if open else 0.0)
	for tile: Vector2i in _decor:
		_place_decor(tile, Game.town)


func _paint_tile(tile: Vector2i, town: TownLayout) -> void:
	var worn := 1.0 if town.is_road(tile) else (1.0 if tile == TownLayout.CAMPFIRE else 0.0)
	var built := town.building_at(tile) != ""
	var blocked := not TownLand.is_bridge(tile) and (TownLand.is_water(tile) or TownLand.climb(tile, 1) > TownLand.STEEP_ROAD)
	_tiles.set_pixelv(tile, Color(worn, float(built), float(blocked)))


## Moves decor on a tile to the ground's height, or hides it if something was built there.
func _place_decor(tile: Vector2i, town: TownLayout) -> void:
	var built := town.is_road(tile) or town.building_at(tile) != "" or town.decorations.has(tile)
	for d: Array in _decor.get(tile, []):
		var where: Transform3D = d[2]
		var hidden := built or (_path_open and _is_on_path(where.origin, 2.5 if d[3] else 0.0))
		where.origin.y += ground(where.origin.x, where.origin.z)
		if d[3]:
			d[3].position = where.origin
			d[3].disabled = hidden
		if hidden:
			where.basis = Basis.from_scale(Vector3.ONE * 0.0001)
		d[0].set_instance_transform(d[1], where)


## Room is how much further from the path something needs to be, for a tree or boulder that would block it.
func _is_on_path(at: Vector3, room: float) -> bool:
	return at.z > TownLand.PATH_START and [-room, 0.0, room].any(func(aside: float): return TownLand.on_path(at.x + aside, at.z) > 0.35)


func _level_ground() -> void:
	_heights = _natural.duplicate()
	var pads := []
	var plots := [] # The middle of each, and half its width.
	for kind: String in _buildings:
		plots.append([TownLayout.building_center(_buildings[kind]), TownLayout.FOOTPRINT * TownLand.TILE / 2])
	for tile: Vector2i in _decorations:
		if _decorations[tile] in LEVELLED:
			plots.append([TownLayout.tile_center(tile), TownLand.TILE / 2])
	for plot: Array in plots:
		var middle: Vector3 = plot[0]
		var half: Vector2 = Vector2.ONE * plot[1]
		var level := 0.0
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
			level += TownLand.height(middle.x + corner.x * half.x, middle.z + corner.y * half.y) / 5.0
		pads.append([Rect2(Vector2(middle.x, middle.z) - half, half * 2), level])
	# Slopes first, then the level pads, so that neighbours don't tilt each other.
	for flat: bool in [false, true]:
		for pad: Array in pads:
			var area: Rect2 = pad[0].grow(0.3 if flat else SKIRT)
			for z in range(ceili(area.position.y), floori(area.end.y) + 1):
				for x in range(ceili(area.position.x), floori(area.end.x) + 1):
					var i := (z - _corner.y) * _count.x + x - _corner.x
					if flat:
						_heights[i] = pad[1]
						continue
					var p := Vector2(x, z)
					var away := p.distance_to(p.clamp(pad[0].position, pad[0].end))
					var weight := 1.0 - smoothstep(0.0, SKIRT, away)
					weight *= smoothstep(TownLand.RIVER_HALF, TownLand.RIVER_HALF + TownLand.BANK, TownLand.river_distance(x, z))
					_heights[i] = lerpf(_heights[i], pad[1], weight)
	_shape_ground()


# --- Ground ------------------------------------------------------------------

func _make_ground() -> void:
	_colors.resize(_heights.size())
	var dry := FastNoiseLite.new()
	dry.seed = 9
	dry.frequency = 0.03
	for z in _count.y:
		for x in _count.x:
			var i := z * _count.x + x
			var wx := _corner.x + x
			var wz := _corner.y + z
			_colors[i] = Color(clampf(0.5 + dry.get_noise_2d(wx, wz) * 0.9, 0, 1), clampf(_heights[i] / 9.0, 0, 1), minf(TownLand.river_distance(wx, wz) / 20.0, 1.0), TownLand.on_path(wx, wz))
			if x + 1 < _count.x and z + 1 < _count.y:
				_indices.append_array([i, i + 1, i + _count.x, i + 1, i + _count.x + 1, i + _count.x])
	_tiles = Image.create_empty(TownLayout.SIZE.x, TownLayout.SIZE.y, false, Image.FORMAT_RGB8)
	_tiles_texture = ImageTexture.create_from_image(_tiles)
	_material.shader = preload("res://scripts/ground.gdshader")
	for texture: String in ["grass", "dirt", "rock"]:
		_material.set_shader_parameter(texture, load("res://assets/ground/%s.png" % texture))
	_material.set_shader_parameter("tiles", _tiles_texture)
	_material.set_shader_parameter("map_start", TownLayout.world_rect().position)
	_material.set_shader_parameter("map_size", Vector2(TownLayout.SIZE))
	_material.set_shader_parameter("tile_size", TownLand.TILE)
	_material.set_shader_parameter("river_edges", Vector2(TownLand.RIVER_HALF, TownLand.RIVER_HALF + TownLand.BANK))
	_ground.material_override = _material
	add_child(_ground)

	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	_solid_ground.map_width = _count.x
	_solid_ground.map_depth = _count.y
	shape.shape = _solid_ground
	body.position = Vector3(_corner.x + (_count.x - 1) / 2.0, 0, _corner.y + (_count.y - 1) / 2.0)
	body.add_child(shape)
	add_child(body)
	_shape_ground()


## Rebuilds the ground's mesh and its solid shape from the heights.
func _shape_ground() -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	points.resize(_heights.size())
	normals.resize(_heights.size())
	var solid := _heights.duplicate()
	var walkable := TownLayout.world_rect().grow(WALK_MARGIN)
	var bridge := TownLand.bridge_rect()
	for z in _count.y:
		for x in _count.x:
			var i := z * _count.x + x
			var at := Vector2(_corner.x + x, _corner.y + z)
			points[i] = Vector3(at.x, _heights[i], at.y)
			var left := _heights[i - 1] if x > 0 else _heights[i]
			var right := _heights[i + 1] if x + 1 < _count.x else _heights[i]
			var above := _heights[i - _count.x] if z > 0 else _heights[i]
			var below := _heights[i + _count.x] if z + 1 < _count.y else _heights[i]
			normals[i] = Vector3(left - right, 2.0, above - below).normalized()
			if bridge.has_point(at):
				solid[i] = TownLand.deck_height(at.x)
			elif not walkable.has_point(at) or _colors[i].b * 20.0 < TownLand.RIVER_HALF:
				solid[i] = _heights[i] + EDGE_WALL
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_ground.mesh = mesh
	_solid_ground.map_data = solid


# --- River and bridge --------------------------------------------------------

func _make_river() -> void:
	var half := TownLand.RIVER_HALF + 1.0 # The edges are hidden under the banks.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var last := Vector3.INF
	var row := 0
	for z in range(_corner.y, _corner.y + _count.y):
		var middle := Vector3(TownLand.river_x(z), TownLand.WATER_LEVEL, z)
		var ahead := Vector3(TownLand.river_x(z + 0.5) - TownLand.river_x(z - 0.5), 0, 1).normalized()
		if last != Vector3.INF:
			along += middle.distance_to(last)
		last = middle
		var side := Vector3(ahead.z, 0, -ahead.x)
		for i in 5:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(i / 4.0, along))
			st.add_vertex(middle + side * half * (i / 2.0 - 1.0))
		if row > 0:
			for i in 4:
				var a := (row - 1) * 5 + i
				for k: int in [a, a + 1, a + 5, a + 1, a + 6, a + 5]:
					st.add_index(k)
		row += 1
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	water.material_override = TownScenery.water_paint(half * 2)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


static func water_paint(width: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/river.gdshader")
	mat.set_shader_parameter("ripples", preload("res://assets/ground/ripples.png"))
	mat.set_shader_parameter("width", width)
	return mat


## The bridge where it stands in town. raid_view.gd has the other end of it.
static func bridge() -> Node3D:
	var out := Node3D.new()
	var area := TownLand.bridge_rect()
	var middle := area.get_center()
	var half := area.size.y / 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var parts := {} # Colour -> SurfaceTool
	var box := func(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> void:
		if not parts.has(color):
			parts[color] = SurfaceTool.new()
			parts[color].begin(Mesh.PRIMITIVE_TRIANGLES)
		var mesh := BoxMesh.new()
		mesh.size = size
		parts[color].append_from(mesh, 0, Transform3D(Basis.from_euler(turn), at))
	var planks: Array[Color] = [Color("6e5036"), Color("5f452e"), Color("7a5c42"), Color("553d2a")]
	var beam := Color("3d2c1f")
	var stone := Color("76716a")
	# Planks across, following the arch.
	var n := roundi(area.size.x / 0.42)
	for i in n:
		var x := area.position.x + (i + 0.5) * area.size.x / n
		var lean := atan(TownLand.deck_height(x + 0.2) - TownLand.deck_height(x - 0.2))
		box.call(Vector3(x, TownLand.deck_height(x) - 0.07 + rng.randf_range(-0.02, 0.02), middle.y + rng.randf_range(-0.05, 0.05)), Vector3(0.38, 0.13, area.size.y + rng.randf_range(0, 0.2)), planks[rng.randi() % 4], Vector3(0, rng.randf_range(-0.03, 0.03), lean * 2.5))
	for s: float in [-1.0, 1.0]:
		var z := middle.y + s * (half - 0.05)
		# Side beams and rails, in short straight lengths.
		var lengths := 8
		for i in lengths:
			var a := Vector3(area.position.x + i * area.size.x / lengths, 0, z)
			var b := Vector3(area.position.x + (i + 1) * area.size.x / lengths, 0, z)
			a.y = TownLand.deck_height(a.x)
			b.y = TownLand.deck_height(b.x)
			var turn := Vector3(0, 0, atan2(b.y - a.y, b.x - a.x))
			var long := a.distance_to(b) + 0.06
			box.call((a + b) / 2 - Vector3(0, 0.3, 0), Vector3(long, 0.34, 0.24), beam, turn)
			box.call((a + b) / 2 + Vector3(0, 0.92, 0), Vector3(long, 0.13, 0.16), planks[i % 2], turn)
			box.call((a + b) / 2 + Vector3(0, 0.5, 0), Vector3(long, 0.09, 0.1), beam, turn)
		for i in lengths + 1:
			var x := area.position.x + i * area.size.x / lengths
			var end := i == 0 or i == lengths
			box.call(Vector3(x, TownLand.deck_height(x) + 0.4, z), Vector3(0.24, 1.35, 0.24) if end else Vector3(0.17, 1.1, 0.17), beam)
		# Stone footings on the banks, and posts standing in the water.
		for x: float in [area.position.x + 1.3, area.end.x - 1.3]:
			for k in 7:
				box.call(Vector3(x + rng.randf_range(-0.6, 0.6), -0.9 + k * 0.17, z + rng.randf_range(-0.12, 0.12)), Vector3(rng.randf_range(0.6, 1.0), 0.45, rng.randf_range(0.5, 0.75)), stone.darkened(rng.randi_range(0, 3) * 0.07), Vector3(0, rng.randf_range(-0.3, 0.3), 0))
		for x: float in [middle.x - 1.7, middle.x + 1.7]:
			box.call(Vector3(x, -0.6, z), Vector3(0.32, 2.8, 0.32), beam)
	for color: Color in parts:
		var part := MeshInstance3D.new()
		part.mesh = parts[color].commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1.0
		part.material_override = mat
		out.add_child(part)
	return out


# --- Plants and rocks --------------------------------------------------------

## Adds many copies of one mesh. Each copy is [Transform3D, Color, radius of its solid part or 0].
func _scatter(mesh: Mesh, copies: Array, tinted: bool, shadows: bool, material: Material = null) -> void:
	if copies.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tinted
	mm.mesh = mesh
	mm.instance_count = copies.size()
	for i in copies.size():
		var where: Transform3D = copies[i][0]
		if tinted:
			mm.set_instance_color(i, copies[i][1])
		mm.set_instance_transform(i, where)
		var trunk: CollisionShape3D = null
		if copies[i][2] > 0.0:
			trunk = CollisionShape3D.new()
			trunk.shape = CylinderShape3D.new()
			trunk.shape.radius = copies[i][2]
			trunk.shape.height = 4.0
			_trunks.add_child(trunk)
		var tile := TownLayout.tile_at(where.origin)
		if not _decor.has(tile):
			_decor[tile] = []
		_decor[tile].append([mm, i, where, trunk])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _plant_grass() -> void:
	var clumps := FastNoiseLite.new()
	clumps.seed = 3
	clumps.frequency = 0.06
	var area := TownLayout.world_rect().grow(12)
	var chunks := {"grass": {}, "reed": {}, "flower": {}}
	for i in 36000:
		var x := _rng.randf_range(area.position.x, area.end.x)
		var z := _rng.randf_range(area.position.y, area.end.y)
		var river := TownLand.river_distance(x, z)
		var thick := clumps.get_noise_2d(x, z)
		var kind := "grass"
		var tints := GRASS_TINTS
		var size := _rng.randf_range(0.7, 1.25)
		if river < TownLand.RIVER_HALF + 1.6:
			# Reeds grow in beds along the waterline.
			if river < TownLand.RIVER_HALF - 0.5 or thick < -0.1 or TownLand.bridge_rect().grow(1.5).has_point(Vector2(x, z)):
				continue
			kind = "reed"
			tints = REED_TINTS
		elif river < TownLand.RIVER_HALF + TownLand.BANK or thick + _rng.randf_range(-0.45, 0.45) < 0.05 or Vector2(x, z).length() < 2.2 or CAVE_FLOOR.has_point(Vector2(x, z)):
			continue
		elif thick < 0.3 and _rng.randf() < 0.07:
			kind = "flower"
			tints = [PETALS[absi(int((x + 200) / 9.0) * 7 + int((z + 200) / 9.0) * 3) % PETALS.size()]] # Each patch has one colour.
		var chunk := Vector2i((Vector2(x, z) / CHUNK).floor())
		var where := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, 0, z))
		chunks[kind].get_or_add(chunk, []).append([where, tints[_rng.randi() % tints.size()].srgb_to_linear(), 0.0])
	var sway := ShaderMaterial.new()
	sway.shader = preload("res://scripts/tuft.gdshader")
	var meshes := {"grass": _tuft_mesh(9, 0.42, 0.035, 0.26), "reed": _tuft_mesh(8, 1.35, 0.05, 0.3), "flower": _flower_mesh()}
	for kind: String in chunks:
		for chunk: Vector2i in chunks[kind]:
			_scatter(meshes[kind], chunks[kind][chunk], true, false, sway)


## Tapering blades leaning out from one spot.
func _tuft_mesh(blades: int, tall: float, wide: float, spread: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + _rng.randf_range(-0.3, 0.3)) / blades)
		var side := out.cross(Vector3.UP) * wide
		var root := out * _rng.randf_range(0.02, spread * 0.6)
		var height := tall * _rng.randf_range(0.65, 1.0)
		var bend := root + out * spread * 0.35 + Vector3.UP * height * 0.6
		var tip := root + out * spread * _rng.randf_range(0.8, 1.4) + Vector3.UP * height
		_triangle(st, [root - side, root + side, bend + side * 0.7], [0.0, 0.0, 0.6])
		_triangle(st, [root - side, bend + side * 0.7, bend - side * 0.7], [0.0, 0.6, 0.6])
		_triangle(st, [bend - side * 0.7, bend + side * 0.7, tip], [0.6, 0.6, 1.0])
	return st.commit()


func _flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var middle := Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(0.2, 0.36), _rng.randf_range(-0.35, 0.35))
		for k in 5:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 5.0) * 0.1
			var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 0.8) / 5.0) * 0.1
			_triangle(st, [middle, middle + a + Vector3.UP * 0.03, middle + b + Vector3.UP * 0.03], [0.8, 1.0, 1.0], 1.0)
	return st.commit()


func _triangle(st: SurfaceTool, points: Array, heights: Array, petal := 0.0) -> void:
	for i in 3:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(petal, heights[i]))
		st.set_color(Color.WHITE)
		st.add_vertex(points[i])


func _plant_trees_and_rocks() -> void:
	var woods := FastNoiseLite.new()
	woods.seed = 14
	woods.frequency = 0.035
	var map := TownLayout.world_rect()
	var pieces := {}
	var add := func(piece: String, x: float, z: float, size: float, solid := 0.0) -> void:
		var where := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, -0.05 * size, z))
		pieces.get_or_add(piece, []).append([where, Color.WHITE, solid])
	var trees := ["pine_a", "pine_b", "pine_c", "pine_a", "pine_c", "oak", "dead_a", "dead_b"]
	# On the map: at most one tree or boulder to a tile, so building there clears it neatly.
	for tx in TownLayout.SIZE.x:
		for ty in TownLayout.SIZE.y:
			var at := TownLayout.tile_center(Vector2i(tx, ty))
			var x := at.x + _rng.randf_range(-0.7, 0.7)
			var z := at.z + _rng.randf_range(-0.7, 0.7)
			var river := TownLand.river_distance(x, z)
			var wood := woods.get_noise_2d(x, z)
			var clear := CLEARING.has_point(Vector2(x, z)) or TownLand.bridge_rect().grow_individual(9, 3, 9, 3).has_point(Vector2(x, z))
			if river < TownLand.RIVER_HALF + 0.7:
				if river > 1.5 and _rng.randf() < 0.3 and not clear: # Stones breaking the water.
					add.call("rock_" + ["a", "b", "c"][_rng.randi() % 3], x, z, _rng.randf_range(4, 8))
			elif not clear and river > TownLand.RIVER_HALF + 1.6 and wood + _rng.randf_range(-0.3, 0.3) > 0.24:
				add.call(trees[_rng.randi() % trees.size()], x, z, _rng.randf_range(3.8, 6.0), 0.45)
			elif not clear and _rng.randf() < (0.25 if TownLand.climb(Vector2i(tx, ty), 1) > 1.8 else 0.035):
				var size := _rng.randf_range(6, 11)
				add.call("rock_" + ["b", "c"][_rng.randi() % 2], x, z, size, size * 0.17)
			elif _rng.randf() < 0.16 and at.length() > 4.0:
				add.call("rock_" + ["a", "b", "c"][_rng.randi() % 3], x, z, _rng.randf_range(1.2, 3.0))
	# Beyond the map: thick woods, kept back on the south side so they don't block the camera.
	for i in 420:
		var x := _rng.randf_range(map.position.x - 34, map.end.x + 34)
		var z := _rng.randf_range(map.position.y - 8, map.end.y + 34)
		if map.grow_individual(8, 9, 8, 10).has_point(Vector2(x, z)) or TownLand.river_distance(x, z) < 9.0:
			continue
		for k in 4:
			var out := Vector2(_rng.randf_range(1.5, 4.5), 0).rotated(TAU * (k + _rng.randf() * 0.7) / 4)
			add.call(trees[_rng.randi() % 5], x + out.x, z + out.y, _rng.randf_range(4.5, 7.0))
	# Mountains along the north, with a gap for the river.
	var ridge := ["peak_b", "peak_a", "peak_c", "peak_b", "peak_a"]
	for i in 34:
		var x := (i / 2 - 8) * 11.0 + (i % 2) * 5.5
		var z := map.position.y - (17.0 if i % 2 else 25.0)
		if TownLand.river_distance(x, z) > 11.0:
			add.call(ridge[i % ridge.size()], x, z, _rng.randf_range(7.0, 10.0))
	# The river springs from behind the last of them.
	add.call("peak_a", TownLand.river_x(map.position.y - 36.0), map.position.y - 36.0, 13.0)
	wild.shader = preload("res://scripts/scenery.gdshader")
	wild.set_shader_parameter("grass", preload("res://assets/ground/grass.png"))
	wild.set_shader_parameter("rock", preload("res://assets/ground/rock.png"))
	for piece: String in pieces:
		var model: Node = load(TownLayout.PIECES % piece).instantiate()
		_scatter(Fx.meshes(model)[0].mesh, pieces[piece], false, true, wild)
		model.free()
