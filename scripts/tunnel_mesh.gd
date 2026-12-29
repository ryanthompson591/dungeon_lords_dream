class_name TunnelMesh
extends Node3D
## Draws tunnels for a set of open map tiles, carved from rock or built of brick. It only draws; collision is
## DungeonView's job. They come in blocks centred on the corners where four tiles meet (see tools/art/tunnels.py and
## tools/art/bricks.py).

const TILE := 4.0
const ROCK_HEIGHT := 2.4
const SHADER := preload("res://assets/tunnels/rock.gdshader")
const FOLDER := "res://assets/tunnels/"
## What each look is made of: its blocks, the pictures for its walls and its floor, and how the shader lays them.
const LOOKS := {
	"rock": {"blocks": "blocks", "wall": "rock", "floor": "earth", "shader": {}},
	"brick": {"blocks": "bricks", "wall": "clay", "floor": "paving", "shader": {"scale": 0.25, "top_earth": 0.0, "mottle": 0.0, "top_tint": Color(0.34, 0.36, 0.42)}},
}
const CORNERS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
const SINK_TIME := 0.25
const RING := 2 # Sculpted rock kept around the tunnels, in tiles.
const BEYOND := 8 # Plain rock around that, further than the camera can see.

static var _blocks := {} # Look -> name -> mesh.

const MOST_HOLES := 16 # As in the shader.

var material := ShaderMaterial.new()
var _look: String
var _holed: ShaderMaterial # The same, for the few blocks with openings in their floor.
var _sink_from := INF
var _sink_tween: Tween


func _init(look := "rock") -> void:
	_look = look
	var made_of: Dictionary = LOOKS[look]
	material.shader = SHADER
	for map: String in ["color", "normal"]:
		material.set_shader_parameter("rock_" + map, load(FOLDER + "%s_%s.png" % [made_of.wall, map]))
		material.set_shader_parameter("earth_" + map, load(FOLDER + "%s_%s.png" % [made_of.floor, map]))
	for key: String in made_of.shader:
		material.set_shader_parameter(key, made_of.shader[key])
	if not _blocks.has(look):
		_blocks[look] = {}
		var source: Node = load(FOLDER + made_of.blocks + ".glb").instantiate()
		for b: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			_blocks[look][String(b.name)] = b.mesh
		source.free()


## Colors the rock and the earth.
func tint(rock: Color, earth: Color) -> void:
	for m: ShaderMaterial in [material, _holed]:
		m.set_shader_parameter("rock_tint", rock)
		m.set_shader_parameter("earth_tint", earth)


func _cut_holes(holes: Array[Rect2]) -> void:
	_holed = material.duplicate()
	var cut := PackedVector4Array()
	for h in holes.slice(0, MOST_HOLES):
		cut.append(Vector4(h.get_center().x, h.get_center().y, h.size.x / 2, h.size.y / 2))
	_holed.set_shader_parameter("holes", cut.size())
	cut.resize(MOST_HOLES)
	_holed.set_shader_parameter("hole", cut)


## open_tiles are map coordinates; the middle of the origin tile ends up at this node's position. Holes are openings in the
## floor, in metres, x and z.
func build(open_tiles: Array, origin: Vector2i, holes: Array[Rect2] = []) -> void:
	_cut_holes(holes)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var open := {}
	for t: Vector2i in open_tiles:
		open[t] = true
	var corners := {}
	var bounds := Rect2i(origin, Vector2i.ONE)
	for t: Vector2i in open_tiles:
		bounds = bounds.merge(Rect2i(t, Vector2i.ONE))
		for x in range(0, 2):
			for y in range(0, 2):
				corners[t + Vector2i(x, y)] = true
	# Some solid rock all round, so the edge of the carved part isn't seen.
	for c: Vector2i in corners.keys():
		for x in range(-RING, RING + 1):
			for y in range(-RING, RING + 1):
				corners[c + Vector2i(x, y)] = true
	_fill_beyond(corners, bounds.grow(BEYOND), origin)
	for c: Vector2i in corners:
		var mask := 0
		for i in 4:
			if open.has(c + CORNERS[i]):
				mask |= 1 << i
		var block := MeshInstance3D.new()
		block.mesh = _blocks[_look]["block_%d_%d_%d" % [mask, posmod(c.x, 2), posmod(c.y, 2)]]
		var middle := Vector2(c.x - origin.x - 0.5, c.y - origin.y - 0.5) * TILE
		var around := Rect2(middle - Vector2.ONE * TILE / 2, Vector2.ONE * TILE)
		block.material_override = _holed if holes.any(around.intersects) else material
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # Dear, and barely seen from above.
		block.position = Vector3(c.x - origin.x - 0.5, 0, c.y - origin.y - 0.5) * TILE
		add_child(block)


func _fill_beyond(taken: Dictionary, bounds: Rect2i, origin: Vector2i) -> void:
	var spots: Array[Vector2i] = []
	for x in range(bounds.position.x, bounds.end.x + 1):
		for y in range(bounds.position.y, bounds.end.y + 1):
			if not taken.has(Vector2i(x, y)):
				spots.append(Vector2i(x, y))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _plain_top()
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(spots[i].x - origin.x - 0.5, 0, spots[i].y - origin.y - 0.5) * TILE))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## A flat square of rock top, finely divided so that it can sink along with the rest.
static func _plain_top() -> Mesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * TILE
	plane.subdivide_depth = 7
	plane.center_offset.y = ROCK_HEIGHT
	var arrays := plane.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color(0.95, 0, 1))
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Sinks the rock between the camera and a point, so whoever stands there stays in view.
func focus(point: Vector3) -> void:
	# Snap to tile rows, so that the rock doesn't ripple with every step.
	var line := roundf(point.z / TILE) * TILE + 1.0
	if line == _sink_from:
		return
	var from := _sink_from if is_finite(_sink_from) else line + TILE
	_sink_from = line
	if _sink_tween:
		_sink_tween.kill()
	_sink_tween = create_tween()
	_sink_tween.tween_method(_set_sink, from, line, SINK_TIME)


## Sinks all of it, for looking at the whole map from above.
func lower_all() -> void:
	_sink_from = -INF
	_set_sink(-100000.0)


func _set_sink(line: float) -> void:
	for m: ShaderMaterial in [material, _holed]:
		m.set_shader_parameter("sink_from", line)
