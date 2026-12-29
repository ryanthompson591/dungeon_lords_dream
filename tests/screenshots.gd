extends Node
## Saves a picture of each screen: godot res://tests/screenshots.tscn -- <out dir> <screen>
## Screens: path_start, path, path_end, burning, burning_alley, burning_square, burning_boss, burning_won, burning_intro, rescue, lord, edric, title, valley, mines, mines_boss, hoard, hoard_boss, load, save, pause, start, intro, dream, dream_monsters, dream_bosses, dream_bosses_open, dream_special, dream_traps, traps, traps_off, traps_skill, news, news_later, morning, crawl, tunnel, fight, warriors, mages, captain, archmage, king, zoo, door, door_open, chest, cleared, sheet, skills, block, whirl, bolt, frost, star, camp, town, sites, raising, build, map, bridge, hill, residents, learning, unlock, panel, decor, decorating,
## and the inside of each building: blacksmith, forge, buying, making, tavern, talk, keeper, house, inn, church, guild, roster, bank, savings, cottage. allies and burning_allies show them in a fight, ally_sheet what one wears.
## goblin_hall, goblin_yard, goblin_boss, turnip, farm, mill, farm_outside, camp_yard, fort_yard, cave_yard, camp_boss, camp_hook, fort_boss, fort_guard, cave_boss, cave_sweep, lord_bowl, lord_burp, lord_feast, valley_ahead, crypt_graves, crypt_souls, crypt_sink, crypt_yard, throne_wave, throne_cuts, throne_yard, camp_geese, open_graves, sealed_door, goose_lady, the_wall, long_sleep, long_sleep_ending, hollow_king_falls, all_buildings (the panel with every one unlocked).
## raid_whirl, raid_dizzy, raid_leap, raid_cuts: the raid captain's moves.
## room_treasury, room_garden, room_brewery, room_prison, dream_rooms, found_garden, found_treasury, found_prison and found_brewery show the special rooms.
## drops, found, looting, altar, pack, iron_armor (worn), all_gear (a helmet and all the rest, worn), shop and vault show things being moved, and altar_room where the altar stands

const LOWER := {"stairs": "crawl", "stairs_close": "crawl", "lower": "crawl", "lower_fight": "crawl", "lower_archer_shoots": "crawl", "lower_archer_volley": "crawl", "lower_goblin_pounces": "crawl", "lower_kobold_lunges": "crawl", "lower_orc_spins": "crawl", "dream_stairs": "dream", "dream_lower": "dream", "dream_lower_monsters": "dream"}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_detach.call_deferred()
	_run.call_deferred(args[0], args[1])


