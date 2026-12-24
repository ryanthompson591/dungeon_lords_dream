class_name TownLayout
extends RefCounted
## What has been built around the campfire. A building only opens once roads join it to the fire.

const SIZE := Vector2i(15, 10)
const CAMPFIRE := Vector2i(7, 4)
const ROAD_COST := 1
const FOOTPRINT := 2 # Every building covers 2x2 tiles.

const BUILDINGS := {
	"house": {"name": "House", "cost": 100, "model": "building_home_A_red", "scale": 6.4,
		"does": "A real bed: one more heart."},
	"blacksmith": {"name": "Blacksmith", "cost": 120, "model": "building_blacksmith_red", "scale": 4.4,
		"does": "Sharpens your weapons."},
	"tavern": {"name": "Tavern", "cost": 80, "model": "building_tavern_yellow", "scale": 4.5,
		"does": "Sells healing potions."},
	"inn": {"name": "Inn", "cost": 100, "model": "building_home_B_yellow", "scale": 5.2,
		"does": "Travellers pay 10 gold a day."},
	"church": {"name": "Church", "cost": 150, "model": "building_church_blue", "scale": 4.8,
		"does": "Once per crawl, death lets you go."},
	"guild": {"name": "Adventurers guild", "cost": 200, "model": "building_barracks_green", "scale": 3.8,
		"does": "+1 Reverie for every monster slain."},
}

var roads := {} # Vector2i -> true
var buildings := {} # kind -> top-left tile


static func rect_of(corner: Vector2i) -> Rect2i:
	return Rect2i(corner, Vector2i.ONE * FOOTPRINT)


## Which building covers a tile, or "".
func building_at(tile: Vector2i) -> String:
	for kind: String in buildings:
		if rect_of(buildings[kind]).has_point(tile):
			return kind
	return ""


func why_not_road(tile: Vector2i, gold: int) -> String:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(tile):
		return "That is outside the clearing."
	if tile == CAMPFIRE or roads.has(tile) or building_at(tile) != "":
		return "Something is already here."
	if gold < ROAD_COST:
		return "Each road tile costs %d gold." % ROAD_COST
	return ""


func why_not_building(kind: String, corner: Vector2i, gold: int) -> String:
	if buildings.has(kind):
		return "You already have this building."
	var rect := rect_of(corner)
	if not Rect2i(Vector2i.ZERO, SIZE).encloses(rect):
		return "That is outside the clearing."
	if rect.has_point(CAMPFIRE):
		return "Leave room for the campfire."
	for x in FOOTPRINT:
		for y in FOOTPRINT:
			var t := corner + Vector2i(x, y)
			if roads.has(t) or building_at(t) != "":
				return "Something is already here."
	if gold < BUILDINGS[kind].cost:
		return "%s costs %d gold. You have %d." % [BUILDINGS[kind].name, BUILDINGS[kind].cost, gold]
	return ""


## Road tiles joined to the campfire.
func joined_roads() -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = [CAMPFIRE]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		for side in DungeonLayout.SIDES:
			var n := tile + side
			if roads.has(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


## Built, and joined to the campfire by road.
func is_working(kind: String) -> bool:
	if not buildings.has(kind):
		return false
	var joined := joined_roads()
	for x in FOOTPRINT:
		for y in FOOTPRINT:
			for side in DungeonLayout.SIDES:
				if joined.has(buildings[kind] + Vector2i(x, y) + side):
					return true
	return false


func to_data() -> Dictionary:
	var data := {"roads": [], "buildings": {}}
	for t: Vector2i in roads:
		data.roads.append([t.x, t.y])
	for kind: String in buildings:
		data.buildings[kind] = [buildings[kind].x, buildings[kind].y]
	return data


static func from_data(data: Dictionary) -> TownLayout:
	var out := TownLayout.new()
	for t: Array in data.roads:
		out.roads[Vector2i(int(t[0]), int(t[1]))] = true
	for kind: String in data.buildings:
		out.buildings[kind] = Vector2i(int(data.buildings[kind][0]), int(data.buildings[kind][1]))
	return out
