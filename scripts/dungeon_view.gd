class_name DungeonView
extends Node3D
## Builds the 3D dungeon from a DungeonLayout. The dream and the crawl both use this,
## so what the hero dreams is exactly what he walks through.

const TILE := 4.0 # Metres per map tile; matches the rock blocks.
const DOOR_HALF := 1.0
const EXIT_TILE := DungeonLayout.ENTRANCE.position + Vector2i(1, 2)
const TORCH_EVERY := 4 # Tiles between wall torches.
const LIGHT_REACH := 28.0 # Lights further than this from the hero are switched off.
const PIECES := "res://assets/props/%s.glb"
const STAIRS_OUT := 0.92 # How far from the middle of their tile stairs stand, towards the wall.
const SHAFT := Vector2(2.66, 1.26) # The opening in the floor for stairs down.
## The second level is built of brick, a little mossy, and lit more by mushrooms than by torches.
const DEEP_BRICK := Color(0.92, 1.0, 0.88)
const DEEP_PAVING := Color(0.86, 1.0, 0.84)
const MUSHROOMS_EVERY := 3
const FRAME_EVERY := 5 # Roughly how many straight tunnel tiles share one timber frame.

@export var with_collision := true
@export var with_torches := true
## Brick walls and paved floors instead of rock and earth. The dungeon's second level always has them.
@export var brick := false

var layout: DungeonLayout
var _lights: Array[OmniLight3D] = []
var _rock: TunnelMesh


## The world is centred on the middle of the cave mouth.
static func tile_center(tile: Vector2i) -> Vector3:
	var t := tile - DungeonLayout.ENTRANCE.get_center()
	return Vector3(t.x, 0, t.y) * TILE


static func tile_at(point: Vector3) -> Vector2i:
	return DungeonLayout.ENTRANCE.get_center() + Vector2i(roundi(point.x / TILE), roundi(point.z / TILE))


static func exit_point() -> Vector3:
	return Vector3(0, 0, TILE * 1.5)


## Where someone should walk next to get somewhere: straight there if nothing is in the way, and otherwise
## to the next tile. Paths is from DungeonLayout.paths_to.
static func way_to(walker: Node3D, goal: Vector3, paths: Dictionary) -> Vector3:
	var from := walker.global_position
	var aside := Hero._flat(goal - from).normalized().rotated(Vector3.UP, PI / 2) * 0.5
	var space := walker.get_world_3d().direct_space_state
	var clear := true
	for s: float in [-1.0, 1.0]:
		var ray := PhysicsRayQueryParameters3D.create(from + aside * s + Vector3.UP, goal + aside * s + Vector3.UP, 1)
		clear = clear and space.intersect_ray(ray).is_empty()
	if clear:
		return goal
	var here := tile_at(from)
	return tile_center(paths.get(here, here))


func build(new_layout: DungeonLayout) -> void:
	layout = new_layout
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_lights.clear()
	var open := layout.floor_tiles()
	var is_first := layout.number == 1
	var is_brick := brick or not is_first
	_rock = TunnelMesh.new("brick" if is_brick else "rock")
	add_child(_rock)
	for tile: Vector2i in open:
		if _has_torch(tile):
			_add_torch(tile)
		elif with_torches and not is_first and posmod(hash(tile), MUSHROOMS_EVERY) == 0:
			_add_mushrooms(tile)
		if not is_brick: # Brick needs no propping up.
			_add_timber(tile)
		if with_collision:
			for side in DungeonLayout.SIDES:
				if not layout.is_floor(tile + side):
					_wall_off(tile, side)
	if is_first: # The way out runs on south, out of sight.
		var way_out := EXIT_TILE + Vector2i.DOWN
		open.append_array([way_out, way_out + Vector2i.DOWN])
	var holes: Array[Rect2] = []
	for tile: Vector2i in layout.stairs():
		_add_stairs(tile, holes)
	_rock.build(open, DungeonLayout.ENTRANCE.get_center(), holes)
	if is_first:
		_furnish_cave_mouth()
	else:
		_rock.tint(DEEP_BRICK, DEEP_PAVING)
	if with_collision:
		_solid(tile_center(Vector2i(DungeonLayout.SIZE.x / 2, DungeonLayout.SIZE.y / 2)) + Vector3.DOWN * 0.5, Vector3(DungeonLayout.SIZE.x + 2, 0, DungeonLayout.SIZE.y + 2) * TILE + Vector3.UP)


