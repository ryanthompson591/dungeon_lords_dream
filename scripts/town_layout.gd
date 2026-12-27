class_name TownLayout
extends RefCounted
## What has been built around the campfire. A building only opens once roads join it to the fire.

const PIECES := "res://assets/town/%s.glb"
const SIZE := Vector2i(43, 30)
const CAMPFIRE := Vector2i(21, 4)
const FIRST_CAMPFIRE := Vector2i(7, 4) # Where it was on the first, smaller map, in saves that don't say.
const ROAD_COST := 10
const FOOTPRINT := 2 # Every building covers 2x2 tiles.

const TAX := 10 # Copper per resident per day.
const INN_RENT := 100
const ARRIVALS := 2 # How many people move in each night, if there is room.
const BUILDER_DISCOUNT := 0.04
const MOST_BUILDER_DISCOUNT := 0.2
const MASONRY_DISCOUNT := 0.15
const LOFT_ROOM := 2
const MANY := "#" # Buildings you can have several of are kept as "cottage", "cottage#2", "cottage#3"...

## Each has a model of the same name, tall metres high. People is who can live there, by job.
const BUILDINGS := {
	"house": {"name": "Your house", "cost": 1000, "tall": 5.8, "people": {},
		"does": "A real bed: +25 hitpoints."},
	"cottage": {"name": "Cottage", "cost": 600, "tall": 4.9, "many": true, "people": {"builder": 1, "villager": 2},
		"does": "Home for a builder and 2 villagers. Build as many as you like."},
	"blacksmith": {"name": "Blacksmith", "cost": 1200, "tall": 5.9, "people": {"smith": 1},
		"does": "Upgrades and buys your weapons and armor."},
	"tavern": {"name": "Tavern", "cost": 800, "tall": 7.6, "people": {"keeper": 1, "adventurer": 2},
		"does": "Meet adventurers, and buy healing potions."},
	"store": {"name": "General store", "cost": 900, "tall": 5.6, "people": {"shopkeeper": 1},
		"does": "Buys and sells all sorts. Adventurers bring it new things."},
	"treasury": {"name": "Treasury", "cost": 1100, "tall": 5.6, "people": {},
		"does": "Keeps the things you don't want to carry."},
	"inn": {"name": "Inn", "cost": 1000, "tall": 7.0, "people": {"adventurer": 2},
		"does": "Travellers pay 1 silver a day."},
	"bank": {"name": "Bank", "cost": 900, "tall": 5.6, "people": {"banker": 1},
		"does": "Keeps your money, and adds 2% each night."},
	"church": {"name": "Church", "cost": 1500, "tall": 9.2, "people": {"priest": 1},
		"does": "Once a day, death lets you go."},
	"guild": {"name": "Adventurers guild", "cost": 2000, "tall": 7.0, "people": {"adventurer": 4},
		"does": "Recruit allies. +1 Reverie for each kill."},
}

## Pretty things that cover one tile. Townsfolk stop at the ones beside a road. Clearing one gives back its price.
const DECORATIONS := {
	"fountain": {"name": "Fountain", "cost": 400, "does": "People toss in a coin and make a wish."},
	"tree": {"name": "Tree", "cost": 50, "does": "Shade to rest in."},
	"sign": {"name": "Sign", "cost": 50, "does": "Points the way to the nearest open building."},
	"bench": {"name": "Bench", "cost": 80, "does": "Room for two. It turns to face a road beside it."},
}

var roads := {} # Vector2i -> true
var buildings := {} # kind -> top-left tile
var paid := {} # kind -> what it cost, to give back if it is cleared
var decorations := {} # Vector2i -> kind
var people: Array = [] # See Townsfolk.
var learned := {} # Lesson in TownTech.ALL -> true
var unlocked := {"cottage": true, "house": true} # Kinds of building that can be built. They never lock again.
var laura_saved := false # The hero has carried Laura home, which unlocks the inn.
var lord_visited := false # The lord has come and gone, which lets the guild unlock.
var arrived: Array = [] # Whoever moved in last night, for the town to announce. Not saved.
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


