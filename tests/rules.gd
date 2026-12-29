extends Node
## Checks the dungeon rules and saving: godot --headless res://tests/rules.tscn

var _failed := 0


func _ready() -> void:
	_check_dungeon()
	_check_stairs()
	_check_town()
	_check_decorations()
	_check_builders()
	_check_potions()
	_check_people()
	_check_unlocks()
	_check_smith_and_friends()
	_check_items()
	_check_store()
	_check_skills()
	_check_traps()
	_check_rooms()
	_check_allies()
	_check_money()
	_check_bank()
	_check_saving()
	_check_unlocked()
	_check_starts()
	print("RULES: ", "PASS" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(mini(_failed, 1))


## A dungeon tile, counted so that the middle of the cave mouth is (15, 18).
func at(x: int, y: int) -> Vector2i:
	return DungeonLayout.ENTRANCE.get_center() + Vector2i(x - 15, y - 18)


func _check_stairs() -> void:
	var d := Dungeon.new()
	for y in range(16, 9, -1):
		d.level(1).dig(at(15, y))
	check(d.why_not_place(1, "stairs_down", at(14, 12), 99) != "" and d.why_not_place(1, "stairs_down", at(15, 12), 9) != "" and d.why_not_place(1, "stairs_down", at(15, 12), 10) == "", "stairs need a tunnel and cost 10")
	check(d.why_not_place(1, "stairs_up", at(15, 12), 99) != "" and d.why_not_place(1, "orc", at(15, 12), 99) != "", "nothing leads up from the first level, and no orc lives there")
	check(d.level(2).why_not_dig(at(15, 12), 99) != "", "the second level can't be dug without stairs")
	check(d.place(1, "stairs_down", at(15, 12)) == -10 and d.level(2).things == {at(15, 12): "stairs_up"} and d.level(2).tunnels.is_empty(), "both ends are built at once")
	check(d.why_not_place(1, "skeleton", at(15, 12), 99) != "" and d.why_not_place(2, "goblin", at(15, 12), 99) != "", "nothing else fits on stairs")
	for y in [11, 10, 9, 8]:
		check(d.level(2).why_not_dig(at(15, y), 9) == "" and d.level(2).dig(at(15, y)) == -1, "dig below, from the stairs")
	check(d.why_not_place(2, "skeleton", at(15, 10), 99) != "" and d.why_not_place(2, "stairs_down", at(15, 10), 99) != "" and d.why_not_place(2, "goblin", at(15, 10), 99) == "", "the second level has its own monsters, and no way further down")
	d.place(2, "goblin", at(15, 10))
	check(d.monster_count() == 1, "monsters are counted on all levels")
	var steps := d.steps_from_mouth()
	check(steps[0][at(15, 12)] == 6 and steps[1][at(15, 12)] == 7 and steps[1][at(15, 8)] == 11, "the way leads down the stairs")
	# Stairs up into solid rock, from where the first level can be dug on.
	check(d.place(2, "stairs_up", at(15, 8)) == -10 and d.level(1).why_not_dig(at(14, 8), 9) == "", "stairs up open a new part of the first level")
	d.level(1).dig(at(14, 8))
	steps = d.steps_from_mouth()
	check(steps[0][at(14, 8)] == 13 and d.level(1).cut_off_tiles(steps[0]).is_empty(), "which is reached from below")
	d.level(1).things[at(15, 10)] = "chest"
	check(d.why_not_place(2, "stairs_up", at(15, 10), 99) != "", "what stands above is in the way")
	check(d.why_not_place(2, "stairs_up", DungeonLayout.ENTRANCE.get_center(), 99) != "", "and so is the cave mouth")
	var copy := Dungeon.from_data(JSON.parse_string(JSON.stringify(d.level(1).to_data())), JSON.parse_string(JSON.stringify(d.deeper_data())))
	check([0, 1].all(func(i: int): return copy.levels[i].things == d.levels[i].things and copy.levels[i].tunnels == d.levels[i].tunnels and copy.levels[i].number == i + 1), "both levels survive saving")
	check(d.erase(2, at(15, 12)) == 10 and not d.level(1).things.has(at(15, 12)) and d.level(1).is_floor(at(15, 12)) and not d.level(2).is_floor(at(15, 12)), "erasing one end takes both, and pays back once")
	steps = d.steps_from_mouth()
	check(d.level(2).cut_off_tiles(steps[1]).size() == 4 and d.level(1).cut_off_tiles(steps[0]).size() == 2, "and what they led to is cut off")


func _check_dungeon() -> void:
	var d := DungeonLayout.new()
	check(d.why_not_dig(at(5, 5), 99) != "", "tunnels grow from the cave mouth")
	check(d.why_not_dig(at(15, 18), 99) != "", "the cave mouth is already open")
	check(d.why_not_dig(at(15, 21), 99) != "", "tunnels stay on the map")
	check(d.why_not_dig(at(15, 16), 0) != "", "digging costs reverie")
	for y in range(16, 9, -1):
		check(d.why_not_dig(at(15, y), 1) == "" and d.dig(at(15, y)) == -1, "dig %d" % y)
	check(d.why_not_place("mage", at(3, 3), 99) != "", "nothing can stand in solid rock")
	check(d.why_not_place("mage", at(15, 18), 99) != "", "nothing can stand in the cave mouth")
	check(d.why_not_place("mage", at(15, 12), 6) != "" and d.why_not_place("mage", at(15, 12), 7) == "", "monsters cost reverie")
	check(d.place("mage", at(15, 12)) == -7, "a mage costs 7")
	check(d.why_not_place("skeleton", at(15, 12), 0) == "" and d.place("skeleton", at(15, 12)) == 2, "swapping pays the difference")
	check(d.place(DungeonLayout.CHEST, at(15, 10)) == -5, "a chest costs 5")
	check(d.monster_count() == 1 and d.chest_count() == 1, "monsters and chests are counted")
	var steps := {}
	var paths := d.paths_to(DungeonLayout.ENTRANCE.get_center(), steps)
	check(steps[at(15, 10)] == 8 and paths[at(15, 10)] == at(15, 11), "paths lead home")
	var copy := DungeonLayout.from_data(JSON.parse_string(JSON.stringify(d.to_data())))
	check(copy.tunnels == d.tunnels and copy.things == d.things, "the dungeon survives saving")
	check(d.erase(at(15, 12)) == 5 and d.is_floor(at(15, 12)), "erasing takes the monster first, at full price")
	check(d.erase(at(15, 12)) == 1 and not d.is_floor(at(15, 12)), "then the tunnel")
	check(d.cut_off_tiles().size() == 2, "cut-off tunnels are noticed")
	check(d.erase(at(15, 18)) == 0, "the cave mouth can't be erased")
	for x in range(12, 19):
		for y in range(3, 11):
			d.tunnels[at(x, y)] = true
	check(d.why_not_place("captain", at(12, 5), 999) != "", "a boss needs a hall")
	check(d.why_not_place("captain", at(14, 5), 39) != "" and d.why_not_place("captain", at(14, 5), 40) == "" and d.place("captain", at(14, 5)) == -40, "a captain costs 40")
	check(d.why_not_place("captain", at(16, 5), 999) != "" and d.why_not_place("king", at(16, 5), 120) == "", "one of each boss")
	d.erase(at(13, 5))
	check(d.cramped_bosses().size() == 1 and d.cramped_bosses()[0] == at(14, 5), "a boss that loses its hall is noticed")
	check(DungeonLayout.depth_at(7) == 1 and DungeonLayout.depth_at(16) == 3 and DungeonLayout.worth_at(3) == 1.5, "deeper monsters are worth more")
	check(d.why_not_place("door", at(15, 4), 99) != "" and d.why_not_place("door", at(15, 14), 2) != "" and d.why_not_place("door", at(15, 14), 3) == "" and d.place("door", at(15, 14)) == -3, "a door costs 3 and needs rock on both sides")
	var monsters := d.monster_count()
	check(d.loose_doors().is_empty() and monsters == d.things.size() - d.chest_count() - 1, "a door is not a monster")
	d.dig(at(14, 14))
	check(d.loose_doors().size() == 1, "a door with no rock beside it is noticed")
	var day := 15 * DungeonLayout.TUNNEL_COST + 2 * DungeonLayout.cost_of("skeleton") + DungeonLayout.CHEST_COST
	check(day == 30 and Game.FIRST_NIGHT_REVERIE == day, "15 tunnels, 2 skeletons and a chest cost one day's reverie")


func _check_town() -> void:
	var t := TownLayout.new()
	check(t.roads.is_empty() and t.buildings.is_empty(), "the town starts as just a campfire")
	check(t.why_not_road(TownLayout.CAMPFIRE, 999) != "", "no road over the campfire")
	var fire := TownLayout.CAMPFIRE
	check(t.why_not_road(fire + Vector2i(1, 0), 0) != "", "no road without money")
	check("unlocked" in t.why_not_building("inn", fire + Vector2i(3, 0), 9990), "an inn can't be built at first")
	t.unlocked["inn"] = true
	check("campfire" in t.why_not_building("inn", fire - Vector2i.ONE, 9990), "no building over the campfire")
	check(t.why_not_building("inn", fire + Vector2i(3, 0), 999) != "" and t.why_not_building("inn", fire + Vector2i(3, 0), 1000) == "", "buildings cost money")
	t.buildings["inn"] = fire + Vector2i(3, 0)
	check(t.why_not_building("inn", fire - Vector2i(6, 3), 9990) != "", "one of each building")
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
			if tile != fire and (t.why_not_road(tile, 999) != "" or TownLand.climb(tile, 2) > TownLand.STEEP_BUILDING):
				blocked.append(tile - fire)
	check(blocked.is_empty(), "everything on the first map can still be built on %s" % [blocked])
	var free := 0
	for x in TownLayout.SIZE.x:
		for y in TownLayout.SIZE.y:
			free += int(t.why_not_road(Vector2i(x, y), 999) == "")
	check(free > 150 * 6, "there is much more room than the first map's 150 tiles (%d)" % free)
	var start := fire + TownLand.BRIDGE.position
	for x in TownLand.BRIDGE.size.x:
		check(TownLand.is_water(start + Vector2i(x, 0)) and TownLand.is_water(start + Vector2i(x, 1)), "the bridge crosses water")
	check(not TownLand.is_water(start - Vector2i(1, 0)) and not TownLand.is_water(start + Vector2i(TownLand.BRIDGE.size.x, 0)), "the bridge reaches both banks")
	check(t.why_not_road(start + Vector2i(0, 1), 999) != "" and t.why_not_building("house", start + Vector2i(0, 1), 9990) != "", "nothing is built in the river")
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


func _check_decorations() -> void:
	var fire := TownLayout.CAMPFIRE
	var t := TownLayout.new()
	var spot := fire + Vector2i(2, 1)
	check(t.why_not_decoration("fountain", spot, 399) != "" and t.why_not_decoration("fountain", spot, 400) == "", "a fountain costs money and nothing else")
	check(t.why_not_decoration("tree", fire, 999) != "" and t.why_not_decoration("tree", Vector2i(-1, 0), 999) != "" and t.why_not_decoration("tree", fire + TownLand.BRIDGE.position, 999) != "", "no trees in the fire, off the map or on the bridge")
	t.decorations[spot] = "bench"
	check(t.why_not_road(spot, 999) != "" and t.why_not_building("cottage", spot, 9990) != "" and t.why_not_decoration("sign", spot, 999) != "", "nothing is built on top of a bench")
	check(t.facing(spot) == Vector2i.DOWN, "a bench with no road faces south")
	t.roads[spot + Vector2i.UP] = true
	check(t.facing(spot) == Vector2i.UP and not t.is_road(spot), "and turns to the road beside it")
	var copy := TownLayout.from_data(JSON.parse_string(JSON.stringify(t.to_data())))
	check(copy.decorations == t.decorations and copy.refund == 0, "decorations survive saving")
	# A town from when the map had nine rows north of the fire.
	var old := TownLayout.from_data({"campfire": [21, 9], "roads": [[21, 8], [21, 0]], "buildings": {"inn": [23, 0], "house": [22, 7]}, "paid": {"inn": 900, "house": 1000}, "people": [{"id": 1.0, "name": "Wat", "job": "adventurer", "home": "inn", "model": "knight"}]})
	check(old.refund == 910 and old.buildings.keys() == ["house"] and old.roads.size() == 1 and old.unlocked.has("inn") and old.people.is_empty(), "what no longer fits on the map is paid back")
	check(TownLand.CAVE.z < TownLayout.world_rect().position.y and TownLand.CAVE.length() < 20.0, "the cave is just off the map and close to the fire")
	var person := {"id": 1, "name": "Wat", "job": "smith", "says": ["One.", "Two."]}
	check([SmallTalk.line(person), SmallTalk.line(person), SmallTalk.line(person)] == ["One.", "Two.", "One."], "someone with their own lines says them in order")


func _check_builders() -> void:
	var fire := TownLayout.CAMPFIRE
	var t := TownLayout.new()
	for x in range(1, 10):
		t.roads[fire + Vector2i(x, 0)] = true
	t.build("cottage", fire + Vector2i(1, 1))
	check(t.level_of("cottage") == 0 and not t.is_working("cottage") and t.places().is_empty() and t.days_left("cottage") == 2, "a new cottage takes the hero two days alone")
	t.build("house", fire + Vector2i(3, 1))
	check(t.days_left("house") == 5 and t.days_for(2) == 7, "what was begun first is finished first")
	check(t.why_not_building("house", fire + Vector2i(5, 1), 9999) != "" and "still working" in t.why_not_raise("cottage", 9999), "a building site can't be built or raised again")
	t.new_day()
	check(t.finished.is_empty() and t.works[0].left == 1, "one work is done a day")
	var copy := TownLayout.from_data(JSON.parse_string(JSON.stringify(t.to_data())))
	check(copy.works == t.works and copy.level_of("cottage") == 0, "building sites survive saving")
	t.new_day()
	check(t.finished == ["cottage"] and t.is_working("cottage") and t.level_of("cottage") == 1 and t.people_with("builder").size() == 1, "the finished cottage brings its builder first")
	check(t.work_a_day() == 1 and t.why_not_raise("cottage", 767) != "" and t.why_not_raise("cottage", 768) == "" and t.raise("cottage") == -768, "raising a level costs gold")
	check(t.level_of("cottage") == 1 and t.is_working("cottage"), "it stays open meanwhile")
	var only: int = t.people_with("builder")[0].id
	check(t.works.size() == 2 and t.builders_at_work() == {only: t.works[0].key}, "one builder is at the site that comes first")
	check(t.do_work(4) == ["house"], "left-over work goes to the next in line")
	check(t.do_work(2) == ["cottage"] and t.level_of("cottage") == 2, "then the cottage is level 2")
	t.settle(9)
	check(t.people_with("journeyman").size() == 1 and t.work_a_day() == 3, "an apprentice and a journeyman do 3 a day")
	var who: String = t.people_with("journeyman")[0].name
	t.raise("cottage")
	t.finish_all()
	t.settle()
	check(t.people_with("journeyman").is_empty() and t.people_with("master")[0].name == who and t.work_a_day() == 4, "the journeyman becomes the master of a level 3 cottage")
	check("manor" in t.why_not_raise("cottage", 9999) and "only one" in t.why_not_raise("store", 9999), "without a manor, levels end at 3")
	_check_manor(t)
	copy = TownLayout.from_data(JSON.parse_string(JSON.stringify(t.to_data())))
	check(copy.level_of("cottage") == 3 and copy.people == t.people and copy.work_a_day() == 4, "levels survive saving")
	var spent: int = t.paid["cottage"]
	check(spent > 600 + 768 and t.demolish("cottage") == spent and t.levels.is_empty(), "clearing gives back the price of every level")
	t.build("tavern", fire + Vector2i(5, 1))
	t.demolish("tavern")
	check(t.works.is_empty(), "clearing a building site ends its work")
	for kind: String in TownLayout.BUILDINGS:
		check(TownLayout.BUILDINGS[kind].get("work", 0) > 0, "%s takes work" % kind)


## With a town whose cottage is at level 3, and its house a house. Leaves it as it was.
func _check_manor(was: TownLayout) -> void:
	var t := TownLayout.from_data(JSON.parse_string(JSON.stringify(was.to_data())))
	check("Hollow King" in t.why_not_raise("house", 1 << 30), "the house can't become a manor before the second act")
	t.goblins_came = true
	t = TownLayout.from_data(JSON.parse_string(JSON.stringify(t.to_data())))
	check(t.goblins_came and t.why_not_raise("house", 1 << 30) == "" and t.why_not_raise("house", 100) != "", "then it can, for a price")
	t.raise("house")
	check(t.called("house") == "Your manor" and not t.has_manor() and t.why_not_raise("cottage", 1 << 30) != "", "it brings nothing until it is finished")
	t.finish_all()
	check(t.has_manor() and "highest" in t.why_not_raise("house", 1 << 30), "the manor is the most a house can be")
	for level: int in [4, 5, 6]:
		check(t.why_not_raise("cottage", 1 << 30) == "", "with it the cottage can reach level %d" % level)
		t.raise("cottage")
		t.finish_all()
		t.settle(9)
	check(t.level_of("cottage") == 6 and "highest" in t.why_not_raise("cottage", 1 << 30), "and no further")
	check(t.people_with("master").size() == 2 and t.people_with("builder").is_empty() and t.people_with("journeyman").is_empty(), "its builders have both become masters")
	for kind: String in TownLayout.BUILDINGS:
		check(ResourceLoader.exists(TownLayout.PIECES % TownLayout.at_level(kind, 6, "model", kind)), "%s has a model" % kind)
		check(kind == "house" or TownLayout.most_levels(kind) in [1, 6], "%s has one level or six" % kind)


func _check_potions() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	Game.money = 10000
	check(not Game.buy_potion("potion"), "no potions without a tavern")
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	Game.town.buildings["tavern"] = TownLayout.CAMPFIRE + Vector2i(2, 0)
	for i in 3:
		check(Game.buy_potion("potion"), "potion %d" % (i + 1))
	check(not Game.buy_potion("potion") and not Game.buy_potion("major_potion") and Game.money == 9550, "a level 1 tavern sells 3 minor potions a day")
	Game.town.levels["tavern"] = 2
	check(Game.buy_potion("major_potion") and not Game.buy_potion("major_potion") and not Game.buy_potion("mana_potion"), "a level 2 one adds a major potion")
	Game.town.levels["tavern"] = 3
	check(Game.potions_for_sale("potion") == 5 and Game.potions_for_sale("major_potion") == 3 and Game.buy_potion("mana_potion"), "a level 3 one sells 8 minor, 4 major and mana potions")
	check(Potions.for_wounds(30) == "potion" and Potions.for_wounds(90) == "major_potion", "he drinks the potion that suits his wounds")
	Game.phase = "town"
	Game.save_game()
	Game._reset()
	check(Game.load_game() and Game.potion_count() == 3 and Game.potion_count("major_potion") == 1 and Game.potions_for_sale("potion") == 5, "potions and the day's sales survive saving")
	Game.today = Game.FRESH_DAY.duplicate(true)
	check(Game.potions_for_sale("potion") == 8, "a new day fills the shelf")
	Game._reset()


func _check_people() -> void:
	var fire := TownLayout.CAMPFIRE
	var t := TownLayout.new()
	for x in range(1, 10):
		t.roads[fire + Vector2i(x, 0)] = true
	check(t.settle(9).is_empty() and t.new_day() == 0, "nobody comes to a bare campfire")
	check(t.build("blacksmith", fire + Vector2i(1, 1)) == -1200 and t.settle().is_empty(), "nobody comes to a building site")
	t.finish_all()
	check(t.settle().size() == 1 and t.people[0].job == "smith", "a smith comes with the blacksmith")
	check(t.build("cottage", fire + Vector2i(3, 1)) == -600, "a cottage costs 6 silver")
	t.finish_all()
	check(t.settle().is_empty(), "nobody else comes before night")
	check(t.new_day() == 30 and t.people.size() == 3, "two people arrive a night, and everyone pays tax")
	t.new_day()
	t.new_day()
	check(t.people.size() == 4, "people only come while there is room")
	check(t.why_not_building("cottage", fire + Vector2i(5, 1), 9990) == "" and t.why_not_building("blacksmith", fire + Vector2i(5, 1), 9990) != "", "cottages can be built again and again")
	check(t.cost_of("house") == 960, "a builder makes buildings 4% cheaper")
	t.build("cottage", fire + Vector2i(5, 1))
	t.finish_all()
	check(t.buildings.has("cottage#2") and t.is_working("cottage#2"), "the second cottage works too")
	t.settle(9)
	check(t.people.size() == 7 and t.cost_of("house") == 920, "it brings three more")
	var ids := {}
	for p: Dictionary in t.people:
		ids[p.id] = p.name
	check(ids.size() == 7 and ids.values().size() == 7, "everyone is somebody")
	check(TownTech.why_not("masonry", t, 9990) != "" and TownTech.why_not("paving", t, 599) != "" and TownTech.why_not("paving", t, 600) == "", "tech needs the step before it, and money")
	check(TownTech.why_not("signposts", TownLayout.new(), 9990) != "", "tech needs residents")
	t.learned = {"paving": true, "masonry": true, "lofts": true, "market": true}
	check(t.income() == 140, "market day doubles tax")
	check(t.settle(9).size() == 4, "lofts make room for two more in each cottage")
	t.unlocked["blacksmith"] = true
	var copy := TownLayout.from_data(JSON.parse_string(JSON.stringify(t.to_data())))
	check(copy.people == t.people and copy.learned == t.learned and copy.unlocked == t.unlocked and copy._next_id == t._next_id, "people and tech survive saving")
	check(copy.demolish("cottage") == 600 and copy.demolish("cottage#2") == 576, "clearing gives back what was paid")
	copy.settle()
	check(copy.people.size() == 1, "people with no home leave")
	var old := TownLayout.from_data({"roads": [[8, 4]], "buildings": {"blacksmith": [9, 4]}})
	check(old.people_with("smith").size() == 1, "an older town gets its people on loading")
	Game._reset()
	var gives := Game.sacrifice_reverie("potion")
	Game.town.people = [{"id": 1, "job": "adventurer"}]
	Game.town.learned = {"shrine": true, "militia": true, "brewing": true}
	check(Game.sacrifice_reverie("potion") == gives + 2 and Game.max_hitpoints() == 120 and Potions.strength("potion") == 65, "adventurers and tech help the hero")
	Game._reset()


func _check_smith_and_friends() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	Game.money = 10000
	Game.ore = 6
	Game.gain_item("round_shield")
	Game.gain_item("leather")
	var dagger: Dictionary = Game.worn.weapon
	var shield: Dictionary = Game.worn.shield
	var leather: Dictionary = Game.worn.armor
	check(not Game.can_sell(dagger) and Items.worth("leather") == 200, "the first dagger can't be sold")
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	Game.town.buildings["blacksmith"] = TownLayout.CAMPFIRE + Vector2i(2, 0)
	check(Game.upgrade(dagger) and not Game.upgrade(dagger), "a level 1 blacksmith upgrades once")
	Game.town.levels["blacksmith"] = 2
	check(Game.most_upgrades("round_shield") == 2 and Game.upgrade(dagger) and Game.upgrade(dagger), "a level 2 one three times, and a shield twice")
	Game.town.levels["blacksmith"] = 3
	check(Game.most_upgrades("dagger") == 5 and Game.most_upgrades("round_shield") == 3, "a level 3 one five times, and a shield three times")
	Game.town.levels["blacksmith"] = 2
	check(not Game.upgrade(dagger) and Game.money == 10000 - 400 - 800 - 1200 and Game.weapon_damage() == 25, "three upgrades is the most, each dearer")
	check(Game.ore == 3, "all but the first take ore")
	Game.town.learned["forge"] = true
	Game.ore = 2
	check(not Game.upgrade(dagger), "without enough ore he can't")
	Game.ore = 3
	check(Game.upgrade(dagger) and Game.ore == 0 and not Game.upgrade(dagger), "a hotter forge allows one more")
	check(Game.upgrade(shield) and Game.guard() == 2 and Items.describe("round_shield", 1) == "Blocks 2 hits a day", "a shield blocks one more")
	check(Game.upgrade(leather) and is_equal_approx(Game.protection(), 0.16) and Items.describe("leather", 1) == "Stops 16% of damage", "armor stops more")
	var before := Game.money
	Game.sell(shield)
	check(Game.money == before + 550 and Game.guard() == 0 and Game.worn.shield.is_empty(), "selling pays back half the upgrades")
	Game.money = 0
	check(not Game.upgrade(leather), "upgrades cost money")
	# Iron.
	Game._reset()
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	Game.town.buildings["blacksmith"] = TownLayout.CAMPFIRE + Vector2i(2, 0)
	Game.pack.add("iron", 12)
	check(Game.why_not_make("iron_sword") == "" and Game.sell_ore(1) == 1 and Game.sell_ore(99) == 11 and Game.ore == 12 and Game.money == 3000 and Game.pack.is_empty(), "the smith buys ore and keeps it")
	check("level 2" in Game.why_not_make("iron_armor") and not Game.make("iron_armor"), "iron armor needs a better blacksmith")
	Game.town.levels["blacksmith"] = 2
	check(Game.make("iron_armor") and Game.worn.armor.id == "iron_armor" and Game.ore == 2 and Game.money == 1800 and Game.found_this_run.is_empty(), "and enough ore")
	check(Game.why_not_make("iron_bow") == "Needs 2 more ore" and not Game.make("iron_bow"), "what he can make depends on the ore he has left")
	Game.pack.add("iron", 3)
	Game.money = 200
	check(Game.why_not_make("iron_sword") == "Costs 5 silver", "ore he carries is paid for, but may not cover the work")
	Game.money = 250
	check(Game.make("iron_sword") and Game.ore == 0 and Game.pack.count("iron") == 2 and Game.money == 0 and Game.owns("iron_sword"), "ore he carries goes straight into the work")
	Game.pack.add("iron")
	Game.money = 5000
	Game.pack.add("idol", 99)
	Game.pack.add("goblet", 99)
	var bears := Game.pack.weight()
	check(not Game.make("iron_greatsword") and not Game.make("iron_armor"), "without enough ore nothing is made")
	Game.ore = 6
	check(not Game.make("iron_greatsword") and Game.ore == 6 and Game.money == 5000 and Game.pack.weight() == bears, "nothing is spent on what is too heavy to carry")
	Game.ore = 5
	check(not Game.make("iron_greatsword") and Game.ore == 5 and Game.money == 5000 and Game.pack.count("iron") == 3, "and he keeps his ore")
	for pair: Array in [["iron_sword", "sword"], ["iron_axe", "axe"], ["iron_greatsword", "greatsword"], ["iron_greataxe", "greataxe"], ["iron_staff", "ember_staff"]]:
		check(Items.ALL[pair[0]].damage > Items.ALL[pair[1]].damage, "%s hits harder than %s" % pair)
	check(Items.aid("iron_bow") > Items.aid("horn_bow"), "and so does the bow")
	# Buying weapons, and working on what lies in the treasury.
	Game._reset()
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	Game.town.buildings["blacksmith"] = TownLayout.CAMPFIRE + Vector2i(2, 0)
	Game.money = 1000
	check("yew_bow" in Game.smith_sells() and not "dagger" in Game.smith_sells() and not Game.smith_sells().any(func(id: String): return Items.MADE.has(id)), "the smith sells weapons, but iron ones have to be forged")
	check("level 2" in Game.why_not_buy("horn_bow") and not Game.buy_weapon("horn_bow"), "better ones need a better smith")
	check(Game.buy_weapon("yew_bow") and Game.pack.count("yew_bow") == 1 and Game.money == 550 and Game.found_this_run.is_empty(), "he buys a bow")
	check(Game.buy_weapon("sword") and Game.worn.weapon.id == "sword" and not Game.buy_weapon("sword") and Game.money == 150, "and a sword, while he can pay")
	Game.treasury.add("axe")
	Game.money = 400
	var stored: Dictionary = Game.all_gear().filter(func(it: Dictionary): return it.id == "axe")[0]
	check(Game.upgrade(stored) and Game.treasury.slots[0].plus == 1, "what is in the treasury can be upgraded there")
	Game.sell(stored)
	check(Game.treasury.is_empty() and Game.money == Items.worth("axe", 1), "and sold")
	for id: String in Items.MADE:
		check(Items.MADE[id].cost > Items.worth(id), "making a %s to sell doesn't pay" % id)
	var people := []
	for i in Adventurers.ALL.size() + 1:
		var p := {"id": i, "job": "adventurer", "name": "Nobody", "model": "ranger"}
		Adventurers.introduce(p, people)
		people.append(p)
	check(people[0].name == "Wren Alder" and people[-1].name == "Nobody" and people[-2].has("character"), "each named adventurer comes once")
	for id: String in Adventurers.ALL:
		var a: Dictionary = Adventurers.ALL[id]
		check(Items.ALL.has(a.gear) and a.talks.size() == 3 and ResourceLoader.exists("res://assets/characters/%s.glb" % a.model), "%s is complete" % a.name)
	Game.friends = {"wren": {"heard": 2, "day": 5}}
	Game.gain_item("iron_armor")
	Game.phase = "town"
	Game.save_game()
	Game._reset()
	check(Game.load_game() and Game.friends == {"wren": {"heard": 2, "day": 5}} and Game.protection() > 0.15, "friends and upgrades survive saving")


func _check_unlocks() -> void:
	var fire := TownLayout.CAMPFIRE
	var t := TownLayout.new()
	for x in range(1, 14):
		t.roads[fire + Vector2i(x, 0)] = true
	check(t.unlocked.keys() == ["cottage", "house"] and t.unlock().is_empty(), "only a cottage and a house can be built at first")
	t.build("cottage", fire + Vector2i(1, 1))
	check("being built" in TownTech.missing("tavern", t), "a cottage that is being built unlocks nothing")
	t.finish_all()
	check(t.unlock().is_empty(), "an empty cottage unlocks nothing")
	t.new_day()
	t.new_day()
	t.smith_came = true
	check(t.unlock() == ["blacksmith"], "the smith's coming unlocks the blacksmith")
	check(t.unlock().is_empty() and TownTech.ALL.keys().all(func(id: String): return not TownTech.is_building(id) or t.unlocked.has(id) or TownTech.missing(id, t) != ""), "and nothing else before the burning town is beaten")
	t.laura_saved = true
	check(TownLayout.from_data(t.to_data()).laura_saved and TownLayout.from_data(t.to_data()).smith_came, "both are saved")
	check(t.unlock() == ["tavern", "store", "inn"] and t.unlock().is_empty(), "saving Laura and 3 residents unlock the tavern, the store and the inn, once")
	t.build("tavern", fire + Vector2i(3, 1))
	t.build("blacksmith", fire + Vector2i(5, 1))
	t.finish_all()
	t.settle(9)
	check(t.unlock() == ["treasury", "bank"] and not t.unlocked.has("church"), "more residents unlock the treasury and the bank")
	t.build("house", fire + Vector2i(7, 1))
	t.finish_all()
	check(t.unlock().is_empty() and "Anwen" in TownTech.missing("church", t), "a church waits for Sister Anwen")
	t.graves_closed = true
	check(TownLayout.from_data(t.to_data()).graves_closed and t.unlock() == ["church"], "beating the Gravecaller unlocks it")
	t.build("inn", fire + Vector2i(9, 1))
	t.build("church", fire + Vector2i(11, 1))
	t.finish_all()
	t.settle(9)
	check(t.unlock().is_empty() and "boss" in TownTech.missing("guild", t), "an open inn alone doesn't unlock the guild")
	t.lord_visited = true
	check(TownLayout.from_data(t.to_data()).lord_visited and t.unlock() == ["guild"], "the lord's visit does")
	t.tobin_came = true
	check(TownLayout.from_data(t.to_data()).tobin_came and t.unlock() == ["farm"], "Tobin's coming unlocks the farm")
	t.build("farm", fire + Vector2i(13, 1))
	t.finish_all()
	check(t.unlock().is_empty(), "a farm alone brings no mill")
	t.harvest_won = true
	check(TownLayout.from_data(t.to_data()).harvest_won and t.unlock() == ["mill"] and t.unlocked.size() == TownLayout.BUILDINGS.size(), "winning the harvest back does, the last one")
	t.demolish("cottage")
	t.settle()
	check(t.unlocked.has("guild") and t.unlock().is_empty(), "nothing locks again when people leave")
	for id: String in TownTech.ALL:
		var after: String = TownTech.ALL[id].after
		check(after == "" or TownTech.ALL[id].has("waits_for") or TownTech.ALL[after].people <= TownTech.ALL[id].people and TownTech.ALL[after].at.x < TownTech.ALL[id].at.x, "%s comes after what it needs" % id)
	check(TownLayout.BUILDINGS.keys().all(func(k: String): return TownTech.ALL.has(k)), "every building is in the tree")
	var old := TownLayout.from_data({"roads": [], "buildings": {"guild": [9, 4]}})
	check(old.unlocked.has("guild") and not old.unlocked.has("inn"), "buildings already standing in an older town stay unlocked")


func _check_skills() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	check(Skills.ALL.keys().all(func(id: String): return Game.skill(id) == 0), "he starts out knowing nothing")
	var by_level := Skills.ALL.keys().filter(func(id: String): return not Skills.is_from_traps(id))
	var firsts := by_level.map(func(id: String): return Skills.ALL[id].at[0])
	check(firsts == [3, 5, 4, 8, 11, 14, 18], "roll at 3, block at 5, the whirling cut at 4, spells at 8, 11, 14 and 18")
	Game.level = 2
	Game.xp = 0
	Game.gain_xp(Game.xp_needed())
	check(Game.level == 3 and Game.skill("roll") == 1 and Game.skill("block") == 0, "a skill comes by itself with the level")
	check(Skills.gained(3, 6) == ["roll", "block", "whirl"] and Skills.gained(1, 2).is_empty(), "what is new or better is announced once")
	Game.level = 11
	check(by_level.map(Game.skill) == [3, 3, 3, 2, 1, 0, 0], "and gets better by itself")
	Game.level = 24
	check(by_level.all(func(id: String): return Game.skill(id) == Skills.MOST_RANK), "at level 24 he has mastered everything")
	check(Game.skill("disarm") == 0 and not "disarm" in Skills.gained(1, 50), "but no level teaches him about traps")
	Game.level = 11
	Game.phase = "town"
	Game.today.mana_used = 12
	Game.save_game()
	Game._reset()
	check(Game.load_game() and int(Game.today.mana_used) == 12 and Game.skill("bolt") == 2, "skills and spent mana survive saving")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path))
	old.skills = {"roll": 1}
	old.today.erase("mana_used")
	_write(JSON.stringify(old))
	check(Game.load_game() and Game.skill("roll") == 3 and Game.skill("bolt") == 2 and int(Game.today.mana_used) == 0, "a save from when skills cost points gets everything its level allows")
	Game._reset()


