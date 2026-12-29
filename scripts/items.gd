class_name Items
## Everything that can lie in a chest or a pack. Only what the hero has sacrificed on the altar can turn up in the
## dungeon's chests. He gets his first gear from what monsters drop: see "drops" in dungeon_layout.gd.
## Potions are items too, but their numbers are in potions.gd.

## The kinds of thing he can wear, each an item's "slot". Treasures and potions only go in the pack.
const SLOTS := {"weapon": "Weapon", "shield": "Shield", "helmet": "Helmet", "armor": "Armor", "gloves": "Gloves", "boots": "Boots", "charm": "Charm"}
## Every place on the hero where something can be worn, and the level that opens it. He has one place for each kind but
## charms, and more of those as he gains levels.
const PLACES := {"weapon": 1, "shield": 1, "helmet": 1, "armor": 1, "gloves": 1, "boots": 1, "charm": 1, "charm_2": 4, "charm_3": 10, "charm_4": 20}
const STARTING_WEAPON := "dagger"

## Weapons: damage per hit, reach in metres, time is swing length (lower is faster). Mana adds to what he has.
## Aid is the share a staff or a bow adds to an ally's arrows or spells. The hero can't use what is allies_only.
## Shields: guard is how many hits they soak up per day.
## Armor: protection is the share of damage it stops, outfit is what the hero is seen wearing.
## Shade colours a weapon, a helmet or an outfit.
## Anything worn may also have protection, speed_bonus, swing_bonus, damage_bonus, hitpoints or mana: see Game.bonus.
## Treasures: only worth what they sell for, at the store or as loot. What is never_sold turns up in no shop by itself.
## Extra offers make something likelier as loot, as if the dungeon had been given that many more.
## Tier decides how full the loot bar must be for an item to appear. Weight is what one adds to his pack. Cost is what the
## store asks; the store and the blacksmith pay half.
const ALL := {
	"dagger": {"name": "Rusty dagger", "slot": "weapon", "tier": 0, "weight": 1, "cost": 0, "damage": 10, "reach": 2.1, "time": 0.8, "model": "dagger_rusty"},
	"copper_sword": {"name": "Copper sword", "slot": "weapon", "tier": 1, "weight": 1, "cost": 250, "damage": 15, "reach": 2.4, "time": 0.95, "aid": 0.15, "model": "sword_1handed", "shade": Color("ff9a5c")},
	"mage_staff": {"name": "Mage's staff", "slot": "weapon", "tier": 1, "weight": 2, "cost": 450, "damage": 16, "reach": 2.7, "time": 1.1, "mana": 20, "aid": 0.2, "model": "staff"},
	"ember_staff": {"name": "Ember staff", "slot": "weapon", "tier": 2, "weight": 2, "cost": 1000, "damage": 26, "reach": 2.7, "time": 1.1, "mana": 35, "aid": 0.45, "model": "staff", "shade": Color(2.4, 1.0, 0.6)},
	"star_staff": {"name": "Star staff", "slot": "weapon", "tier": 3, "weight": 2, "cost": 2000, "damage": 38, "reach": 2.7, "time": 1.1, "mana": 50, "aid": 0.75, "model": "staff", "shade": Color(1.5, 2.1, 3.4)},
	"yew_bow": {"name": "Yew bow", "slot": "weapon", "tier": 1, "weight": 1, "cost": 450, "aid": 0.2, "allies_only": true, "model": "bow"},
	"horn_bow": {"name": "Horn bow", "slot": "weapon", "tier": 2, "weight": 2, "cost": 1000, "aid": 0.45, "allies_only": true, "model": "bow", "shade": Color(1.7, 1.5, 0.9)},
	"heartwood_bow": {"name": "Heartwood bow", "slot": "weapon", "tier": 3, "weight": 2, "cost": 2000, "aid": 0.75, "allies_only": true, "model": "bow", "shade": Color(1.9, 0.7, 0.6)},
	"sword": {"name": "Long sword", "slot": "weapon", "tier": 1, "weight": 2, "cost": 400, "damage": 20, "reach": 2.5, "time": 1.0, "aid": 0.35, "model": "sword_1handed"},
	"axe": {"name": "Woodsman's axe", "slot": "weapon", "tier": 1, "weight": 2, "cost": 400, "damage": 30, "reach": 2.3, "time": 1.3, "model": "axe_1handed"},
	"greatsword": {"name": "Greatsword", "slot": "weapon", "tier": 2, "weight": 4, "cost": 900, "damage": 40, "reach": 3.1, "time": 1.45, "model": "sword_2handed", "two_handed": true},
	"greataxe": {"name": "Giant's axe", "slot": "weapon", "tier": 3, "weight": 5, "cost": 1800, "damage": 60, "reach": 2.9, "time": 1.75, "model": "axe_2handed", "two_handed": true},
	"iron_sword": {"name": "Iron sword", "slot": "weapon", "tier": 2, "weight": 2, "cost": 900, "damage": 28, "reach": 2.5, "time": 1.0, "aid": 0.55, "model": "sword_1handed", "shade": Color(0.5, 0.54, 0.64), "never_sold": true},
	"iron_axe": {"name": "Iron axe", "slot": "weapon", "tier": 2, "weight": 3, "cost": 900, "damage": 40, "reach": 2.3, "time": 1.3, "model": "axe_1handed", "shade": Color(0.5, 0.54, 0.64), "never_sold": true},
	"iron_bow": {"name": "Iron-bound bow", "slot": "weapon", "tier": 2, "weight": 2, "cost": 1300, "aid": 0.55, "allies_only": true, "model": "bow", "shade": Color(1.1, 1.5, 2.3), "never_sold": true},
	"iron_staff": {"name": "Iron-shod staff", "slot": "weapon", "tier": 2, "weight": 2, "cost": 1300, "damage": 32, "reach": 2.7, "time": 1.1, "mana": 35, "aid": 0.55, "model": "staff", "shade": Color(1.1, 1.5, 2.3), "never_sold": true},
	"iron_greatsword": {"name": "Iron greatsword", "slot": "weapon", "tier": 3, "weight": 5, "cost": 1700, "damage": 54, "reach": 3.1, "time": 1.45, "model": "sword_2handed", "shade": Color(0.5, 0.54, 0.64), "two_handed": true, "never_sold": true},
	"iron_greataxe": {"name": "Iron greataxe", "slot": "weapon", "tier": 3, "weight": 6, "cost": 2400, "damage": 78, "reach": 2.9, "time": 1.75, "model": "axe_2handed", "shade": Color(0.5, 0.54, 0.64), "two_handed": true, "never_sold": true},
	"spear": {"name": "Kobold spear", "slot": "weapon", "tier": 3, "weight": 2, "cost": 2000, "damage": 42, "reach": 3.1, "time": 1.15, "model": "spear", "never_sold": true},
	"war_staff": {"name": "Shaman's staff", "slot": "weapon", "tier": 3, "weight": 2, "cost": 2400, "damage": 36, "reach": 2.7, "time": 1.1, "mana": 60, "aid": 0.8, "model": "staff", "shade": Color("7fe0b0"), "never_sold": true},
	"cleaver": {"name": "Goblin cleaver", "slot": "weapon", "tier": 3, "weight": 3, "cost": 2600, "damage": 52, "reach": 2.5, "time": 1.3, "aid": 0.8, "model": "cleaver", "never_sold": true},
	"lords_club": {"name": "Goblin Lord's club", "slot": "weapon", "tier": 3, "weight": 6, "cost": 4200, "damage": 84, "reach": 2.9, "time": 1.75, "model": "club", "two_handed": true, "never_sold": true},
	"chiefs_axe": {"name": "Orc Chief's axe", "slot": "weapon", "tier": 3, "weight": 4, "cost": 4600, "damage": 64, "reach": 2.6, "time": 1.35, "model": "axe_war", "never_sold": true},
	"generals_blade": {"name": "General's greatsword", "slot": "weapon", "tier": 3, "weight": 6, "cost": 5200, "damage": 76, "reach": 3.2, "time": 1.45, "model": "sword_2handed", "shade": Color(0.75, 0.32, 0.28), "two_handed": true, "never_sold": true},
	"stone_club": {"name": "Troll's stone club", "slot": "weapon", "tier": 3, "weight": 8, "cost": 6500, "damage": 104, "reach": 3.1, "time": 1.9, "model": "club", "shade": Color(0.75, 0.85, 1.0), "two_handed": true, "never_sold": true},
	"round_shield": {"name": "Round shield", "slot": "shield", "tier": 1, "weight": 2, "cost": 400, "guard": 1, "model": "shield_round"},
	"knight_shield": {"name": "Knight's shield", "slot": "shield", "tier": 2, "weight": 3, "cost": 900, "guard": 2, "model": "shield_badge"},
	"spiked_shield": {"name": "Spiked shield", "slot": "shield", "tier": 3, "weight": 4, "cost": 1800, "guard": 3, "model": "shield_spikes"},
	"goblin_shield": {"name": "Goblin shield", "slot": "shield", "tier": 3, "weight": 3, "cost": 2400, "guard": 4, "model": "shield_round", "shade": Color("86b060"), "never_sold": true},
	"leather": {"name": "Leather armor", "slot": "armor", "tier": 1, "weight": 3, "cost": 400, "protection": 0.12, "outfit": "leather"},
	"copper_plate": {"name": "Copper plate armor", "slot": "armor", "tier": 1, "weight": 4, "cost": 550, "protection": 0.17, "outfit": "plate", "shade": Color("d0794c")},
	"chain": {"name": "Chainmail", "slot": "armor", "tier": 2, "weight": 5, "cost": 900, "protection": 0.22, "outfit": "chain"},
	"plate": {"name": "Knight's plate", "slot": "armor", "tier": 3, "weight": 7, "cost": 1800, "protection": 0.32, "outfit": "plate"},
	"iron_armor": {"name": "Iron armor", "slot": "armor", "tier": 3, "weight": 6, "cost": 1400, "protection": 0.28, "outfit": "plate", "shade": Color("8f8078"), "never_sold": true},
	"orc_plate": {"name": "Orc plate", "slot": "armor", "tier": 3, "weight": 8, "cost": 3200, "protection": 0.4, "outfit": "plate", "shade": Color("6f8a5c"), "never_sold": true},
	"leather_cap": {"name": "Leather cap", "slot": "helmet", "tier": 1, "weight": 1, "cost": 250, "protection": 0.03, "model": "helm_leather"},
	"knight_helm": {"name": "Knight's helm", "slot": "helmet", "tier": 2, "weight": 2, "cost": 800, "protection": 0.06, "model": "helm_knight"},
	"iron_helm": {"name": "Iron helm", "slot": "helmet", "tier": 2, "weight": 2, "cost": 900, "protection": 0.07, "model": "helm_knight", "shade": Color(0.5, 0.54, 0.64), "never_sold": true},
	"goblin_helm": {"name": "Goblin helm", "slot": "helmet", "tier": 3, "weight": 2, "cost": 2000, "protection": 0.1, "model": "helm_knight", "shade": Color("86b060"), "never_sold": true},
	"leather_gloves": {"name": "Leather gloves", "slot": "gloves", "tier": 1, "weight": 1, "cost": 200, "protection": 0.02},
	"iron_gauntlets": {"name": "Iron gauntlets", "slot": "gloves", "tier": 2, "weight": 1, "cost": 700, "protection": 0.05, "never_sold": true},
	"fencer_gloves": {"name": "Fencer's gloves", "slot": "gloves", "tier": 3, "weight": 1, "cost": 1800, "protection": 0.02, "swing_bonus": 0.12},
	"leather_boots": {"name": "Leather boots", "slot": "boots", "tier": 1, "weight": 1, "cost": 200, "protection": 0.02},
	"swift_boots": {"name": "Swift boots", "slot": "boots", "tier": 1, "weight": 1, "cost": 400, "speed_bonus": 0.15},
	"iron_boots": {"name": "Iron boots", "slot": "boots", "tier": 2, "weight": 2, "cost": 700, "protection": 0.05, "never_sold": true},
	"orc_boots": {"name": "Orc boots", "slot": "boots", "tier": 3, "weight": 2, "cost": 2000, "protection": 0.06, "speed_bonus": 0.08, "never_sold": true},
	"lucky_coin": {"name": "Lucky coin", "slot": "charm", "tier": 1, "weight": 1, "cost": 400, "gold_bonus": 0.25, "text": "Take 25% more coins from chests"},
	"vigor_ring": {"name": "Ring of vigor", "slot": "charm", "tier": 2, "weight": 1, "cost": 900, "hitpoints": 25, "text": "+25 hitpoints"},
	"dream_shard": {"name": "Dream shard", "slot": "charm", "tier": 2, "weight": 1, "cost": 900, "chest_reverie": 2, "text": "+2 Reverie from each chest"},
	"stone_talisman": {"name": "Stone talisman", "slot": "charm", "tier": 1, "weight": 1, "cost": 500, "protection": 0.04, "text": "Stops 4% of damage"},
	"moon_pendant": {"name": "Moon pendant", "slot": "charm", "tier": 2, "weight": 1, "cost": 900, "mana": 25, "text": "+25 mana"},
	"wolf_fang": {"name": "Wolf's fang", "slot": "charm", "tier": 2, "weight": 1, "cost": 900, "damage_bonus": 0.1, "text": "Hits 10% harder"},
	"iron": {"name": "Iron ore", "slot": "treasure", "tier": 1, "weight": 1, "cost": 500, "extra_offers": 3, "never_sold": true},
	"mushroom": {"name": "Cave mushroom", "slot": "treasure", "tier": 1, "weight": 1, "cost": 120, "never_sold": true},
	"goblet": {"name": "Pewter goblet", "slot": "treasure", "tier": 1, "weight": 1, "cost": 160},
	"pelt": {"name": "Wolf pelt", "slot": "treasure", "tier": 1, "weight": 1, "cost": 240},
	"candlestick": {"name": "Silver candlestick", "slot": "treasure", "tier": 1, "weight": 1, "cost": 320},
	"tome": {"name": "Forbidden book", "slot": "treasure", "tier": 2, "weight": 2, "cost": 600},
	"necklace": {"name": "Pearl necklace", "slot": "treasure", "tier": 2, "weight": 1, "cost": 800},
	"idol": {"name": "Bone idol", "slot": "treasure", "tier": 2, "weight": 2, "cost": 1100},
	"ruby": {"name": "Uncut ruby", "slot": "treasure", "tier": 3, "weight": 1, "cost": 1600},
	"crown": {"name": "Sunken crown", "slot": "treasure", "tier": 3, "weight": 1, "cost": 2400},
}

