class_name DungeonView
extends Node3D
## Builds the 3D dungeon from a DungeonLayout. The dream and the crawl both use this,
## so what the hero dreams is exactly what he walks through.

const TILE := 4.0 # Metres per map tile; matches the wall and floor models.
const DOOR_HALF := 1.0
const CUT := 0.14 # Height scale of walls lowered so the camera can see past them.
const LIGHT_REACH := 36.0 # Lights further than this from the hero are switched off.
const PIECES := "res://assets/dungeon/%s.glb"

@export var with_collision := true
@export var with_torches := true

var layout: DungeonLayout
var _cuttable: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _cut_across := INF
var _cut_along := INF


## The world is centred on the middle of the cave mouth.
static func tile_center(tile: Vector2i) -> Vector3:
	var t := tile - DungeonLayout.ENTRANCE.get_center()
	return Vector3(t.x, 0, t.y) * TILE


static func tile_at(point: Vector3) -> Vector2i:
	return DungeonLayout.ENTRANCE.get_center() + Vector2i(roundi(point.x / TILE), roundi(point.z / TILE))


static func rect_center(rect: Rect2i) -> Vector3:
	return (tile_center(rect.position) + tile_center(rect.end - Vector2i.ONE)) / 2.0


static func exit_point() -> Vector3:
	return Vector3(0, 0, TILE * 1.5)


func build(new_layout: DungeonLayout) -> void:
	layout = new_layout
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_cuttable.clear()
	_lights.clear()
	_cut_across = INF
	_cut_along = INF
	var corners := {} # Corner point -> which of its four sides have a wall.
	for tile: Vector2i in layout.floor_tiles():
		var region := layout.region_at(tile)
		var rough := region <= 0 # Tunnels and the cave mouth are bare earth.
		piece("floor_dirt_large" if rough else "floor_tile_large", tile_center(tile), (hash(tile) % 4) * PI / 2)
		for side in DungeonLayout.SIDES:
			var other := tile + side
			var other_region := layout.region_at(other)
			if other_region == region:
				continue
			# A boundary between two floors is built once, by the tile above or left of it.
			if other_region != DungeonLayout.SOLID and side in [Vector2i.UP, Vector2i.LEFT]:
				continue
			_build_wall(tile, side)
			var middle := Vector2(tile) + Vector2(side) / 2
			var along := Vector2(side.y, side.x).abs() / 2
			for s: float in [-1.0, 1.0]:
				var corner := middle + along * s
				if not corners.has(corner):
					corners[corner] = {}
				corners[corner][along * -s] = true
	for c: Vector2 in corners:
		# Straight runs of wall don't need a pillar.
		var arms: Array = corners[c].keys()
		if arms.size() == 2 and arms[0] == -arms[1]:
			continue
		var at := Vector3(c.x - DungeonLayout.ENTRANCE.get_center().x, 0, c.y - DungeonLayout.ENTRANCE.get_center().y) * TILE
		var pillar := piece("pillar", at)
		pillar.scale = Vector3(0.8, 1, 0.8)
		_cuttable.append({"node": pillar, "z": at.z, "across": true})
	for i in layout.rooms.size():
		_furnish(i)
	if with_collision:
		_solid(tile_center(Vector2i(DungeonLayout.SIZE.x / 2, DungeonLayout.SIZE.y / 2)) + Vector3.DOWN * 0.5, Vector3(DungeonLayout.SIZE.x + 2, 0, DungeonLayout.SIZE.y + 2) * TILE + Vector3.UP)


## Lowers walls between the camera and the hero, and lights only what is near him.
func focus(point: Vector3) -> void:
	var tile := tile_at(point)
	var region := layout.region_at(tile)
	if region != DungeonLayout.SOLID:
		var rect: Rect2i = layout.rooms[region].rect if region >= 0 else Rect2i(tile, Vector2i.ONE)
		var middle := rect_center(rect).z
		_cut(middle, middle + rect.size.y * TILE / 2)
	for l in _lights:
		l.visible = l.position.distance_to(point) < LIGHT_REACH


func lower_all_walls() -> void:
	_cut(-INF, -INF, false)


func piece(piece_name: String, at: Vector3, turn := 0.0, parent: Node = self) -> Node3D:
	var n: Node3D = load(PIECES % piece_name).instantiate()
	n.position = at
	n.rotation.y = turn
	parent.add_child(n)
	return n


