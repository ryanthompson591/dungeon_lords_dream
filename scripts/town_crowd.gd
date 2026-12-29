class_name TownCrowd
extends Node3D
## Puts the town's people in its buildings and on its roads, and lets them speak to the hero. Everyone walks where a road joins the campfire, bridge included.

const READABLE := 4.5 # How close the hero must be to read someone's name.
const EARSHOT := 3.8 # How close he must pass for them to speak.
const FROM_SITE := 3.45 # How far from the middle of a building site its builders stand.
const BETWEEN_LINES := 2.2 # Seconds before the next person speaks.

var land: TownScenery
var hero: Hero
var names_shown := true

var _roads := AStar2D.new()
var _doors := {} # Building -> the ways in, as [road tile, point just inside]
var _sights: Array[Vector2i] = [] # Road tiles beside a decoration
var _town: TownLayout
var _begun := false
var _hush := 1.5 # Seconds until anyone may speak
var _bubbles := CanvasLayer.new()
var _walkers := {} # Person's id -> Villager
var _site_lines := 0 # How often a builder at work has spoken.


func _ready() -> void:
	_bubbles.layer = 0 # Under the game's own buttons and messages.
	add_child(_bubbles)


## Only the closest person's name is shown, so that names never pile up. They speak one at a time too.
func _process(delta: float) -> void:
	var closest: Villager = null
	var speaker: Villager = null
	for v: Villager in _walkers.values():
		var away := v.position.distance_to(hero.position)
		if names_shown and v.visible and away < READABLE:
			if closest == null or away < closest.position.distance_to(hero.position):
				closest = v
			if away < EARSHOT and v.can_speak() and (speaker == null or away < speaker.position.distance_to(hero.position)):
				speaker = v
	for v: Villager in _walkers.values():
		v.show_name(v == closest)
	_hush -= delta
	if speaker and _hush <= 0.0:
		_hush = BETWEEN_LINES
		speaker.speak(_bubbles)


## Call whenever roads, buildings, decorations or people change.
func refresh(town: TownLayout) -> void:
	_town = town
	_map_roads(town)
	var here := {}
	if _roads.get_point_count() > 1:
		for p: Dictionary in town.people:
			here[p.id] = p
		if Game.laura_up:
			var laura := Townsfolk.laura()
			here[laura.id] = laura
	for id: int in _walkers.keys():
		if not here.has(id):
			_walkers[id].queue_free()
			_walkers.erase(id)
	var sites := _places_at_sites()
	var new := here.keys().filter(func(id: int): return not _walkers.has(id))
	new.shuffle()
	# At first, the usual share of people are out. Whoever moves in later is seen arriving.
	var out := new.size() if _begun else maxi(1, roundi(new.size() * Villager.TIME_OUT))
	var opening := not _begun
	_begun = true
	for v: Villager in _walkers.values():
		v.site = sites.get(v.person.id, {})
		v.rethink()
	for i in new.size():
		var v := Villager.new()
		v.person = here[new[i]]
		v.crowd = self
		v.position = _start()
		v.begin(i < out or not has_door(v.person.home), randf_range(0.0, 3.0) if i < out else randf_range(5.0, 200.0))
		if sites.has(v.person.id):
			v.site = sites[v.person.id]
			v.begin(true, 0.0)
			if opening: # They have been at it since morning.
				v.position = on_ground(v.site.at)
		add_child(v)
		_walkers[new[i]] = v


## Where each builder at work stands and looks: {"at", "look"} by their id.
func _places_at_sites() -> Dictionary:
	var out := {}
	var taken: Array[Vector3] = []
	var at_work := _town.builders_at_work()
	for id: int in at_work:
		for spot: Dictionary in _beside(_town.buildings[at_work[id]]):
			if not spot.at in taken:
				taken.append(spot.at)
				out[id] = spot
				break
	return out