## What the blacksmith can do for each kind of gear: how much one upgrade adds, the price of the first (the
## second costs twice that, and so on). How many it can take depends on the blacksmith: see Game.most_upgrades.
const UPGRADES := {
	"weapon": {"adds": 5, "aid": 0.05, "cost": 400},
	"shield": {"adds": 1, "cost": 700},
	"armor": {"adds": 0.04, "cost": 500},
	"helmet": {"adds": 0.01, "cost": 200},
	"gloves": {"adds": 0.01, "cost": 200},
	"boots": {"adds": 0.01, "cost": 200},
}

## What the blacksmith can make from iron ore: how much of it that takes, his price for the work, and the level he must be.
## Nobody else has any of it, but what is sacrificed can turn up in the dungeon. He sells other weapons ready-made: see
## Game.smith_sells. Upgrades take ore too, after the first: see Game.upgrade_ore.
const MADE := {
	"iron_sword": {"ore": 3, "cost": 500, "level": 1},
	"iron_axe": {"ore": 3, "cost": 500, "level": 1},
	"iron_helm": {"ore": 3, "cost": 500, "level": 1},
	"iron_gauntlets": {"ore": 2, "cost": 400, "level": 1},
	"iron_boots": {"ore": 2, "cost": 400, "level": 1},
	"iron_bow": {"ore": 4, "cost": 800, "level": 2},
	"iron_staff": {"ore": 4, "cost": 800, "level": 2},
	"iron_greatsword": {"ore": 6, "cost": 1000, "level": 2},
	"iron_armor": {"ore": 10, "cost": 1200, "level": 2},
	"iron_greataxe": {"ore": 12, "cost": 1600, "level": 3},
}

