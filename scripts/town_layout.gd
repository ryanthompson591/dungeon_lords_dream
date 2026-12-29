class_name TownLayout
extends RefCounted
## What has been built around the campfire. Builders work each night, and a building opens once they have finished it
## and roads join it to the fire.

const PIECES := "res://assets/town/%s.glb"
const SIZE := Vector2i(43, 30)
const CAMPFIRE := Vector2i(21, 4)
const FIRST_CAMPFIRE := Vector2i(7, 4) # Where it was on the first, smaller map, in saves that don't say.
const ROAD_COST := 10
const FOOTPRINT := 2 # Every building covers 2x2 tiles.

const TAX := 10 # Copper per resident per day.
const ARRIVALS := 2 # How many people move in each night, if there is room.
const BUILDER_DISCOUNT := 0.04
const MOST_BUILDER_DISCOUNT := 0.2
const MASONRY_DISCOUNT := 0.15
const LOFT_ROOM := 2
const MANY := "#" # Buildings you can have several of are kept as "cottage", "cottage#2", "cottage#3"...

## Each has a model of the same name, tall metres high. People is who can live there, by job. Work is how much
## building it takes: see Townsfolk.WORK for how much a builder does in a day.
## Levels are what it can be raised to after the first. Each says only what differs from the level before it. A level
## can bring a new name and model, as the manor does.
##   sells: potions the tavern has each day.   upgrades: how far the blacksmith can take weapons and armor.
const BUILDINGS := {
	"house": {"name": "Your house", "cost": 1000, "work": 3, "tall": 5.8, "people": {}, "hitpoints": 25,
		"does": "A real bed: +25 hitpoints.",
		"levels": [
			{"name": "Your manor", "model": "manor", "tall": 7.9, "cost": 10000, "work": 12, "hitpoints": 75, "does": "+75 hitpoints. Other buildings can be raised to level 6."},
		]},
	"cottage": {"name": "Cottage", "cost": 600, "work": 2, "tall": 4.9, "many": true, "people": {"builder": 1, "villager": 2},
		"does": "Home for an apprentice builder and 2 villagers. Build as many as you like.",
		"levels": [
			{"cost": 800, "work": 3, "people": {"builder": 1, "journeyman": 1, "villager": 2}, "does": "Adds a journeyman, who does 2 work a day."},
			{"cost": 1600, "work": 5, "people": {"builder": 1, "master": 1, "villager": 2}, "does": "The journeyman becomes a master, who does 3 work a day."},
			{"cost": 3000, "work": 8, "people": {"builder": 1, "master": 1, "villager": 4}, "does": "Room for 2 more villagers."},
			{"cost": 4500, "work": 11, "people": {"journeyman": 1, "master": 1, "villager": 4}, "does": "The apprentice becomes a journeyman."},
			{"cost": 7000, "work": 15, "people": {"master": 2, "villager": 6}, "does": "Two masters, and room for 2 more villagers."},
		]},
	"blacksmith": {"name": "Blacksmith", "cost": 1200, "work": 4, "tall": 5.9, "people": {"smith": 1}, "upgrades": 1,
		"does": "Upgrades your weapons and armor, and makes more from iron ore.",
		"levels": [
			{"cost": 1400, "work": 5, "upgrades": 3, "does": "Upgrades weapons and armor 3 times, and shields twice."},
			{"cost": 2800, "work": 7, "upgrades": 5, "does": "Upgrades weapons and armor 5 times, and shields 3 times."},
			{"cost": 5000, "work": 10, "upgrades": 6, "does": "Upgrades weapons and armor 6 times, and shields 4 times."},
			{"cost": 8000, "work": 14, "upgrades": 7, "does": "Upgrades weapons and armor 7 times, and shields 5 times."},
			{"cost": 12000, "work": 18, "upgrades": 8, "does": "Upgrades weapons and armor 8 times, and shields 6 times."},
		]},
	"tavern": {"name": "Tavern", "cost": 800, "work": 3, "tall": 7.6, "people": {"keeper": 1, "adventurer": 2}, "sells": {"potion": 3},
		"does": "Meet adventurers, and buy up to 3 minor healing potions a day.",
		"levels": [
			{"cost": 1000, "work": 4, "sells": {"potion": 3, "major_potion": 1}, "does": "Also sells a major healing potion each day."},
			{"cost": 2000, "work": 6, "sells": {"potion": 8, "major_potion": 4, "mana_potion": 3}, "does": "Sells 8 minor and 4 major healing potions and 3 mana potions a day."},
			{"cost": 3500, "work": 9, "people": {"keeper": 1, "adventurer": 3}, "sells": {"potion": 8, "major_potion": 6, "mana_potion": 5}, "does": "Sells 6 major healing and 5 mana potions a day. Room for a third adventurer."},
			{"cost": 6000, "work": 12, "sells": {"potion": 8, "major_potion": 9, "mana_potion": 7}, "does": "Sells 9 major healing and 7 mana potions a day."},
			{"cost": 9000, "work": 16, "people": {"keeper": 1, "adventurer": 4}, "sells": {"potion": 10, "major_potion": 12, "mana_potion": 10}, "does": "Sells 12 major healing and 10 mana potions a day. Room for a fourth adventurer."},
		]},
	"farm": {"name": "Farm", "cost": 2500, "work": 6, "tall": 4.4, "people": {"farmer": 1, "villager": 2}, "hitpoints": 25,
		"does": "A good breakfast every day: +25 hitpoints. Home to Tobin and 2 villagers."},
	"mill": {"name": "Mill", "cost": 4000, "work": 8, "tall": 6.9, "people": {"villager": 2}, "earns": 300,
		"does": "Sells bread from the farm's grain: 3 silver a day."},
	"store": {"name": "General store", "cost": 900, "work": 3, "tall": 5.6, "people": {"shopkeeper": 1},
		"does": "Buys and sells all sorts. Adventurers bring it new things."},
	"treasury": {"name": "Treasury", "cost": 1100, "work": 4, "tall": 5.6, "people": {},
		"does": "Keeps the things you don't want to carry."},
	"inn": {"name": "Inn", "cost": 1000, "work": 4, "tall": 7.0, "people": {"adventurer": 2}, "earns": 100,
		"does": "Travellers pay 1 silver a day."},
	"bank": {"name": "Bank", "cost": 900, "work": 3, "tall": 5.6, "people": {"banker": 1},
		"does": "Keeps your money, and adds 2% each night."},
	"church": {"name": "Church", "cost": 1500, "work": 5, "tall": 9.2, "people": {"priest": 1},
		"does": "Once a day, death lets you go."},
	"guild": {"name": "Adventurers guild", "cost": 2000, "work": 6, "tall": 7.0, "people": {"adventurer": 4},
		"does": "Recruit allies. +1 Reverie for each kill."},
}
const MOST_WITHOUT_MANOR := 3 # The level the others can reach before the house is a manor.
const BUILDERS_A_SITE := 2 # The most who are seen working at one.
const WORK_ALONE := 1 # What the hero gets done in a day while the town has no builder.

