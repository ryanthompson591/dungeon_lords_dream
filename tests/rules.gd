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
	check(d.why_not_dig(Vector2i(5, 5), 99) != "", "tunnels grow from the cave mouth")
	check(d.why_not_dig(Vector2i(15, 18), 99) != "", "the cave mouth is already open")
	check(d.why_not_dig(Vector2i(15, 20), 99) != "", "tunnels stay on the map")
	check(d.why_not_dig(Vector2i(15, 16), 0) != "", "digging costs reverie")
	for y in range(16, 9, -1):
		check(d.why_not_dig(Vector2i(15, y), 1) == "" and d.dig(Vector2i(15, y)) == -1, "dig %d" % y)
	check(d.why_not_place("mage", Vector2i(3, 3), 99) != "", "nothing can stand in solid rock")
	check(d.why_not_place("mage", Vector2i(15, 18), 99) != "", "nothing can stand in the cave mouth")
	check(d.why_not_place("mage", Vector2i(15, 12), 6) != "" and d.why_not_place("mage", Vector2i(15, 12), 7) == "", "monsters cost reverie")
	check(d.place("mage", Vector2i(15, 12)) == -7, "a mage costs 7")
	check(d.why_not_place("skeleton", Vector2i(15, 12), 0) == "" and d.place("skeleton", Vector2i(15, 12)) == 2, "swapping pays the difference")
	check(d.place(DungeonLayout.CHEST, Vector2i(15, 10)) == -5, "a chest costs 5")
	check(d.monster_count() == 1 and d.chest_count() == 1, "monsters and chests are counted")
	var steps := {}
	var paths := d.paths_to(DungeonLayout.ENTRANCE.get_center(), steps)
	check(steps[Vector2i(15, 10)] == 8 and paths[Vector2i(15, 10)] == Vector2i(15, 11), "paths lead home")
	var copy := DungeonLayout.from_data(JSON.parse_string(JSON.stringify(d.to_data())))
	check(copy.tunnels == d.tunnels and copy.things == d.things, "the dungeon survives saving")
	check(d.erase(Vector2i(15, 12)) == 5 and d.is_floor(Vector2i(15, 12)), "erasing takes the monster first, at full price")
	check(d.erase(Vector2i(15, 12)) == 1 and not d.is_floor(Vector2i(15, 12)), "then the tunnel")
	check(d.cut_off_tiles().size() == 2, "cut-off tunnels are noticed")
	check(d.erase(Vector2i(15, 18)) == 0, "the cave mouth can't be erased")
	var day := 15 * DungeonLayout.TUNNEL_COST + 2 * DungeonLayout.cost_of("skeleton") + DungeonLayout.CHEST_COST
	check(day == 30 and Game.FIRST_NIGHT_REVERIE == day, "15 tunnels, 2 skeletons and a chest cost one day's reverie")


func _check_town() -> void:
	var t := TownLayout.new()
	check(t.roads.is_empty() and t.buildings.is_empty(), "the town starts as just a campfire")
	check(t.why_not_road(TownLayout.CAMPFIRE, 99) != "", "no road over the campfire")
	var fire := TownLayout.CAMPFIRE
	check(t.why_not_road(fire + Vector2i(1, 0), 0) != "", "no road without gold")
	check(t.why_not_building("inn", fire - Vector2i.ONE, 999) != "", "no building over the campfire")
	check(t.why_not_building("inn", fire + Vector2i(3, 0), 99) != "" and t.why_not_building("inn", fire + Vector2i(3, 0), 100) == "", "buildings cost gold")
	t.buildings["inn"] = fire + Vector2i(3, 0)
	check(t.why_not_building("inn", fire - Vector2i(6, 3), 999) != "", "one of each building")
	t.roads[fire + Vector2i(2, 0)] = true
	check(not t.is_working("inn"), "a road that misses the fire isn't enough")
	t.roads[fire + Vector2i(1, 0)] = true
	check(t.is_working("inn"), "a road to the fire opens the building")
	_check_land()


