class_name TownCrowd
extends Node3D
## Puts the town's people on its roads. Everyone walks where a road joins the campfire, bridge included.

const READABLE := 4.5 # How close the hero must be to read someone's name.
const MOST_OUTDOORS := 30 # Beyond this the rest are taken to be at home.

var land: TownScenery
var hero: Hero
var names_shown := true

var _roads := AStar2D.new()
var _doors := {} # Building -> the road tiles beside it
var _walkers := {} # Person's id -> Villager


## Only the closest person's name is shown, so that names never pile up.
func _process(_delta: float) -> void:
	var closest: Villager = null
	var gap := READABLE
	for v: Villager in _walkers.values():
		var away := v.position.distance_to(hero.position)
		if names_shown and v.visible and away < gap:
			gap = away
			closest = v
	for v: Villager in _walkers.values():
		v.show_name(v == closest)


## Call whenever roads, buildings or people change.
func refresh(town: TownLayout) -> void:
	_map_roads(town)
	var out := {}
	if _roads.get_point_count() > 1:
		for p: Dictionary in town.people.slice(0, MOST_OUTDOORS):
			out[p.id] = p
	for id: int in _walkers.keys():
		if not out.has(id):
			_walkers[id].queue_free()
			_walkers.erase(id)
	for id: int in out:
		if not _walkers.has(id):
			var v := Villager.new()
			v.person = out[id]
			v.crowd = self
			v.position = _start(v.person)
			add_child(v)
			_walkers[id] = v
		else:
			_walkers[id]._path.clear() # The road may have gone from under the way they chose.


func size() -> int:
	return _walkers.size()


func on_ground(at: Vector3) -> Vector3:
	at.y = land.ground(at.x, at.z)
	if TownLand.bridge_rect().has_point(Vector2(at.x, at.z)):
		at.y = TownLand.deck_height(at.x)
	return at


func at_a_door(at: Vector3) -> bool:
	var tile := TownLayout.tile_at(at)
	return _doors.values().any(func(tiles: Array): return tile in tiles)


## A tile worth walking to: home, a building, the fire, or just along the road.
func somewhere(person: Dictionary) -> Vector2i:
	var roll := randf()
	if roll < 0.25 and _doors.has(person.home):
		return _doors[person.home].pick_random()
	if roll < 0.7 and not _doors.is_empty():
		return _doors.values().pick_random().pick_random()
	if roll < 0.85:
		return TownLayout.CAMPFIRE
	return Vector2i(_roads.get_point_position(Array(_roads.get_point_ids()).pick_random()))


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


func _start(person: Dictionary) -> Vector3:
	var tile := somewhere(person)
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
	for key: String in town.buildings:
		var rect := TownLayout.rect_of(town.buildings[key])
		for tile: Vector2i in joined:
			if tile != TownLayout.CAMPFIRE and rect.grow(1).has_point(tile) and (rect.grow_individual(1, 0, 1, 0).has_point(tile) or rect.grow_individual(0, 1, 0, 1).has_point(tile)):
				_doors.get_or_add(key, []).append(tile)


func _id(tile: Vector2i) -> int:
	return tile.y * TownLayout.SIZE.x + tile.x
