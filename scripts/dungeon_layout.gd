class_name DungeonLayout
extends RefCounted
## One level of the dungeon as the hero dreamed it: tunnels dug tile by tile, with monsters and chests placed
## in them. Digging side by side makes wider halls. Everything costs reverie, and erasing gives it back.
## Pure rules with no visuals, shared by the dream (editing) and the crawl (playing). dungeon.gd joins the levels with stairs.

const SIZE := Vector2i(61, 41)
const ENTRANCE := Rect2i(29, 38, 3, 3)
const CHEST := "chest"
const DOOR := "door"
const STAIRS_DOWN := "stairs_down"
const STAIRS_UP := "stairs_up"
const TUNNEL_COST := 1
const CHEST_COST := 5
const DOOR_COST := 3
const STAIRS_COST := 10 # For both ends.
## Monsters this many steps further from the cave mouth are one depth stronger, and worth more.
const DEPTH_TILES := 8

## Coins, in copper, are what each kill adds to every chest. Danger improves the gear they hold.
## Killing a monster gives back a little reverie. Bosses need a hall to fight in, one of each at most.
## A pack is several for one price; its coins and experience are for each. Essence is
## the gear it may drop, one piece at a time: see Game.roll_drop. The model, scale and tint are for the dream.
## Each lives on one level of the dungeon only, the first unless it says otherwise. Those on level 0 are met on quests and
## can't be dreamed.
const MONSTERS := {
	"skeleton": {"name": "Skeleton", "color": Color("d8d0b8"), "cost": 5, "danger": 1, "coins": 150, "xp": 10, "reverie": 1, "model": "monster_skeleton", "drops": ["copper_sword"], "does": "Plain and dependable."},
	"mage": {"name": "Mage", "color": Color("a070ff"), "cost": 7, "danger": 2, "coins": 240, "xp": 16, "reverie": 1, "model": "monster_mage", "drops": ["leather", "mage_staff", "leather_cap"], "does": "Throws bolts from afar."},
	"warrior": {"name": "Warrior", "color": Color("d86a4a"), "cost": 9, "danger": 3, "coins": 350, "xp": 25, "reverie": 1, "model": "monster_warrior", "drops": ["round_shield", "copper_plate", "leather_gloves"], "does": "Slow, wide, heavy blows."},
	"boneling": {"name": "Bonelings", "color": Color("f0e0a0"), "cost": 6, "danger": 1, "coins": 60, "xp": 4, "reverie": 1, "pack": 3, "model": "monster_boneling", "scale": 1.0, "drops": ["lucky_coin"], "does": "Three small, quick biters."},
	"burster": {"name": "Burster", "color": Color("ff8a2a"), "cost": 6, "danger": 1, "coins": 180, "xp": 12, "reverie": 1, "model": "monster_burster", "drops": ["axe", "leather_boots", "stone_talisman"], "does": "Runs up and explodes, hurting monsters too."},
	"ghoul": {"name": "Ghoul", "color": Color("8fbf6a"), "cost": 8, "danger": 2, "coins": 280, "xp": 18, "reverie": 1, "model": "monster_ghoul", "drops": ["swift_boots", "yew_bow", "wolf_fang"], "does": "Leaps on him from a distance."},
	"guard": {"name": "Bone Guard", "color": Color("6aa0f0"), "cost": 9, "danger": 3, "coins": 340, "xp": 24, "reverie": 1, "model": "monster_guard", "drops": ["sword", "knight_shield", "knight_helm"], "does": "Its shield stops blows until it swings."},
	"gravecaller": {"name": "Gravecaller", "color": Color("50e0a0"), "cost": 11, "danger": 3, "coins": 400, "xp": 28, "reverie": 1, "model": "monster_gravecaller", "drops": ["vigor_ring", "ember_staff", "moon_pendant"], "does": "Raises fallen monsters."},
	"kobold": {"name": "Kobolds", "color": Color("e0915a"), "cost": 10, "danger": 2, "coins": 150, "xp": 11, "reverie": 1, "level": 2, "pack": 3, "model": "monster_kobold", "scale": 1.1, "drops": ["spear", "fencer_gloves"], "does": "Three of them, quick and never alone."},
	"goblin": {"name": "Goblin", "color": Color("7ec850"), "cost": 11, "danger": 3, "coins": 520, "xp": 36, "reverie": 1, "level": 2, "model": "monster_goblin", "scale": 1.4, "drops": ["cleaver", "goblin_helm"], "does": "Fast, and strikes sooner than you expect."},
	"orc": {"name": "Orc", "color": Color("4f8f5a"), "cost": 16, "danger": 5, "coins": 950, "xp": 64, "reverie": 2, "level": 2, "model": "monster_orc", "scale": 1.8, "drops": ["orc_plate", "orc_boots"], "does": "Hard to bring down. Its axe breaks bones."},
	"goblin_archer": {"name": "Goblin Archer", "color": Color("c8d850"), "cost": 12, "danger": 3, "coins": 560, "xp": 38, "reverie": 1, "level": 2, "model": "monster_goblin_archer", "scale": 1.4, "drops": ["goblin_shield"], "does": "Quick arrows from afar."},
	"orc_shaman": {"name": "Orc Shaman", "color": Color("40c8b0"), "cost": 15, "danger": 4, "coins": 800, "xp": 54, "reverie": 2, "level": 2, "model": "monster_orc_shaman", "scale": 1.7, "drops": ["war_staff"], "does": "Slow bolts that hit like a hammer."},
	"troll": {"name": "Troll", "color": Color("8a9a7a"), "cost": 22, "danger": 7, "coins": 1400, "xp": 95, "reverie": 3, "level": 2, "model": "monster_troll", "scale": 2.1, "drops": [], "does": "Slow, and as wide as the tunnel. Don't stand in front of it."},
	"captain": {"name": "Bone Captain", "color": Color("ff5040"), "cost": 40, "danger": 8, "coins": 1500, "xp": 90, "reverie": 5, "boss": true, "model": "monster_captain", "scale": 2.8, "drops": ["greatsword", "horn_bow"], "does": "Charges, and calls skeletons."},
	"cinderbone": {"name": "Cinderbone", "color": Color("ff8a20"), "cost": 55, "danger": 10, "coins": 2000, "xp": 120, "reverie": 7, "boss": true, "model": "monster_cinderbone", "scale": 2.8, "drops": ["chain"], "does": "Charges, and the ground burns behind it."},
	"bone_king": {"name": "Bone King", "color": Color("ffb830"), "cost": 60, "danger": 11, "coins": 2300, "xp": 140, "reverie": 8, "boss": true, "model": "monster_guard", "scale": 2.8, "drops": ["spiked_shield", "heartwood_bow"], "does": "Half safe behind its shield. Calls skeletons, and throws bolts all around."},
	"archmage": {"name": "Archmage", "color": Color("c050ff"), "cost": 70, "danger": 12, "coins": 2700, "xp": 160, "reverie": 9, "boss": true, "model": "monster_archmage", "scale": 2.8, "drops": ["dream_shard", "star_staff"], "does": "Fans of bolts, and never stands still."},
	"king": {"name": "Hollow King", "color": Color("ffd040"), "cost": 120, "danger": 20, "coins": 5000, "xp": 300, "reverie": 15, "boss": true, "model": "monster_king", "scale": 2.8, "drops": ["greataxe", "plate"], "does": "One word from him shakes the hall, and his blade cuts from afar."},
	"raider": {"name": "Raider", "color": Color("c04a34"), "cost": 0, "danger": 3, "coins": 0, "xp": 22, "reverie": 0, "level": 0, "model": "monster_raider", "drops": [], "does": "One of Lord Goldworth's men."},
	"raider_archer": {"name": "Raider Archer", "color": Color("d88a4a"), "cost": 0, "danger": 3, "coins": 0, "xp": 24, "reverie": 0, "level": 0, "model": "monster_raider_archer", "drops": [], "does": "Shoots burning arrows."},
	"raid_captain": {"name": "Raid Captain", "color": Color("e8b040"), "cost": 0, "danger": 11, "coins": 0, "xp": 150, "reverie": 8, "level": 0, "boss": true, "model": "monster_raid_captain", "drops": [], "does": "Whirls, leaps, cuts three times running, and calls men out of the tents."},
	"grave_lord": {"name": "Great Gravecaller", "color": Color("50e0a0"), "cost": 0, "danger": 13, "coins": 0, "xp": 200, "reverie": 10, "level": 0, "boss": true, "model": "monster_gravecaller", "scale": 2.6, "drops": [], "does": "Sinks into the ground, and comes up under your feet."},
	"goblin_lord": {"name": "Goblin Lord", "color": Color("9ad040"), "cost": 140, "danger": 22, "coins": 6500, "xp": 380, "reverie": 17, "boss": true, "level": 2, "model": "monster_goblin_lord", "scale": 2.9, "drops": ["lords_club"], "does": "Bowls pumpkins, belches, and bounces off the walls. Hit him hard when he sits down to eat."},
	"orc_chief": {"name": "Orc Chief", "color": Color("c0503a"), "cost": 150, "danger": 24, "coins": 7500, "xp": 440, "reverie": 18, "boss": true, "level": 2, "model": "monster_orc", "scale": 2.7, "drops": ["chiefs_axe"], "does": "Throws an axe that comes back, and drags you in with a hook."},
	"orc_general": {"name": "Orc General", "color": Color("e04030"), "cost": 170, "danger": 27, "coins": 9000, "xp": 520, "reverie": 20, "boss": true, "level": 2, "model": "monster_orc_general", "scale": 2.8, "drops": ["generals_blade"], "does": "Calls down rows of arrows. When he stands on guard, strike from behind."},
	"cavern_troll": {"name": "Giant Cavern Troll", "color": Color("8ad8ff"), "cost": 200, "danger": 32, "coins": 12000, "xp": 650, "reverie": 24, "boss": true, "level": 2, "model": "monster_cavern_troll", "scale": 3.0, "drops": ["stone_club"], "does": "Throws rocks and shakes the floor. Its wounds close when you let it rest."},
}

