class_name Valley
## The quests of the valley, and what the hero learns to dream from each. The story decides when a quest opens; he
## travels there from town. Add a quest here, give it a map in quest_map.gd and a scene, and it joins the list by itself.
##   opens: a property of Game that is true once a cutscene has sent him there.
##   tale, after: instead of that, a story that is told some morning after another quest is won, with a tavern open. It is
##     the comic scenes/<tale>.tscn (next = "hear_tale") if there is one. Until then tale.tscn tells it in the words of TALES.
##   laura_sleeps: she won't wake from then until the quest is won.
##   unlocks: what his dungeon can hold once it is won.   pays, ore: what he brings home, in copper and in iron ore.
##   goblins: true for a goblin level. Winning it brings the next traps, besides what it unlocks: see traps.gd.
##   thanks: said with what it pays.   joins: an adventurer who fights beside him there, and is his ally from then on.
##   brings: a property of TownLayout that becomes true.
##   holds: special rooms to be found there. Seeing one is enough to dream of it: see rooms.gd.
##   inside: where that is, in words.
##   depth: how strong its monsters are, as if they lay this deep in his dungeon. Past fair_level they grow with him.

const START := ["skeleton", "mage", "chest"]
const SECOND_NIGHT := ["door", "darts"]
## The boss whose fall, in his own dungeon, brings the stairs and all that lives on the second level.
const OPENS_STAIRS := "king"
const SECOND_LEVEL := ["stairs_down", "stairs_up", "kobold", "goblin", "goblin_archer", "orc", "orc_shaman", "jaws"]

const QUESTS := {
	"burning_town": {"name": "The burning town", "boss": "cinderbone", "opens": "saw_fire", "unlocks": ["cinderbone", "boneling", "warrior"],
		"does": "Your old town is on fire, and Laura is in it.", "depth": 1, "fair_level": 5, "scene": "res://scenes/burning_town.tscn"},
	"iron_mines": {"name": "Travel to the iron mines", "boss": "captain", "opens": "met_edric", "unlocks": ["captain"], "ore": 10, "holds": [Rooms.GARDEN],
		"does": "The Bone Captain stands on the iron that Edric needs.", "depth": 2, "fair_level": 8, "inside": "in the iron mines", "scene": "res://scenes/iron_mines.tscn"},
	"bone_hoard": {"name": "Challenge the Bone King's Hoard", "boss": "bone_king", "opens": "heard_of_gold", "unlocks": ["bone_king", "guard", "ghoul"], "pays": Money.GOLD, "holds": [Rooms.TREASURY, Rooms.PRISON],
		"thanks": "The town has its gold back, and your share is %s.",
		"does": "Ghouls took the town's gold down below, to their king.", "depth": 2, "fair_level": 9, "inside": "in the Bone King's Hoard", "scene": "res://scenes/bone_hoard.tscn"},
	# The Gravecaller's and the Hollow King's own quests aren't in the game yet. Until they are, this brings what all three will.
	"raid": {"name": "The raid across the bridge", "boss": "raid_captain", "opens": "lord_has_come", "unlocks": ["burster", "gravecaller", "archmage", "king"], "pays": Money.GOLD, "joins": "osric",
		"thanks": "Goldworth's men are gone, and they left %s behind.",
		"does": "Lord Goldworth's men mean to burn the town. Ser Osric will stand with you.", "depth": 2, "fair_level": 10, "scene": "res://scenes/raid.tscn"},
	"goblin_hall": {"name": "Storm the Goblin Lord's hall", "boss": "goblin_lord", "opens": "met_tobin", "unlocks": ["goblin_lord"], "pays": 15000, "brings": "harvest_won", "goblins": true, "holds": [Rooms.BREWERY],
		"thanks": "The harvest is home, and the farmers pay you %s.",
		"does": "The Goblin Lord is eating the harvest of Tobin's whole family.", "depth": 1, "fair_level": 32, "inside": "in the Goblin Lord's hall", "scene": "res://scenes/goblin_hall.tscn"},
	"orc_camp": {"name": "Raid the orc camp", "boss": "orc_chief", "tale": "goose_lady", "after": "goblin_hall", "unlocks": ["orc_chief"], "pays": 20000, "goblins": true, "holds": [Rooms.BREWERY],
		"thanks": "The road is safe again, and the traders pay you %s.",
		"does": "The Orc Chief's band robs every wagon that comes near the town.", "depth": 1, "fair_level": 36, "inside": "in the orc camp", "scene": "res://scenes/orc_camp.tscn"},
	"orc_fort": {"name": "Break the Orc General's fort", "boss": "orc_general", "tale": "burned_paper", "after": "orc_camp", "unlocks": ["orc_general"], "pays": 25000, "goblins": true, "holds": [Rooms.PRISON],
		"thanks": "The army has no general, and you carry off %s of its pay.",
		"does": "The Orc General is gathering an army to march on the town.", "depth": 1, "fair_level": 40, "inside": "in the Orc General's fort", "scene": "res://scenes/orc_fort.tscn"},
	"troll_cave": {"name": "Hunt the Giant Cavern Troll", "boss": "cavern_troll", "tale": "long_sleep", "after": "orc_fort", "unlocks": ["troll", "cavern_troll"], "pays": 30000, "goblins": true, "holds": [Rooms.GARDEN], "laura_sleeps": true,
		"thanks": "Laura is awake! You find %s in the troll's cave as well.",
		"does": "The herb that wakes Laura grows on the Giant Cavern Troll's back.", "depth": 1, "fair_level": 44, "inside": "in the troll's cave", "scene": "res://scenes/troll_cave.tscn"},
}