## Walls across the view are lowered south of one line, side walls south of another.
func _cut(across: float, along: float, animate := true) -> void:
	if across == _cut_across and along == _cut_along:
		return
	_cut_across = across
	_cut_along = along
	for w in _cuttable:
		var lowered: bool = w.z > (across if w.across else along)
		if w.get("lowered", false) == lowered:
			continue
		w.lowered = lowered
		if w.has("low"):
			w.node.visible = not lowered
			w.low.visible = lowered
		elif animate:
			create_tween().tween_property(w.node, "scale:y", CUT if lowered else 1.0, 0.25)
		else:
			w.node.scale.y = CUT if lowered else 1.0


func _build_wall(tile: Vector2i, side: Vector2i) -> void:
	var at := tile_center(tile) + Vector3(side.x, 0, side.y) * TILE / 2
	var across := side.x == 0
	var turn := 0.0 if across else PI / 2
	var is_exit := tile == DungeonLayout.ENTRANCE.end - Vector2i(2, 1) and side == Vector2i.DOWN
	if is_exit or layout.is_open(tile, tile + side):
		_build_doorway(at, turn, across)
		if with_collision:
			var length := TILE / 2 - DOOR_HALF
			for s: float in [-1.0, 1.0]:
				_solid(at + Vector3(s * (DOOR_HALF + length / 2), 2, 0).rotated(Vector3.UP, turn), Vector3(length, 4, 1), turn)
			if is_exit:
				_solid(at + Vector3(0, 2, 0.9), Vector3(4, 4, 1))
		return
	var wall := piece("wall_cracked" if hash([tile, side]) % 6 == 0 else "wall", at, turn)
	_cuttable.append({"node": wall, "z": at.z, "across": across})
	if with_collision:
		_solid(at + Vector3.UP * 2, Vector3(TILE, 4, 1), turn)


func _build_doorway(at: Vector3, turn: float, across: bool) -> void:
	var arch := piece("wall_doorway", at, turn)
	arch.find_child("wall_doorway_door", true, false).visible = false
	# Squashing an arch would block the view of the gap, so swap in two low stubs instead.
	var low := Node3D.new()
	low.position = at
	low.rotation.y = turn
	low.visible = false
	add_child(low)
	var stub := TILE / 2 - DOOR_HALF
	for s: float in [-1.0, 1.0]:
		var w := piece("wall", Vector3(s * (DOOR_HALF + stub / 2), 0, 0), 0.0, low)
		w.scale = Vector3(stub / TILE, CUT, 1)
	_cuttable.append({"node": arch, "low": low, "z": at.z, "across": across})


func _furnish(index: int) -> void:
	var rect: Rect2i = layout.rooms[index].rect
	var size := rect.size.x
	if with_torches:
		# Torches along the back wall, skipping doorways.
		for x in range(rect.position.x, rect.end.x):
			var tile := Vector2i(x, rect.position.y)
			if (x - rect.position.x) % 2 == 0 and not layout.is_open(tile, tile + Vector2i.UP):
				var at := tile_center(tile) + Vector3(0, 2.1, -TILE / 2 + 0.5)
				piece("torch_mounted", at)
				var fire := Fx.flame(1.3)
				fire.position = at + Vector3(0, 0.75, 0.4)
				add_child(fire)
		var light := OmniLight3D.new()
		light.position = rect_center(rect) + Vector3(0, 3.6, -size * 0.9)
		light.light_color = Color("ffb066")
		light.light_energy = 1.5
		light.omni_range = 3.0 + size * 2.9
		light.omni_attenuation = 0.8
		add_child(light)
		_lights.append(light)
	# Clutter tucked into the back corners, clear of any doorway.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(rect)
	var clutter := ["barrel_large", "crates_stacked", "keg", "barrel_small", "trunk_medium_A"]
	for s: int in [-1, 1]:
		var tile := Vector2i(rect.position.x if s < 0 else rect.end.x - 1, rect.position.y)
		if rng.randf() > 0.75 or layout.is_open(tile, tile + Vector2i.UP) or layout.is_open(tile, tile + Vector2i(s, 0)):
			continue
		var at := tile_center(tile) + Vector3(s * 0.75, 0, -0.75)
		piece(clutter[rng.randi() % clutter.size()], at, rng.randf_range(-0.3, 0.3)).scale = Vector3.ONE * 0.8
		if with_collision:
			_solid(at + Vector3.UP, Vector3(1.4, 2, 1.4))


func _solid(at: Vector3, size: Vector3, turn := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	body.rotation.y = turn
	add_child(body)