## Sinks the rock between the camera and the hero, and lights only what is near him.
func focus(point: Vector3) -> void:
	_rock.focus(point)
	for l in _lights:
		l.visible = l.position.distance_to(point) < LIGHT_REACH


func lower_all_walls() -> void:
	_rock.lower_all()


func piece(piece_name: String, at: Vector3, turn := 0.0, parent: Node = self) -> Node3D:
	var n: Node3D = load(PIECES % piece_name).instantiate()
	n.position = at
	n.rotation.y = turn
	parent.add_child(n)
	return n


func _wall_off(tile: Vector2i, side: Vector2i) -> void:
	var at := tile_center(tile) + Vector3(side.x, 0, side.y) * TILE / 2
	var turn := 0.0 if side.x == 0 else PI / 2
	if tile == EXIT_TILE and side == Vector2i.DOWN and layout.is_mouth(tile):
		var length := TILE / 2 - DOOR_HALF
		for s: float in [-1.0, 1.0]:
			_solid(at + Vector3(s * (DOOR_HALF + length / 2), 2, 0), Vector3(length, 4, 1))
		_solid(at + Vector3(0, 2, 0.9), Vector3(4, 4, 1))
		return
	_solid(at + Vector3.UP * 2, Vector3(TILE, 4, 1), turn)


## Props up some of the straight stretches, and the way out.
func _add_timber(tile: Vector2i) -> void:
	if tile == EXIT_TILE and layout.is_mouth(tile):
		piece("timber_frame", tile_center(tile) + Vector3(0, 0, TILE / 2)).scale.x = 0.85
	var open := DungeonLayout.SIDES.filter(func(s: Vector2i) -> bool: return layout.is_floor(tile + s))
	if open.size() != 2 or open[0] != -open[1] or posmod(hash(tile), FRAME_EVERY) != 0 or layout.things.has(tile):
		return
	piece("timber_frame", tile_center(tile), PI / 2 if open[0].x != 0 else 0.0)


func _has_torch(tile: Vector2i) -> bool:
	var every := TORCH_EVERY * (1 if layout.number == 1 else 2)
	return with_torches and not layout.is_floor(tile + Vector2i.UP) and posmod(tile.x + tile.y * 2, every) == 0 \
			and not DungeonLayout.is_stairs(layout.things.get(tile, ""))


## In a corner by a wall, giving a little light of their own.
func _add_mushrooms(tile: Vector2i) -> void:
	if layout.things.has(tile):
		return
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(tile)
	for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		if layout.is_floor(tile + side):
			continue
		var out := Vector3(side.x, 0, side.y)
		var at := tile_center(tile) + out * 1.2 + out.cross(Vector3.UP) * luck.randf_range(-1.1, 1.1)
		piece("mushrooms", at, luck.randf() * TAU).scale = Vector3.ONE * luck.randf_range(1.0, 1.7)
		var glow := OmniLight3D.new()
		glow.position = at + Vector3(0, 0.9, 0) - out * 0.4
		glow.light_color = Color("5fe8b8")
		glow.light_energy = 1.1
		glow.omni_range = 4.5
		add_child(glow)
		_lights.append(glow)
		return


## Where stairs stand: along a wall if there is one, so that there is room to pass. Returns [position, turn].
func stairs_spot(tile: Vector2i) -> Array:
	var against := Vector2i.UP
	for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		if not layout.is_floor(tile + side):
			against = side
			break
	return [tile_center(tile) + Vector3(against.x, 0, against.y) * STAIRS_OUT, atan2(-against.x, -against.y)]


## Where someone stands who has just come by these stairs.
func beside_stairs(tile: Vector2i) -> Vector3:
	var spot := stairs_spot(tile)
	return spot[0] + Vector3(0, 0, 1.35).rotated(Vector3.UP, spot[1])