func _run(out: String, screen: String) -> void:
	Game.save_path = "user://screenshots_%s.json" % screen
	var off := DungeonLayout.ENTRANCE.get_center() - Vector2i(15, 18) # The tiles below count the cave mouth as (15, 18).
	for leg: Array in [[Vector2i(15, 16), Vector2i(15, 6)], [Vector2i(8, 11), Vector2i(23, 11)], [Vector2i(8, 11), Vector2i(8, 4)], [Vector2i(23, 11), Vector2i(23, 7)], [Vector2i(12, 6), Vector2i(18, 6)], [Vector2i(12, 5), Vector2i(18, 5)], [Vector2i(12, 4), Vector2i(18, 4)]]:
		for x in range(mini(leg[0].x, leg[1].x), maxi(leg[0].x, leg[1].x) + 1):
			for y in range(mini(leg[0].y, leg[1].y), maxi(leg[0].y, leg[1].y) + 1):
				Game.layout.dig(Vector2i(x, y) + off)
	for t: Array in [["skeleton", 15, 13], ["skeleton", 11, 11], ["skeleton", 19, 11], ["mage", 23, 9], ["mage", 8, 8], ["warrior", 14, 5], ["warrior", 17, 5], ["chest", 8, 4], ["chest", 23, 7], ["chest", 15, 4]]:
		Game.layout.place(t[0], Vector2i(t[1], t[2]) + off)
	if screen in ["door", "door_open", "dream"]:
		Game.layout.things[Vector2i(15, 9) + off] = "door"
		Game.layout.things[Vector2i(12, 11) + off] = "door"
	if screen in ["zoo", "dream"]:
		for t: Array in [["boneling", 13, 5], ["burster", 14, 6], ["ghoul", 16, 6], ["guard", 14, 4], ["gravecaller", 17, 4]]:
			Game.layout.things[Vector2i(t[1], t[2]) + off] = t[0]
	if screen in ["captain", "archmage", "king", "drops"]:
		Game.layout.things.erase(Vector2i(14, 5) + off)
		Game.layout.things.erase(Vector2i(17, 5) + off)
		Game.layout.things.erase(Vector2i(15, 4) + off)
		Game.layout.place("captain" if screen == "drops" else screen, Vector2i(15, 5) + off)
	if screen in LOWER:
		_dig_lower(off)
	if screen in ["dream_traps", "traps", "traps_off"]:
		for x in range(8, 23):
			for y in [12, 13]:
				Game.layout.dig(Vector2i(x, y) + off)
		for tile in Game.layout.things.keys():
			if tile.y - off.y in [11, 12, 13]:
				Game.layout.things.erase(tile)
		for i in Traps.ALL.size():
			Game.layout.things[Vector2i(13 + i % 4, 11 + i / 4) + off] = Traps.ALL.keys()[i]
		Game.unlock(Valley.SECOND_NIGHT + Valley.SECOND_LEVEL + Traps.brought_by(2))
	if screen.begins_with("traps"):
		Game.trap_xp = 14
	if screen.begins_with("room_") or screen == "dream_rooms":
		_dig_rooms(off)
	Game.level = 2
	Game.xp = 25
	Game.money = 13460
	Game.gain_item("round_shield")
	Game.gain_item("sword")
	Game.gain_item("lucky_coin")
	Game.pack.add("potion", 2)
	Game.pack.add("major_potion")
	Game.pack.add("mana_potion")
	if screen in ["skills", "block", "whirl", "bolt", "frost", "star"]:
		Game.level = 14 if screen == "skills" else 18
	if screen.begins_with("raid"):
		Game.town.lord_visited = true
		Game.level = 10
	if screen in ["allies", "burning_allies", "roster", "ally_sheet"]:
		Game.level = 50 if screen != "roster" else 30
		Game.company = ["sister_anwen", "maelis", "wren"].slice(0, Allies.most(Game.level))
		for id: String in ["sister_anwen", "maelis", "wren"]:
			Game.allies[id] = Allies.fresh(Game.level / 2 + 3)
			Game.allies[id].worn = Allies.outfit(id, 2, 1)
	if screen in ["path_start", "path", "path_end", "town", "sites", "raising", "manor_outside", "build", "map", "bridge", "hill", "cave", "residents", "learning", "decor", "decorating"]:
		var fire := TownLayout.CAMPFIRE
		for x in range(-4, 10):
			Game.town.roads[fire + Vector2i(x, 1)] = true
		for y in range(2, 9):
			Game.town.roads[fire + Vector2i(-4, y)] = true
		for x in range(14, 17):
			Game.town.roads[fire + Vector2i(x, 1)] = true
		for kind: Array in [["house", 1, -1], ["blacksmith", 2, 2], ["tavern", -3, 2], ["church", -3, -1], ["guild", 5, -1], ["inn", -6, 5], ["bank", 8, 2]]:
			Game.town.buildings[kind[0]] = fire + Vector2i(kind[1], kind[2])
		for at: Vector2i in [Vector2i(-6, 2), Vector2i(-3, 4), Vector2i(-3, 6), Vector2i(15, 2)]:
			Game.town.build("cottage", fire + at)
		Game.town.finish_all()
		for d: Array in [[-1, 2, "fountain"], [0, 2, "bench"], [3, 0, "bench"], [4, 0, "tree"], [4, 2, "sign"], [-5, 1, "tree"], [7, 2, "bench"], [8, 0, "tree"]]:
			Game.town.decorations[fire + Vector2i(d[0], d[1])] = d[2]
		Game.town.learned = {"paving": true, "signposts": true}
		Game.town.unlock()
		Game.town.settle(99)
		if screen.begins_with("path"):
			Game.level = 5
	if screen in ["iron_armor", "all_gear"]:
		Game.gain_item("iron_armor")
		if screen == "all_gear":
			Game.level = 12
			for id: String in ["knight_helm", "iron_gauntlets", "iron_boots", "stone_talisman", "moon_pendant"]:
				Game.gain_item(id)
		screen = "sheet"
	if screen in ["looting", "altar", "pack", "shop", "vault", "sheet"]:
		for it: Array in [["goblet", 3], ["pelt", 2], ["ruby", 1], ["dream_shard", 1], ["axe", 1], ["tome", 1]]:
			Game.pack.add(it[0], it[1])
		Game.pack.add("round_shield", 1, 1)
		for id: String in ["crown", "goblet", "candlestick", "axe", "idol", "chain", "necklace"]:
			Game.offered[id] = 1
		for it: Array in [["plate", 1], ["crown", 2], ["idol", 4], ["candlestick", 7], ["greataxe", 1], ["necklace", 1], ["potion", 6]]:
			Game.treasury.add(it[0], it[1])
	if screen in ["manor", "store", "treasury", "shop", "vault", "blacksmith", "forge", "buying", "making", "tavern", "talk", "keeper", "house", "laura", "laura_up", "laura_close", "inn", "church", "guild", "roster", "bank", "savings", "cottage", "farm", "mill"]:
		var fire := TownLayout.CAMPFIRE
		for x in range(0, 18):
			Game.town.roads[fire + Vector2i(x, 1)] = true
		var kinds := ["blacksmith", "tavern", "house", "inn", "church", "guild", "bank", "cottage", "store", "treasury", "farm", "mill"]
		for x in range(18, 25):
			Game.town.roads[fire + Vector2i(x, 1)] = true
		for i in kinds.size():
			Game.town.buildings[kinds[i]] = fire + Vector2i(1 + i * 2, 2)
		Game.town.settle(99)
		Game.gain_item("chain")
		Game.gain_item("greatsword")
		Game.worn.weapon.plus = 2
		if screen.begins_with("laura"):
			Game.laura_home = true
			Game.laura_up = screen == "laura_up"
		Game.inside = {"manor": "house", "laura": "house", "laura_up": "house", "laura_close": "house", "forge": "blacksmith", "making": "blacksmith", "buying": "blacksmith", "talk": "tavern", "keeper": "tavern", "roster": "guild", "shop": "store", "vault": "treasury", "savings": "bank"}.get(screen, screen)
		screen = {"forge": "forge", "making": "making", "buying": "buying", "talk": "talk", "keeper": "keeper", "laura_close": "laura_close", "roster": "roster", "shop": "shop", "vault": "vault", "savings": "savings"}.get(screen, "interior")
	if screen.begins_with("manor") or Game.inside == "house" and OS.get_cmdline_user_args()[1] == "manor":
		Game.town.levels["house"] = 2
		Game.laura_home = true
		Game.laura_up = true
	var scene: String = {"raid_whirl": "raid", "raid_dizzy": "raid", "raid_leap": "raid", "raid_cuts": "raid", "lord_bowl": "goblin_hall", "lord_burp": "goblin_hall", "lord_feast": "goblin_hall", "camp_hook": "orc_camp", "camp_geese": "orc_camp", "crypt_graves": "crypt", "crypt_souls": "crypt", "crypt_sink": "crypt", "crypt_yard": "crypt", "throne_wave": "hollow_throne", "throne_cuts": "hollow_throne", "throne_yard": "hollow_throne", "fort_guard": "orc_fort", "cave_sweep": "troll_cave", "camp_yard": "orc_camp", "camp_boss": "orc_camp", "fort_yard": "orc_fort", "fort_boss": "orc_fort", "cave_yard": "troll_cave", "cave_boss": "troll_cave", "valley_ahead": "town", "goblin_hall": "goblin_hall", "goblin_yard": "goblin_hall", "goblin_boss": "goblin_hall", "farm_outside": "town", "all_buildings": "town", "raid": "raid", "raid_road": "raid", "raid_captain": "raid", "raid_won": "raid", "raid_bridge": "town", "manor_outside": "town", "mines": "iron_mines", "mines_boss": "iron_mines", "hoard": "bone_hoard", "hoard_boss": "bone_hoard", "valley": "town", "making": "interior", "buying": "interior", "sites": "town", "raising": "town", "keeper": "interior", "load": "title", "save": "town", "pause": "town", "start": "town", "dream_monsters": "dream", "dream_bosses": "dream", "news": "dream", "news_later": "dream", "morning": "town", "dream_bosses_open": "dream", "dream_special": "dream", "dream_traps": "dream", "traps": "crawl", "traps_off": "crawl", "traps_skill": "crawl", "savings": "interior", "shop": "interior", "vault": "interior", "looting": "crawl", "found": "crawl", "drops": "crawl", "altar": "crawl", "altar_room": "crawl", "pack": "crawl", "roster": "interior", "ally_sheet": "crawl", "allies": "crawl", "burning_allies": "burning_town", "burning": "burning_town", "burning_alley": "burning_town", "burning_square": "burning_town", "burning_boss": "burning_town", "burning_won": "burning_town", "forge": "interior", "laura_close": "interior", "talk": "interior", "fight": "crawl", "warriors": "crawl", "mages": "crawl", "chest": "crawl", "cleared": "crawl", "tunnel": "crawl", "sheet": "crawl", "skills": "crawl", "block": "crawl", "whirl": "crawl", "bolt": "crawl", "frost": "crawl", "star": "crawl", "door": "crawl", "door_open": "crawl", "zoo": "crawl", "captain": "crawl", "archmage": "crawl", "king": "crawl", "path_start": "town", "path": "town", "path_end": "town", "build": "town", "camp": "town", "map": "town", "bridge": "town", "cave": "town", "hill": "town", "residents": "town", "learning": "town", "unlock": "town", "panel": "town", "decor": "town", "decorating": "town"}.get(screen, screen)
	scene = LOWER.get(screen, scene)
	if screen.begins_with("room_"):
		scene = "crawl"
	elif screen == "dream_rooms":
		scene = "dream"
	elif screen.begins_with("found_"):
		scene = Rooms.quest_with(screen.trim_prefix("found_"))
	if screen.begins_with("lower"):
		Game.dungeon_level = 2
		Game.came_by = Vector2i(11, 11) + off
	if scene == "dream" and not screen.begins_with("news"):
		Game.announced = Game.known_to_dungeon()
	if screen == "news":
		Game.offered = {}
	if screen == "news_later":
		Game.offered = {}
		Game.new_to_dungeon()
		Game.unlock(DungeonLayout.MONSTERS.keys().slice(0, 4))
		Game.offered = {"sword": 1, "leather": 1}
	if screen == "start":
		StoryStarts.begin(4)
	if screen == "raid_bridge":
		StoryStarts.begin(4)
	if screen in ["farm_outside", "all_buildings"]:
		StoryStarts.begin(StoryStarts.ALL.size() - 1)
	if screen == "valley_ahead":
		StoryStarts.begin(8)
		Game.town.tobin_came = true
	if screen == "valley":
		StoryStarts.begin(3)
		Game.heard_of_gold = true
	if screen == "morning":
		StoryStarts.begin(1)
		Game.town_message = "Morning. The cave to the north is deeper than it was last night."
		Game.banked = 5000
		Game.town.buildings.bank = TownLayout.CAMPFIRE + Vector2i(3, -1)
		Game.town.arrived = Game.town.people.filter(func(p: Dictionary): return p.job in ["builder", "villager"]).slice(0, 2)
		for p: Dictionary in Game.town.arrived:
			Game._tell("person", p.id, "A new townsperson has arrived", Townsfolk.introduction(p))
		Game._tell("building", "tavern", "The builders have finished", "Tavern")
		Game._tell("building", "store", "Trade at the general store", "Merek sold the store a pewter goblet.\nA trader brought a long sword and a wolf pelt.\nOthers bought: iron ore x5, woodsman's axe and 3 more.")
		Game._tell("building", "bank", "Interest from the bank", "1 silver added to your savings")
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene)
	await _frames(8)
	var s = get_tree().current_scene
	match screen:
		"load", "save", "pause", "start":
			Game.set_paused(screen in ["save", "pause"])
			for n in ([] if screen == "start" else [1, 2]):
				StoryStarts.begin(n)
				Game.phase = "town"
				Saves.save_to_slot(n)
			Saves.keep("morning")
			if screen == "load":
				Game.saves.open_to_load()
			elif screen == "save":
				Game.saves.open_to_save()
			await _frames(5)
		"intro", "burning_intro", "rescue", "lord", "edric", "act_2", "drums", "turnip", "open_graves", "sealed_door", "goose_lady", "the_wall", "long_sleep", "long_sleep_ending", "hollow_king_falls":
			while s._panel < s._pages[0].panels.size() - 1:
				s._next()
			await get_tree().create_timer(2.5).timeout
		"fight", "warriors", "mages":
			var foe: Monster = null
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				if m.kind == {"fight": "skeleton", "warriors": "warrior", "mages": "mage"}[screen]:
					foe = m
			await _stand(foe.position + (Vector3(0.5, 0, 5) if screen == "mages" else Vector3(-3, 0, 0.5)))
			while foe.state != Monster.State.WINDUP or foe._timer > 0.25:
				await get_tree().process_frame
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				if m.global_position.distance_to(s.hero.global_position) < 5.0:
					m.take_hit(s.hero.global_position, 19, 5.0)
			await get_tree().create_timer(0.25).timeout
		"captain", "archmage", "king":
			var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(boss.position + Vector3(-3, 0, 4))
			boss._begin({"captain": "charge", "archmage": "fan", "king": "eruption"}[screen])
			await get_tree().create_timer(0.7 if screen == "captain" else 1.2).timeout
		"door", "door_open":
			await _stand(DungeonView.tile_center(Vector2i(15, 9) + off) + Vector3(0, 0, 2.2))
			if screen == "door_open":
				s._open_door(s._door_in_reach())
			await get_tree().create_timer(1.0).timeout
		"dream_monsters", "dream_bosses", "dream_bosses_open", "dream_special":
			if screen == "dream_bosses_open":
				Game.unlock(DungeonLayout.MONSTERS.keys())
			s.choose_tool({"dream_monsters": "ghoul", "dream_special": "door"}.get(screen, "captain"))
			s._show_counts()
			s._panel._show_name(s._panel.tabs[DreamPanel.SPECIAL] if screen == "dream_special" else s._panel.buttons[s.tool])
			await _frames(5)
		"dream_rooms":
			s.choose_tool("brewery")
			s._show_counts()
			s._zoom_by(0.75)
			await _seconds(0.5)
		"room_treasury", "room_garden", "room_brewery", "room_prison", "found_garden", "found_treasury", "found_prison", "found_brewery":
			for tile: Vector2i in s.rooms:
				if s.rooms[tile].kind == screen.get_slice("_", 1):
					await _stand(DungeonView.tile_center(tile) + Vector3(-1.6 if screen == "room_brewery" else 0.6, 0, 2.5))
			await _seconds(1.2)
		"dream_traps":
			s.choose_tool("spikes")
			s._show_counts()
			s._zoom_by(0.6)
			await _frames(5)
		"traps", "traps_off":
			s.hero.max_hitpoints = 999
			s.hero.hitpoints = 999
			await _stand(DungeonView.tile_center(Vector2i(15, 12) + off) + Vector3(-2, 0, 1.6))
			for t: Trap in s.traps:
				if not t.found:
					t.find(true)
			if screen == "traps_off":
				for t: Trap in s.traps:
					t._works.visible = true
					if t.kind == "rockfall":
						t._drop_rocks()
					if t.kind != "lightning":
						t._go_off()
				await _seconds(0.75)
				Engine.time_scale = 0.02 # Lightning is gone in a moment.
				s.traps[7]._go_off()
				await _frames(4)
		"traps_skill":
			Game.sheet.open("Skills")
			await _seconds(0.3)
			Game.sheet._pages.Skills.scroll_vertical = 330
			await _frames(3)
		"zoo":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(DungeonView.tile_center(Vector2i(15, 5) + off))
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				m.wake()
			await get_tree().create_timer(1.9).timeout
		"chest":
			await _stand(s.chests[0].node.position + Vector3(0, 0, 1.7))
			s.chest_coins = 740
			s._open(s.chests[0])
			await get_tree().create_timer(0.7).timeout
		"cleared":
			await _stand(s.chests[0].node.position + Vector3(0, 0, 1.7))
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				m.free()
			s._open(s.chests[0])
			await get_tree().create_timer(1.0).timeout
		"burning":
			await _stand(DungeonView.tile_center(BurningMap.corner() + Vector2i(11, 23)))
			await _seconds(1.5)
		"burning_alley":
			await _stand(DungeonView.tile_center(BurningMap.corner() + Vector2i(4, 16)))
			await _seconds(1.5)
		"burning_square":
			await _stand(DungeonView.tile_center(BurningMap.corner() + Vector2i(11, 8)))
			await _seconds(1.5)
		"burning_boss", "burning_won":
			var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(boss.position + Vector3(-4, 0, 3.5))
			await _seconds(1.8)
			boss._begin("charge")
			await _seconds(1.5)
			if screen == "burning_won":
				boss.take_hit(s.hero.position, 9999, 1.0)
				await _seconds(1.5)
		"raid":
			await _seconds(2.6)
		"raid_road":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(DungeonView.tile_center(RaidMap.corner() + Vector2i(10, 13)))
			_bring_osric(s, Vector3(1.8, 0, -0.5))
			await _seconds(2.2)
		"raid_captain", "raid_won":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
			await _stand(boss.position + Vector3(-3, 0, 3.5))
			_bring_osric(s, Vector3(3.5, 0, 0.5))
			await _seconds(2.0)
			if screen == "raid_won":
				boss.take_hit(s.hero.position, 9999, 1.0)
				await _seconds(2.4)
		"raid_whirl", "raid_dizzy", "raid_leap", "raid_cuts":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
			await _stand(boss.position + Vector3(-1, 0, 5.5))
			_bring_osric(s, Vector3(3.5, 0, 0.5))
			boss.wake()
			await _seconds(0.6)
			boss._begin({"raid_leap": "leap", "raid_cuts": "cuts"}.get(screen, "whirl"))
			await _seconds({"raid_whirl": 2.05, "raid_dizzy": 3.9, "raid_leap": 1.0, "raid_cuts": 1.6}[screen])
		"raid_bridge":
			await _stand(s._bridge_foot() + Vector3(4, 0, 0))
			await _seconds(1.2)
		"camp_yard", "fort_yard", "cave_yard", "crypt_yard", "throne_yard", "camp_geese":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(DungeonView.tile_center(QuestMap.corner(s.quest) + {"camp_yard": Vector2i(12, 9), "fort_yard": Vector2i(12, 8), "cave_yard": Vector2i(6, 14), "crypt_yard": Vector2i(7, 9), "throne_yard": Vector2i(12, 9), "camp_geese": Vector2i(8, 3)}[screen]))
			await _seconds(1.2)
		"camp_boss", "camp_hook", "fort_boss", "fort_guard", "cave_boss", "cave_sweep", "lord_bowl", "lord_burp", "lord_feast", "crypt_graves", "crypt_souls", "crypt_sink", "throne_wave", "throne_cuts":
			var shot: Array = {"camp_boss": ["axes", 0.95, 5.0], "camp_hook": ["hook", 0.6, 6.0], "fort_boss": ["volley", 1.75, 5.0], "fort_guard": ["guard", 1.0, 4.0], "cave_boss": ["quake", 1.35, 5.0], "cave_sweep": ["sweep", 0.9, 4.0],
				"crypt_graves": ["graves", 1.35, 6.0], "crypt_souls": ["souls", 1.5, 6.5], "crypt_sink": ["sink", 2.6, 4.0], "throne_wave": ["kneel", 1.35, 6.0], "throne_cuts": ["reap", 1.2, 8.0],
				"lord_bowl": ["bowl", 1.35, 7.0], "lord_burp": ["burp", 1.6, 4.5], "lord_feast": ["feast", 1.6, 4.5]}[screen]
			var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
			await _stand(boss.position + Vector3(-1.5, 0, shot[2]))
			s.hero.max_hitpoints = 99999
			s.hero.hitpoints = 99999
			boss.health = roundi(boss.health * 0.6)
			boss.wake()
			boss._wait = 99.0
			boss._timer = 0.3
			await _seconds(0.35)
			boss._facing = Hero._flat(s.hero.position - boss.position).normalized()
			boss._begin(shot[0])
			await _seconds(shot[1])
		"valley", "valley_ahead":
			await _seconds(1.0)
			s._go_to_valley()
			await _seconds(0.5)
		"mines", "hoard":
			await _stand(DungeonView.tile_center(QuestMap.corner(s.quest) + (Vector2i(4, 14) if screen == "mines" else Vector2i(10, 19))))
			await _seconds(1.5)
		"goblin_hall", "goblin_yard":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(DungeonView.tile_center(QuestMap.corner(s.quest) + (Vector2i(12, 19) if screen == "goblin_hall" else Vector2i(5, 15))))
			await _seconds(1.5)
		"farm_outside":
			await _stand(TownLayout.building_center(Game.town.buildings["farm"]) + Vector3(1.0, 0, 5.4))
			await _seconds(0.5)
		"all_buildings":
			s.start_building()
			await _seconds(1.0)
		"mines_boss", "hoard_boss", "goblin_boss":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(DungeonView.tile_center(QuestMap.corner(s.quest) + Vector2i(12, 3)) + Vector3(-5, 0, 1.5))
			await _seconds(1.9)
		"tunnel":
			await _stand(DungeonView.tile_center(Vector2i(15, 15) + off))
			await get_tree().create_timer(0.5).timeout
		"interior":
			await _seconds(1.2)
		"laura_close":
			s.set_process(false)
			s._camera.target = null
			s._camera.set_process(false)
			s._camera.set_physics_process(false)
			s._camera.look_at_from_position(Vector3(-1.9, 2.9, -1.4), Vector3(-3.4, 0.8, -2.7))
			await _seconds(1.2)
		"roster":
			for id: String in ["yew_bow", "star_staff", "chain", "swift_boots", "heartwood_bow", "horn_bow"]:
				Game.pack.add(id)
			s._choose_allies("maelis")
			await _seconds(0.5)
		"allies", "burning_allies":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9000
			var at: Vector3 = DungeonView.tile_center(BurningMap.corner() + Vector2i(4, 15)) if screen == "burning_allies" else DungeonView.tile_center(Vector2i(15, 7) + off)
			await _stand(at)
			s.company._trail.clear()
			for i in 20:
				s.company._trail.append(at + Vector3(0, 0, (19 - i) * 0.4))
			for a: Ally in s.company.allies:
				a.position = s.company.spot(a._place) + Vector3(1.1 * (a._place - 1), 0, 0)
			var foes := get_tree().get_nodes_in_group("enemies").filter(func(m): return not m is Boss)
			foes.sort_custom(func(a, b): return a.position.distance_to(at) < b.position.distance_to(at))
			for i in 3:
				foes[i].health = 999
				foes[i].position = at + Vector3(i * 1.6 - 1.6, 0, -2.6 - i % 2)
				foes[i].wake()
			await _seconds(2.6)
			for i in 600: # Until a spell is in the air.
				if s.get_children().any(func(n): return n is AllyShot and not n.is_arrow):
					break
				await get_tree().physics_frame
			await _seconds(0.12)
		"forge":
			s._hold()
			s._trade()
			await _seconds(0.5)
		"buying":
			s._hold()
			s._trade()
			s._smithy._open_tab(Smithy.BUY)
			await _seconds(0.5)
		"making":
			s._hold()
			Game.ore = 11
			Game.pack.add("iron", 3)
			s._trade()
			s._smithy._open_tab(Smithy.FORGE)
			await _seconds(0.5)
		"talk":
			await _stand(s.room.seats[0].at + Vector3(0.6, 0, 1.0))
			s._talk_to(s._guests()[0])
			s._hear(s._guests()[0])
			await _seconds(1.0)
		"shop":
			await _seconds(1.0)
			s._shop()
			for id: String in ["ruby", "idol", "sword", "necklace", "chain", "tome", "candlestick", "candlestick"]:
				Game.shelves.add(id)
			Game.shelves.add("pelt", 13)
			Game.shelves.add("sword", 4)
			s._store.refresh()
			s._store.other.slots[1].grab_focus()
			await _seconds(0.3)
		"vault":
			await _seconds(1.0)
			s._open_treasury()
			await _seconds(0.3)
		"altar_room":
			s.danger_slain = 8
			s.carried = 1234
			s._show_money()
			await _stand(Vector3(0, 0, -0.5))
			await _seconds(1.2)
		"altar":
			await _stand(Vector3(-1.5, 0, -1.5))
			await _seconds(0.5)
			s._altar_panel.open()
			s._altar_panel._sacrifice(Game.pack.find("ruby"), 1)
		"drops":
			await _stand(s.chests[0].node.position + Vector3(0.8, 0, 0.8))
			Game.worn.weapon = Stash.stack("copper_sword", 1)
			Game.worn.armor = Stash.stack("copper_plate", 1)
			Game.gear_changed.emit()
			var ids := ["copper_sword", "copper_plate", "mage_staff", "round_shield"]
			for i in ids.size():
				s._lay_down(ids[i], s.hero.position + Vector3(-2.0 + 1.7 * (i % 2), 0, 1.6 + 1.7 * (i / 2))).fall()
			await _seconds(0.8)
		"found":
			await _stand(s.chests[0].node.position + Vector3(0.8, 0, 0.8))
			s.chest_coins = 340
			s.danger_slain = 12
			s._open(s.chests[0])
			await _seconds(0.95)
		"looting":
			s.danger_slain = 12
			s._show_money()
			await _seconds(0.8)
			s.chests[0].left.add("necklace")
			s._chest_panel.look_in(s.chests[0].left)
		"keeper":
			Game.town.levels["tavern"] = 3
			await _stand(s.room.things.staff)
			s._talk_to(s._who_runs_it())
			await _seconds(1.0)
		"ally_sheet":
			for id: String in ["star_staff", "chain", "swift_boots"]:
				Game.pack.add(id)
			Game.sheet.open()
			Game.sheet._show_person("maelis")
			await _seconds(0.5)
		"sheet":
			Game.sheet.open()
		"skills":
			Game.sheet.open("Skills")
			await _seconds(0.5)
		"stairs":
			await _stand(DungeonView.tile_center(Vector2i(12, 11) + off) + Vector3(-1.5, 0, 0.9))
			await _seconds(0.5)
		"lower":
			await _seconds(0.8)
		"stairs_close":
			await _stand(DungeonView.tile_center(Vector2i(12, 11) + off) + Vector3(-1.5, 0, 0.9))
			s._camera.offset *= 0.45
			s._camera.snap()
			await _seconds(0.3)
		"lower_fight":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(DungeonView.tile_center(Vector2i(11, 17) + off))
			await _seconds(2.4)
		"lower_archer_shoots", "lower_archer_volley", "lower_goblin_pounces", "lower_kobold_lunges", "lower_orc_spins":
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				m.free()
			await _stand(DungeonView.tile_center(Vector2i(11, 16) + off))
			var foe: Monster = load("res://scenes/monsters/%s.tscn" % {"a": "goblin_archer", "g": "goblin", "k": "kobold", "o": "orc"}[screen[6]]).instantiate()
			foe.position = s.hero.position + Vector3(-5.5 if screen[6] == "a" else -3.4 if screen[6] != "o" else -2.4, 0, -0.8)
			s.add_child(foe)
			foe.state = Monster.State.CHASE
			foe._facing = Hero._flat(s.hero.position - foe.position).normalized()
			if screen == "lower_archer_shoots":
				foe._wind_up(foe.windup_time)
			else:
				foe._begin({"a": "volley", "g": "pounce", "k": "lunge", "o": "spin"}[screen[6]])
			while foe.state == Monster.State.WINDUP and (screen != "lower_orc_spins" or foe._timer > 0.1):
				await get_tree().physics_frame
			for i in 8 if screen[6] == "a" else 6:
				await get_tree().physics_frame
			get_tree().paused = true
		"dream_stairs":
			s._zoom_by(0.7)
			s.choose_tool("stairs_down")
			await _seconds(0.5)
		"dream_lower", "dream_lower_monsters":
			s.show_level(2)
			s._zoom_by(0.8)
			s.choose_tool("goblin" if screen.ends_with("monsters") else "stairs_up")
			await _seconds(0.5)
		"block", "whirl", "bolt", "frost", "star":
			s.hero.max_hitpoints = 9999
			s.hero.hitpoints = 9999
			await _stand(DungeonView.tile_center(Vector2i(15, 6) + off))
			var foes := get_tree().get_nodes_in_group("enemies").filter(func(m): return m.global_position.distance_to(s.hero.global_position) < 8.0)
			for i in foes.size():
				foes[i].health = 999
				foes[i].position = s.hero.position + (Vector3(3.2, 0, -4.0) if screen == "bolt" else Vector3(2.0 - 3.6 * i, 0, -1.6))
				foes[i].wake()
			await _seconds(1.5)
			match screen:
				"block":
					Input.action_press("block")
					await _seconds(0.7)
				"whirl":
					s.hero._whirl_buffer = 0.2
					await _seconds(0.3)
				_:
					s.hero._want_spell(screen)
					await _seconds({"bolt": 0.36, "frost": 0.38, "star": 0.62}[screen])
		"build":
			s.start_building()
			s.choose_tool("road")
			s._move_cursor(TownLayout.CAMPFIRE + Vector2i(0, 3))
			await get_tree().create_timer(1.5).timeout
		"map":
			s.start_building()
			s._pan(Vector2(0, 14))
			s._zoom_by(2.0)
			s.choose_tool("inn")
			await get_tree().create_timer(1.5).timeout
		"bridge":
			await _stand(Vector3(30, 0.5, 3))
		"cave":
			await _stand(Vector3(1.5, 0.5, -13))
		"sites":
			Game.town.levels = {"tavern": 2, "cottage": 2}
			Game.town.buildings.erase("church")
			Game.town.settle(99)
			Game.town.build("church", TownLayout.CAMPFIRE + Vector2i(-3, -1))
			Game.town.do_work(2)
			Game.town.raise("blacksmith")
			s._crowd._begun = false # As if he had just walked in.
			for id: int in s._crowd._walkers.keys():
				s._crowd._walkers[id].free()
				s._crowd._walkers.erase(id)
			s._show_town()
			await _stand(Vector3(1, 0, 4))
			var site: Vector3 = TownLayout.building_center(Game.town.buildings["blacksmith"])
			await _stand(site + Vector3(1.2, 0, 5.4))
			await _seconds(2.2)
		"manor_outside":
			Game.town.buildings.erase("blacksmith")
			s._show_town()
			await _stand(TownLayout.building_center(Game.town.buildings["house"]) + Vector3(1.0, 0, 5.4))
		"raising":
			s.start_building()
			s.choose_tool("upgrade")
			s._move_cursor(Game.town.buildings["tavern"])
			await get_tree().create_timer(1.0).timeout
		"hill":
			await _stand(Vector3(-36, 8, -8))
		"decor":
			for v: Villager in s._crowd._walkers.values():
				v.begin(true, 0.0)
				v._dress()
				v.visible = true
				v.position = s._crowd.on_ground(s._crowd._start())
			s.hero.position = Vector3(40, 0, 60)
			for i in 1200: # Until the bench and the fountain are both in use.
				for v: Villager in s._crowd._walkers.values():
					v._process(0.05)
				var kinds: Array = s._crowd._walkers.values().filter(func(v: Villager): return v._busy and v._wait > 3.0).map(func(v: Villager): return v.stop.kind)
				if i > 200 and "bench" in kinds and "fountain" in kinds:
					break
			s._camera.offset *= 0.75
			await _stand(Vector3(-1.2, 0, 5.2))
			await _seconds(1.6)
		"panel", "decorating":
			s.start_building()
			if screen == "decorating":
				s.choose_tool("bench")
			await get_tree().create_timer(1.0).timeout
		"unlock":
			for x in range(1, 5):
				Game.town.roads[TownLayout.CAMPFIRE + Vector2i(x, 0)] = true
			Game.town.build("cottage", TownLayout.CAMPFIRE + Vector2i(2, -2))
			Game.town.finish_all()
			Game.town.settle(2)
			s._show_town()
			await _stand(Vector3(3, 0, 4))
			s.start_building()
			s.stop_building()
			await get_tree().create_timer(1.5).timeout
		"savings":
			Game.deposit(11200)
			s._use_bank()
			s._show_money()
		"residents":
			s._screen.open()
		"learning":
			s._screen.open()
			s._screen.show_tab("Tech tree")
		"town":
			await _stand(Vector3(3, 0, 4))
		"path_start":
			await _stand(Vector3(0, 0, 3))
			await _seconds(0.5)
		"path":
			await _stand(Vector3(TownLand.path_x(40), 0, 40))
		"path_end":
			await _stand(TownLand.PATH_END + Vector3(0, 0, -1.5))
			await _seconds(0.5)
		"news", "news_later", "morning":
			await _seconds(1.5)
		"camp":
			await _stand(Vector3(0, 0, -4))
	if screen in ["path_start", "path", "path_end", "town", "sites", "bridge", "cave", "hill", "decor"]:
		s._banner.visible = false # So that it doesn't cover the view.
	if not screen in ["fight", "warriors", "mages", "whirl", "bolt", "frost", "star"]:
		await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, OS.get_cmdline_user_args()[1]])
	get_tree().quit()


