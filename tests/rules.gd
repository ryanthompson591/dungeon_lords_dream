extends Node
## Checks the dungeon rules and saving: godot --headless res://tests/rules.tscn

var _failed := 0


func _ready() -> void:
	_check_dungeon()
	_check_town()
	_check_saving()
	print("RULES: ", "PASS" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(mini(_failed, 1))


func _check_dungeon() -> void:
	var d := DungeonLayout.new()
	check(not d.add_room(Rect2i(14, 16, 3, 3), "skeleton", 3), "rooms can't overlap the cave mouth")
	check(not d.add_room(Rect2i(29, 0, 3, 3), "skeleton", 3), "rooms stay on the map")
	check(DungeonLayout.room_rect(Vector2i(30, 0), 6) == Rect2i(25, 0, 6, 6), "rooms are nudged back onto the map")
	check(d.add_room(Rect2i(13, 10, 4, 4), "skeleton", 3), "a 4x4 room")
	check(d.add_room(Rect2i(5, 10, 3, 3), "treasure", 3), "a 3x3 room")
	check(d.add_room(Rect2i(22, 3, 6, 6), "mage", 3), "a 6x6 room")
	check(not d.add_room(Rect2i(0, 0, 3, 3), "skeleton", 3), "no room past the limit")
	check(d.add_room(Rect2i(0, 0, 3, 3), "skeleton", 4), "a higher limit allows another")
	check(d.erase(Vector2i(1, 1)) and d.room_count() == 3, "a room can be erased")
	check(d.unreachable_rooms().size() == 3, "rooms start unconnected")
	check(d.plan_tunnel(Vector2i(0, 19), Vector2i(15, 11)).why != "", "a tunnel can't start in solid rock")
	check(d.plan_tunnel(Vector2i(13, 10), Vector2i(14, 11)).why != "", "a tunnel can't join a room to itself")
	var plan := d.plan_tunnel(DungeonLayout.ENTRANCE.get_center(), Vector2i(14, 11))
	check(d.dig(plan) and plan.tiles.size() == 3 and plan.doors.size() == 2, "a straight tunnel with a door at each end")
	check(d.unreachable_rooms().size() == 2, "the tunnel connects its room")
	check(d.dig(d.plan_tunnel(Vector2i(14, 11), Vector2i(6, 11))) and d.dig(d.plan_tunnel(Vector2i(15, 14), Vector2i(25, 5))), "tunnels from rooms and from tunnels")
	check(d.unreachable_rooms().is_empty(), "everything is connected")
	var tile := Vector2i(6, 11)
	var steps := 0
	var paths := d.paths_to(DungeonLayout.ENTRANCE.get_center())
	while tile != DungeonLayout.ENTRANCE.get_center() and steps < 100:
		if not d.is_open(tile, paths[tile]):
			check(false, "every step of a path is walkable")
		tile = paths[tile]
		steps += 1
	check(steps < 100, "a path leads home")
	check(d.total_danger() == 2 * 1 + 4 * 2 and DungeonLayout.chest_gold(10) == 90, "danger makes chests richer")
	var copy := DungeonLayout.from_data(JSON.parse_string(JSON.stringify(d.to_data())))
	check(copy.rooms == d.rooms and copy.tunnels == d.tunnels and copy.doors == d.doors, "the dungeon survives saving")
	check(not d.erase(DungeonLayout.ENTRANCE.position), "the cave mouth can't be erased")
	d.erase(Vector2i(14, 11))
	check(d.unreachable_rooms().size() == 1, "erasing a room breaks the way through it")
	var orphan := false
	for e: Vector4i in d.doors:
		orphan = orphan or not d.is_floor(Vector2i(e.x, e.y)) or not d.is_floor(Vector2i(e.z, e.w))
	check(not orphan, "erasing a room removes its doors")


func _check_town() -> void:
	var t := TownLayout.new()
	check(t.roads.is_empty() and t.buildings.is_empty(), "the town starts as just a campfire")
	check(t.why_not_road(TownLayout.CAMPFIRE, 99) != "", "no road over the campfire")
	check(t.why_not_road(Vector2i(8, 4), 0) != "", "no road without gold")
	check(t.why_not_building("inn", Vector2i(6, 3), 999) != "", "no building over the campfire")
	check(t.why_not_building("inn", Vector2i(10, 4), 99) != "" and t.why_not_building("inn", Vector2i(10, 4), 100) == "", "buildings cost gold")
	t.buildings["inn"] = Vector2i(10, 4)
	check(t.why_not_building("inn", Vector2i(1, 1), 999) != "", "one of each building")
	t.roads[Vector2i(9, 4)] = true
	check(not t.is_working("inn"), "a road that misses the fire isn't enough")
	t.roads[Vector2i(8, 4)] = true
	check(t.is_working("inn"), "a road to the fire opens the building")


func _check_saving() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	check(Game.max_hearts() == 3 and Game.weapon_damage() == 1 and Game.gear == ["dagger"], "the hero starts with three hearts and a dagger")
	Game.phase = "town"
	Game.gold = 57
	Game.day = 4
	Game.reverie = 11
	check(Game.buy_room() and Game.room_limit == 4 and Game.reverie == 3 and not Game.buy_room(), "reverie buys another room, and the next costs more")
	Game.town.buildings["house"] = Vector2i(8, 4)
	check(Game.max_hearts() == 3, "a house with no road gives nothing")
	Game.town.buildings["house"] = Vector2i(9, 4)
	Game.town.roads[Vector2i(8, 4)] = true
	check(Game.max_hearts() == 4, "a house on a road adds a heart")
	Game.gain_item("sword")
	check(Game.weapon_damage() == 2, "a better weapon goes straight into his hand")
	Game.gain_item("knight_shield")
	check(Game.guard() == 2, "a shield blocks")
	Game.gain_item("greatsword")
	Game.equip("greatsword")
	check(Game.guard() == 0 and Game.weapon_damage() == 4, "two-handed weapons leave no hand for the shield")
	Game._start_run()
	Game.gain_item("vigor_ring")
	check(Game.max_hearts() == 5, "charms work")
	Game._lose_finds()
	check(Game.max_hearts() == 4 and not "vigor_ring" in Game.gear and "greatsword" in Game.gear, "death takes only this run's finds")
	Game.sharpened["greatsword"] = 1
	Game.save_game()
	Game._reset()
	check(Game.load_game(), "save loads")
	check(Game.gold == 57 and Game.day == 4 and Game.reverie == 3 and Game.room_limit == 4 and Game.max_hearts() == 4 and Game.weapon_damage() == 5 and Game.phase == "town", "everything survives saving")
	_write('{"version":1,"day":3,"gold":20,"house_built":true,"rooms":[[2,2,"skeleton"]],"phase":"crawl"}')
	check(Game.load_game() and Game.day == 3 and Game.gold == 120 and Game.phase == "dream", "a save from the first version keeps its gold")
	for bad: String in ["", "not json", "[]", "{}"]:
		_write(bad)
		check(not Game.load_game(), "damaged save is refused: '%s'" % bad)
	var rng := RandomNumberGenerator.new()
	var all_ids := Items.ALL.keys()
	check(Items.roll(["dagger"], 0, rng) in all_ids, "the first chest always holds gear")
	for i in 200:
		var find := Items.roll(all_ids, 50, rng)
		if not find in ["", "potion"]:
			check(false, "no duplicate gear")
	DirAccess.remove_absolute(Game.save_path)


func _write(text: String) -> void:
	FileAccess.open(Game.save_path, FileAccess.WRITE).store_string(text)


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("  ok    " if ok else "  FAIL  ", what)
