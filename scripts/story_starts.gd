class_name StoryStarts
## Ready-made games that begin partway through the story. Each step adds to all the steps before it.
##   money: in copper.   dig: tunnels, and place: what stands in them, both counted from the cave mouth.
##   dig_below and place_below: the same for the second level.
##   roads and build: counted from the campfire.
##   won: quests of the valley. own_boss: he has beaten a boss in his own dungeon.
##   trap_xp: what traps have taught him.   goblin_wins: goblin levels beaten.
##   ally_level: how far his allies have come. pieces: how good their gear is, from 0 to 3.
##   tales: stories that have opened quests of the valley.
##   levels: what buildings have been raised to. goblins: the second act has begun.
## The rules test checks that a player could have built each of them.

const ALL: Array[Dictionary] = [
	{"name": "A small town", "does": "A cottage, a house and a first sword.",
		"day": 4, "level": 3, "money": 1200, "reverie": 20, "slain": 14, "potions": 1,
		"gear": ["sword"],
		"dig": [Rect2i(0, -12, 1, 11), Rect2i(-7, -7, 16, 1), Rect2i(-7, -14, 1, 7), Rect2i(8, -11, 1, 4), Rect2i(-3, -14, 7, 3)],
		"place": {Vector2i(0, -5): "skeleton", Vector2i(-4, -7): "skeleton", Vector2i(4, -7): "skeleton", Vector2i(8, -9): "mage", Vector2i(-7, -10): "skeleton", Vector2i(0, -13): "mage",
			Vector2i(-7, -14): "chest", Vector2i(8, -11): "chest", Vector2i(0, -14): "chest"},
		"roads": [Rect2i(-4, 1, 8, 1), Rect2i(-4, 2, 1, 2)],
		"build": {"cottage": Vector2i(-6, 2), "house": Vector2i(1, -1)}},
	{"name": "The path south opens", "does": "Ready to walk to the burning town.",
		"day": 7, "level": 5, "trap_xp": 3, "money": 1800, "reverie": 25, "slain": 34, "potions": 3,
		"gear": ["leather", "lucky_coin", "leather_cap", "leather_gloves"],
		"place": {Vector2i(-2, -13): "mage", Vector2i(2, -13): "skeleton", Vector2i(0, -10): "door", Vector2i(2, -7): "darts", Vector2i(0, -8): "darts"},
		"roads": [Rect2i(-4, 2, 1, 7)],
		"build": {"cottage": Vector2i(-3, 4)},
		"learned": ["paving"]},
	{"name": "Laura is home", "does": "The burning town is beaten. Build an inn, and beat a boss in your own dungeon.",
		"day": 11, "level": 8, "trap_xp": 4, "money": 2600, "reverie": 90, "slain": 70, "potions": 3, "beaten": ["cinderbone"], "won": ["burning_town"],
		"gear": ["round_shield", "axe", "knight_shield", "chain", "leather_boots", "stone_talisman"],
		"dig": [Rect2i(0, -20, 1, 6), Rect2i(-3, -23, 7, 3)],
		"place": {Vector2i(0, -17): "boneling", Vector2i(-2, -22): "mage", Vector2i(3, -23): "chest"},
		"build": {"tavern": Vector2i(-3, 2), "store": Vector2i(-1, 2), "cottage": Vector2i(-3, 6), "bank": Vector2i(3, -1), "treasury": Vector2i(-6, 7)},
		"levels": {"cottage": 2},
		"learned": ["signposts"]},
	{"name": "The iron mines", "does": "Edric has come, and the valley has a quest for you.",
		"day": 13, "level": 9, "trap_xp": 4, "money": 3200, "reverie": 60, "slain": 85, "potions": 3, "own_boss": true,
		"sharpened": {"axe": 1},
		"build": {"blacksmith": Vector2i(2, 2)},
		"learned": ["forge"],
		"place": {Vector2i(0, -22): "cinderbone"}},
	{"name": "The guild is open", "does": "The lord has come and gone, and his raiders wait across the bridge.",
		"day": 15, "level": 10, "trap_xp": 5, "money": 4000, "ore": 5, "reverie": 60, "slain": 105, "potions": 3, "beaten": ["captain", "bone_king"], "won": ["iron_mines", "bone_hoard"], "lord": true,
		"gear": ["vigor_ring", "knight_helm"], "sharpened": {"axe": 2, "chain": 1},
		"place": {Vector2i(0, -22): "captain", Vector2i(-2, -13): "ghoul", Vector2i(2, -13): "guard"},
		"roads": [Rect2i(4, 1, 6, 1)],
		"build": {"inn": Vector2i(-6, 5), "guild": Vector2i(5, -1)},
		"levels": {"tavern": 2, "blacksmith": 2},
		"learned": ["masonry", "market"]},
	{"name": "All four spells", "does": "One ally, and the falling star.",
		"day": 24, "level": 18, "trap_xp": 6, "money": 7000, "ore": 8, "reverie": 110, "slain": 210, "potions": 3, "beaten": ["raid_captain", "archmage"], "won": ["raid"],
		"gear": ["greatsword", "swift_boots", "dream_shard"], "sharpened": {"axe": 3, "chain": 2, "knight_shield": 1},
		"allies": ["sister_anwen"], "ally_level": 14, "pieces": 1,
		"dig": [Rect2i(-18, -14, 11, 1), Rect2i(-21, -15, 3, 3)],
		"place": {Vector2i(-20, -14): "archmage", Vector2i(-14, -14): "guard", Vector2i(-11, -14): "mage", Vector2i(-21, -15): "chest"},
		"build": {"cottage": Vector2i(7, 2)},
		"levels": {"cottage": 3, "cottage#2": 2},
		"learned": ["militia", "brewing"]},
	{"name": "Two allies", "does": "The best gear, and every boss to fight.",
		"day": 40, "level": 30, "trap_xp": 8, "money": 15000, "ore": 15, "reverie": 160, "slain": 430, "potions": 3, "beaten": ["grave_lord", "king"], "won": ["crypt", "hollow_throne"], "tales": ["open_graves", "sealed_door"],
		"gear": ["greataxe", "spiked_shield", "plate"], "sharpened": {"greataxe": 2, "axe": 4, "plate": 2, "spiked_shield": 1},
		"allies": ["maelis"], "ally_level": 25, "pieces": 2,
		"dig": [Rect2i(9, -11, 11, 1), Rect2i(20, -12, 3, 3)],
		"place": {Vector2i(21, -11): "king", Vector2i(-2, -13): "cinderbone", Vector2i(12, -11): "gravecaller", Vector2i(16, -11): "warrior", Vector2i(22, -12): "chest"},
		"build": {"church": Vector2i(-3, -1)},
		"levels": {"tavern": 3, "blacksmith": 3, "cottage#2": 3},
		"learned": ["shrine", "lofts"]},
	{"name": "The second level", "does": "The Hollow King has fallen, and stairs lead down to goblins, orcs and kobolds.",
		"day": 42, "level": 31, "trap_xp": 8, "money": 15000, "ore": 15, "reverie": 160, "slain": 450, "potions": 3,
		"sharpened": {"greataxe": 3, "plate": 3}, "ally_level": 26, "pieces": 2,
		"place": {Vector2i(-2, -7): "stairs_down"},
		"dig_below": [Rect2i(-2, -11, 1, 4), Rect2i(-5, -15, 7, 4), Rect2i(2, -13, 9, 1), Rect2i(11, -15, 4, 4)],
		"place_below": {Vector2i(-4, -13): "goblin", Vector2i(0, -13): "kobold", Vector2i(6, -13): "door", Vector2i(12, -14): "goblin_archer", Vector2i(13, -12): "orc", Vector2i(-2, -15): "chest", Vector2i(14, -15): "chest", Vector2i(-2, -10): "jaws", Vector2i(9, -13): "jaws"}},
	{"name": "The manor", "does": "Act 2 has begun, and the town can grow past level 3.",
		"day": 50, "level": 35, "trap_xp": 10, "money": 20000, "ore": 20, "reverie": 180, "slain": 550, "potions": 3, "goblins": true,
		"sharpened": {"greataxe": 4, "plate": 4}, "ally_level": 28, "pieces": 2,
		"levels": {"house": 2, "blacksmith": 4}},
	{"name": "The goblin levels", "does": "All four are open, to try in any order. Press V in town.",
		"day": 58, "level": 44, "trap_xp": 12, "money": 25000, "ore": 22, "reverie": 220, "slain": 680, "potions": 3,
		"tales": ["turnip", "goose_lady", "the_wall", "long_sleep"],
		"sharpened": {"greataxe": 5, "plate": 5}, "ally_level": 38, "pieces": 3,
		"levels": {"blacksmith": 5}},
	{"name": "Three allies", "does": "Level 50, with a full company and every kind of trap. All the goblin levels are won.",
		"day": 65, "level": 50, "trap_xp": 14, "goblin_wins": 4, "money": 30000, "ore": 25, "reverie": 250, "slain": 800, "potions": 3, "beaten": ["goblin_lord", "orc_chief", "orc_general", "cavern_troll"], "won": ["goblin_hall", "orc_camp", "orc_fort", "troll_cave"],
		"build": {"farm": Vector2i(7, -1), "mill": Vector2i(5, 2)},
		"sharpened": {"greataxe": 4, "plate": 4, "spiked_shield": 3},
		"allies": ["wren"], "ally_level": 45, "pieces": 3,
		"place_below": {Vector2i(-4, -15): "rockfall", Vector2i(1, -15): "gas", Vector2i(3, -13): "spikes", Vector2i(5, -13): "flames", Vector2i(11, -13): "acid", Vector2i(14, -13): "lightning"}},
]