## Stories whose comic isn't drawn yet.
const TALES := {
	"goose_lady": {"title": "The Goose Lady", "who": "hilda", "words": [
		"Hilda Stonearm walks into the tavern with a goose under each arm.",
		"\"There were nine,\" she says. \"Orcs took the wagon and ate the rest. Their chief wore my scarf.\"",
		"\"It is a scarf. He said it was a sock. Now I want his camp, and you know the valley.\""]},
	"burned_paper": {"title": "The Burned Paper", "who": "corvin", "words": [
		"Corvin Ash puts a paper into the tavern fire, and watches until it is gone.",
		"\"That was my last job. Here is a worse one, and nobody is paying for it.\"",
		"\"The chief you beat had a general. He has a fort, an army, and a map with your town on it.\""]},
	"long_sleep": {"title": "The Long Sleep", "who": "laura", "words": [
		"In the morning Laura doesn't wake. You call her name until Bram Oxley comes to the door.",
		"\"My wife is the same,\" he says. \"There is an herb for it. It grows on the back of a troll, the biggest one there is.\"",
		"\"I looked for that cave for a year. I can show you where it is. I never dared go in.\""]},
}


## The quests he can travel to now.
static func open_quests() -> Array:
	return QUESTS.keys().filter(func(id: String): return is_known(id) and not id in Game.quests_won)


## Whether the story has sent him there.
static func is_known(id: String) -> bool:
	return QUESTS[id].tale in Game.tales if QUESTS[id].has("tale") else Game.get(QUESTS[id].opens)


## The quest whose tale is told this morning, or "".
static func next_tale() -> String:
	for id: String in QUESTS:
		if QUESTS[id].has("tale") and not is_known(id) and QUESTS[id].after in Game.quests_won and Game.town.has_open("tavern"):
			return id
	return ""


## Goblin levels the story hasn't opened yet, from when the second level is within reach.
static func still_ahead() -> Array:
	if not Game.is_unlocked(OPENS_STAIRS) and not OPENS_STAIRS in Game.bosses_beaten:
		return []
	return QUESTS.keys().filter(func(id: String): return QUESTS[id].get("goblins", false) and not is_known(id) and not id in Game.quests_won)


## What he has to do next for a goblin level to open.
static func how_to_open(id: String) -> String:
	if QUESTS[id].has("after") and not QUESTS[id].after in Game.quests_won:
		return "First: %s." % QUESTS[QUESTS[id].after].name
	if not Game.town.goblins_came and not OPENS_STAIRS in Game.bosses_beaten:
		var placed: bool = OPENS_STAIRS in Game.layout.things.values()
		return "Beat the Hollow King in your own dungeon." if placed else "Dream the Hollow King into your own dungeon tonight, then beat it."
	if not Game.town.has_open("tavern"):
		return "Open a tavern. Whoever knows the way will come there."
	return "Sleep. Someone who knows the way is coming." if Game.town.goblins_came else "Sleep two nights. Someone who knows the way is coming."


## What has to happen before something can be dreamed.
static func how_to_unlock(kind: String) -> String:
	if kind in SECOND_NIGHT:
		return "It comes to you on the second night."
	if Traps.how_to_unlock(kind) != "":
		return Traps.how_to_unlock(kind)
	if Rooms.is_room(kind):
		var where := Rooms.quest_with(kind)
		return "There is one to be found %s, in the valley.%s" % [QUESTS[where].inside, " You can go back there to look for it." if where in Game.quests_won else ""]
	for id: String in QUESTS:
		if kind in QUESTS[id].unlocks:
			if id == "burning_town":
				return "Beat the burning town first: the path south opens at level %d, once you have a house." % Game.SOUTH_PATH_LEVEL
			if id == "raid":
				return "Beat Lord Goldworth's raiders first: they come across the bridge after his visit."
			return "Beat the %s in the valley first." % DungeonLayout.MONSTERS[QUESTS[id].boss].name
	if kind in SECOND_LEVEL:
		return "Beat the %s in your own dungeon first." % DungeonLayout.MONSTERS[OPENS_STAIRS].name
	return ""


## What the valley is waiting for while nothing there is open, or "".
static func what_next() -> String:
	if not open_quests().is_empty():
		return ""
	if not "burning_town" in Game.quests_won:
		return "Take the path south first."
	if not "iron_mines" in Game.quests_won:
		return "The valley is quiet. Beat a boss in your own dungeon, and someone will bring news."
	if not "bone_hoard" in Game.quests_won:
		return "The valley is quiet. " + ("Sleep, and see what the morning brings." if Game.town.has_open("tavern") else "Open a tavern, and guests will bring news.")
	if not "raid" in Game.quests_won:
		return "The valley is quiet. A town with an inn and a boss in its dungeon draws visitors in the night."
	for id in still_ahead():
		return "The valley is quiet. " + how_to_open(id)
	return "The valley is quiet for now."