func _check_traps() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	var d := DungeonLayout.new()
	for y in range(16, 9, -1):
		d.dig(at(15, y))
	check(d.why_not_place("darts", at(14, 12), 99) != "" and d.why_not_place("darts", at(15, 12), 2) != "" and d.why_not_place("darts", at(15, 12), 3) == "", "a trap needs a tunnel and its price")
	check(Traps.ALL.keys().all(func(kind: String): return DungeonLayout.fits_level(kind, 1) and DungeonLayout.fits_level(kind, 2)), "traps fit on both levels")
	check(d.place("darts", at(15, 12)) == -3 and d.place("flames", at(15, 12)) == -6 and d.erase(at(15, 12)) == 9 and d.monster_count() == 0, "one trap replaces another, and erasing pays back")
	var tiers := Traps.ALL.values().map(func(it: Dictionary): return it.tier)
	check([1, 2, 3].all(func(t: int): return tiers.count(t) >= 2), "there are several of each strength")
	check(Game.trap_sight() == 0.0 and not Game.learn_from_trap("darts") and not Game.learn_from_trap("jaws") and not Game.learn_from_trap("darts") and Game.learn_from_trap("darts"), "the fourth weak trap teaches him the skill")
	check(Game.skill("disarm") == 1 and Game.trap_sight() == 5.0 and Game.level == 1, "with no help from his level")
	for i in 4:
		Game.learn_from_trap("spikes")
	check(Game.skill("disarm") == 2, "stronger traps teach him more")
	# What the goblins bring.
	Game.unlock(Valley.SECOND_NIGHT + Valley.SECOND_LEVEL)
	check(Traps.ALL.keys().filter(Game.is_unlocked) == ["darts", "jaws"], "only weak traps come without beating goblins")
	check(Game.clear_second_level() == "", "clearing an empty second level counts for nothing")
	Game.dungeon.place(1, "stairs_down", at(15, 12))
	for i in 4:
		Game.dungeon.level(2).things[at(14 - i, 12)] = "goblin"
	check("spike trap" in Game.clear_second_level() and Game.is_unlocked("rockfall") and not Game.is_unlocked("gas"), "a full one brings the first of the goblins' traps")
	check(Game.clear_second_level() == "" and Game.goblin_wins == 1, "once a day")
	Game.day = 9
	Game.phase = "town"
	Game.save_game()
	var trained := Game.trap_xp
	Game._reset()
	check(Game.load_game() and Game.trap_xp == trained and Game.goblin_wins == 1 and Game.today.beat_goblins and Game.is_unlocked("spikes"), "all of it survives saving")
	check("2 more goblin levels" in Traps.how_to_unlock("flames"), "the dream says how many more it takes")
	for i in 5:
		Game.beat_goblin_level()
	check(Traps.ALL.keys().all(Game.is_unlocked) and Game.beat_goblin_level() == "", "four goblin levels bring them all")
	var old := Saves.read(Game.save_path)
	for new: String in ["trap_xp", "goblin_wins"]:
		old.erase(new)
	old.today.erase("traps")
	old.unlocked = ["skeleton", "mage", "chest", "door", "stairs_down"]
	_write(JSON.stringify(old))
	check(Game.load_game() and Game.skill("disarm") == 0 and Game.today.traps == [] and Traps.ALL.keys().filter(Game.is_unlocked) == ["darts", "jaws"], "a save from before there were traps gets the weak ones")
	Saves.remove_all()
	Game._reset()