func _check_land() -> void:
	var fire := TownLayout.CAMPFIRE
	var t := TownLayout.new()
	var blocked := []
	for x in 15:
		for y in 10:
			var tile := Vector2i(x, y) + fire - TownLayout.FIRST_CAMPFIRE
			if tile != fire and (t.why_not_road(tile, 99) != "" or TownLand.climb(tile, 2) > TownLand.STEEP_BUILDING):
				blocked.append(tile - fire)
	check(blocked.is_empty(), "everything on the first map can still be built on %s" % [blocked])
	var free := 0
	for x in TownLayout.SIZE.x:
		for y in TownLayout.SIZE.y:
			free += int(t.why_not_road(Vector2i(x, y), 99) == "")
	check(free > 150 * 6, "there is much more room than the first map's 150 tiles (%d)" % free)
	var start := fire + TownLand.BRIDGE.position
	for x in TownLand.BRIDGE.size.x:
		check(TownLand.is_water(start + Vector2i(x, 0)) and TownLand.is_water(start + Vector2i(x, 1)), "the bridge crosses water")
	check(not TownLand.is_water(start - Vector2i(1, 0)) and not TownLand.is_water(start + Vector2i(TownLand.BRIDGE.size.x, 0)), "the bridge reaches both banks")
	check(t.why_not_road(start + Vector2i(0, 1), 99) != "" and t.why_not_building("inn", start + Vector2i(0, 1), 999) != "", "nothing is built in the river")
	t.buildings["inn"] = start + Vector2i(5, 0)
	t.roads[start + Vector2i(4, 0)] = true
	check(not t.is_working("inn"), "the bridge alone doesn't open a building across the river")
	for x in range(1, start.x - fire.x):
		t.roads[fire + Vector2i(x, 1)] = true
	t.roads[fire + Vector2i(0, 1)] = true
	check(t.is_working("inn"), "a road over the bridge does")
	var copy := TownLayout.from_data(JSON.parse_string(JSON.stringify(t.to_data())))
	check(copy.roads == t.roads and copy.buildings == t.buildings, "the town survives saving")
	var old := TownLayout.from_data({"roads": [[8, 4]], "buildings": {"inn": [9, 4]}})
	check(old.buildings["inn"] == fire + Vector2i(2, 0) and old.is_working("inn"), "a town from the smaller map keeps its place by the fire")


func _check_saving() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	check(Game.max_hitpoints() == 100 and Game.weapon_damage() == 10 and Game.gear == ["dagger"], "the hero starts with 100 hitpoints and a dagger")
	Game.phase = "town"
	Game.gold = 57
	Game.day = 4
	Game.reverie = 11
	check(Game.gain_xp(39) == 0 and Game.gain_xp(1) == 1 and Game.max_hitpoints() == 110 and Game.weapon_damage() == 11, "40 experience makes level 2")
	check(Game.gain_xp(65) == 1 and Game.level == 3 and Game.xp == 5, "leftover experience carries over")
	Game.level = 1
	Game.town.buildings["house"] = TownLayout.CAMPFIRE + Vector2i(1, 0)
	check(Game.max_hitpoints() == 100, "a house with no road gives nothing")
	Game.town.buildings["house"] = TownLayout.CAMPFIRE + Vector2i(2, 0)
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	check(Game.max_hitpoints() == 125, "a house on a road adds 25 hitpoints")
	Game.gain_item("sword")
	check(Game.weapon_damage() == 20, "a better weapon goes straight into his hand")
	Game.gain_item("knight_shield")
	check(Game.guard() == 2, "a shield blocks")
	Game.gain_item("greatsword")
	Game.equip("greatsword")
	check(Game.guard() == 0 and Game.weapon_damage() == 40, "two-handed weapons leave no hand for the shield")
	Game._start_run()
	Game.gain_item("vigor_ring")
	check(Game.max_hitpoints() == 150, "charms work")
	Game._lose_finds()
	check(Game.max_hitpoints() == 125 and not "vigor_ring" in Game.gear and "greatsword" in Game.gear, "death takes only this run's finds")
	Game.sharpened["greatsword"] = 1
	Game.save_game()
	Game._reset()
	check(Game.load_game(), "save loads")
	check(Game.gold == 57 and Game.day == 4 and Game.reverie == 11 and Game.xp == 5 and Game.max_hitpoints() == 125 and Game.weapon_damage() == 45 and Game.phase == "town", "everything survives saving")
	_write('{"version":1,"day":3,"gold":20,"house_built":true,"rooms":[[2,2,"skeleton"]],"phase":"crawl"}')
	check(Game.load_game() and Game.day == 3 and Game.gold == 120 and Game.phase == "dream", "a save from the first version keeps its gold")
	_write('{"version":2,"phase":"town","day":5,"gold":70,"reverie":6,"room_limit":5,"dungeon":{"rooms":[],"tunnels":[],"doors":[]},"town":{"roads":[[8,4]],"buildings":{"inn":[9,4]}},"gear":["dagger","axe"],"equipped":{"weapon":"axe","shield":"","charm":""},"sharpened":{"axe":1},"potions":1,"slain":9,"deaths":2}')
	check(Game.load_game() and Game.gold == 70 and Game.town.is_working("inn") and Game.weapon_damage() == 35 and Game.reverie == 66 and Game.phase == "dream", "a save from the second version keeps the town and gear")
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