const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var number := 1 # Which level of the dungeon this is. Only the first has the cave mouth.
var tunnels := {} # Vector2i -> true
var things := {} # Vector2i -> CHEST, DOOR, STAIRS_DOWN, STAIRS_UP or a key of MONSTERS, Traps.ALL or Rooms.ALL


func _init(which := 1) -> void:
	number = which


static func cost_of(kind: String) -> int:
	match kind:
		CHEST: return CHEST_COST
		DOOR: return DOOR_COST
		STAIRS_DOWN, STAIRS_UP: return STAIRS_COST
	if Rooms.is_room(kind):
		return Rooms.ALL[kind].cost
	return Traps.ALL[kind].cost if Traps.is_trap(kind) else MONSTERS[kind].cost


static func is_boss(kind: String) -> bool:
	return MONSTERS.get(kind, {}).get("boss", false)


## False for those who only turn up on quests.
static func can_be_dreamed(kind: String) -> bool:
	return MONSTERS.get(kind, {}).get("level", 1) > 0


static func is_stairs(kind: String) -> bool:
	return kind == STAIRS_DOWN or kind == STAIRS_UP


## Whether something belongs on a level of the dungeon.
static func fits_level(kind: String, level: int) -> bool:
	match kind:
		STAIRS_DOWN: return level < Dungeon.DEPTH
		STAIRS_UP: return level > 1
	return not MONSTERS.has(kind) or MONSTERS[kind].get("level", 1) == level