func _check_rooms() -> void:
	Game._reset()
	var d := Dungeon.new()
	for y in range(6, 17):
		for x in range(12, 19):
			if not d.level(1).is_floor(at(x, y)):
				d.level(1).dig(at(x, y))
	for id: String in Rooms.ALL:
		check(Rooms.quest_with(id) != "" and "found" in Valley.how_to_unlock(id) and not Game.is_unlocked(id), "%s is found on a quest" % id)
	check(d.why_not_place(1, "treasury", at(12, 10), 99) != "" and d.why_not_place(1, "treasury", at(13, 10), 24) != "" and d.why_not_place(1, "treasury", at(13, 10), 25) == "", "a room needs a hall, and has a price")
	d.place(1, "treasury", at(13, 10))
	check(d.why_not_place(1, "treasury", at(17, 10), 99) != "" and d.why_not_place(1, "garden", at(15, 10), 99) != "" and d.why_not_place(1, "garden", at(16, 10), 99) == "", "one of each, and none share a hall")
	check(d.why_not_place(1, "captain", at(14, 9), 99) != "" and d.why_not_place(1, "captain", at(15, 9), 99) == "" and d.why_not_place(1, "skeleton", at(14, 9), 99) == "", "a boss needs its hall to itself, but others may guard a room")
	d.place(1, "captain", at(15, 9))
	check("Captain" in d.why_not_place(1, "garden", at(16, 10), 99), "and a room can't be put there afterwards")
	for x in range(12, 15):
		for y in range(9, 12):
			d.level(2).tunnels[at(x, y)] = true
	check("another level" in d.why_not_place(2, "treasury", at(13, 10), 99) and d.why_not_place(2, "prison", at(13, 10), 99) == "", "one of each in the whole dungeon")
	d.level(1).erase(at(12, 9))
	check(d.level(1).cramped_rooms() == [at(13, 10)], "it can lose its hall")
	check(d.erase(1, at(13, 10)) == 25 and not d.has_room("treasury"), "erasing it gives the Reverie back")
	# Mushrooms.
	Game.pack.add("mushroom", 5)
	check(Game.sell_mushrooms() == 0 and Game.pack.count("mushroom") == 5, "nobody buys mushrooms without a tavern")
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	Game.town.build("tavern", TownLayout.CAMPFIRE + Vector2i(1, 1))
	Game.town.finish_all()
	Game.town.settle(9)
	var each := Items.worth("mushroom")
	Game.money = 0
	check(Game.potions_for_sale("potion") == 3 and Game.sell_mushrooms() == 5 and Game.money == 5 * each and Game.potions_for_sale("potion") == 8, "the tavern buys them, and has that many more potions")
	Game.money = 99999
	for i in 4:
		Game.buy_potion("potion")
	Game.today = Game.FRESH_DAY.duplicate(true)
	check(Game.potions_for_sale("potion") == 7 and Game.brewed.potion == 4, "those keep until they are bought")
	Game.town.levels["tavern"] = 3
	Game.brewed = {}
	Game.mushrooms_sold = 0
	Game.pack.clear()
	Game.pack.add("mushroom", 6)
	Game.sell_mushrooms()
	check(Game.brewed == {"potion": 2, "major_potion": 2, "mana_potion": 2}, "a better tavern makes every kind it knows")
	# Drinks and the prison.
	Game.level = 30
	var hitpoints := Game.max_hitpoints()
	var mana := Game.max_mana()
	for id: String in ["maelis", "wren", "sister_anwen"]:
		Game.allies[id] = Allies.fresh(10)
	Game.company = ["maelis", "wren"]
	var hers := Allies.hitpoints("wren")
	Game.today.ally_wounds = {"maelis": Allies.hitpoints("maelis")}
	Game.drink_brew(Rooms.ALE)
	check(Game.max_hitpoints() == roundi(hitpoints * 1.25) and Game.max_mana() == mana and Allies.hitpoints("wren") == roundi(hers * 1.25), "ale brings hitpoints, to allies too")
	check(Allies.is_down("maelis") and not Allies.is_down("wren"), "but doesn't raise the fallen")
	Game.today.brew = Rooms.MEAD
	check(Game.max_mana() == roundi(mana * 1.25) and Game.max_hitpoints() == hitpoints, "mead brings mana")
	Game.today.brew = ""
	Game.capture("maelis")
	Game.hoard = 1234
	check(Game.company == ["wren"] and Allies.why_not_join("maelis") != "" and not Allies.take_along("maelis"), "a captive can't come along")
	Game.save_path = "user://rules_test.json"
	Game.save_game()
	Game._reset()
	check(Game.captives.is_empty() and Game.hoard == 0 and Game.load_game() and Game.captives == ["maelis"] and Game.hoard == 1234 and Game.brewed.mana_potion == 2 and Game.mushrooms_sold == 6, "rooms survive saving")
	check(Game.free_captive("maelis") and Game.company == ["wren", "maelis"] and Allies.wounds("maelis") == roundi(Allies.hitpoints("maelis") * 0.5), "freed the same day, they are half well")
	Game.capture("maelis")
	Game.today = Game.FRESH_DAY.duplicate(true)
	Game.company.append("sister_anwen")
	check(not Game.free_captive("maelis") and Allies.wounds("maelis") == 0 and Game.captives.is_empty() and Allies.why_not_join("maelis") != "", "another day they are well, but there may be no room for them")
	Game.capture("wren")
	Game._let_captives_go()
	check(Game.captives.is_empty() and "Wren" in Game.town_message, "without a prison everyone goes free")
	Saves.remove_all()
	Game._reset()


