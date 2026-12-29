class_name Dungeon
extends RefCounted
## All the levels of the hero's dungeon, and the stairs between them. Each level is a DungeonLayout; the first has the
## cave mouth, and every other is reached only by stairs.
## A flight of stairs joins the same tile on two levels, and is one thing with two ends: stairs down on the upper level, and
## stairs up on the lower. Building or erasing either end does the same to the other. The far end is carved out of the
## rock by itself, so stairs up can open a part of the upper level that no tunnel there leads to.

const DEPTH := 2 # How many levels it can have.

var levels: Array[DungeonLayout] = []


func _init() -> void:
	for n in DEPTH:
		levels.append(DungeonLayout.new(n + 1))


## Levels are counted from 1.
func level(number: int) -> DungeonLayout:
	return levels[number - 1]


## "the second level". The word level alone also means the hero's own.
static func name_of(number: int) -> String:
	return "the %s level" % ["first", "second", "third", "fourth"][number - 1]


## The level a flight of stairs leads to.
static func beyond(stairs: String, number: int) -> int:
	return number + (1 if stairs == DungeonLayout.STAIRS_DOWN else -1)


## What the other end of a flight of stairs is.
static func other_end(stairs: String) -> String:
	return DungeonLayout.STAIRS_UP if stairs == DungeonLayout.STAIRS_DOWN else DungeonLayout.STAIRS_DOWN


func has_stairs() -> bool:
	return DungeonLayout.STAIRS_DOWN in levels[0].things.values()


func has_room(kind: String) -> bool:
	return levels.any(func(l: DungeonLayout): return kind in l.things.values())


func monster_count() -> int:
	return levels.reduce(func(sum: int, l: DungeonLayout): return sum + l.monster_count(), 0)


# --- Editing -----------------------------------------------------------------

## Returns "" if this can be placed here, otherwise the reason it can't.
func why_not_place(number: int, kind: String, tile: Vector2i, reverie: int) -> String:
	var here := level(number)
	if DungeonLayout.is_stairs(here.things.get(tile, "")):
		return "There are already stairs here." if DungeonLayout.is_stairs(kind) else "Stairs are here. Erase them first."
	if DungeonLayout.is_stairs(kind):
		var to := beyond(kind, number)
		if to < 1 or to > DEPTH:
			return "There is nothing %s this level." % ("above" if to < 1 else "below")
		if here.things.has(tile):
			return "Something is in the way here. Erase it first."
		if level(to).is_mouth(tile):
			return "That would come out in the cave mouth. Try a little further away."
		if level(to).things.has(tile):
			return "Something is in the way on %s, where these would come out." % name_of(to)
	if Rooms.is_room(kind) and has_room(kind) and not kind in here.things.values():
		return "There is already a %s on another level." % Rooms.ALL[kind].name.to_lower()
	return here.why_not_place(kind, tile, reverie)


## The edits return the change in reverie. Check why_not_place first.
func place(number: int, kind: String, tile: Vector2i) -> int:
	if DungeonLayout.is_stairs(kind):
		level(beyond(kind, number)).things[tile] = other_end(kind)
	return level(number).place(kind, tile)


func erase(number: int, tile: Vector2i) -> int:
	var kind: String = level(number).things.get(tile, "")
	if DungeonLayout.is_stairs(kind):
		level(beyond(kind, number)).things.erase(tile)
	return level(number).erase(tile)


# --- Finding the way ---------------------------------------------------------

## For each level, every tile that can be reached from the cave mouth, with how many steps away it is. Taking the stairs is
## one step.
func steps_from_mouth() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l in levels:
		out.append({})
	var start := DungeonLayout.ENTRANCE.get_center()
	out[0][start] = 0
	var queue: Array[Vector3i] = [Vector3i(start.x, start.y, 1)]
	var i := 0
	while i < queue.size():
		var number := queue[i].z
		var tile := Vector2i(queue[i].x, queue[i].y)
		i += 1
		var away: int = out[number - 1][tile] + 1
		var kind: String = level(number).things.get(tile, "")
		if DungeonLayout.is_stairs(kind):
			var to := beyond(kind, number)
			if not out[to - 1].has(tile):
				out[to - 1][tile] = away
				queue.append(Vector3i(tile.x, tile.y, to))
		for side in DungeonLayout.SIDES:
			var n := tile + side
			if level(number).is_floor(n) and not out[number - 1].has(n):
				out[number - 1][n] = away
				queue.append(Vector3i(n.x, n.y, number))
	return out


# --- Saving ------------------------------------------------------------------

## The first level is saved by itself, as it was when it was the only one.
func deeper_data() -> Array:
	return levels.slice(1).map(func(l: DungeonLayout): return l.to_data())


static func from_data(first: Dictionary, deeper: Array) -> Dungeon:
	var out := Dungeon.new()
	out.levels[0] = DungeonLayout.from_data(first)
	for i in mini(deeper.size(), DEPTH - 1):
		out.levels[i + 1] = DungeonLayout.from_data(deeper[i], Vector2i.ZERO, i + 2)
	return out