## Pretty things that cover one tile. Townsfolk stop at the ones beside a road. Clearing one gives back its price.
const DECORATIONS := {
	"fountain": {"name": "Fountain", "cost": 400, "does": "People toss in a coin and make a wish."},
	"tree": {"name": "Tree", "cost": 50, "does": "Shade to rest in."},
	"sign": {"name": "Sign", "cost": 50, "does": "Points the way to the nearest open building."},
	"bench": {"name": "Bench", "cost": 80, "does": "Room for two. It turns to face a road beside it."},
}

var roads := {} # Vector2i -> true
var buildings := {} # kind -> top-left tile
var levels := {} # kind -> its level, for those above the first
var works: Array = [] # What is being built or raised a level, in order: {"key", "left": work still to do, "of": all of it, "new": not built before}
var paid := {} # kind -> what it cost, to give back if it is cleared
var decorations := {} # Vector2i -> kind
var people: Array = [] # See Townsfolk.
var learned := {} # Lesson in TownTech.ALL -> true
var unlocked := {"cottage": true, "house": true} # Kinds of building that can be built. They never lock again.
var laura_saved := false # The hero has carried Laura home, which lets most buildings unlock.
var graves_closed := false # The Gravecaller is beaten, which lets a church be built.
var smith_came := false # Edric has come, which unlocks the blacksmith.
var lord_visited := false # The lord has come and gone, which lets the guild unlock.
var goblins_came := false # The second act has begun, which lets the house become a manor.
var tobin_came := false # Tobin wants to start a farm, which unlocks it.
var harvest_won := false # The Goblin Lord's hall is won, which unlocks the mill.
var finished: Array = [] # Keys of what the builders finished last night, for the morning news. Not saved.
var arrived: Array = [] # Whoever moved in last night, for the morning news. Not saved.
var refund := 0 # Money owed for what no longer fits on the map after loading an older save.
var _next_id := 1