## Built, and joined to the campfire by road.
func is_working(kind: String) -> bool:
	if not buildings.has(kind):
		return false
	return _touches(kind, joined_roads())


## Whether any building of a kind stands, or stands open on a road.
func has_any(kind: String) -> bool:
	return buildings.keys().any(func(key: String): return kind_of(key) == kind)


func has_open(kind: String) -> bool:
	return buildings.keys().any(func(key: String): return kind_of(key) == kind and is_working(key))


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
	var off := minf(people_with("builder").size() * BUILDER_DISCOUNT, MOST_BUILDER_DISCOUNT)
	return roundi(BUILDINGS[kind].cost * (1.0 - off - (MASONRY_DISCOUNT if knows("masonry") else 0.0)))


## Returns the change in money.
func build(kind: String, corner: Vector2i) -> int:
	var key := kind
	var n := 2
	while buildings.has(key):
		key = kind + MANY + str(n)
		n += 1
	buildings[key] = corner
	paid[key] = cost_of(kind)
	return -paid[key]


## Returns the money given back.
func demolish(key: String) -> int:
	var back: int = paid.get(key, BUILDINGS[kind_of(key)].cost)
	buildings.erase(key)
	paid.erase(key)
	return back


## Unlocks every building whose needs are met. Returns the new ones, to announce.
func unlock() -> Array[String]:
	var out: Array[String] = []
	for kind: String in BUILDINGS:
		if not unlocked.has(kind) and TownTech.missing(kind, self) == "":
			unlocked[kind] = true
			out.append(kind)
	return out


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
		if not _touches(key, joined):
			continue
		var room: Dictionary = BUILDINGS[kind_of(key)].people
		for job: String in room:
			var count: int = room[job] + (LOFT_ROOM if job == "villager" and knows("lofts") else 0)
			for i in count:
				out.append([key, job])
	return out


## Brings the people in line with the buildings. Those whose home is gone take another place or leave,
## staff move in at once, and up to this many others arrive. Returns the newcomers.
func settle(arrivals := 0) -> Array:
	var free := places()
	var homeless := []
	for p: Dictionary in people:
		var at := free.find([p.home, p.job])
		if at >= 0:
			free.remove_at(at)
		else:
			homeless.append(p)
	for p: Dictionary in homeless:
		var at := free.find_custom(func(place: Array): return place[1] == p.job)
		if at >= 0:
			p.home = free[at][0]
			free.remove_at(at)
		else:
			people.erase(p)
	var newcomers := []
	free.shuffle()
	for place: Array in free:
		if not place[1] in Townsfolk.STAFF:
			if arrivals <= 0:
				continue
			arrivals -= 1
		var person := Townsfolk.create(_next_id, place[1], place[0], people)
		_next_id += 1
		people.append(person)
		newcomers.append(person)
	return newcomers


## Money the town brings in each day.
func income() -> int:
	return people.size() * TAX * (2 if knows("market") else 1) + (INN_RENT if is_working("inn") else 0)


## Call once when a day begins. People move in, and the town's money for the day is returned.
func new_day() -> int:
	arrived = settle(ARRIVALS + (2 if knows("signposts") else 0))
	return income()


# --- Saving ------------------------------------------------------------------

func to_data() -> Dictionary:
	var data := {"campfire": [CAMPFIRE.x, CAMPFIRE.y], "roads": [], "buildings": {}, "decorations": [], "paid": paid, "people": people, "learned": learned.keys(), "unlocked": unlocked.keys(), "laura_saved": laura_saved, "lord_visited": lord_visited, "next_id": _next_id}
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
	out.lord_visited = data.get("lord_visited", false)
	for kind: String in data.get("unlocked", []):
		out.unlocked[kind] = true
	for key: String in out.buildings:
		out.unlocked[kind_of(key)] = true
	if not data.has("unlocked"):
		out.unlock() # Nothing to announce: these could already be built before buildings were locked.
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
