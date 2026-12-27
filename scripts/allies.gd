class_name Allies
## The adventurers who fight beside the hero: what each kind can do, what makes them better, and what it costs.
## They are recruited at the guild. Who can be recruited is marked "ally" in adventurers.gd, and ally.gd plays them out.
## Game.allies holds everyone recruited, and Game.company those who come along. Tune the balance here.

## Hero level -> how many may come along.
const LIMITS := {10: 1, 30: 2, 50: 3}
const HIRE_COST := 1000

## power: hitpoints healed, or damage done, each time.   every: seconds between times.   reach: metres.
## Each weapon adds to power. "at" is the hero level it can be bought from.
const CALLINGS := {
	"healer": {"name": "Healer", "does": "Heals you, slowly. Heals the others when you are well.", "hitpoints": 90, "power": 3.0, "every": 6.0, "reach": 12.0, "model": "staff",
		"weapons": [
			{"name": "Pilgrim's staff", "adds": 0.0},
			{"name": "Blessed staff", "adds": 1.0, "at": 15, "cost": 1200},
			{"name": "Silver staff", "adds": 2.0, "at": 25, "cost": 2800},
			{"name": "Saint's staff", "adds": 4.0, "at": 40, "cost": 6000}]},
	"ranger": {"name": "Ranger", "does": "Shoots whatever you are fighting.", "hitpoints": 100, "power": 11.0, "every": 1.9, "reach": 11.0, "model": "bow",
		"weapons": [
			{"name": "Hunting bow", "adds": 0.0},
			{"name": "Yew bow", "adds": 2.0, "at": 15, "cost": 1200},
			{"name": "Horn bow", "adds": 5.0, "at": 25, "cost": 2800},
			{"name": "Heartwood bow", "adds": 8.0, "at": 40, "cost": 6000}]},
	"mage": {"name": "Mage", "does": "Throws fire that burns a whole group, and frost that slows.", "hitpoints": 80, "power": 16.0, "every": 3.0, "reach": 10.0, "model": "staff",
		"weapons": [
			{"name": "Ash staff", "adds": 0.0},
			{"name": "Runed staff", "adds": 3.0, "at": 15, "cost": 1200},
			{"name": "Ember staff", "adds": 7.0, "at": 25, "cost": 2800},
			{"name": "Star staff", "adds": 12.0, "at": 40, "cost": 6000}]},
}
## Adds is the share of damage it stops.
const ARMORS: Array[Dictionary] = [
	{"name": "Travelling clothes", "adds": 0.0},
	{"name": "Padded coat", "adds": 0.12, "at": 15, "cost": 1000},
	{"name": "Mail shirt", "adds": 0.24, "at": 25, "cost": 2400},
	{"name": "Warded mail", "adds": 0.36, "at": 40, "cost": 5200},
]
## What money can train. Each step costs TRAINING_COST more than the last.
const STATS := {
	"vigor": {"name": "Vigor", "adds": 15.0, "does": "+15 hitpoints"},
	"power": {"name": "Power", "adds": 0.06, "does": "+6% strength"},
	"haste": {"name": "Haste", "adds": 0.03, "does": "acts 3% sooner"},
}
const TRAINING_COST := 400
const MOST_TRAINING := 8
const LEVELS_PER_TRAINING := 5 # One step of each for every this many levels of the hero's.
const UNTRAINED := {"weapon": 0, "armor": 0, "vigor": 0, "power": 0, "haste": 0}


# --- Who may come ------------------------------------------------------------

static func most(level: int) -> int:
	var out := 0
	for at: int in LIMITS:
		if level >= at:
			out = maxi(out, LIMITS[at])
	return out


## The next hero level that lets one more come along, or 0.
static func next_level(level: int) -> int:
	for at: int in LIMITS:
		if at > level:
			return at
	return 0


## Everyone who could ever be recruited.
static func candidates() -> Array:
	return Adventurers.ALL.keys().filter(func(id: String): return Adventurers.ALL[id].has("ally"))


static func calling(id: String) -> Dictionary:
	return CALLINGS[Adventurers.ALL[id].ally]


static func is_recruited(id: String) -> bool:
	return Game.allies.has(id)


static func is_in_town(id: String) -> bool:
	return is_recruited(id) or Game.town.people.any(func(p: Dictionary): return p.get("character", "") == id)


## Too hurt to come along until the hero has slept.
static func is_down(id: String) -> bool:
	return wounds(id) >= hitpoints(id)


