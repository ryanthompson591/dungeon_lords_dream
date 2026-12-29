class_name RaidView
extends OutdoorView
## Draws the far bank at night from a RaidMap: the river and the bridge the hero came by, the road, and the raiders' tents,
## torches and campfires.

const TENT_SIZE := 1.15
const TORCH_TOP := 2.3
const BRIDGE_END := 5.2 # How far south of the middle of the arrival the bridge begins, where the bank drops.


func build(new_layout: DungeonLayout) -> void:
	layout = new_layout
	var map := layout as RaidMap
	_rng.seed = 12
	paved = false
	kinds_of_tree = ["pine_a", "pine_b", "pine_c", "oak", "oak", "pine_a"]
	_lay_ground(map)
	_fence_in()
	_add_river()
	_add_bridge()
	for tile in map.tents:
		var at := tile_center(tile) + Vector3(0.5, 0, 0.5) * TILE
		_stand("tent", at, TENT_SIZE, _rng.randf_range(-0.2, 0.2))
	for tile in map.torches:
		var at := tile_center(tile)
		_stand("torch", at, 1.0, _rng.randf() * TAU)
		_add_flame(at + Vector3.UP * TORCH_TOP, 0.9)
		_add_firelight(at + Vector3.UP * (TORCH_TOP + 0.6), 4.0, 10.0)
	for tile in map.fires:
		var at := tile_center(tile)
		_stand("campfire", at, 1.2, _rng.randf() * TAU)
		_add_flame(at + Vector3.UP * 0.7, 2.0)
		_add_firelight(at + Vector3.UP * 1.8, 5.0, 12.0)
	for tile in map.junk:
		_add_junk(tile)
	_plant_woods(map)
	_draw_many(_flames, preload("res://scripts/fire.gdshader"))
	_add_embers()
	_embers.amount = 24 # Only from the campfires.


func _stand(model: String, at: Vector3, size: float, turn: float) -> void:
	var n: Node3D = load("res://assets/town/%s.glb" % model).instantiate()
	n.position = at
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	add_child(n)


# --- The river ---------------------------------------------------------------

## The middle of the river, which runs straight across from west to east.
static func river_z() -> float:
	return BRIDGE_END + TownLand.RIVER_HALF + TownLand.BANK


func _river_edges() -> Vector2:
	return Vector2(TownLand.RIVER_HALF, TownLand.RIVER_HALF + TownLand.BANK)


## Flat, but for the river's bed. The colours are as in town_scenery.gd.
func _ground_piece(first: Vector2i) -> Mesh:
	var start := tile_center(first) - Vector3(1, 0, 1) * TILE / 2
	var side := int(CHUNK * TILE)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in side + 1:
		for x in side + 1:
			var from_river := absf(start.z + z - river_z())
			st.set_color(Color(0.45, 0.2, minf(from_river / 20.0, 1.0), 0.0))
			st.add_vertex(start + Vector3(x, _bank_height(from_river), z))
	for z in side:
		for x in side:
			var a := z * (side + 1) + x
			for k: int in [a, a + 1, a + side + 1, a + 1, a + side + 2, a + side + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


static func _bank_height(from_river: float) -> float:
	return lerpf(TownLand.RIVER_BED, 0.0, smoothstep(TownLand.RIVER_HALF - 1.6, TownLand.RIVER_HALF + TownLand.BANK, from_river))


func _add_river() -> void:
	var wide := (layout as RaidMap).area.grow(WOODS)
	var from := tile_center(wide.position).x
	var to := tile_center(wide.end).x
	var half := TownLand.RIVER_HALF + 1.0 # The edges are hidden under the banks.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for x: float in [from, to]:
		for side: float in [1.0, -1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(side / 2 + 0.5, x - from))
			st.add_vertex(Vector3(x, TownLand.WATER_LEVEL, river_z() + side * half))
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	water.material_override = TownScenery.water_paint(half * 2)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## The town's own bridge, seen from its other end.
func _add_bridge() -> void:
	var area := TownLand.bridge_rect()
	var holder := Node3D.new()
	holder.rotation.y = -PI / 2 # Its length, from west to east, runs south.
	holder.position = Vector3(area.get_center().y, 0, BRIDGE_END - area.position.x)
	holder.add_child(TownScenery.bridge())
	add_child(holder)
