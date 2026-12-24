class_name DungeonLayout
extends RefCounted
## The dungeon as the hero dreamed it: rooms of any size on a big map, joined by dug tunnels.
## Pure rules with no visuals, shared by the dream (editing) and the crawl (playing).

const SIZE := Vector2i(31, 20)
const ENTRANCE := Rect2i(14, 17, 3, 3)
const ENTRANCE_KIND := "entrance"
const TREASURE := "treasure"
const MIN_ROOM := 3
const MAX_ROOM := 6

## What a room can hold. Danger makes chests richer; gold and reverie are earned per monster.
const MONSTERS := {
	"skeleton": {"name": "Skeletons", "danger": 1, "gold": 5, "reverie": 1},
	"warrior": {"name": "Warriors", "danger": 3, "gold": 12, "reverie": 3},
	"mage": {"name": "Mages", "danger": 2, "gold": 8, "reverie": 2},
}
const MONSTERS_BY_SIZE := {3: 1, 4: 2, 5: 3, 6: 4}
const CHESTS_BY_SIZE := {3: 1, 4: 1, 5: 2, 6: 3}
const CHEST_BASE_GOLD := 10
const CHEST_GOLD_PER_DANGER := 8

const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## What region_at() returns for tiles that aren't in a room. The cave mouth is room 0.
const SOLID := -1
const TUNNEL := -2

var rooms: Array[Dictionary] = [{"rect": ENTRANCE, "kind": ENTRANCE_KIND}]
var tunnels := {} # Vector2i -> true
var doors := {} # edge() -> true

var _regions := {} # Vector2i -> index in rooms


func _init() -> void:
	_index_rooms()


# --- Reading the map ---------------------------------------------------------

func region_at(tile: Vector2i) -> int:
	if _regions.has(tile):
		return _regions[tile]
	return TUNNEL if tunnels.has(tile) else SOLID


func is_floor(tile: Vector2i) -> bool:
	return region_at(tile) != SOLID


## The key for the boundary between two neighbouring tiles.
static func edge(a: Vector2i, b: Vector2i) -> Vector4i:
	return Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)


## Can you walk between these neighbouring tiles?
func is_open(a: Vector2i, b: Vector2i) -> bool:
	var ra := region_at(a)
	var rb := region_at(b)
	if ra == SOLID or rb == SOLID:
		return false
	return ra == rb or doors.has(edge(a, b))


func floor_tiles() -> Array:
	return _regions.keys() + tunnels.keys()


func room_count() -> int:
	return rooms.size() - 1


## Every tile that can reach `goal`, each mapped to its next step along a shortest path.
func paths_to(goal: Vector2i) -> Dictionary:
	if not is_floor(goal):
		return {}
	var next := {goal: goal}
	var queue: Array[Vector2i] = [goal]
	var i := 0
	while i < queue.size():
		var tile := queue[i]
		i += 1
		for side in SIDES:
			var n := tile + side
			if not next.has(n) and is_open(tile, n):
				next[n] = tile
				queue.append(n)
	return next


func unreachable_rooms() -> Array[int]:
	var reached := paths_to(ENTRANCE.get_center())
	var out: Array[int] = []
	for i in rooms.size():
		if not reached.has(rooms[i].rect.position):
			out.append(i)
	return out


func monster_count(room: Dictionary) -> int:
	return MONSTERS_BY_SIZE[room.rect.size.x] if MONSTERS.has(room.kind) else 0


func chest_count(room: Dictionary) -> int:
	return CHESTS_BY_SIZE[room.rect.size.x] if room.kind == TREASURE else 0


static func chest_gold(danger_slain: int) -> int:
	return CHEST_BASE_GOLD + CHEST_GOLD_PER_DANGER * danger_slain


func total_danger() -> int:
	var sum := 0
	for r in rooms:
		if MONSTERS.has(r.kind):
			sum += monster_count(r) * MONSTERS[r.kind].danger
	return sum


## The most gold this dungeon can give: every monster slain before any chest is opened.
func total_gold() -> int:
	var sum := 0
	for r in rooms:
		if MONSTERS.has(r.kind):
			sum += monster_count(r) * MONSTERS[r.kind].gold
		sum += chest_count(r) * chest_gold(total_danger())
	return sum


# --- Rooms -------------------------------------------------------------------

## A square room centred on a tile, nudged to stay on the map.
static func room_rect(center: Vector2i, size: int) -> Rect2i:
	var corner := (center - Vector2i.ONE * (size / 2)).clamp(Vector2i.ZERO, SIZE - Vector2i.ONE * size)
	return Rect2i(corner, Vector2i.ONE * size)


## Returns "" if the room fits here, otherwise the reason it doesn't.
func why_not_room(rect: Rect2i, limit: int) -> String:
	if not Rect2i(Vector2i.ZERO, SIZE).encloses(rect):
		return "That is beyond the edge of the dream."
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			if is_floor(Vector2i(x, y)):
				return "Something is already here."
	if room_count() >= limit:
		return "You can only hold %d rooms in your mind for now." % limit
	return ""


func add_room(rect: Rect2i, kind: String, limit: int) -> bool:
	if why_not_room(rect, limit) != "":
		return false
	rooms.append({"rect": rect, "kind": kind})
	_index_rooms()
	return true


