class_name DungeonLayout
extends RefCounted
## The dungeon as the hero dreamed it: tunnels dug tile by tile, with monsters and chests placed
## in them. Digging side by side makes wider halls. Everything costs reverie, and erasing gives it back.
## Pure rules with no visuals, shared by the dream (editing) and the crawl (playing).

const SIZE := Vector2i(31, 20)
const ENTRANCE := Rect2i(14, 17, 3, 3)
const CHEST := "chest"
const TUNNEL_COST := 1
const CHEST_COST := 5

## Chest gold is what each kill adds to every chest. Danger improves the gear they hold.
const MONSTERS := {
	"skeleton": {"name": "Skeleton", "cost": 5, "danger": 1, "chest_gold": 15, "xp": 10},
	"mage": {"name": "Mage", "cost": 7, "danger": 2, "chest_gold": 24, "xp": 16},
	"warrior": {"name": "Warrior", "cost": 9, "danger": 3, "chest_gold": 35, "xp": 25},
}

const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var tunnels := {} # Vector2i -> true
var things := {} # Vector2i -> CHEST or a key of MONSTERS


static func cost_of(kind: String) -> int:
	return CHEST_COST if kind == CHEST else MONSTERS[kind].cost


# --- Reading the map ---------------------------------------------------------

func is_floor(tile: Vector2i) -> bool:
	return tunnels.has(tile) or ENTRANCE.has_point(tile)


func floor_tiles() -> Array:
	var out := tunnels.keys()
	for x in range(ENTRANCE.position.x, ENTRANCE.end.x):
		for y in range(ENTRANCE.position.y, ENTRANCE.end.y):
			out.append(Vector2i(x, y))
	return out


func monster_count() -> int:
	return things.size() - chest_count()


func chest_count() -> int:
	return things.values().count(CHEST)


## Every tile that can reach `goal`, each mapped to its next step along a shortest path.
## Fills `steps` with how many tiles away each one is.
func paths_to(goal: Vector2i, steps := {}) -> Dictionary:
	if not is_floor(goal):
		return {}
	var next := {goal: goal}
	steps[goal] = 0
	var queue: Array[Vector2i] = [goal]
	var i := 0
	while i < queue.size():
		var tile := queue[i]
		i += 1
		for side in SIDES:
			var n := tile + side
			if not next.has(n) and is_floor(n):
				next[n] = tile
				steps[n] = steps[tile] + 1
				queue.append(n)
	return next


## Tunnels that no longer join up with the cave mouth.
func cut_off_tiles() -> Array[Vector2i]:
	var reached := paths_to(ENTRANCE.get_center())
	var out: Array[Vector2i] = []
	for t: Vector2i in tunnels:
		if not reached.has(t):
			out.append(t)
	return out


# --- Editing -----------------------------------------------------------------

## Returns "" if a tunnel can be dug here, otherwise the reason it can't.
func why_not_dig(tile: Vector2i, reverie: int) -> String:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(tile):
		return "That is beyond the edge of the dream."
	if is_floor(tile):
		return "This is already dug."
	var touches := false
	for side in SIDES:
		touches = touches or is_floor(tile + side)
	if not touches:
		return "Dig outward from the cave mouth or another tunnel."
	if reverie < TUNNEL_COST:
		return "You are out of Reverie."
	return ""


## Returns "" if this can be placed here, otherwise the reason it can't.
func why_not_place(kind: String, tile: Vector2i, reverie: int) -> String:
	if ENTRANCE.has_point(tile):
		return "Keep the cave mouth clear."
	if not tunnels.has(tile):
		return "Dig a tunnel here first."
	if things.get(tile, "") == kind:
		return "There is already one here."
	var refund := cost_of(things[tile]) if things.has(tile) else 0
	if reverie + refund < cost_of(kind):
		return "That costs %d Reverie. You have %d." % [cost_of(kind), reverie]
	return ""


## The edits below return the change in reverie. Check why_not_... first.

func dig(tile: Vector2i) -> int:
	tunnels[tile] = true
	return -TUNNEL_COST


func place(kind: String, tile: Vector2i) -> int:
	var change := cost_of(things[tile]) if things.has(tile) else 0
	things[tile] = kind
	return change - cost_of(kind)


## Erases what stands on a tile or, if it is empty, the tunnel itself.
func erase(tile: Vector2i) -> int:
	if things.has(tile):
		var back := cost_of(things[tile])
		things.erase(tile)
		return back
	return TUNNEL_COST if tunnels.erase(tile) else 0


# --- Saving ------------------------------------------------------------------

func to_data() -> Dictionary:
	var data := {"tunnels": [], "things": []}
	for t: Vector2i in tunnels:
		data.tunnels.append([t.x, t.y])
	for t: Vector2i in things:
		data.things.append([t.x, t.y, things[t]])
	return data


static func from_data(data: Dictionary) -> DungeonLayout:
	var out := DungeonLayout.new()
	for t: Array in data.tunnels:
		out.tunnels[Vector2i(int(t[0]), int(t[1]))] = true
	for t: Array in data.things:
		out.things[Vector2i(int(t[0]), int(t[1]))] = str(t[2])
	return out