static func wounds(id: String) -> int:
	return int(Game.today.ally_wounds.get(id, 0))


## Why this one can't join the hero now, or "".
static func why_not_join(id: String) -> String:
	if not is_in_town(id):
		return "Not in town yet. Adventurers come when there is a bed for them."
	if most(Game.level) == 0:
		return "Allies will follow you once you are level %d. You are level %d." % [next_level(Game.level), Game.level]
	if not is_recruited(id) and Game.money < HIRE_COST:
		return "Costs %s. You have %s." % [Money.text(HIRE_COST), Money.text(Game.money)]
	if is_recruited(id) and Game.company.size() >= most(Game.level):
		var next := next_level(Game.level)
		return "Only %d can come with you%s." % [most(Game.level), "" if next == 0 else " until level %d" % next]
	return ""


## Recruits someone, who comes along at once if there is room.
static func recruit(id: String) -> bool:
	if is_recruited(id) or why_not_join(id) != "":
		return false
	Game.money -= HIRE_COST
	Game.allies[id] = UNTRAINED.duplicate()
	if Game.company.size() < most(Game.level):
		Game.company.append(id)
	Game.save_game()
	return true


static func take_along(id: String) -> bool:
	if not is_recruited(id) or id in Game.company or why_not_join(id) != "":
		return false
	Game.company.append(id)
	Game.save_game()
	return true


static func leave_behind(id: String) -> void:
	Game.company.erase(id)
	Game.save_game()


# --- Stats and equipment -----------------------------------------------------

static func hitpoints(id: String) -> int:
	return calling(id).hitpoints + int(STATS.vigor.adds * _done(id, "vigor"))


static func power(id: String) -> float:
	return (calling(id).power + weapon(id).adds) * (1.0 + STATS.power.adds * _done(id, "power"))


static func every(id: String) -> float:
	return calling(id).every * (1.0 - STATS.haste.adds * _done(id, "haste"))


static func protection(id: String) -> float:
	return ARMORS[_done(id, "armor")].adds


static func weapon(id: String) -> Dictionary:
	return calling(id).weapons[_done(id, "weapon")]


static func _done(id: String, what: String) -> int:
	return int(Game.allies.get(id, UNTRAINED)[what])


## The next weapon or armor to buy, or {}.
static func next_piece(id: String, slot: String) -> Dictionary:
	var pieces: Array = calling(id).weapons if slot == "weapon" else ARMORS
	return pieces[_done(id, slot) + 1] if _done(id, slot) + 1 < pieces.size() else {}


## What the next step of a stat, or the next weapon or armor, costs.
static func cost(id: String, what: String) -> int:
	return TRAINING_COST * (_done(id, what) + 1) if STATS.has(what) else next_piece(id, what).get("cost", 0)


## The hero level the next step needs, or 0 if there is no next step.
static func level_for(id: String, what: String) -> int:
	if STATS.has(what):
		return 0 if _done(id, what) >= MOST_TRAINING else LEVELS_PER_TRAINING * (_done(id, what) + 1)
	return next_piece(id, what).get("at", 0)


static func can_improve(id: String, what: String) -> bool:
	var needs := level_for(id, what)
	return is_recruited(id) and needs > 0 and Game.level >= needs and Game.money >= cost(id, what)


static func improve(id: String, what: String) -> bool:
	if not can_improve(id, what):
		return false
	Game.money -= cost(id, what)
	Game.allies[id][what] = _done(id, what) + 1
	Game.save_game()
	return true


## What someone can do now, in a line for each number.
static func describe(id: String) -> String:
	var does := "Heals %.1f" % power(id) if Adventurers.ALL[id].ally == "healer" else "%d damage" % roundi(power(id))
	return "%s every %.1f seconds\n%d hitpoints, %d%% of damage stopped" % [does, every(id), hitpoints(id), roundi(protection(id) * 100)]


# --- Saving ------------------------------------------------------------------

## Saved numbers come back as floats, and people or steps may have been taken out of the game since.
static func from_data(data: Dictionary) -> Dictionary:
	var out := {}
	for id: String in data:
		if id in candidates():
			out[id] = UNTRAINED.duplicate()
			for what: String in UNTRAINED:
				var last: int = MOST_TRAINING if STATS.has(what) else (calling(id).weapons.size() if what == "weapon" else ARMORS.size()) - 1
				out[id][what] = clampi(int(data[id].get(what, 0)), 0, last)
	return out