## Removes the room or tunnel at a tile, and any doors it had.
func erase(tile: Vector2i) -> bool:
	var region := region_at(tile)
	if region in [SOLID, 0]:
		return false
	if region == TUNNEL:
		tunnels.erase(tile)
	else:
		rooms.remove_at(region)
		_index_rooms()
	for e: Vector4i in doors.keys():
		if not is_floor(Vector2i(e.x, e.y)) or not is_floor(Vector2i(e.z, e.w)):
			doors.erase(e)
	return true


# --- Tunnels -----------------------------------------------------------------

## Finds a tidy route for a tunnel. Returns {"why": reason it can't} or
## {"why": "", "tiles": new tunnel tiles, "doors": new doorways}.
func plan_tunnel(from: Vector2i, to: Vector2i) -> Dictionary:
	var start := region_at(from)
	var goal := region_at(to)
	if start == SOLID:
		return {"why": "Start the tunnel from a room or another tunnel."}
	if from == to or (start >= 0 and start == goal):
		return {"why": "Choose somewhere else for the tunnel to lead."}
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(to):
		return {"why": "That is beyond the edge of the dream."}
	# Dijkstra over (tile, direction), with costs in whole numbers kept in buckets.
	var best := {}
	var came := {}
	var buckets := {0: []}
	var sources: Array = _tiles_of(rooms[start].rect) if start >= 0 else [from]
	for s: Vector2i in sources:
		var key := Vector3i(s.x, s.y, -1)
		best[key] = 0
		buckets[0].append(key)
	var cost := 0
	var highest := 0
	while cost <= highest:
		for key: Vector3i in buckets.get(cost, []):
			if best[key] != cost:
				continue
			var tile := Vector2i(key.x, key.y)
			if tile == to or (goal >= 0 and region_at(tile) == goal):
				return _trace(key, came)
			for d in 4:
				var n := tile + SIDES[d]
				var region := region_at(n)
				if not Rect2i(Vector2i.ZERO, SIZE).has_point(n) or (region >= 0 and region != goal):
					continue
				var step := 10 if region == SOLID else 3
				if key.z != -1 and key.z != d:
					step += 6
				if not is_open(tile, n): # Prefer doorways near the middle of a wall.
					step += _off_center(tile, d) + _off_center(n, d)
				var next := Vector3i(n.x, n.y, d)
				if cost + step < best.get(next, 1 << 30):
					best[next] = cost + step
					came[next] = key
					if not buckets.has(cost + step):
						buckets[cost + step] = []
					buckets[cost + step].append(next)
					highest = maxi(highest, cost + step)
		cost += 1
	return {"why": "There is no way through to there."}


func dig(plan: Dictionary) -> bool:
	if plan.why != "":
		return false
	for t: Vector2i in plan.tiles:
		tunnels[t] = true
	for e: Vector4i in plan.doors:
		doors[e] = true
	return true


func _trace(key: Vector3i, came: Dictionary) -> Dictionary:
	var path: Array[Vector2i] = [Vector2i(key.x, key.y)]
	while came.has(key):
		key = came[key]
		path.push_front(Vector2i(key.x, key.y))
	var plan := {"why": "", "tiles": [], "doors": []}
	for i in path.size():
		if region_at(path[i]) == SOLID:
			plan.tiles.append(path[i])
		if i > 0:
			var a := region_at(path[i - 1])
			var b := region_at(path[i])
			if a != b and (a >= 0 or b >= 0) and not is_open(path[i - 1], path[i]):
				plan.doors.append(edge(path[i - 1], path[i]))
	return plan


func _off_center(tile: Vector2i, direction: int) -> int:
	var region := region_at(tile)
	if region < 0:
		return 0
	var rect: Rect2i = rooms[region].rect
	var middle := Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0
	var off := Vector2(tile) - middle
	return int(2.0 * absf(off.x if SIDES[direction].x == 0 else off.y))


static func _tiles_of(rect: Rect2i) -> Array:
	var out := []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			out.append(Vector2i(x, y))
	return out


func _index_rooms() -> void:
	_regions.clear()
	for i in rooms.size():
		for t: Vector2i in _tiles_of(rooms[i].rect):
			_regions[t] = i


# --- Saving ------------------------------------------------------------------

func to_data() -> Dictionary:
	var data := {"rooms": [], "tunnels": [], "doors": []}
	for i in range(1, rooms.size()):
		var r: Rect2i = rooms[i].rect
		data.rooms.append([r.position.x, r.position.y, r.size.x, rooms[i].kind])
	for t: Vector2i in tunnels:
		data.tunnels.append([t.x, t.y])
	for e: Vector4i in doors:
		data.doors.append([e.x, e.y, e.z, e.w])
	return data


static func from_data(data: Dictionary) -> DungeonLayout:
	var out := DungeonLayout.new()
	for r: Array in data.rooms:
		out.rooms.append({"rect": Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[2])), "kind": str(r[3])})
	for t: Array in data.tunnels:
		out.tunnels[Vector2i(int(t[0]), int(t[1]))] = true
	for e: Array in data.doors:
		out.doors[Vector4i(int(e[0]), int(e[1]), int(e[2]), int(e[3]))] = true
	out._index_rooms()
	return out