## Fills Game with one of them, on a morning in town.
static func begin(number: int) -> void:
	seed(number + 1) # The same people each time.
	Game._reset()
	var mouth := DungeonLayout.ENTRANCE.get_center()
	var fire := TownLayout.CAMPFIRE
	var gear: Array[String] = [Items.STARTING_WEAPON]
	var sharpened := {}
	for step: Dictionary in ALL.slice(0, number + 1):
		for area: Rect2i in step.get("dig", []):
			for tile in tiles(area):
				if not Game.layout.is_floor(mouth + tile):
					Game.layout.dig(mouth + tile)
		for tile: Vector2i in step.get("place", {}):
			Game.dungeon.place(1, step.place[tile], mouth + tile)
		for area: Rect2i in step.get("dig_below", []):
			for tile in tiles(area):
				if not Game.dungeon.level(2).is_floor(mouth + tile):
					Game.dungeon.level(2).dig(mouth + tile)
		for tile: Vector2i in step.get("place_below", {}):
			Game.dungeon.place(2, step.place_below[tile], mouth + tile)
		for area: Rect2i in step.get("roads", []):
			for tile in tiles(area):
				Game.town.roads[fire + tile] = true
		for kind: String in step.get("build", {}):
			Game.town.build(kind, fire + step.build[kind])
		Game.town.finish_all()
		for key: String in step.get("levels", {}):
			while Game.town.level_of(key) < step.levels[key]:
				Game.town.raise(key)
				Game.town.finish_all()
		for lesson: String in step.get("learned", []):
			Game.town.learned[lesson] = true
		for id: String in step.get("gear", []):
			gear.append(id)
		sharpened.merge(step.get("sharpened", {}), true)
		Game.bosses_beaten.append_array(step.get("beaten", []))
		for quest: String in step.get("won", []):
			Game.quests_won.append(quest)
			Game.unlock(Valley.QUESTS[quest].unlocks + Valley.QUESTS[quest].get("holds", []))
			if Valley.QUESTS[quest].has("joins"):
				Game.allies[Valley.QUESTS[quest].joins] = {}
			if Valley.QUESTS[quest].has("brings"):
				Game.town.set(Valley.QUESTS[quest].brings, true)
		Game.unlock(Valley.SECOND_NIGHT)
		Game.beat_own_boss = Game.beat_own_boss or step.has("own_boss")
		Game.town.lord_visited = Game.town.lord_visited or step.has("lord")
		Game.tales.append_array(step.get("tales", []))
		Game.town.goblins_came = Game.town.goblins_came or step.has("goblins")
		for id: String in step.get("allies", []):
			Game.allies[id] = {}
			Game.company.append(id)
	var last := ALL[number]
	for what: String in ["day", "level", "money", "reverie", "slain"]:
		Game.set(what, last[what])
	Game.ore = last.get("ore", 0)
	Game.trap_xp = last.get("trap_xp", 0)
	Game.goblin_wins = last.get("goblin_wins", 0)
	Game.unlock(Traps.brought_by(Game.goblin_wins))
	for kind: String in Game.layout.things.values():
		if DungeonLayout.MONSTERS.has(kind) and (not DungeonLayout.is_boss(kind) or kind in Game.bosses_beaten):
			for id: String in DungeonLayout.MONSTERS[kind].drops: # As if he had sacrificed one of each.
				Game.offered[id] = 1
	if Game.beat_own_boss:
		Game.learn_iron()
	for id: String in Game.allies:
		Game.allies[id] = Allies.fresh(last.ally_level)
		Game.allies[id].worn = Allies.outfit(id, last.pieces, last.pieces)
	_equip(gear, sharpened, last.potions)
	Game.met_edric = Game.beat_own_boss
	Game.heard_of_gold = "bone_hoard" in Game.quests_won
	Game.town.tobin_came = "turnip" in Game.tales
	Game.learn_stairs()
	Game.saw_fire = Game.burning_town_is_beaten()
	Game.laura_home = Game.saw_fire
	Game.town.laura_saved = Game.laura_home
	Game.town.smith_came = Game.met_edric
	Game.laura_up = Game.town.lord_visited and not "long_sleep" in Game.tales
	Game.town.settle(Game.town.places().size())
	Game.town.unlock()
	Game.announced = Game.known_to_dungeon()
	Game.town_message = "%s. %s" % [last.name, last.does]
	randomize()


## He wears the newest of each kind, but keeps a hand free for his shield. The potions and as much of the rest as he can
## carry are in his pack. It has all been found in the dungeon, so it can turn up there again.
static func _equip(gear: Array[String], sharpened: Dictionary, potions: int) -> void:
	Game.pack.add("potion", potions)
	for i in range(gear.size() - 1, -1, -1):
		var id := gear[i]
		var place := Game.place_for(id)
		if id != Items.STARTING_WEAPON:
			Game.offered[id] = maxi(Game.offered.get(id, 0), 1)
		if not Items.ALL[id].get("two_handed", false) and (Game.worn[place].is_empty() or Game.worn[place].id == Items.STARTING_WEAPON):
			Game.worn[place] = Stash.stack(id, 1, sharpened.get(id, 0))
		elif id != Items.STARTING_WEAPON:
			Game.pack.add(id, 1, sharpened.get(id, 0))


static func tiles(area: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in area.size.y:
		for x in area.size.x:
			out.append(area.position + Vector2i(x, y))
	return out