static func tile_center(tile: Vector2i) -> Vector3:
	return Vector3(tile.x - CAMPFIRE.x, 0, tile.y - CAMPFIRE.y) * TownLand.TILE


static func building_center(corner: Vector2i) -> Vector3:
	return tile_center(corner) + Vector3(0.5, 0, 0.5) * TownLand.TILE


static func tile_at(point: Vector3) -> Vector2i:
	return CAMPFIRE + Vector2i(roundi(point.x / TownLand.TILE), roundi(point.z / TownLand.TILE))


## The buildable land in metres.
static func world_rect() -> Rect2:
	return Rect2((-Vector2(CAMPFIRE) - Vector2.ONE * 0.5) * TownLand.TILE, Vector2(SIZE) * TownLand.TILE)


static func rect_of(corner: Vector2i) -> Rect2i:
	return Rect2i(corner, Vector2i.ONE * FOOTPRINT)


## Laid road, or the bridge.
func is_road(tile: Vector2i) -> bool:
	return roads.has(tile) or TownLand.is_bridge(tile)


## Which building covers a tile, or "".
func building_at(tile: Vector2i) -> String:
	for kind: String in buildings:
		if rect_of(buildings[kind]).has_point(tile):
			return kind
	return ""


## Whether something was put on a tile, or the fire burns there.
func is_taken(tile: Vector2i) -> bool:
	return tile == CAMPFIRE or roads.has(tile) or decorations.has(tile) or building_at(tile) != ""


func why_not_road(tile: Vector2i, money: int) -> String:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(tile):
		return "That is too far from the campfire."
	if TownLand.is_bridge(tile):
		return "The bridge already works as a road."
	if is_taken(tile):
		return "Something is already here."
	if TownLand.is_water(tile):
		return "The river is in the way. Cross it at the bridge."
	if TownLand.climb(tile, 1) > TownLand.STEEP_ROAD:
		return "The hill is too steep here."
	if money < ROAD_COST:
		return "Each road tile costs %s." % Money.text(ROAD_COST)
	return ""


func why_not_building(kind: String, corner: Vector2i, money: int) -> String:
	if not unlocked.has(kind):
		return "%s isn't unlocked yet. %s" % [BUILDINGS[kind].name, TownTech.missing(kind, self)]
	if buildings.has(kind) and not BUILDINGS[kind].has("many"):
		return "You already have this building."
	var rect := rect_of(corner)
	if not Rect2i(Vector2i.ZERO, SIZE).encloses(rect):
		return "That is too far from the campfire."
	if rect.has_point(CAMPFIRE):
		return "Leave room for the campfire."
	for x in FOOTPRINT:
		for y in FOOTPRINT:
			var t := corner + Vector2i(x, y)
			if is_taken(t):
				return "Something is already here."
			if TownLand.is_water(t) or TownLand.is_bridge(t):
				return "The river is in the way."
	if TownLand.climb(corner, FOOTPRINT) > TownLand.STEEP_BUILDING:
		return "The hill is too steep here."
	if money < cost_of(kind):
		return "%s costs %s. You have %s." % [BUILDINGS[kind].name, Money.text(cost_of(kind)), Money.text(money)]
	return ""