func _check_allies() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	Game.phase = "town"
	Game.money = 50000
	Game.level = 9
	for id: String in Allies.candidates():
		check(Allies.CALLINGS.has(Adventurers.ALL[id].ally) and ["glb", "gltf"].any(func(kind: String): return ResourceLoader.exists("res://assets/weapons/%s.%s" % [Allies.calling(id).model, kind])), "%s can be an ally" % id)
	check(Allies.CALLINGS.keys().all(func(c: String): return Allies.candidates().any(func(id: String): return Adventurers.ALL[id].ally == c)), "someone can be recruited for each calling")
	check(not Allies.recruit("wren"), "nobody can be recruited before they come to town")
	for id: String in Allies.candidates():
		Game.town.people.append({"id": 1, "job": "adventurer", "home": "inn", "name": id, "model": "ranger", "character": id})
	check(not Allies.recruit("wren") and Game.money == 50000, "nobody follows a hero below level 10")
	check([9, 10, 29, 30, 49, 50, 99].map(Allies.most) == [0, 1, 1, 2, 2, 3, 3], "1 ally at level 10, 2 at 30 and 3 at 50")
	Game.level = 10
	check(Allies.recruit("sister_anwen") and Game.company == ["sister_anwen"] and Game.money == 50000 - Allies.HIRE_COST, "a recruit costs money and comes along")
	check(not Allies.recruit("sister_anwen"), "and is recruited once")
	check(not Allies.take_along("maelis"), "only recruits can come along")
	check(Allies.recruit("maelis") and Game.company == ["sister_anwen"] and not Allies.take_along("maelis"), "a second recruit stays behind until there is room")
	Allies.leave_behind("sister_anwen")
	check(Allies.take_along("maelis") and Game.company == ["maelis"], "they can be swapped")
	check(Allies.power("sister_anwen") / Allies.every("sister_anwen") <= 0.5, "healing starts very slow")
	# Levels.
	check(Allies.level("maelis") == 5 and Allies.level("wren") == 5, "they join at half the hero's level")
	var weak := [Allies.power("maelis"), Allies.hitpoints("maelis"), -Allies.every("maelis")]
	check(Allies.gain_xp("maelis", Game.xp_needed(5) - 1) == 0 and Allies.gain_xp("maelis", 1) == 1 and Allies.level("maelis") == 6 and Game.allies.maelis.xp == 0, "a level takes them what it takes the hero")
	var strong := [Allies.power("maelis"), Allies.hitpoints("maelis"), -Allies.every("maelis")]
	check([0, 1, 2].all(func(i): return strong[i] > weak[i]), "and makes them stronger, tougher and quicker")
	check(Allies.gain_xp("maelis", 100000) > 50, "many at once")
	Game.allies.maelis = Allies.fresh(5)
	# Gear.
	Game.pack.clear()
	for id: String in ["ember_staff", "yew_bow", "chain", "vigor_ring", "round_shield", "ruby"]:
		Game.pack.add(id, 1, 2 if id == "ember_staff" else 0)
	check(Game.wear(1, "maelis") != "" and Game.wear(4, "maelis") != "" and Game.wear(5, "maelis") != "" and Game.wear(1) != "", "a mage has no use for a bow, a shield or a ruby, and the hero none for a bow")
	check(Game.wear(0, "maelis") == "" and Game.wear(2, "maelis") == "" and Game.wear(3, "maelis") == "" and Game.pack.weight() == Items.info("yew_bow").weight + Items.info("round_shield").weight + Items.info("ruby").weight, "what they wear leaves his pack")
	check(is_equal_approx(Allies.power("maelis"), weak[0] * 1.55) and Allies.hitpoints("maelis") == weak[1] + 25 and is_equal_approx(Allies.protection("maelis"), 0.22), "and all of it helps them")
	check(Game.everyones_gear().size() == 1 + 2 + 3, "the smith can work on it too")
	Game.pack.add("mage_staff")
	check(Game.wear(0, "maelis") == "" and Game.pack.slots[0] == Stash.stack("ember_staff", 1, 2), "a new staff trades places with the old")
	check(Game.take_off("weapon", -1, "maelis") == "" and Allies.worn("maelis", "weapon").is_empty() and Game.pack.count("mage_staff") == 1, "and can be taken back")
	Game.found_this_run = ["chain"]
	Game._lose_finds()
	check(Allies.worn("maelis", "armor").is_empty() and not Allies.worn("maelis", "charm").is_empty(), "dying costs what he found and gave away")
	Game.pack.add("lucky_coin")
	Game.wear(Game.pack.find("lucky_coin"), "maelis")
	check(Game.charm_bonus("gold_bonus") == 0.25, "a coin is lucky for all of them")
	Game.sell(Allies.worn("maelis", "charm"))
	check(Allies.worn("maelis", "charm").is_empty() and Game.charm_bonus("gold_bonus") == 0.0, "what they wear can be sold")
	for id: String in Allies.candidates():
		var last := 0.0
		for tier in 4:
			Game.allies[id] = Allies.fresh(20)
			Game.allies[id].worn = Allies.outfit(id, tier, tier)
			check(Allies.SLOTS.all(func(slot): return Allies.worn(id, slot).is_empty() or Allies.why_not_wear(id, Allies.worn(id, slot).id) == ""), "%s can use gear of quality %d" % [id, tier])
			check(Allies.power(id) > last, "and it is better")
			last = Allies.power(id)
	Game.allies.erase("wren")
	Game.company = ["maelis"]
	Game.level = 60
	Game.money = 1000000
	Game.allies.erase("osric")
	check(not Allies.recruit("osric") and Allies.why_not_join("osric") != "", "money doesn't bring Ser Osric")
	Game.town.lord_visited = true
	check(Game.raid_is_on() and not Allies.recruit("osric"), "nor does the lord's visit")
	Game.quests_won.append("raid")
	Allies.welcome("osric")
	check(Allies.level("osric") == 30 and Game.money == 1000000 and Game.company == ["maelis", "osric"] and not Game.raid_is_on(), "winning the raid does")
	check("straps" in Allies.why_not_wear("osric", "round_shield") and Allies.why_not_wear("osric", "greatsword") != "" and Allies.why_not_wear("osric", "sword") == "", "he fights with a sword in one hand, and his own shield")
	for id: String in Allies.candidates():
		Allies.recruit(id)
		Allies.take_along(id)
	Game.allies.maelis.worn.weapon.plus = 2
	Game.allies.maelis.xp = 7
	check(Game.company.size() == 3, "three at most")
	Game.today.ally_wounds = {"maelis": 9999}
	check(Allies.is_down("maelis") and not Allies.is_down("wren"), "one who fell is out until he sleeps")
	Game.save_game()
	var kept := Game.allies.duplicate(true)
	var with_him := Game.company.duplicate()
	Game._reset()
	check(Game.allies.is_empty() and Game.company.is_empty(), "a new game starts alone")
	check(Game.load_game() and Game.allies == kept and Game.company == with_him and Allies.is_down("maelis"), "allies survive saving")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path))
	old.erase("allies")
	old.erase("company")
	old.today.erase("ally_wounds")
	_write(JSON.stringify(old))
	check(Game.load_game() and Game.allies.is_empty() and Game.today.ally_wounds.is_empty(), "a save from before allies loads")
	old.level = 30
	old.allies = {"wren": {"weapon": 2, "armor": 1, "vigor": 6, "power": 6, "haste": 6}, "maelis": {"weapon": 0, "armor": 0, "vigor": 0, "power": 0, "haste": 0}}
	_write(JSON.stringify(old))
	check(Game.load_game() and Allies.level("wren") == 30 and Allies.worn("wren", "weapon") == Stash.stack("horn_bow") and Allies.worn("wren", "armor") == Stash.stack("leather"), "bought training becomes levels, and bought gear real gear")
	check(Allies.level("maelis") == 15 and Allies.worn("maelis", "weapon").is_empty(), "and nobody ends up below a new recruit")
	Game.friends = {"wren": {"heard": 3, "day": 1}, "osric": {"heard": 3, "day": 1}}
	var back := {"id": 1, "job": "adventurer", "name": "Nobody", "model": "ranger"}
	Adventurers.introduce(back, [])
	check(back.character == "wren", "someone who can be recruited comes back after leaving")
	Game._reset()