func _add_stairs(tile: Vector2i, holes: Array[Rect2]) -> void:
	var goes_down: bool = layout.things[tile] == DungeonLayout.STAIRS_DOWN
	var spot := stairs_spot(tile)
	var at: Vector3 = spot[0]
	piece(layout.things[tile], at, spot[1])
	if goes_down:
		var size := SHAFT if is_zero_approx(sin(spot[1])) else Vector2(SHAFT.y, SHAFT.x)
		holes.append(Rect2(Vector2(at.x, at.z) - size / 2, size))
	if with_collision: # Low enough beside a shaft for bolts to fly over, and high enough for monsters to see they must go around.
		var height := 1.05 if goes_down else 2.2
		_solid(at + Vector3(0, height / 2, 0), Vector3(2.7, height, 1.2), spot[1])
	if with_torches: # A gleam from the level below, or torchlight from the one above.
		var gleam := OmniLight3D.new()
		gleam.position = at + (Vector3(0.9, -0.7, 0) if goes_down else Vector3(-0.8, 2.9, 0.2)).rotated(Vector3.UP, spot[1])
		gleam.light_color = Color("5fe8b8") if goes_down else Color("ffb867")
		gleam.light_energy = 0.8 if goes_down else 2.8
		gleam.omni_range = 3.0 if goes_down else 5.0
		add_child(gleam)
		_lights.append(gleam)


func _add_torch(tile: Vector2i) -> void:
	var at := tile_center(tile) + Vector3(0, 1.3, -TILE / 2 + 0.42)
	piece("torch", at).scale = Vector3.ONE * 1.25
	var fire := Fx.flame(1.2)
	fire.position = at + Vector3(0, 0.72, 0.37)
	add_child(fire)
	var light := TorchLight.new()
	light.position = at + Vector3(0, 1.1, 0.9)
	add_child(light)
	_lights.append(light)


## Where a chest stands: against a wall if it can, so it doesn't block the tunnel.
## Returns [position, turn].
func chest_spot(tile: Vector2i) -> Array:
	for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		if not layout.is_floor(tile + side):
			return [tile_center(tile) + Vector3(side.x, 0, side.y) * 0.95, atan2(-side.x, -side.y)]
	return [tile_center(tile), 0.0]


## Where the sacrifice altar stands: against the north wall of the cave mouth if it can, out of the way of the tunnels.
## Returns [position, turn].
func altar_spot() -> Array:
	var mouth := DungeonLayout.ENTRANCE
	for spot: Array in [[Vector2i(0, 0), Vector2i.UP], [Vector2i(2, 0), Vector2i.UP], [Vector2i(1, 0), Vector2i.UP], [Vector2i(0, 1), Vector2i.LEFT], [Vector2i(2, 1), Vector2i.RIGHT], [Vector2i(0, 2), Vector2i.LEFT], [Vector2i(2, 2), Vector2i.RIGHT]]:
		var tile: Vector2i = mouth.position + spot[0]
		var side: Vector2i = spot[1]
		if not layout.is_floor(tile + side):
			return [tile_center(tile) + Vector3(side.x, 0, side.y) * 0.85, atan2(-side.x, -side.y)]
	return [tile_center(mouth.position) + Vector3(-1, 0, -1), 0.7]


func _furnish_cave_mouth() -> void:
	var spot := altar_spot()
	piece("altar", spot[0], spot[1])
	if with_collision:
		_solid(spot[0] + Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 1.2), spot[1])
	var glow := OmniLight3D.new()
	glow.position = spot[0] + Vector3(0, 1.7, 0) + Vector3(0, 0, 0.7).rotated(Vector3.UP, spot[1])
	glow.light_color = Color("b070ff")
	glow.light_energy = 1.6
	glow.omni_range = 4.5
	add_child(glow)
	# What is left of whoever found the cave first.
	piece("bones", tile_center(DungeonLayout.ENTRANCE.position + Vector2i(0, 2)) + Vector3(-0.6, 0.02, 0.4), 0.5).scale = Vector3.ONE * 1.3


func _solid(at: Vector3, size: Vector3, turn := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	body.rotation.y = turn
	add_child(body)