## How deep a tile is, from 1 at the cave mouth, given its steps from there.
static func depth_at(steps_away: int) -> int:
	return 1 + steps_away / DEPTH_TILES


## What a monster this deep is worth, compared with one by the cave mouth.
static func worth_at(depth: int) -> float:
	return 1.0 + 0.25 * (depth - 1)


# --- Reading the map ---------------------------------------------------------

func is_mouth(tile: Vector2i) -> bool:
	return number == 1 and ENTRANCE.has_point(tile)


## The foot or the head of stairs built from another level may stand where nothing was dug.
func is_floor(tile: Vector2i) -> bool:
	return tunnels.has(tile) or is_mouth(tile) or is_stairs(things.get(tile, ""))


func floor_tiles() -> Array:
	var out := tunnels.keys()
	for t: Vector2i in things:
		if is_stairs(things[t]) and not tunnels.has(t):
			out.append(t)
	if number > 1:
		return out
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


func stairs() -> Array:
	return things.keys().filter(func(t: Vector2i): return is_stairs(things[t]))


## Floor that can't be reached from the cave mouth. For a dungeon with stairs, pass what Dungeon.steps_from_mouth finds.
func cut_off_tiles(reached := {}) -> Array[Vector2i]:
	if reached.is_empty() and number == 1:
		reached = paths_to(ENTRANCE.get_center())
	var out: Array[Vector2i] = []
	for t: Vector2i in floor_tiles():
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