func _check_money() -> void:
	check(Money.split(12345) == [1, 23, 45], "100 copper make a silver, and 100 silver a gold")
	check(Money.text(12345) == "1 gold 23 silver 45 copper" and Money.short(10005) == "1g 5c" and Money.text(0) == "0 copper", "money is written without the coins there are none of")
	Game.save_path = "user://rules_test.json"
	Game._reset()
	Game.phase = "town"
	Game.town.build("house", TownLayout.CAMPFIRE + Vector2i(2, 0))
	Game.today.chest_coins = 70
	Game.save_game()
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path))
	# As it was saved when there was only gold, and a house cost 100 of it.
	old.erase("money")
	old.gold = 345
	old.town.paid.house = 100
	old.today.erase("chest_coins")
	old.today.chest_gold = 31
	_write(JSON.stringify(old))
	check(Game.load_game() and Game.money == 3450 and Game.today.chest_coins == 310, "an older save's gold becomes silver and copper that buy as much")
	check(Game.town.demolish("house") == TownLayout.BUILDINGS.house.cost, "and its buildings give back their new price")
	Game.save_game()
	check(Game.load_game() and Game.money == 3450, "but only once")
	Game._reset()


## A helmet, gloves, boots, and more charms as he gains levels.
func _check_places() -> void:
	Game._reset()
	for id: String in ["leather_cap", "leather", "leather_gloves", "leather_boots", "vigor_ring"]:
		Game.gain_item(id)
	check(Game.pack.count("dagger") == 0 and Game.pack.is_empty() and is_equal_approx(Game.protection(), 0.03 + 0.12 + 0.02 + 0.02), "he puts on one of each, and all of it stops damage")
	Game.worn.helmet.plus = 2
	check(is_equal_approx(Game.protection(), 0.21), "upgrades to a helmet count")
	Game.gain_item("moon_pendant")
	check(Game.pack.count("moon_pendant") == 1 and "level 4" in Game.wear(Game.pack.find("moon_pendant"), "", "charm_2"), "a second charm has to wait for level 4")
	var mana := Game.max_mana()
	check(Game.wear(Game.pack.find("moon_pendant")) == "" and Game.worn.charm.id == "moon_pendant" and Game.pack.count("vigor_ring") == 1 and Game.max_mana() == mana + 25, "but can take the place of the first")
	Game.level = 4
	check(Game.wear(Game.pack.find("vigor_ring")) == "" and Game.worn.charm_2.id == "vigor_ring" and Game.max_hitpoints() == 155, "then both work")
	Game.pack.add("vigor_ring")
	check(Game.wear(Game.pack.find("vigor_ring"), "", "charm") != "" and Game.worn.charm.id == "moon_pendant", "two of the same can't be worn")
	Game.pack.add("leather_cap")
	check(Game.wear(Game.pack.find("leather_cap"), "", "boots") != "", "a cap doesn't go on his feet")
	Game.level = 20
	var hits := Game.weapon_damage()
	Game.gain_item("wolf_fang")
	Game.gain_item("lucky_coin")
	check(Items.PLACES.keys().filter(func(place): return Items.kind_of(place) == "charm").all(func(place): return not Game.worn[place].is_empty()) and Game.charm_bonus("gold_bonus") == 0.25 and Game.weapon_damage() == roundi(hits * 1.1), "at level 20 he wears four")
	Game.found_this_run = ["wolf_fang"]
	Game._lose_finds()
	check(not Game.owns("wolf_fang") and Game.owns("lucky_coin"), "and can lose one of them")
	Game.save_game()
	var older := Saves.read(Game.save_path)
	Game._reset()
	check(Game.load_game() and Game.worn.charm_2.id == "vigor_ring" and Game.worn.helmet.plus == 2, "all of it survives saving")
	older.worn = {"weapon": Stash.stack("sword"), "shield": {}, "armor": {}, "charm": Stash.stack("swift_boots")}
	older.allies = {"wren": {"level": 5, "xp": 0, "worn": {"weapon": {}, "armor": {}, "charm": Stash.stack("swift_boots")}}}
	_write(JSON.stringify(older))
	check(Game.load_game() and Game.worn.boots.id == "swift_boots" and Game.worn.charm.is_empty() and Game.bonus("speed_bonus") == 0.15, "swift boots worn as a charm move to his feet")
	check(Allies.worn("wren", "boots").id == "swift_boots" and Allies.worn("wren", "charm").is_empty(), "and to an ally's")
	Game.worn.armor = Stash.stack("orc_plate", 1, 9)
	Game.worn.helmet = Stash.stack("goblin_helm", 1, 9)
	check(Game.protection() == Game.MOST_PROTECTION, "armor never stops everything")
	Game._reset()