## The Reverie one brings when it is sacrificed on the altar.
const SACRIFICES := {
	"dagger": 2, "copper_sword": 3, "sword": 3, "axe": 3, "mage_staff": 5, "ember_staff": 8, "star_staff": 13, "yew_bow": 4, "horn_bow": 7, "heartwood_bow": 12, "greatsword": 7, "greataxe": 12, "spear": 13, "war_staff": 14, "cleaver": 15, "lords_club": 20, "chiefs_axe": 22, "generals_blade": 23, "stone_club": 26,
	"iron_sword": 7, "iron_axe": 7, "iron_bow": 9, "iron_staff": 9, "iron_greatsword": 11, "iron_greataxe": 15,
	"round_shield": 3, "knight_shield": 7, "spiked_shield": 12, "goblin_shield": 14,
	"leather": 4, "copper_plate": 4, "chain": 8, "plate": 13, "iron_armor": 11, "orc_plate": 17,
	"leather_cap": 3, "knight_helm": 6, "iron_helm": 7, "goblin_helm": 12, "leather_gloves": 3, "iron_gauntlets": 6, "fencer_gloves": 12,
	"leather_boots": 3, "swift_boots": 4, "iron_boots": 6, "orc_boots": 12,
	"stone_talisman": 5, "moon_pendant": 7, "wolf_fang": 7, "lucky_coin": 4, "vigor_ring": 7, "dream_shard": 10,
	"iron": 3, "mushroom": 1, "goblet": 2, "pelt": 2, "candlestick": 3, "tome": 5, "necklace": 6, "idol": 8, "ruby": 11, "crown": 15,
	"potion": 5, "mana_potion": 7, "major_potion": 9,
}

