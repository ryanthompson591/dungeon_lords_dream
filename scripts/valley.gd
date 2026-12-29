class_name Valley
## The quests of the valley, and what the hero learns to dream from each. The story decides when a quest opens; he
## travels there from town. Add a quest here, give it a map in quest_map.gd and a scene, and it joins the list by itself.
##   opens: a property of Game that is true once a cutscene has sent him there.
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
}


## The quests he can travel to now.
static func open_quests() -> Array:
	return QUESTS.keys().filter(func(id: String): return Game.get(QUESTS[id].opens) and not id in Game.quests_won)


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
	if Game.town.goblins_came and not "goblin_hall" in Game.quests_won:
		return "The valley is quiet. " + ("Sleep, and see what the morning brings." if Game.town.has_open("tavern") else "Open a tavern, and guests will bring news.")
	return "The valley is quiet for now."