func _check_items() -> void:
	_check_places()
	for id: String in Items.ALL.keys() + Potions.ALL.keys():
		check(Items.info(id).weight > 0 and Items.describe(id) != "" and ResourceLoader.exists("res://assets/items/%s.png" % id), "%s has a weight, words and a picture" % id)
	# The pack.
	var limit := Game.pack_weight()
	check(Game.pack.add("goblet", 13) == 13 and Game.pack.slots[0].n == 10 and Game.pack.slots[1].n == 3 and Game.pack.weight() == 13, "like things stack, ten to a slot")
	check(Game.pack.add("idol", 20) == 18 and Game.pack.weight() == 49, "he can only carry so much")
	check(not Game.gain_item("greatsword") == false and Game.worn.weapon.id == "greatsword", "what he wears weighs nothing")
	check(Game.take_off("weapon") != "" and Game.worn.weapon.id == "greatsword", "he is never without a weapon")
	Game.worn.armor = Stash.stack("plate")
	check(Game.take_off("armor") != "" and not Game.worn.armor.is_empty(), "armor too heavy for the pack stays on")
	Game.pack.take(Game.pack.find("idol"), 2)
	Game.pack.add("dagger", 1, 2)
	check(Game.pack.slots[Game.pack.find("dagger")].plus == 0 and Game.pack.count("dagger") == 2, "an upgraded dagger is kept apart from a plain one")
	check(Game.pack.weight() <= limit, "the pack is within its limit")
	# Moving between stashes.
	var a := Stash.new(3)
	var b := Stash.new(3)
	a.add("pelt", 8)
	a.add("ruby", 1)
	check(a.move(0, b, 2, 3) == 3 and a.slots[0].n == 5 and b.slots[2].n == 3, "part of a stack can be moved")
	check(a.move(0, b, 2, 99) == 5 and a.slots[0].is_empty() and b.slots[2].n == 8, "like stacks join")
	check(a.move(1, b, 2, 99) == 1 and a.slots[1].id == "pelt" and b.slots[2].id == "ruby", "different ones trade places")
	b.most_weight = func(): return 5
	check(a.move(1, b, 0, 99) == 4 and b.weight() == 5 and a.slots[1].n == 4 and a.move(1, b, 0, 99) == -1, "only as much goes across as the other side can bear")
	# The altar.
	Game._reset()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for i in 100:
		seen[Items.roll(Game.offered, 50, rng)] = true
	check(seen.keys() == ["potion"], "a dungeon that knows nothing only has potions, and a full bar always brings one")
	var had := Game.reverie
	check(Game.sacrifice("sword") == 3 and Game.sacrifice("leather") == 4 and Game.reverie == had + 7, "sacrifices give Reverie")
	check((Items.ALL.keys() + Potions.ALL.keys()).all(func(id): return Items.SACRIFICES.get(id, 0) > 0), "whatever they are")
	check(Game.offered == {"sword": 1, "leather": 1}, "it learns gear from the altar")
	for i in 400:
		seen[Items.roll(Game.offered, 50, rng)] = true
	check(seen.size() == 3 and seen.has("sword") and seen.has("leather"), "and then that turns up")
	check("Iron ore" in Game.learn_iron() and Game.offered.iron == 1 and Game.learn_iron() == "" and Game.offered.iron == 1, "iron is learned once")
	# What monsters drop.
	var dropped := []
	for kind: String in DungeonLayout.MONSTERS:
		dropped.append_array(DungeonLayout.MONSTERS[kind].drops)
	check(dropped.all(func(id): return Items.is_gear(id)) and Items.ALL.keys().all(func(id): return not Items.is_gear(id) or id == Items.STARTING_WEAPON or Items.MADE.has(id) or dropped.count(id) == 1), "every piece of gear but what the smith makes is dropped by one kind of monster")
	var tally := {"skeleton": {}, "mage": {}, "warrior": {}, "boneling": {}, "king": {}}
	for kind: String in tally:
		for i in 3000:
			var id := Game.roll_drop(kind, rng)
			tally[kind][id] = int(tally[kind].get(id, 0)) + 1
	check(tally.skeleton.size() == 2 and absf(tally.skeleton.copper_sword / 3000.0 - 0.25) < 0.04, "a skeleton drops a copper sword one time in four")
	check(tally.mage.has_all(["leather", "mage_staff", ""]) and tally.warrior.has_all(["round_shield", "copper_plate", ""]), "some drop one of two things")
	check(absf(tally.boneling.lucky_coin / 3000.0 - 0.25 / 3) < 0.03, "a pack shares one chance")
	check(not tally.king.has("") and tally.king.size() == 2, "a boss always drops something")
	var mana := Game.max_mana()
	Game.worn.weapon = Stash.stack("mage_staff", 1)
	check(Game.max_mana() == mana + 20, "a mage's staff gives mana")
	Game.worn.weapon = Stash.stack(Items.STARTING_WEAPON, 1)
	Game.gain_item("crown")
	Game.sacrifice("crown")
	check(Game.offered.crown == 1 and Game.found_this_run.is_empty(), "a sacrifice is taken")
	seen = {}
	for i in 400:
		seen[Items.roll(Game.offered, 50, rng)] = true
	check(seen.has("crown"), "and can turn up from then on")
	seen = {}
	for i in 400:
		seen[Items.roll(Game.offered, Items.TIER_3_DANGER - 1, rng)] = true
	check(not seen.has("crown") and seen.has("") and seen.has("potion"), "but the best things need a full bar")
	check(Items.roll(Game.offered, 0, rng, true) in ["sword", "axe", "leather", "iron"], "the first chest always holds something")
	Game._reset()


