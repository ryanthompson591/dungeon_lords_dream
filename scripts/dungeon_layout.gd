class_name DungeonLayout
extends RefCounted
## The dungeon as the hero dreamed it: tunnels dug tile by tile, with monsters and chests placed
## in them. Digging side by side makes wider halls. Everything costs reverie, and erasing gives it back.
## Pure rules with no visuals, shared by the dream (editing) and the crawl (playing).

const SIZE := Vector2i(61, 41)
const ENTRANCE := Rect2i(29, 38, 3, 3)
const CHEST := "chest"
const DOOR := "door"
const TUNNEL_COST := 1
const CHEST_COST := 5
const DOOR_COST := 3
## Monsters this many steps further from the cave mouth are one depth stronger, and worth more.
const DEPTH_TILES := 8

## Coins, in copper, are what each kill adds to every chest. Danger improves the gear they hold.
## Killing a monster gives back a little reverie. Bosses need a hall to fight in, one of each at most.
## A pack is several for one price; its coins and experience are for each. Essence is
## the gear it may drop, one piece at a time: see Game.roll_drop. The model, scale and tint are for the dream.
const MONSTERS := {
	"skeleton": {"name": "Skeleton", "color": Color("d8d0b8"), "cost": 5, "danger": 1, "coins": 150, "xp": 10, "reverie": 1, "model": "monster_skeleton", "drops": ["copper_sword"], "does": "Plain and dependable."},
	"mage": {"name": "Mage", "color": Color("a070ff"), "cost": 7, "danger": 2, "coins": 240, "xp": 16, "reverie": 1, "model": "monster_mage", "drops": ["leather", "mage_staff"], "does": "Throws bolts from afar."},
	"warrior": {"name": "Warrior", "color": Color("d86a4a"), "cost": 9, "danger": 3, "coins": 350, "xp": 25, "reverie": 1, "model": "monster_warrior", "drops": ["round_shield", "copper_plate"], "does": "Slow, wide, heavy blows."},
	"boneling": {"name": "Bonelings", "color": Color("f0e0a0"), "cost": 6, "danger": 1, "coins": 60, "xp": 4, "reverie": 1, "pack": 3, "model": "monster_boneling", "scale": 1.0, "drops": ["lucky_coin"], "does": "Three small, quick biters."},
	"burster": {"name": "Burster", "color": Color("ff8a2a"), "cost": 6, "danger": 1, "coins": 180, "xp": 12, "reverie": 1, "model": "monster_burster", "drops": ["axe"], "does": "Runs up and explodes, hurting monsters too."},
	"ghoul": {"name": "Ghoul", "color": Color("8fbf6a"), "cost": 8, "danger": 2, "coins": 280, "xp": 18, "reverie": 1, "model": "monster_ghoul", "drops": ["swift_boots", "yew_bow"], "does": "Leaps on him from a distance."},
	"guard": {"name": "Bone Guard", "color": Color("6aa0f0"), "cost": 9, "danger": 3, "coins": 340, "xp": 24, "reverie": 1, "model": "monster_guard", "drops": ["sword", "knight_shield"], "does": "Its shield stops blows until it swings."},
	"gravecaller": {"name": "Gravecaller", "color": Color("50e0a0"), "cost": 11, "danger": 3, "coins": 400, "xp": 28, "reverie": 1, "model": "monster_gravecaller", "drops": ["vigor_ring", "ember_staff"], "does": "Raises fallen monsters."},
	"captain": {"name": "Bone Captain", "color": Color("ff5040"), "cost": 40, "danger": 8, "coins": 1500, "xp": 90, "reverie": 5, "boss": true, "model": "monster_captain", "scale": 2.8, "drops": ["greatsword", "horn_bow"], "does": "Charges, and calls skeletons."},
	"cinderbone": {"name": "Cinderbone", "color": Color("ff8a20"), "cost": 55, "danger": 10, "coins": 2000, "xp": 120, "reverie": 7, "boss": true, "model": "monster_cinderbone", "scale": 2.8, "drops": ["chain"], "does": "Charges, and the ground burns behind it."},
	"bone_king": {"name": "Bone King", "color": Color("ffb830"), "cost": 60, "danger": 11, "coins": 2300, "xp": 140, "reverie": 8, "boss": true, "model": "monster_guard", "scale": 2.8, "drops": ["spiked_shield", "heartwood_bow"], "does": "Half safe behind its shield. Calls skeletons, and throws bolts all around."},
	"archmage": {"name": "Archmage", "color": Color("c050ff"), "cost": 70, "danger": 12, "coins": 2700, "xp": 160, "reverie": 9, "boss": true, "model": "monster_archmage", "scale": 2.8, "drops": ["dream_shard", "star_staff"], "does": "Fans of bolts, and never stands still."},
	"king": {"name": "Hollow King", "color": Color("ffd040"), "cost": 120, "danger": 20, "coins": 5000, "xp": 300, "reverie": 15, "boss": true, "model": "monster_king", "scale": 2.8, "drops": ["greataxe", "plate"], "does": "Everything the others do, and the floor bursts."},
}