## The middles of the special rooms here.
func rooms() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in things:
		if Rooms.is_room(things[t]):
			out.append(t)
	return out


## The corners of a room's hall where nothing stands, as (-1, 1) and so on.
func free_corners(middle: Vector2i) -> Array:
	return [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)].filter(func(c: Vector2i): return not things.has(middle + c))


## Special rooms that have lost part of their hall.
func cramped_rooms() -> Array[Vector2i]:
	return rooms().filter(func(t: Vector2i): return not has_hall(t))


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


## The same for a trap with something at either side, so that it stands by the walls.
func trap_turn(tile: Vector2i) -> float:
	return PI / 2 if is_floor(tile + Vector2i.LEFT) and is_floor(tile + Vector2i.RIGHT) else 0.0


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
		return "Dig outward from the cave mouth or another tunnel." if number == 1 else "Dig outward from the stairs or another tunnel."
	if reverie < TUNNEL_COST:
		return "You are out of Reverie."
	return ""


## Returns "" if this can be placed here, otherwise the reason it can't. Ask Dungeon instead, which knows about stairs.
func why_not_place(kind: String, tile: Vector2i, reverie: int) -> String:
	if not fits_level(kind, number):
		return "%s: only for %s." % [MONSTERS[kind].name, Dungeon.name_of(MONSTERS[kind].get("level", 1))] if MONSTERS.has(kind) else "These stairs lead nowhere from here."
	if is_mouth(tile):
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
		for t in rooms():
			if t != tile and Rooms.covers(t, tile):
				return "The %s takes up too much of this hall for a boss to fight in." % Rooms.ALL[things[t]].name.to_lower()
	if Rooms.is_room(kind):
		if kind in things.values():
			return "There can only be one %s." % Rooms.ALL[kind].name.to_lower()
		if not has_hall(tile):
			return "This room needs a hall. Dig 3 by 3 tiles around this spot."
		for t: Vector2i in things:
			if t != tile and Rooms.is_room(things[t]) and Rooms.overlap(t, tile):
				return "This is too close to the %s. Each room needs a hall of its own." % Rooms.ALL[things[t]].name.to_lower()
			if t != tile and is_boss(things[t]) and Rooms.covers(tile, t):
				return "The %s needs this hall to fight in." % MONSTERS[things[t]].name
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
static func from_data(data: Dictionary, saved_mouth := Vector2i.ZERO, which := 1) -> DungeonLayout:
	var out := DungeonLayout.new(which)
	var shift := ENTRANCE.get_center() - saved_mouth
	for t: Array in data.tunnels:
		out.tunnels[Vector2i(int(t[0]), int(t[1])) + shift] = true
	for t: Array in data.things:
		out.things[Vector2i(int(t[0]), int(t[1])) + shift] = str(t[2])
	return out