func _check_store() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	var rng := RandomNumberGenerator.new()
	Game.town.people = [{"id": 1, "job": "adventurer", "name": "Wren"}, {"id": 2, "job": "villager", "name": "Wat"}]
	Game.town.arrived = [Game.town.people[0]]
	check(GeneralStore.open_day(Game.town, Game.shelves, 1, rng).is_empty() and Game.shelves.is_empty(), "nobody sells without a store")
	Game.town.buildings["store"] = TownLayout.CAMPFIRE + Vector2i(1, 1)
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	var news := GeneralStore.open_day(Game.town, Game.shelves, 1, rng)
	check(news.size() == 2 and news[0].begins_with("Wren sold the store ") and news[1].begins_with("A trader brought ") and not Game.shelves.is_empty(), "an adventurer who has just come sells something")
	Game.town.arrived = []
	var seen := {}
	for i in 200:
		GeneralStore.open_day(Game.town, Game.shelves, 20, rng)
		for it: Dictionary in Game.shelves.slots:
			if not it.is_empty():
				seen[it.id] = true
	var stock: int = Game.shelves.slots.reduce(func(sum: int, it: Dictionary): return sum + it.get("n", 0), 0)
	check(seen.size() > 20 and stock > 5 and stock < 80, "stock comes and goes, and never piles up (%d kinds, %d now)" % [seen.size(), stock])
	var alone := 0
	var surplus := 0
	for i in 100:
		Game.shelves.clear()
		Game.shelves.add("pelt", 1)
		Game.shelves.add("goblet", 40)
		GeneralStore._sell_to_others(Game.shelves, rng)
		alone += 1 - Game.shelves.count("pelt")
		surplus += 40 - Game.shelves.count("goblet")
	check(alone > 2 and alone < 30 and surplus > 1700 and surplus < 2300, "a surplus sells faster (%d%% and %d%%)" % [alone, surplus / 40])
	Game.shelves.clear()
	Game.pack.add("dagger")
	Game.pack.add("dagger")
	Game.pack.add("potion", 3)
	Game.pack.add("sword", 1, 2)
	Game.pack.add("sword")
	for i in 5:
		GeneralStore.sell(i, 9999)
	check(Game.pack.is_empty() and Game.shelves.slots.slice(0, 4) == [Stash.stack("dagger", 2), Stash.stack("potion", 3), Stash.stack("sword", 1, 2), Stash.stack("sword")], "the store buys anything, and like things share a slot")
	check(Game.money == 2 * 20 + 3 * 75 + Items.worth("sword", 2) + 200, "and pays for all of it")
	Game.shelves.fill([[0, "axe", 1, 0], [3, "axe", 1, 0], [4, "pelt", 10, 0], [5, "pelt", 4, 0]])
	check(Game.shelves.slots[0].n == 2 and Game.shelves.slots[3].is_empty() and Game.shelves.slots[4].n == 14, "shelves in older saves are gathered into piles")
	Game.shelves.clear()
	for i in GeneralStore.SHELVES:
		Game.shelves.slots[i] = Stash.stack("sword", 1, i + 1)
	Game.pack.add("ruby")
	GeneralStore.sell(0, 1)
	check(Game.shelves.count("ruby") == 1 and Game.shelves.count("sword") == GeneralStore.SHELVES - 1, "full shelves make room for more")
	Game.shelves.clear()
	Game.shelves.add("candlestick", 2)
	Game.money = 400
	check(GeneralStore.buy(0) == "" and Game.money == 80 and Game.pack.count("candlestick") == 1 and Game.shelves.count("candlestick") == 1, "buying costs its price")
	check(GeneralStore.buy(0) != "" and Game.money == 80, "and he needs the money")
	GeneralStore.sell(Game.pack.find("candlestick"), 1)
	check(Game.money == 240 and Game.shelves.count("candlestick") == 2, "selling pays half")


func _check_bank() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	Game.phase = "town"
	Game.money = 12000
	Game.deposit(10000)
	check(Game.money == 2000 and Game.banked == 10000, "money goes into the bank")
	check(Game.interest() == 0, "which adds nothing while no bank is open")
	var fire := TownLayout.CAMPFIRE
	Game.town.roads[fire + Vector2i(1, 0)] = true
	Game.town.buildings["bank"] = fire + Vector2i(2, 0)
	check(Game.interest() == 200, "an open one adds 2% a night")
	Game._reset()
	check(Game.load_game() and Game.banked == 10000, "savings survive saving")
	Game.withdraw(99999)
	check(Game.money == 12000 and Game.banked == 0, "he can't take out more than he has")
	Game.deposit(99999)
	check(Game.money == 0 and Game.banked == 12000, "or put in more than he carries")
	Game.town.roads[fire + Vector2i(1, 0)] = true
	Game.town.buildings["bank"] = fire + Vector2i(2, 0)
	Game.banked = 1000000
	check(Game.interest() == Game.MOST_INTEREST, "there is a most it adds")
	Game._reset()


func _check_saving() -> void:
	check(not Items.ALL.keys().any(func(id: String): return DungeonLayout.MONSTERS.has(id) or id in [DungeonLayout.CHEST, DungeonLayout.DOOR]), "no item shares its id with something in the dungeon")
	Game.save_path = "user://rules_test.json"
	Game._reset()
	check(Game.max_hitpoints() == 100 and Game.weapon_damage() == 10 and Game.gear().map(func(it): return it.id) == ["dagger"], "the hero starts with 100 hitpoints and a dagger")
	Game.phase = "town"
	Game.money = 57
	Game.day = 4
	Game.reverie = 11
	check(Game.gain_xp(39) == 0 and Game.gain_xp(1) == 1 and Game.max_hitpoints() == 110 and Game.weapon_damage() == 11, "40 experience makes level 2")
	check(Game.gain_xp(65) == 1 and Game.level == 3 and Game.xp == 5, "leftover experience carries over")
	Game.bosses_beaten = ["captain"]
	Game.level = 1
	Game.town.buildings["house"] = TownLayout.CAMPFIRE + Vector2i(1, 0)
	check(Game.max_hitpoints() == 100, "a house with no road gives nothing")
	Game.town.buildings["house"] = TownLayout.CAMPFIRE + Vector2i(2, 0)
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	check(Game.max_hitpoints() == 125, "a house on a road adds 25 hitpoints")
	Game.town.levels["house"] = 2
	check(Game.max_hitpoints() == 175, "a manor adds 75")
	Game.town.levels.erase("house")
	Game.gain_item("sword")
	check(Game.weapon_damage() == 20, "a better weapon goes straight into his hand")
	Game.gain_item("knight_shield")
	check(Game.guard() == 2, "a shield blocks")
	Game.gain_item("greatsword")
	Game.equip("greatsword")
	check(Game.guard() == 0 and Game.weapon_damage() == 40, "two-handed weapons leave no hand for the shield")
	Game.gain_item("chain")
	var hero: Hero = load("res://scenes/hero.tscn").instantiate()
	add_child(hero)
	hero.guard_used = 99
	hero.take_hit(Vector3.ONE, 50)
	check(hero.max_hitpoints - hero.hitpoints == 39, "chainmail stops 22% of a hit")
	hero.free()
	Engine.time_scale = 1.0
	Game._start_run()
	Game.gain_item("vigor_ring")
	check(Game.max_hitpoints() == 150, "charms work")
	Game._lose_finds()
	check(Game.max_hitpoints() == 125 and not Game.owns("vigor_ring") and Game.owns("greatsword"), "death takes only this run's finds")
	Game.worn.weapon.plus = 1
	Game.today.slain["3,4"] = 2
	Game.treasury.add("ruby", 3)
	Game.pack.add("pelt", 2)
	Game.offered.ruby = 4
	Game.ore = 7
	Game.today.dropped = [{"id": "axe", "x": 3.0, "z": -4.5}]
	Game.offered.swift_boots = 1
	Game.unlock(Valley.SECOND_NIGHT) # As the day says.
	check(Game.new_to_dungeon().slice(-2) == ["ruby", "swift_boots"] and Game.new_to_dungeon().is_empty(), "what the dungeon has learned is announced once")
	Game._tell("person", 7, "New", "Luke")
	Game.today.wounds = 30
	Game.save_game()
	Game._reset()
	check(Game.load_game(), "save loads")
	check(Game.new_to_dungeon().is_empty() and Game.news.size() == 1 and int(Game.news[0].id) == 7, "the news and what was announced survive saving")
	check(Game.treasury.count("ruby") == 3 and Game.pack.count("pelt") == 2 and Game.offered.ruby == 4 and Game.today.dropped == [{"id": "axe", "x": 3.0, "z": -4.5}] and Game.ore == 7 and Game.worn.weapon == Stash.stack("greatsword", 1, 1) and Game.pack.count("sword") == 1, "so does all he owns")
	check(Game.money == 57 and Game.day == 4 and Game.reverie == 11 and Game.xp == 5 and Game.today.slain["3,4"] == 2 and Game.hitpoints_now() == Game.max_hitpoints() - 30 and Game.bosses_beaten == ["captain"] and Game.max_hitpoints() == 125 and Game.weapon_damage() == 45 and Game.phase == "town", "everything survives saving")
	_write('{"version":1,"day":3,"gold":20,"house_built":true,"rooms":[[2,2,"skeleton"]],"phase":"crawl"}')
	check(Game.load_game() and Game.day == 3 and Game.money == 1200 and Game.phase == "dream", "a save from the first version keeps its money's worth")
	_write('{"version":2,"phase":"town","day":5,"gold":70,"reverie":6,"room_limit":5,"dungeon":{"rooms":[],"tunnels":[],"doors":[]},"town":{"roads":[[8,4]],"buildings":{"inn":[9,4]}},"gear":["dagger","axe"],"equipped":{"weapon":"axe","shield":"","charm":""},"sharpened":{"axe":1},"potions":1,"slain":9,"deaths":2}')
	check(Game.load_game() and Game.money == 700 and Game.town.is_working("inn") and Game.weapon_damage() == 35 and Game.reverie == 66 and Game.phase == "dream", "a save from the second version keeps the town and gear")
	check(Game.pack.count("dagger") == 1 and Game.potion_count() == 1 and Game.offered.has("axe") and Game.worn.shield.is_empty(), "what he owned is in his pack, and can still turn up in the dungeon")
	_write('{"version":3,"phase":"dream","day":5,"gold":70,"reverie":6,"level":3,"xp":4,"dungeon":{"tunnels":[[15,16],[15,15]],"things":[[15,15,"mage"]]},"town":{"roads":[],"buildings":{}},"gear":["dagger"],"equipped":{"weapon":"dagger","shield":"","charm":""},"sharpened":{},"potions":1,"slain":9,"deaths":2}')
	check(Game.load_game() and Game.level == 3 and Game.item("armor").is_empty() and Game.layout.things == {at(15, 15): "mage"} and Game.layout.is_floor(at(15, 16)) and Game.layout.cut_off_tiles().is_empty(), "a dungeon from the smaller map moves to the bigger one")
	var older := Saves.read(Game.save_path)
	older.potions = {"potion": 2, "mana_potion": 1}
	_write(JSON.stringify(older))
	check(Game.load_game() and Game.potion_count() == 2 and Game.potion_count("mana_potion") == 1, "potions from before there was a pack move into it")
	Game._reset()
	Game.save_game()
	older = Saves.read(Game.save_path)
	older.version = 5
	older.erase("announced")
	older.offered = {"sword": 1, "round_shield": 3, "leather": 1, "ruby": 1}
	for beaten: Array in [["cinderbone"], ["cinderbone", "captain"]]:
		older.bosses_beaten = beaten
		_write(JSON.stringify(older))
		check(Game.load_game() and Game.offered.get("round_shield", 0) == 2 and Game.offered.size() == beaten.size() + 1 and Game.offered.has("iron") == ("captain" in beaten), "a save from before must learn the first three things again, and has iron if a boss fell in the dungeon")
		check(Game.new_to_dungeon().is_empty(), "and isn't told what it already had")
	for bad: String in ["", "not json", "[]", "{}"]:
		_write(bad)
		check(not Game.load_game(), "damaged save is refused: '%s'" % bad)
	var rng := RandomNumberGenerator.new()
	Saves.remove_all()