## Stairs beside the first tunnel, and a cave with every monster of the second level below them.
func _dig_lower(off: Vector2i) -> void:
	Game.unlock(Valley.SECOND_LEVEL)
	Game.layout.things.erase(Vector2i(11, 11) + off)
	Game.dungeon.place(1, DungeonLayout.STAIRS_DOWN, Vector2i(11, 11) + off)
	var low := Game.dungeon.level(2)
	for area: Rect2i in [Rect2i(11, 11, 1, 4), Rect2i(8, 15, 7, 3), Rect2i(12, 12, 9, 1), Rect2i(20, 8, 1, 4), Rect2i(18, 5, 5, 3)]:
		for tile in StoryStarts.tiles(area):
			if not low.is_floor(tile + off):
				low.dig(tile + off)
	for t: Array in [["goblin", 9, 16], ["orc", 11, 16], ["kobold", 13, 16], ["goblin_archer", 19, 6], ["orc_shaman", 21, 6], ["chest", 20, 5], ["door", 20, 10]]:
		Game.dungeon.place(2, t[0], Vector2i(t[1], t[2]) + off)
	Game.dungeon.place(2, DungeonLayout.STAIRS_UP, Vector2i(16, 12) + off)


## All four special rooms, two on each side of a tunnel.
func _dig_rooms(off: Vector2i) -> void:
	Game.layout = DungeonLayout.new()
	for y in range(4, 17):
		Game.layout.tunnels[Vector2i(15, y) + off] = true
	var middles := {"treasury": Vector2i(13, 13), "garden": Vector2i(17, 13), "brewery": Vector2i(13, 8), "prison": Vector2i(17, 8)}
	for kind: String in middles:
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				Game.layout.tunnels[middles[kind] + Vector2i(x, y) + off] = true
		Game.layout.things[middles[kind] + off] = kind
	Game.layout.things[Vector2i(15, 5) + off] = "skeleton"
	Game.unlock(Rooms.ALL.keys())
	Game.hoard = 3500
	Game.level = 30
	for id: String in ["sister_anwen", "maelis"]:
		Game.allies[id] = Allies.fresh(20)
	Game.captives = ["sister_anwen", "maelis"]


func _bring_osric(s: Node, aside: Vector3) -> void:
	s.company.allies[0].position = s.hero.position + aside
	s.company._trail.clear()
	for i in 20:
		s.company._trail.append(s.hero.position + aside)


func _stand(at: Vector3) -> void:
	var s = get_tree().current_scene
	s.hero.position = at
	if s.name == "Town":
		s._free_hero()
	s._camera.snap()
	await _frames(2)


func _seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Stops being the current scene, so that scene changes don't remove this node.
func _detach() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