## The clear spots around a building, those the camera sees best first.
func _beside(corner: Vector2i) -> Array:
	var out := []
	var middle := TownLayout.building_center(corner)
	for along: float in [-1.1, 1.1]:
		for side: Vector3 in [Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
			var at := middle + side * FROM_SITE + Vector3(side.z, 0, side.x) * along
			var tile := TownLayout.tile_at(at)
			if (_town.is_road(tile) or not _town.is_taken(tile)) and not TownLand.is_water(tile):
				out.append({"at": at, "look": -side})
	return out


## What a builder at work says next.
func site_line(person: Dictionary) -> String:
	_site_lines += 1
	return SmallTalk.BUILDING_HINT if _site_lines % 2 == 1 and not person.has("says") else SmallTalk.line(person, "site")


## The way to a spot that may be off the road.
func way_to_spot(from: Vector3, at: Vector3, side: float) -> Array[Vector3]:
	var out := way(from, Vector2i(_roads.get_point_position(_roads.get_closest_point(TownLayout.tile_at(at)))), side)
	out.append(at)
	return out


func size() -> int:
	return _walkers.size()


func on_ground(at: Vector3) -> Vector3:
	at.y = land.ground(at.x, at.z)
	if TownLand.bridge_rect().has_point(Vector2(at.x, at.z)):
		at.y = TownLand.deck_height(at.x)
	return at


func has_door(building: String) -> bool:
	return _doors.has(building)


## One of the ways into a building: the road tile beside it, and a point just inside the wall.
func door(building: String) -> Array:
	return _doors[building].pick_random()


## A tile worth walking to: beside a decoration, a building, the fire, or just along the road.
func somewhere() -> Vector2i:
	var roll := randf()
	if roll < 0.4 and not _sights.is_empty():
		return _sights.pick_random()
	if roll < 0.75 and not _doors.is_empty():
		return _doors.values().pick_random().pick_random()[0]
	if roll < 0.88:
		return TownLayout.CAMPFIRE
	return Vector2i(_roads.get_point_position(Array(_roads.get_point_ids()).pick_random()))


## A free place at a decoration beside a road tile, or {}: the decoration's tile and kind, where to
## stand or sit, and which way to look.
func stop_beside(road: Vector2i, but_not: Vector2i) -> Dictionary:
	for side: Vector2i in DungeonLayout.SIDES:
		var tile := road + side
		if tile == but_not or not _town.decorations.has(tile):
			continue
		var kind: String = _town.decorations[tile]
		var look := Vector3(side.x, 0, side.y)
		var middle := Decoration.middle(_town, tile)
		if kind == "bench":
			if _town.facing(tile) != -side:
				continue # Nobody climbs over the back.
			look = -look
		var across := Vector3(look.z, 0, -look.x)
		var spots := []
		match kind:
			"bench": spots = [middle + across * 0.42, middle - across * 0.42]
			"fountain": spots = [middle - look * 1.4 + across * 0.45, middle - look * 1.4 - across * 0.45]
			_: spots = [middle - look * 1.0 + across * 0.3]
		for at: Vector3 in spots:
			if not _walkers.values().any(func(v: Villager): return not v.stop.is_empty() and v.stop.at.is_equal_approx(at)):
				return {"tile": tile, "kind": kind, "at": at, "look": look}
	return {}


## Points to walk through from a position to a tile, keeping to the right-hand side.
func way(from: Vector3, to: Vector2i, side: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _roads.get_point_count() == 0:
		return out
	var here := TownLayout.tile_at(from)
	var start := _id(here) if _roads.has_point(_id(here)) else _roads.get_closest_point(here)
	var tiles := _roads.get_point_path(start, _id(to))
	for i in tiles.size():
		var tile := Vector2i(tiles[i])
		var next := tiles[mini(i + 1, tiles.size() - 1)] - tiles[maxi(i - 1, 0)]
		var right := Vector3(-next.y, 0, next.x).normalized() * side
		var at := TownLayout.tile_center(tile)
		if tile == TownLayout.CAMPFIRE:
			if i > 0:
				break # Stop at the edge of the fire, not in it.
			continue
		if i == tiles.size() - 1:
			right += Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		out.append(at + right)
	return out


func _start() -> Vector3:
	var tile := somewhere()
	if tile == TownLayout.CAMPFIRE:
		tile = Vector2i(_roads.get_point_position(_roads.get_point_connections(_id(tile))[0]))
	return on_ground(TownLayout.tile_center(tile) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))


func _map_roads(town: TownLayout) -> void:
	_roads.clear()
	var joined := town.joined_roads()
	joined[TownLayout.CAMPFIRE] = true
	for tile: Vector2i in joined:
		# Crossing the fire's own tile costs more, so they go round it if there is a way.
		_roads.add_point(_id(tile), tile, 6.0 if tile == TownLayout.CAMPFIRE else 1.0)
	for tile: Vector2i in joined:
		for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if joined.has(tile + side):
				_roads.connect_points(_id(tile), _id(tile + side))
	_doors = {}
	_sights = []
	for tile: Vector2i in joined:
		if tile == TownLayout.CAMPFIRE:
			continue
		for side: Vector2i in DungeonLayout.SIDES:
			var building := town.building_at(tile + side)
			if town.level_of(building) > 0:
				_doors.get_or_add(building, []).append([tile, TownLayout.tile_center(tile) + Vector3(side.x, 0, side.y) * 2.5])
			elif building == "" and town.decorations.has(tile + side):
				_sights.append(tile)


func _id(tile: Vector2i) -> int:
	return tile.y * TownLayout.SIZE.x + tile.x