## What he can dream of, in new games and in saves from before the quests of the valley.
func _check_unlocked() -> void:
	Game.save_path = "user://rules_test.json"
	Game._reset()
	check(Game.unlocked == ["skeleton", "mage", "chest"], "a new game has only skeletons, mages and chests")
	var brought := Valley.START + Valley.SECOND_NIGHT + Valley.SECOND_LEVEL + Traps.brought_by(99)
	for id: String in Valley.QUESTS:
		brought += Valley.QUESTS[id].unlocks + Valley.QUESTS[id].get("holds", [])
		check((Valley.QUESTS[id].boss in Valley.QUESTS[id].unlocks or not DungeonLayout.can_be_dreamed(Valley.QUESTS[id].boss)) and ResourceLoader.exists(Valley.QUESTS[id].scene), "%s has a place and brings its boss" % id)
		if id != "burning_town":
			var map: DungeonLayout = RaidMap.new() if id == "raid" else QuestMap.new(id)
			check(map.cut_off_tiles().is_empty() and map.cramped_bosses().is_empty() and Valley.QUESTS[id].boss in map.things.values(), "and its boss can be reached")
			check(map.things.values().all(func(kind: String): return kind in brought or not DungeonLayout.can_be_dreamed(kind)), "and it holds nothing he can't have by then")
			var held := map.rooms().map(func(t: Vector2i): return map.things[t])
			held.sort()
			var said: Array = Valley.QUESTS[id].get("holds", []).duplicate()
			said.sort()
			check(held == said and map.cramped_rooms().is_empty(), "and the special rooms it is said to")
	check((DungeonLayout.MONSTERS.keys().filter(DungeonLayout.can_be_dreamed) + [DungeonLayout.CHEST, DungeonLayout.DOOR, DungeonLayout.STAIRS_DOWN, DungeonLayout.STAIRS_UP] + Traps.ALL.keys()).all(func(kind: String): return brought.count(kind) == 1), "everything comes to him once")
	for kind: String in brought:
		if not kind in Valley.START:
			check(Valley.how_to_unlock(kind) != "", "%s: %s" % [kind, Valley.how_to_unlock(kind)])
	for kind: String in ["raider", "raider_archer", "raid_captain", "grave_lord"]:
		check(not Game.is_unlocked(kind) and not DungeonLayout.fits_level(kind, 1) and not DungeonLayout.fits_level(kind, 2) and Game.roll_drop(kind, RandomNumberGenerator.new()) == "", "a %s is only ever met on its quest" % kind)
	Game.layout.tunnels[at(15, 16)] = true
	Game.layout.things[at(15, 16)] = "ghoul"
	Game.day = 6
	Game.save_game()
	var older := Saves.read(Game.save_path)
	for new: String in ["unlocked", "quests_won", "heard_of_gold"]:
		older.erase(new)
	older.absorbed = ["burster"]
	older.bosses_beaten = ["cinderbone", "king"]
	_write(JSON.stringify(older))
	check(Game.load_game() and ["door", "ghoul", "burster", "king"].all(Game.is_unlocked) and not Game.is_unlocked("captain") and not Game.is_unlocked("cinderbone") and Game.quests_won.is_empty(), "an older save keeps what stands in its dungeon or was beaten there")
	check(Game.is_unlocked("stairs_down") and Game.is_unlocked("orc"), "with stairs down, if the Hollow King was beaten there")
	older.laura_home = true
	older.town.lord_visited = true
	_write(JSON.stringify(older))
	check(Game.load_game() and Game.is_unlocked("cinderbone") and Game.is_unlocked("warrior") and Game.is_unlocked("gravecaller") and Game.quests_won == ["burning_town"], "and what its story has brought so far")
	Game.unlocked.erase("warrior")
	Game.save_game()
	check(Game.load_game() and Game.is_unlocked("warrior"), "and what a quest has come to bring since he won it")
	Saves.remove_all()
	Game._reset()


## Everything in a ready-made start must be something a player could have made.
func _check_starts() -> void:
	Game.save_path = "user://rules_test.json"
	for i in StoryStarts.ALL.size():
		StoryStarts.begin(i)
		var wrong := []
		var dug := Dungeon.new()
		for l in Game.dungeon.levels:
			var copy := dug.level(l.number)
			copy.tunnels = l.tunnels
			for tile: Vector2i in l.things:
				wrong.append("" if Game.is_unlocked(l.things[tile]) else "%s is locked" % l.things[tile])
				if l.things[tile] != DungeonLayout.STAIRS_UP: # These come with the other end.
					wrong.append(dug.why_not_place(l.number, l.things[tile], tile, 9999))
					dug.place(l.number, l.things[tile], tile)
		for l in dug.levels:
			wrong.append_array(l.cut_off_tiles(dug.steps_from_mouth()[l.number - 1]) + l.cramped_bosses() + l.loose_doors())
			if l.things != Game.dungeon.level(l.number).things:
				wrong.append("stairs without another end")
		var town := TownLayout.new()
		town.unlocked = Game.town.unlocked
		for key: String in Game.town.buildings:
			wrong.append(town.why_not_building(TownLayout.kind_of(key), Game.town.buildings[key], 99990))
			town.build(TownLayout.kind_of(key), Game.town.buildings[key])
		for tile: Vector2i in Game.town.roads:
			wrong.append(town.why_not_road(tile, 9999))
			town.roads[tile] = true
		for key: String in Game.town.buildings:
			wrong.append("" if Game.town.is_working(key) else key + " has no road")
			wrong.append(TownTech.missing(TownLayout.kind_of(key), Game.town))
		for lesson: String in Game.town.learned:
			wrong.append(TownTech.missing(lesson, Game.town))
		for it: Dictionary in Game.gear():
			if it.plus > 0 and it.plus > Game.most_upgrades(it.id):
				wrong.append(it.id + " upgraded too far")
		if Game.pack.weight() > Game.pack_weight():
			wrong.append("more than he can carry")
		for id: String in Game.allies:
			if Allies.level(id) > Game.level or Allies.SLOTS.any(func(slot): return not Allies.worn(id, slot).is_empty() and Allies.why_not_wear(id, Allies.worn(id, slot).id) != ""):
				wrong.append("%s has come too far" % id)
		if Game.company.size() > Allies.most(Game.level):
			wrong.append("too many allies")
		wrong = wrong.filter(func(w): return not w is String or w != "")
		check(wrong.is_empty(), "a player could have made the start '%s' %s" % [StoryStarts.ALL[i].name, wrong])
		Game.save_game()
		var before := Saves.read(Game.save_path)
		check(Game.load_game() and Game.save_game(), "and it loads")
		var after := Saves.read(Game.save_path)
		for data: Dictionary in [before, after]:
			data.town.unlocked.sort() # The order doesn't matter.
			for person: Dictionary in data.town.people:
				person.erase("model") # Shown by character instead.
		check(Saves._same(before, after), "and it survives saving")
	Saves.remove_all()
	Game._reset()


func _write(text: String) -> void:
	FileAccess.open(Game.save_path, FileAccess.WRITE).store_string(text)


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("  ok    " if ok else "  FAIL  ", what)