const MOST_IN_SLOT := 10 # Of treasures and potions. Gear takes a slot each.

## The loot bar counts the danger slain since a chest was last opened. It has a mark where each better tier can appear,
## and is full at the last.
const TIER_2_DANGER := 5
const TIER_3_DANGER := 12
const LEAST_CHANCE := 0.3 # That a chest holds an item, with the bar all but empty. A full bar always brings one.
const MOST_OFFERS := 5 # Sacrificing more of the same makes it no likelier.


static var _pictures := {}


static func info(id: String) -> Dictionary:
	return ALL[id] if ALL.has(id) else Potions.ALL[id]


static func exists(id: String) -> bool:
	return ALL.has(id) or Potions.ALL.has(id)


static func is_potion(id: String) -> bool:
	return Potions.ALL.has(id)


## Whether he can wear or wield it.
static func is_gear(id: String) -> bool:
	return ALL.has(id) and SLOTS.has(ALL[id].slot)


## The kind of thing that goes in one of PLACES.
static func kind_of(place: String) -> String:
	return place.get_slice("_", 0)


## Whether the hero can use it himself.
static func is_for_hero(id: String) -> bool:
	return is_gear(id) and not ALL[id].has("allies_only")


## The share a weapon adds to an ally's power.
static func aid(id: String, upgrades := 0) -> float:
	return ALL[id].get("aid", 0.0) + UPGRADES.weapon.aid * upgrades