const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var tunnels := {} # Vector2i -> true
var things := {} # Vector2i -> CHEST, DOOR or a key of MONSTERS


static func cost_of(kind: String) -> int:
	match kind:
		CHEST: return CHEST_COST
		DOOR: return DOOR_COST
	return MONSTERS[kind].cost


static func is_boss(kind: String) -> bool:
	return MONSTERS.get(kind, {}).get("boss", false)


## How deep a tile is, from 1 at the cave mouth, given its steps from there.
static func depth_at(steps_away: int) -> int:
	return 1 + steps_away / DEPTH_TILES


## What a monster this deep is worth, compared with one by the cave mouth.
static func worth_at(depth: int) -> float:
	return 1.0 + 0.25 * (depth - 1)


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
	return things.values().filter(func(kind: String): return MONSTERS.has(kind)).size()


func chest_count() -> int:
	return things.values().count(CHEST)


## Every tile that can reach `goal`, each mapped to its next step along a shortest path.
## Fills `steps` with how many tiles away each one is. Tiles in `shut` can't be passed.
func paths_to(goal: Vector2i, steps := {}, shut := {}) -> Dictionary:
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
			if not next.has(n) and is_floor(n) and not shut.has(n):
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


## Bosses that have lost the hall around them.
func cramped_bosses() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in things:
		if is_boss(things[t]) and not has_hall(t):
			out.append(t)
	return out


## True if the 3 by 3 tiles around this one are all dug.
func has_hall(tile: Vector2i) -> bool:
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			if not is_floor(tile + Vector2i(x, y)):
				return false
	return true


## Doors that no longer have rock on both sides.
func loose_doors() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in things:
		if things[t] == DOOR and not is_passage(t):
			out.append(t)
	return out


## True for a straight stretch of tunnel one tile wide, where a door fits.
func is_passage(tile: Vector2i) -> bool:
	var open := SIDES.map(func(side: Vector2i): return is_floor(tile + side))
	return open[0] == open[2] and open[1] == open[3] and open[0] != open[1]


## Which way a door on this tile turns, so that it stands across the tunnel.
func door_turn(tile: Vector2i) -> float:
	return PI / 2 if is_floor(tile + Vector2i.LEFT) or is_floor(tile + Vector2i.RIGHT) else 0.0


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
	if kind == DOOR and not is_passage(tile):
		return "A door needs a straight tunnel with rock on both sides."
	if is_boss(kind):
		if kind in things.values():
			return "There can only be one %s." % MONSTERS[kind].name
		if not has_hall(tile):
			return "A boss needs a hall. Dig 3 by 3 tiles around this spot."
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
# Tiles are saved relative to the cave mouth, so the map can grow without breaking saves.

func to_data() -> Dictionary:
	var data := {"tunnels": [], "things": []}
	var mouth := ENTRANCE.get_center()
	for t: Vector2i in tunnels:
		data.tunnels.append([t.x - mouth.x, t.y - mouth.y])
	for t: Vector2i in things:
		data.things.append([t.x - mouth.x, t.y - mouth.y, things[t]])
	return data


## `saved_mouth` is where the cave mouth is in the data's own coordinates.
static func from_data(data: Dictionary, saved_mouth := Vector2i.ZERO) -> DungeonLayout:
	var out := DungeonLayout.new()
	var shift := ENTRANCE.get_center() - saved_mouth
	for t: Array in data.tunnels:
		out.tunnels[Vector2i(int(t[0]), int(t[1])) + shift] = true
	for t: Array in data.things:
		out.things[Vector2i(int(t[0]), int(t[1])) + shift] = str(t[2])
	return out
