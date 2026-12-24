class_name DungeonLayout
extends RefCounted
## The dungeon as the hero dreamed it: which grid cells hold rooms, and what is in each.
## Pure rules with no visuals, shared by the dream (editing) and the crawl (playing).

const SKELETON := "skeleton"
const TREASURE := "treasure"
const GRID := Vector2i(5, 4)
const ENTRANCE := Vector2i(2, 3)
const MAX_ROOMS := 3
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## Gold in each chest, plus a bonus per skeleton in the dungeon: danger makes treasure richer.
const CHEST_BASE_GOLD := 10
const CHEST_GOLD_PER_SKELETON := 20
const SKELETON_GOLD := 5

var rooms := {} # Vector2i -> SKELETON or TREASURE


func has_cell(cell: Vector2i) -> bool:
	return cell == ENTRANCE or rooms.has(cell)


func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = [ENTRANCE]
	out.append_array(rooms.keys())
	return out


func neighbours(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for side in SIDES:
		if has_cell(cell + side):
			out.append(cell + side)
	return out


func count(kind: String) -> int:
	return rooms.values().count(kind)


func chest_gold() -> int:
	return CHEST_BASE_GOLD + CHEST_GOLD_PER_SKELETON * count(SKELETON)


func total_gold() -> int:
	return count(TREASURE) * chest_gold() + count(SKELETON) * SKELETON_GOLD


## Returns "" if a room may go here, otherwise the reason it can't.
func why_not_place(cell: Vector2i) -> String:
	if not Rect2i(Vector2i.ZERO, GRID).has_point(cell):
		return "That is beyond the edge of the dream."
	if cell == ENTRANCE:
		return "This is the cave mouth. Build out from here."
	if rooms.has(cell):
		return "" # Swapping what a room holds is always fine.
	if rooms.size() >= MAX_ROOMS:
		return "You can only dream %d rooms for now." % MAX_ROOMS
	if neighbours(cell).is_empty():
		return "Rooms must touch the cave mouth or another room."
	return ""


func place(cell: Vector2i, kind: String) -> bool:
	if why_not_place(cell) != "":
		return false
	rooms[cell] = kind
	return true


## Returns "" if the room here may be removed, otherwise the reason it can't.
func why_not_remove(cell: Vector2i) -> String:
	if not rooms.has(cell):
		return "There is no room here to forget."
	var rest := DungeonLayout.new()
	rest.rooms = rooms.duplicate()
	rest.rooms.erase(cell)
	for other: Vector2i in rest.rooms:
		if rest.next_step(other, ENTRANCE) == other:
			return "Forgetting this room would cut off another."
	return ""


func remove(cell: Vector2i) -> bool:
	if why_not_remove(cell) != "":
		return false
	rooms.erase(cell)
	return true


## The next cell on the shortest path between two cells, or `from` if there is no path.
func next_step(from: Vector2i, to: Vector2i) -> Vector2i:
	var came_from := {to: to}
	var queue: Array[Vector2i] = [to]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == from:
			return came_from[cell]
		for n in neighbours(cell):
			if not came_from.has(n):
				came_from[n] = cell
				queue.append(n)
	return from


func to_data() -> Array:
	var out := []
	for cell: Vector2i in rooms:
		out.append([cell.x, cell.y, rooms[cell]])
	return out


static func from_data(data: Array) -> DungeonLayout:
	var out := DungeonLayout.new()
	for r: Array in data:
		out.rooms[Vector2i(int(r[0]), int(r[1]))] = str(r[2])
	return out