func why_not_decoration(kind: String, tile: Vector2i, money: int) -> String:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(tile):
		return "That is too far from the campfire."
	if is_taken(tile):
		return "Something is already here."
	if TownLand.is_water(tile) or TownLand.is_bridge(tile):
		return "The river is in the way."
	if TownLand.climb(tile, 1) > TownLand.STEEP_ROAD:
		return "The hill is too steep here."
	if money < DECORATIONS[kind].cost:
		return "%s costs %s. You have %s." % [DECORATIONS[kind].name, Money.text(DECORATIONS[kind].cost), Money.text(money)]
	return ""


## Which way a decoration looks: towards a road beside it, or else towards the camera.
func facing(tile: Vector2i) -> Vector2i:
	for side: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if is_road(tile + side):
			return side
	return Vector2i.DOWN


## Road tiles joined to the campfire.
func joined_roads() -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = [CAMPFIRE]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		for side in DungeonLayout.SIDES:
			var n := tile + side
			if is_road(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


## Finished, and joined to the campfire by road. It stays open while it is raised a level.
func is_working(kind: String) -> bool:
	if level_of(kind) == 0:
		return false
	return _touches(kind, joined_roads())


## Whether any building of a kind has been put down, or stands open on a road.
func has_any(kind: String) -> bool:
	return buildings.keys().any(func(key: String): return kind_of(key) == kind)


func has_open(kind: String) -> bool:
	return buildings.keys().any(func(key: String): return kind_of(key) == kind and is_working(key))


## The highest level among the open buildings of a kind, or 0.
func best_level(kind: String) -> int:
	return buildings.keys().reduce(func(best: int, key: String): return maxi(best, level_of(key)) if kind_of(key) == kind and is_working(key) else best, 0)


func _touches(kind: String, joined: Dictionary) -> bool:
	for x in FOOTPRINT:
		for y in FOOTPRINT:
			for side in DungeonLayout.SIDES:
				if joined.has(buildings[kind] + Vector2i(x, y) + side):
					return true
	return false


# --- Building ----------------------------------------------------------------

## What a key of buildings is one of: "cottage#2" is a "cottage".
static func kind_of(key: String) -> String:
	return key.get_slice(MANY, 0)


func cost_of(kind: String) -> int:
	return _price(BUILDINGS[kind].cost)


func _price(full: int) -> int:
	var off := minf(builders().size() * BUILDER_DISCOUNT, MOST_BUILDER_DISCOUNT)
	return roundi(full * (1.0 - off - (MASONRY_DISCOUNT if knows("masonry") else 0.0)))


## Puts down a building for the builders to work on. Returns the change in money.
func build(kind: String, corner: Vector2i) -> int:
	var key := kind
	var n := 2
	while buildings.has(key):
		key = kind + MANY + str(n)
		n += 1
	buildings[key] = corner
	paid[key] = cost_of(kind)
	works.append({"key": key, "left": BUILDINGS[kind].work, "of": BUILDINGS[kind].work, "new": true})
	return -paid[key]


## Returns the money given back.
func demolish(key: String) -> int:
	var back: int = paid.get(key, BUILDINGS[kind_of(key)].cost)
	buildings.erase(key)
	paid.erase(key)
	levels.erase(key)
	works = works.filter(func(w: Dictionary): return w.key != key)
	return back


## Unlocks every building whose needs are met. Returns the new ones, to announce.
func unlock() -> Array[String]:
	var out: Array[String] = []
	for kind: String in BUILDINGS:
		if not unlocked.has(kind) and TownTech.missing(kind, self) == "":
			unlocked[kind] = true
			out.append(kind)
	return out


# --- Levels and builders -----------------------------------------------------

## 0 for one that doesn't stand, or is still being built for the first time.
func level_of(key: String) -> int:
	return 0 if not buildings.has(key) or work_on(key).get("new", false) else int(levels.get(key, 1))


static func most_levels(kind: String) -> int:
	return 1 + BUILDINGS[kind].get("levels", []).size()


## What a kind of building has at a level, such as its "people", "work" or "does".
static func at_level(kind: String, level: int, what: String, otherwise = null) -> Variant:
	var found = BUILDINGS[kind].get(what, otherwise)
	for step: Dictionary in BUILDINGS[kind].get("levels", []).slice(0, maxi(level - 1, 0)):
		found = step.get(what, found)
	return found


## A building's name, with the level it has or is being raised to if that is above the first.
func called(key: String) -> String:
	var level := level_of(key) + int(not work_on(key).is_empty())
	var kind := kind_of(key)
	var its_name: String = at_level(kind, level, "name")
	return its_name + ("" if level < 2 or its_name != BUILDINGS[kind].name else " (level %d)" % level)


func has_manor() -> bool:
	return level_of("house") > 1


## The work going on at a building, or {}.
func work_on(key: String) -> Dictionary:
	for w: Dictionary in works:
		if w.key == key:
			return w
	return {}


func raise_cost(key: String) -> int:
	return _price(at_level(kind_of(key), level_of(key) + 1, "cost"))


## Why a building can't be raised a level now, or "".
func why_not_raise(key: String, money: int) -> String:
	if key == "":
		return "Choose a building to raise a level."
	var kind := kind_of(key)
	if not work_on(key).is_empty():
		return "The builders are still working on this. It will be ready in %s." % days(days_left(key))
	if most_levels(kind) == 1:
		return "%s has only one level." % BUILDINGS[kind].name
	if level_of(key) >= most_levels(kind):
		return "%s is at its highest level." % at_level(kind, level_of(key), "name")
	if kind == "house" and not goblins_came:
		return "Your house can't become a manor yet. Beat the Hollow King in your own dungeon first."
	if kind != "house" and level_of(key) >= MOST_WITHOUT_MANOR and not has_manor():
		return "Level %d needs a manor. Raise your house first." % (level_of(key) + 1)
	if money < raise_cost(key):
		return "Level %d costs %s. You have %s." % [level_of(key) + 1, Money.text(raise_cost(key)), Money.text(money)]
	return ""


## Has the builders raise a building a level. Returns the change in money.
func raise(key: String) -> int:
	var cost := raise_cost(key)
	var work: int = at_level(kind_of(key), level_of(key) + 1, "work")
	paid[key] = int(paid.get(key, BUILDINGS[kind_of(key)].cost)) + cost
	works.append({"key": key, "left": work, "of": work, "new": false})
	return -cost


func builders() -> Array:
	return people.filter(func(p: Dictionary): return Townsfolk.WORK.has(p.job))


## Which building site each builder stands at, by their id. They share out between the sites, what was begun first
## coming first, and those there is no place for have the day off.
func builders_at_work() -> Dictionary:
	var out := {}
	var them := builders()
	for i in mini(them.size(), works.size() * BUILDERS_A_SITE):
		out[them[i].id] = works[i % works.size()].key
	return out


## How much the builders get done in a day. With none in town, the hero does what he can.
func work_a_day() -> int:
	var them := builders()
	return WORK_ALONE if them.is_empty() else them.reduce(func(sum: int, p: Dictionary): return sum + Townsfolk.WORK[p.job], 0)


## Days until a building is finished, as things are now. They finish what was begun first.
func days_left(key: String) -> int:
	var ahead := 0
	for w: Dictionary in works:
		ahead += int(w.left)
		if w.key == key:
			break
	return ceili(float(ahead) / work_a_day())


## Days until something begun now would be finished.
func days_for(work: int) -> int:
	return ceili(float(works.reduce(func(sum: int, w: Dictionary): return sum + int(w.left), work)) / work_a_day())


static func days(n: int) -> String:
	return "1 day" if n == 1 else "%d days" % n


## Does some of the work that is waiting. Returns the keys of what it finished.
func do_work(amount: int) -> Array:
	var done := []
	while amount > 0 and not works.is_empty():
		var w: Dictionary = works[0]
		var part := mini(amount, w.left)
		w.left -= part
		amount -= part
		if w.left == 0:
			works.pop_front()
			if not w.new:
				levels[w.key] = level_of(w.key) + 1
			done.append(w.key)
	return done


## Finishes all the work there is, for tests and pictures.
func finish_all() -> void:
	do_work(1 << 30)


# --- People ------------------------------------------------------------------

func knows(tech: String) -> bool:
	return learned.has(tech)


func people_with(job: String) -> Array:
	return people.filter(func(p: Dictionary): return p.job == job)


## Everyone the open buildings have room for, as [building, job] for each place.
func places() -> Array:
	var out := []
	var joined := joined_roads()
	for key: String in buildings:
		if level_of(key) == 0 or not _touches(key, joined):
			continue
		var room: Dictionary = at_level(kind_of(key), level_of(key), "people")
		for job: String in room:
			var count: int = room[job] + (LOFT_ROOM if job == "villager" and knows("lofts") else 0)
			for i in count:
				out.append([key, job])
	return out


## Brings the people in line with the buildings. Those whose home is gone take another place or leave,
## staff move in at once, and up to this many others arrive, builders first. Returns the newcomers.
func settle(arrivals := 0) -> Array:
	var free := places()
	var homeless := []
	for p: Dictionary in people:
		var at := free.find([p.home, p.job])
		if at >= 0:
			free.remove_at(at)
		else:
			homeless.append(p)
	for p: Dictionary in homeless.duplicate():
		var better := free.find([p.home, Townsfolk.BECOMES.get(p.job, "")])
		if better >= 0: # His home has been raised a level, and he with it.
			p.job = free[better][1]
			free.remove_at(better)
			homeless.erase(p)
	for p: Dictionary in homeless:
		var at := free.find_custom(func(place: Array): return place[1] == p.job)
		if at >= 0:
			p.home = free[at][0]
			free.remove_at(at)
		else:
			people.erase(p)
	var newcomers := []
	free.shuffle()
	var for_builders := free.filter(func(place: Array): return Townsfolk.WORK.has(place[1]))
	free = for_builders + free.filter(func(place: Array): return not place in for_builders)
	for place: Array in free:
		if not place[1] in Townsfolk.STAFF:
			if arrivals <= 0:
				continue
			arrivals -= 1
		if place[1] == "farmer": # Tobin puts down his sword, if he was here with one.
			people = people.filter(func(p: Dictionary): return p.get("character", "") != Townsfolk.TOBIN.character)
		var person := Townsfolk.create(_next_id, place[1], place[0], people)
		_next_id += 1
		people.append(person)
		newcomers.append(person)
	return newcomers


## Money the town brings in each day.
func income() -> int:
	return people.size() * TAX * (2 if knows("market") else 1) + buildings.keys().reduce(func(sum: int, key: String): return sum + (int(BUILDINGS[kind_of(key)].get("earns", 0)) if is_working(key) else 0), 0)


## Call once when a day begins. The builders' work is done, people move in, and the town's money for the day is returned.
func new_day() -> int:
	finished = do_work(work_a_day())
	arrived = settle(ARRIVALS + (2 if knows("signposts") else 0))
	return income()


# --- Saving ------------------------------------------------------------------

func to_data() -> Dictionary:
	var data := {"campfire": [CAMPFIRE.x, CAMPFIRE.y], "roads": [], "buildings": {}, "decorations": [], "paid": paid, "levels": levels, "works": works, "people": people, "learned": learned.keys(), "unlocked": unlocked.keys(), "laura_saved": laura_saved, "graves_closed": graves_closed, "smith_came": smith_came, "lord_visited": lord_visited, "goblins_came": goblins_came, "tobin_came": tobin_came, "harvest_won": harvest_won, "next_id": _next_id}
	for t: Vector2i in roads:
		data.roads.append([t.x, t.y])
	for kind: String in buildings:
		data.buildings[kind] = [buildings[kind].x, buildings[kind].y]
	for t: Vector2i in decorations:
		data.decorations.append([t.x, t.y, decorations[t]])
	return data


static func from_data(data: Dictionary) -> TownLayout:
	var out := TownLayout.new()
	# Tiles are counted from the map's corner, so shift towns saved when the map was another size.
	var was: Array = data.get("campfire", [FIRST_CAMPFIRE.x, FIRST_CAMPFIRE.y])
	var shift := CAMPFIRE - Vector2i(int(was[0]), int(was[1]))
	for t: Array in data.roads:
		out.roads[Vector2i(int(t[0]), int(t[1])) + shift] = true
	for kind: String in data.buildings:
		out.buildings[kind] = Vector2i(int(data.buildings[kind][0]), int(data.buildings[kind][1])) + shift
	# Everything below is missing from older saves.
	for d: Array in data.get("decorations", []):
		out.decorations[Vector2i(int(d[0]), int(d[1])) + shift] = d[2]
	for kind: String in data.get("paid", {}):
		out.paid[kind] = int(data.paid[kind])
	for key: String in data.get("levels", {}): # Without these, whatever stands is finished and at its first level.
		out.levels[key] = int(data.levels[key])
	for w: Dictionary in data.get("works", []):
		out.works.append({"key": w.key, "left": int(w.left), "of": int(w.of), "new": w.new})
	out.people = data.get("people", [])
	for p: Dictionary in out.people:
		p.id = int(p.id)
		var models: Array = Townsfolk.JOBS[p.job].models
		if not p.model in models:
			p.model = models[p.id % models.size()] # The job has a new look since the town was saved.
	for tech: String in data.get("learned", []):
		out.learned[tech] = true
	out._next_id = int(data.get("next_id", 1))
	if not data.has("people"):
		out.settle(out.places().size())
	out._drop_what_does_not_fit()
	out.laura_saved = data.get("laura_saved", false)
	out.graves_closed = data.get("graves_closed", false)
	out.smith_came = data.get("smith_came", false)
	out.lord_visited = data.get("lord_visited", false)
	out.goblins_came = data.get("goblins_came", false)
	out.tobin_came = data.get("tobin_came", false)
	out.harvest_won = data.get("harvest_won", false)
	for kind: String in data.get("unlocked", []):
		out.unlocked[kind] = true
	for key: String in out.buildings:
		out.unlocked[kind_of(key)] = true
	if not data.has("unlocked"):
		out.unlock() # From before buildings were locked. What stands is kept, and the rest comes as in a new game.
	return out


## The map was once longer to the north. Clears what a saved town had there, and gives the money back.
func _drop_what_does_not_fit() -> void:
	var map := Rect2i(Vector2i.ZERO, SIZE)
	for tile: Vector2i in roads.keys():
		if not map.has_point(tile):
			roads.erase(tile)
			refund += ROAD_COST
	for key: String in buildings.keys():
		if not map.encloses(rect_of(buildings[key])):
			unlocked[kind_of(key)] = true
			refund += demolish(key)
	if refund > 0:
		settle()
