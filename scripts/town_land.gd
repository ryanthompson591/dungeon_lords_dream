class_name TownLand
## The country around the campfire: hills, the river and its bridge. It is the same in every game, so
## saved towns always fit it. Pure shape with no visuals: TownLayout reads it for the building
## rules and TownScenery draws it. World positions are in metres with the campfire at zero.

const TILE := 3.0

## Each hill is x, z, height and radius.
const HILLS: Array[Vector4] = [
	Vector4(-45, -14, 9.5, 12), Vector4(-52, 18, 6, 13), Vector4(-31, 36, 7, 13), Vector4(-3, 45, 5, 12),
	Vector4(-20, -11, 3.6, 9), Vector4(17, -13, 3.4, 8), Vector4(-15, 15, 3.0, 8), Vector4(15, 15, 2.8, 8),
	Vector4(-34, 3, 3.5, 9), Vector4(48, 6, 3.0, 9), Vector4(12, 33, 4.0, 10), Vector4(-14, 30, 3.5, 9),
	Vector4(56, -14, 10, 12), Vector4(55, 21, 6.5, 12), Vector4(41, 47, 8, 13),
]

const CAVE := Vector3(0, 0, -18.5) # The way into the dungeon, just off the north edge of the map.

const RIVER_HALF := 3.4 # From the middle to the waterline.
const BANK := 2.6
const WATER_LEVEL := -0.7
const RIVER_BED := -1.9

## Tiles from the campfire: a crossing that counts as road and costs nothing.
const BRIDGE := Rect2i(10, 1, 4, 1)
const BRIDGE_ARCH := 0.9
const STEEP_ROAD := 2.6 # Most a tile can rise from side to side.
const STEEP_BUILDING := 4.0

## The path to the burning town. It winds from near the campfire to beyond the south edge of the map.
const PATH_START := 5.0
const PATH_END := Vector3(-9, 0, 79.5) # Where the hero takes it: past the last tile that can be built on.
const PATH_HALF := 1.5

static var _bumps: FastNoiseLite


static func river_x(z: float) -> float:
	return 29.5 + 5.0 * cos((z - 3.0) / 14.0) - 25.0 * smoothstep(20.0, 75.0, z)


## Metres from the middle of the river, near enough.
static func river_distance(x: float, z: float) -> float:
	var lean := river_x(z + 0.5) - river_x(z - 0.5)
	return absf(x - river_x(z)) / sqrt(1.0 + lean * lean)


static func path_x(z: float) -> float:
	return PATH_END.x * smoothstep(8.0, 62.0, z) + 1.8 * sin((z - PATH_END.z) / 8.0)


## 1 on the path, fading to 0 at its edges and where it begins.
static func on_path(x: float, z: float) -> float:
	var lean := path_x(z + 0.5) - path_x(z - 0.5)
	var away := absf(x - path_x(z)) / sqrt(1.0 + lean * lean)
	return (1.0 - smoothstep(PATH_HALF * 0.6, PATH_HALF * 1.6, away)) * smoothstep(PATH_START, PATH_START + 4.0, z)


## The untouched ground, before any building levels it.
static func height(x: float, z: float) -> float:
	if _bumps == null:
		_bumps = FastNoiseLite.new()
		_bumps.seed = 5
		_bumps.frequency = 0.045
		_bumps.fractal_octaves = 2
	var h := 0.35 + 0.9 * _bumps.get_noise_2d(x, z)
	for hill in HILLS:
		var away := ((x - hill.x) * (x - hill.x) + (z - hill.y) * (z - hill.y)) / (hill.w * hill.w)
		if away < 6.0:
			h += hill.z * exp(-away)
	# Higher ground closes in around the edges of the map, less so to the south where the camera is.
	var edge := TownLayout.world_rect()
	var outside := maxf(maxf(edge.position.x - x, x - edge.end.x), edge.position.y - z)
	h += 7.0 * smoothstep(0.0, 32.0, outside) + 2.0 * smoothstep(0.0, 25.0, z - edge.end.y)
	# Level ground for the campfire and in front of the cave.
	h *= smoothstep(2.5, 9.0, Vector2(x, z).length())
	h *= smoothstep(7.0, 15.0, Vector2(x, z - CAVE.z + 0.5).length())
	return carve(h, river_distance(x, z))


## Cuts the river's valley into ground of height h.
static func carve(h: float, from_river: float) -> float:
	h = lerpf(0.15, h, smoothstep(RIVER_HALF + BANK, 17.0, from_river))
	return lerpf(RIVER_BED, h, smoothstep(RIVER_HALF - 1.6, RIVER_HALF + BANK, from_river))


## The top of the bridge's planks.
static func deck_height(x: float) -> float:
	var ends := bridge_rect()
	return 0.2 + BRIDGE_ARCH * sin(PI * clampf((x - ends.position.x) / ends.size.x, 0.0, 1.0))


static func bridge_rect() -> Rect2:
	return Rect2((Vector2(BRIDGE.position) - Vector2.ONE * 0.5) * TILE, Vector2(BRIDGE.size) * TILE)


static func is_bridge(tile: Vector2i) -> bool:
	return BRIDGE.has_point(tile - TownLayout.CAMPFIRE)


static func is_water(tile: Vector2i) -> bool:
	var at := TownLayout.tile_center(tile)
	return river_distance(at.x, at.z) < RIVER_HALF + 1.3


## How far the ground climbs across a square of tiles.
static func climb(corner: Vector2i, tiles: int) -> float:
	var low := INF
	var high := -INF
	var start := TownLayout.tile_center(corner) - Vector3(TILE, 0, TILE) / 2
	for x in tiles + 1:
		for y in tiles + 1:
			var h := height(start.x + x * TILE, start.z + y * TILE)
			low = minf(low, h)
			high = maxf(high, h)
	return high - low