static func most_in_slot(id: String) -> int:
	return 1 if is_gear(id) else MOST_IN_SLOT


## Kept once loaded, because drawing a picture doesn't hold on to it.
static func picture(id: String) -> Texture2D:
	if not _pictures.has(id):
		_pictures[id] = load("res://assets/items/%s.png" % id)
	return _pictures[id]


## What the store asks for one. Half of what was spent on upgrades adds to it, and so to what is paid for it.
static func cost(id: String, plus := 0) -> int:
	return info(id).cost + 2 * _spent_back(id, plus)


## What a shop pays the hero for one.
static func worth(id: String, plus := 0) -> int:
	return info(id).cost / 2 + _spent_back(id, plus)


static func _spent_back(id: String, plus: int) -> int:
	var back := 0
	for n in plus:
		back += UPGRADES[ALL[id].slot].cost * (n + 1) / 2
	return back


static func name_of(stack: Dictionary) -> String:
	return info(stack.id).name + ("  +%d" % stack.plus if stack.get("plus", 0) > 0 else "")


static func describe(id: String, upgrades := 0) -> String:
	if is_potion(id):
		return Potions.describe(id)
	var it: Dictionary = ALL[id]
	var extra: float = UPGRADES[it.slot].adds * upgrades if UPGRADES.has(it.slot) else 0.0
	match it.slot:
		"weapon":
			if it.has("allies_only"):
				return "For a ranger, whose arrows hit %d%% harder" % roundi(aid(id, upgrades) * 100)
			var pace := "quick" if it.time < 0.95 else ("slow" if it.time > 1.2 else "steady")
			return "%d damage, %s%s%s%s" % [it.damage + int(extra), pace, ", two-handed" if it.get("two_handed", false) else "", ", +%d mana" % it.mana if it.has("mana") else "", (". Makes an ally's spells %d%% stronger" if it.model == "staff" else ". A knight at your side hits %d%% harder with it") % roundi(aid(id, upgrades) * 100) if it.has("aid") else ""]
		"shield":
			return "Blocks %d hit%s a day" % [it.guard + int(extra), "" if it.guard + int(extra) == 1 else "s"]
		"armor", "helmet", "gloves", "boots":
			var does: Array[String] = []
			if it.get("protection", 0.0) + extra > 0.0:
				does.append("Stops %d%% of damage" % roundi((it.get("protection", 0.0) + extra) * 100))
			if it.has("speed_bonus"):
				does.append("Move %d%% faster" % roundi(it.speed_bonus * 100))
			if it.has("swing_bonus"):
				does.append("Strike %d%% faster" % roundi(it.swing_bonus * 100))
			return ". ".join(does)
		"treasure":
			if id == "mushroom":
				return "The tavern pays %s for it, and brews another potion" % Money.text(worth(id))
			return "The store pays %s for it" % Money.text(worth(id))
	return it.text


