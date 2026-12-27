class_name Items
## Everything that can lie in a chest or a pack. What the hero sacrifices on the altar can turn up in the dungeon.
## Potions are items too, but their numbers are in potions.gd.

const SLOTS := {"weapon": "Weapon", "shield": "Shield", "armor": "Armor", "charm": "Charm"}
const STARTING_WEAPON := "dagger"

## Weapons: damage per hit, reach in metres, time is swing length (lower is faster).
## Shields: guard is how many hits they soak up per day.
## Armor: protection is the share of damage it stops, and outfit is what the hero is seen wearing.
## Treasures: only worth what they sell for, at the store or as loot.
## Tier decides how full the loot bar must be for an item to appear. Weight is what one adds to his pack. Cost is what the
## store asks, in whole gold; it pays half.
const ALL := {
	"dagger": {"name": "Rusty dagger", "slot": "weapon", "tier": 0, "weight": 1, "cost": 0, "damage": 10, "reach": 2.1, "time": 0.8, "model": "dagger_rusty"},
	"sword": {"name": "Soldier's sword", "slot": "weapon", "tier": 1, "weight": 4, "cost": 40, "damage": 20, "reach": 2.5, "time": 1.0, "model": "sword_1handed"},
	"axe": {"name": "Woodsman's axe", "slot": "weapon", "tier": 1, "weight": 5, "cost": 40, "damage": 30, "reach": 2.3, "time": 1.3, "model": "axe_1handed"},
	"greatsword": {"name": "Greatsword", "slot": "weapon", "tier": 2, "weight": 8, "cost": 90, "damage": 40, "reach": 3.1, "time": 1.45, "model": "sword_2handed", "two_handed": true},
	"greataxe": {"name": "Giant's axe", "slot": "weapon", "tier": 3, "weight": 10, "cost": 180, "damage": 60, "reach": 2.9, "time": 1.75, "model": "axe_2handed", "two_handed": true},
	"round_shield": {"name": "Round shield", "slot": "shield", "tier": 1, "weight": 5, "cost": 40, "guard": 1, "model": "shield_round"},
	"knight_shield": {"name": "Knight's shield", "slot": "shield", "tier": 2, "weight": 7, "cost": 90, "guard": 2, "model": "shield_badge"},
	"spiked_shield": {"name": "Spiked shield", "slot": "shield", "tier": 3, "weight": 9, "cost": 180, "guard": 3, "model": "shield_spikes"},
	"leather": {"name": "Padded leather", "slot": "armor", "tier": 1, "weight": 6, "cost": 40, "protection": 0.12, "outfit": "leather"},
	"chain": {"name": "Chainmail", "slot": "armor", "tier": 2, "weight": 11, "cost": 90, "protection": 0.22, "outfit": "chain"},
	"plate": {"name": "Knight's plate", "slot": "armor", "tier": 3, "weight": 16, "cost": 180, "protection": 0.32, "outfit": "plate"},
	"lucky_coin": {"name": "Lucky coin", "slot": "charm", "tier": 1, "weight": 1, "cost": 40, "gold_bonus": 0.25, "text": "Take 25% more gold from chests"},
	"swift_boots": {"name": "Swift boots", "slot": "charm", "tier": 1, "weight": 2, "cost": 40, "speed_bonus": 0.15, "text": "Move 15% faster"},
	"vigor_ring": {"name": "Ring of vigor", "slot": "charm", "tier": 2, "weight": 1, "cost": 90, "hitpoints": 25, "text": "+25 hitpoints"},
	"dream_shard": {"name": "Dream shard", "slot": "charm", "tier": 2, "weight": 1, "cost": 90, "chest_reverie": 2, "text": "+2 Reverie from each chest"},
	"goblet": {"name": "Pewter goblet", "slot": "treasure", "tier": 1, "weight": 2, "cost": 16},
	"pelt": {"name": "Wolf pelt", "slot": "treasure", "tier": 1, "weight": 4, "cost": 24},
	"candlestick": {"name": "Silver candlestick", "slot": "treasure", "tier": 1, "weight": 3, "cost": 32},
	"tome": {"name": "Forbidden book", "slot": "treasure", "tier": 2, "weight": 4, "cost": 60},
	"necklace": {"name": "Pearl necklace", "slot": "treasure", "tier": 2, "weight": 1, "cost": 80},
	"idol": {"name": "Bone idol", "slot": "treasure", "tier": 2, "weight": 5, "cost": 110},
	"ruby": {"name": "Uncut ruby", "slot": "treasure", "tier": 3, "weight": 1, "cost": 160},
	"crown": {"name": "Sunken crown", "slot": "treasure", "tier": 3, "weight": 3, "cost": 240},
}

## What the blacksmith can do for each kind of gear: how much one upgrade adds, the price of the first (the
## second costs twice that, and so on) and how many it can take.
const UPGRADES := {
	"weapon": {"adds": 5, "cost": 40, "most": 3},
	"shield": {"adds": 1, "cost": 70, "most": 2},
	"armor": {"adds": 0.04, "cost": 50, "most": 3},
}
const PRICES: Array[int] = [0, 20, 45, 90] # What the blacksmith pays, by tier.

const TIER_2_DANGER := 5
const TIER_3_DANGER := 12


static func describe(id: String, upgrades := 0) -> String:
	var it: Dictionary = ALL[id]
	var extra: float = UPGRADES[it.slot].adds * upgrades if UPGRADES.has(it.slot) else 0.0
	match it.slot:
		"weapon":
			var pace := "quick" if it.time < 0.95 else ("slow" if it.time > 1.2 else "steady")
			return "%d damage, %s%s" % [it.damage + int(extra), pace, ", two-handed" if it.get("two_handed", false) else ""]
		"shield":
			return "Blocks %d hit%s a day" % [it.guard + int(extra), "" if it.guard + int(extra) == 1 else "s"]
		"armor":
			return "Stops %d%% of damage" % roundi((it.protection + extra) * 100)
	return it.text


## What a chest holds besides gold: an item id, "potion" or "". The danger slain since a chest was
## last opened raises the odds and quality, so holding out for one big chest pays off.
static func roll(owned: Array, danger_slain: int, rng: RandomNumberGenerator) -> String:
	var first_find := owned.size() <= 1
	if first_find or rng.randf() < minf(0.3 + 0.04 * danger_slain, 0.75):
		var top := 3 if danger_slain >= TIER_3_DANGER else (2 if danger_slain >= TIER_2_DANGER else 1)
		var pool: Array[String] = []
		for id: String in ALL:
			if ALL[id].tier <= top and not id in owned:
				pool.append(id)
		if not pool.is_empty():
			return pool[rng.randi() % pool.size()]
	return "potion" if rng.randf() < 0.5 else ""
