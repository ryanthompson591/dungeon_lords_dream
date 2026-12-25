class_name Skills
## What the hero can learn. Each level brings one skill point. A point buys the next rank of a skill, or
## improves a spell. Spells come to him by themselves at the level in "at", at rank 1.
##   at: the hero level each rank needs.   mana: what a cast costs.   wait: seconds before using it again.
## Everything else is a list with one number per rank. Tune the feel here.

const MOST_RANK := 3
const ALL := {
	"roll": {"name": "Roll", "at": [3, 6, 9], "action": "dodge",
		"does": ["Rolls further, and is ready again sooner.", "Rolls further, and a blow straight out of a roll hits 50% harder.", "He rolls right through monsters and staggers them."],
		"start": "He can already dodge. This makes a real roll of it.",
		"speed": [1.2, 1.2, 1.2], "wait": [0.1, 0.1, 0.1], "blow": [1.0, 1.5, 1.5]},
	"block": {"name": "Block", "at": [5, 8, 11], "action": "block",
		"does": ["Hold to stop half of any blow from the front.", "Stops 65%. Raised at the last moment, it stops everything.", "Stops 80%. At the last moment, it also stuns the attacker."],
		"stops": [0.5, 0.65, 0.8]},
	"whirl": {"name": "Whirling cut", "at": [4, 7, 10], "action": "whirl",
		"does": ["Cuts everything around him at once, for 1.5 times his damage.", "Cuts all around him for twice his damage.", "Cuts for 2.5 times his damage, and is ready again sooner."],
		"damage": [1.5, 2.0, 2.5], "wait": [7.0, 7.0, 4.5]},
	"bolt": {"name": "Dream bolt", "at": [8, 11, 14], "action": "spell_1", "spell": true, "mana": 10,
		"does": ["Throws a bolt at the closest enemy, for 38 damage.", "The bolt does 55 damage.", "The bolt does 75 damage, and flies through to the next enemy."],
		"damage": [38, 55, 75]},
	"frost": {"name": "Frost ring", "at": [11, 14, 17], "action": "spell_2", "spell": true, "mana": 15,
		"does": ["Hurts everything close by for 25, and slows it for 3 seconds.", "Hurts for 40, and slows for 4 seconds.", "Hurts for 60, slows for 5 seconds, and reaches further."],
		"damage": [25, 40, 60], "seconds": [3.0, 4.0, 5.0], "reach": [4.5, 4.5, 6.0]},
	"mend": {"name": "Mend", "at": [14, 17, 20], "action": "spell_3", "spell": true, "mana": 25,
		"does": ["Heals 40 hitpoints.", "Heals 60 hitpoints.", "Heals 85 hitpoints."],
		"heals": [40, 60, 85]},
	"star": {"name": "Falling star", "at": [18, 21, 24], "action": "spell_4", "spell": true, "mana": 30,
		"does": ["Drops a star on the closest enemy and all around it, for 120 damage.", "The star does 170 damage.", "The star does 230 damage, over a wider space."],
		"damage": [120, 170, 230], "reach": [3.0, 3.0, 4.0]},
}

const MANA := 30
const MANA_PER_LEVEL := 2
const MANA_PER_BLOW := 2 # Back for every swing that lands. Sleep brings back the rest.


static func is_spell(id: String) -> bool:
	return ALL[id].get("spell", false)


## How far along he is, from 0 (doesn't have it) to 3. bought: id -> points spent on it.
static func rank(id: String, level: int, bought: Dictionary) -> int:
	var free := int(is_spell(id) and level >= ALL[id].at[0])
	return mini(free + int(bought.get(id, 0)), MOST_RANK)


## One of a skill's numbers at this rank.
static func number(id: String, what: String, at_rank: int) -> float:
	return ALL[id][what][clampi(at_rank, 1, MOST_RANK) - 1]


static func points(level: int, bought: Dictionary) -> int:
	return maxi(level - 1 - bought.values().reduce(func(sum: int, n: int): return sum + n, 0), 0)


## Why the next rank can't be bought now, or "".
static func why_not(id: String, level: int, bought: Dictionary) -> String:
	var now := rank(id, level, bought)
	if now >= MOST_RANK:
		return "Mastered"
	if level < ALL[id].at[now]:
		return "Comes at level %d" % ALL[id].at[now] if is_spell(id) and now == 0 else "Needs level %d" % ALL[id].at[now]
	return "" if points(level, bought) > 0 else "Needs a skill point"


static func can_learn_any(level: int, bought: Dictionary) -> bool:
	return ALL.keys().any(func(id: String): return why_not(id, level, bought) == "")


## Takes back points spent on ranks this level doesn't allow, for saves from when they came sooner.
static func allowed(level: int, bought: Dictionary) -> Dictionary:
	var out := {}
	for id: String in bought:
		var reached: int = ALL[id].at.filter(func(at: int): return at <= level).size()
		var most := maxi(reached - int(is_spell(id)), 0) # A spell's first rank is free.
		if mini(bought[id], most) > 0:
			out[id] = mini(bought[id], most)
	return out


## Spells that arrive between these two levels.
static func new_spells(before: int, after: int) -> Array:
	return ALL.keys().filter(func(id: String): return is_spell(id) and ALL[id].at[0] > before and ALL[id].at[0] <= after)


## The keyboard key for a skill, as printed on the keyboard.
static func key_name(id: String) -> String:
	for e in InputMap.action_get_events(ALL[id].action):
		if e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode)
	return ""