## How full the loot bar is, from 0 to 1.
static func fullness(danger_slain: int) -> float:
	return minf(float(danger_slain) / TIER_3_DANGER, 1.0)


## The best tier the loot bar has reached.
static func top_tier(danger_slain: int) -> int:
	return 3 if danger_slain >= TIER_3_DANGER else (2 if danger_slain >= TIER_2_DANGER else 1)


## What a chest holds besides coins: an item id, "potion" or "". Only what has been offered to the dungeon can turn
## up, and what was offered more often does so more often. A fuller loot bar brings more and better. A chest that is
## sure to hold something holds a potion if the dungeon knows nothing else.
static func roll(offered: Dictionary, danger_slain: int, rng: RandomNumberGenerator, sure := false) -> String:
	sure = sure or danger_slain >= TIER_3_DANGER
	if sure or rng.randf() <= lerpf(LEAST_CHANCE, 1.0, fullness(danger_slain)):
		var pool: Array[String] = []
		for id: String in offered:
			if exists(id) and info(id).get("tier", 1) <= top_tier(danger_slain):
				for i in mini(offered[id], MOST_OFFERS) + info(id).get("extra_offers", 0):
					pool.append(id)
		if not pool.is_empty():
			return pool[rng.randi() % pool.size()]
	return "potion" if sure or rng.randf() < 0.5 else ""


## How many of it a chest holds. Ore comes in lumps, more of them with a fuller loot bar.
static func how_many(id: String, danger_slain: int, rng: RandomNumberGenerator) -> int:
	return top_tier(danger_slain) + rng.randi_range(0, 1) if id == "iron" else 1
