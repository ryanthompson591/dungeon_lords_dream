class_name DungeonView
extends Node3D
## Builds the 3D dungeon from a DungeonLayout. The dream and the crawl both use this,
## so what the hero dreams is exactly what he walks through.

const CELL := 12.0 # Room size in metres: three 4 m floor tiles.
const WALL := 4.0
const DOOR_HALF := 1.0
const CUT := 0.14 # Height scale of walls lowered so the camera can see past them.

const PIECES := "res://assets/dungeon/%s.glb"

@export var with_collision := true
@export var with_lights := true

var layout: DungeonLayout
var _cuttable: Array[Dictionary] = []
var _cut_below := INF


static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - DungeonLayout.ENTRANCE.x, 0, cell.y - DungeonLayout.ENTRANCE.y) * CELL


static func cell_at(point: Vector3) -> Vector2i:
	return DungeonLayout.ENTRANCE + Vector2i(roundi(point.x / CELL), roundi(point.z / CELL))


func build(new_layout: DungeonLayout) -> void:
	layout = new_layout
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_cuttable.clear()
	var corners := {}
	for cell in layout.cells():
		_build_room(cell)
		for side in DungeonLayout.SIDES:
			var open := layout.has_cell(cell + side)
			# A shared wall is built once, by the room to its north or west.
			if not open or side in [Vector2i.DOWN, Vector2i.RIGHT]:
				_build_wall(cell, side, open)
		for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			corners[Vector2(cell) + c] = true
	for c: Vector2 in corners:
		var at := Vector3(c.x - DungeonLayout.ENTRANCE.x, 0, c.y - DungeonLayout.ENTRANCE.y) * CELL
		var pillar := piece("pillar", at)
		_cuttable.append({"node": pillar, "z": at.z})
	_apply_cut(false)


## Lowers every wall south of this z, so the fixed camera sees into the room.
func cut_walls_below(z: float, animate := true) -> void:
	if is_equal_approx(z, _cut_below):
		return
	_cut_below = z
	_apply_cut(animate)


func piece(piece_name: String, at: Vector3, turn := 0.0, parent: Node = self) -> Node3D:
	var n: Node3D = load(PIECES % piece_name).instantiate()
	n.position = at
	n.rotation.y = turn
	parent.add_child(n)
	return n


func _apply_cut(animate: bool) -> void:
	for w in _cuttable:
		var lowered: bool = w.z > _cut_below
		if w.has("low"):
			w.node.visible = not lowered
			w.low.visible = lowered
			continue
		var target := CUT if lowered else 1.0
		if animate:
			create_tween().tween_property(w.node, "scale:y", target, 0.25)
		else:
			w.node.scale.y = target


func _build_room(cell: Vector2i) -> void:
	var center := cell_center(cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell)
	for x in 3:
		for z in 3:
			var at := center + Vector3((x - 1) * 4, 0, (z - 1) * 4)
			var tile := "floor_dirt_large" if cell == DungeonLayout.ENTRANCE else "floor_tile_large"
			piece(tile, at, rng.randi_range(0, 3) * PI / 2)
	if with_collision:
		_solid(center + Vector3(0, -0.5, 0), Vector3(CELL, 1, CELL))
	# Torches on the back wall, either side of any doorway.
	for x: float in [-4.0, 4.0]:
		var at := center + Vector3(x, 2.1, -CELL / 2 + 0.5)
		piece("torch_mounted", at)
		var fire := Fx.flame(1.3)
		fire.position = at + Vector3(0, 0.75, 0.4)
		add_child(fire)
	if with_lights:
		var light := OmniLight3D.new()
		light.position = center + Vector3(0, 3.6, -3.2)
		light.light_color = Color("ffb066")
		light.light_energy = 1.5
		light.omni_range = 11.0
		light.omni_attenuation = 0.8
		add_child(light)
	# Clutter in the back corners, clear of the doors.
	var clutter := ["barrel_large", "crates_stacked", "keg", "barrel_small", "trunk_medium_A"]
	for x: float in [-4.4, 4.4]:
		if rng.randf() < 0.75:
			var at := center + Vector3(x, 0, -4.3)
			piece(clutter[rng.randi() % clutter.size()], at, rng.randf_range(-0.3, 0.3))
			if with_collision:
				_solid(at + Vector3.UP, Vector3(1.7, 2, 1.7))


func _build_wall(cell: Vector2i, side: Vector2i, open: bool) -> void:
	var center := cell_center(cell) + Vector3(side.x, 0, side.y) * CELL / 2
	var turn := 0.0 if side.x == 0 else PI / 2
	# Walls across the view are lowered by their own z; side walls go with their room.
	var z := center.z if side.x == 0 else center.z - CELL / 2 + 0.1
	var is_exit := cell == DungeonLayout.ENTRANCE and side == Vector2i.DOWN
	for i: int in [-1, 0, 1]:
		var along := Vector3(i * WALL, 0, 0).rotated(Vector3.UP, turn)
		if i == 0 and (open or is_exit):
			_build_doorway(center, turn, z)
			continue
		var wall := piece("wall_cracked" if hash([cell, side, i]) % 5 == 0 else "wall", center + along, turn)
		_cuttable.append({"node": wall, "z": z})
	if not with_collision:
		return
	if open or is_exit:
		var length := CELL / 2 - DOOR_HALF
		for s: float in [-1.0, 1.0]:
			var along := Vector3(s * (DOOR_HALF + length / 2), 2, 0).rotated(Vector3.UP, turn)
			_solid(center + along, Vector3(length, 4, 1), turn)
		if is_exit:
			_solid(center + Vector3(0, 2, 0.9), Vector3(4, 4, 1))
	else:
		_solid(center + Vector3(0, 2, 0), Vector3(CELL, 4, 1), turn)


func _build_doorway(center: Vector3, turn: float, z: float) -> void:
	var arch := piece("wall_doorway", center, turn)
	arch.find_child("wall_doorway_door", true, false).visible = false
	# Squashing an arch would block the view of the gap, so swap in two low stubs instead.
	var low := Node3D.new()
	low.position = center
	low.rotation.y = turn
	add_child(low)
	var stub := WALL / 2 - DOOR_HALF
	for s: float in [-1.0, 1.0]:
		var w := piece("wall", Vector3(s * (DOOR_HALF + stub / 2), 0, 0), 0.0, low)
		w.scale = Vector3(stub / WALL, CUT, 1)
	_cuttable.append({"node": arch, "low": low, "z": z})


func _solid(at: Vector3, size: Vector3, turn := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	body.rotation.y = turn
	add_child(body)
