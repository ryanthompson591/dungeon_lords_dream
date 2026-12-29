class_name Allies
## The adventurers who fight beside the hero: what each kind can do, and how levels and gear make them better.
## They are recruited at the guild. Who can be recruited is marked "ally" in adventurers.gd, and ally.gd plays them out.
## Game.allies holds everyone recruited, and Game.company those who come along. Tune the balance here.

## Hero level -> how many may come along.
const LIMITS := {10: 1, 30: 2, 50: 3}
const HIRE_COST := 1000

## They join at this share of the hero's level. From then on they learn from every monster that falls while they stand, as
## much as he does, so they catch up with him bit by bit.
const JOINS_AT := 0.5

## power: hitpoints healed, or damage done, each time.   every: seconds between times.   reach: metres.
## grows: the share each level adds to power.   model: what they fight with. Only weapons that look like it suit them.
## blades: other weapons that do.   shield: what they carry in the other hand, always.
const CALLINGS := {
	"healer": {"name": "Healer", "does": "Heals you, slowly. Heals the others when you are well.", "hitpoints": 80, "power": 2.6, "grows": 0.026, "every": 6.0, "reach": 12.0, "model": "staff"},
	"ranger": {"name": "Ranger", "does": "Shoots whatever you are fighting.", "hitpoints": 90, "power": 10.5, "grows": 0.011, "every": 1.9, "reach": 11.0, "model": "bow"},
	"mage": {"name": "Mage", "does": "Throws fire that burns a whole group, and frost that slows.", "hitpoints": 70, "power": 15.0, "grows": 0.011, "every": 3.0, "reach": 10.0, "model": "staff"},
	"knight": {"name": "Knight", "does": "Fights in front with sword and shield. Every third blow knocks them back.", "hitpoints": 150, "power": 13.0, "grows": 0.011, "every": 1.7, "reach": 2.3, "model": "sword_1handed", "blades": ["cleaver"], "shield": "shield_badge"},
}
const HITPOINTS_PER_LEVEL := 3
const FASTER_PER_LEVEL := 0.006

## What they can be handed from the hero's pack. What each does for them is in items.gd: "aid" is what a weapon adds to power.
const SLOTS: Array[String] = ["weapon", "helmet", "armor", "gloves", "boots", "charm"]
## Gear of each quality, for allies from saves in which it was bought, and for story_starts.gd.
const TIERS := {
	"staff": ["", "mage_staff", "ember_staff", "star_staff"],
	"bow": ["", "yew_bow", "horn_bow", "heartwood_bow"],
	"sword_1handed": ["", "copper_sword", "sword", "cleaver"],
	"armor": ["", "leather", "chain", "plate"],
}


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


## The quest that has to be won together before someone joins, or "" if money will do.
static func quest_first(id: String) -> String:
	for quest: String in Valley.QUESTS:
		if Valley.QUESTS[quest].get("joins", "") == id and not quest in Game.quests_won:
			return quest
	return ""


static func is_recruited(id: String) -> bool:
	return Game.allies.has(id)


static func is_in_town(id: String) -> bool:
	return is_recruited(id) or Game.town.people.any(func(p: Dictionary): return p.get("character", "") == id)


## Too hurt to come along until the hero has slept.
static func is_down(id: String) -> bool:
	return wounds(id) >= hitpoints(id)


## Locked up in the prison of the hero's own dungeon.
static func is_captive(id: String) -> bool:
	return id in Game.captives


static func wounds(id: String) -> int:
	return int(Game.today.ally_wounds.get(id, 0))


## Why this one can't join the hero now, or "".
static func why_not_join(id: String) -> String:
	if quest_first(id) != "" and not is_recruited(id):
		return "He will join you once you have fought side by side." if Game.get(Valley.QUESTS[quest_first(id)].opens) else "He says he will know when he is needed."
	if is_captive(id):
		return "Locked up in your dungeon's prison. Go there and open the cage."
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
	Game.allies[id] = fresh(joining_level(Game.level))
	if Game.company.size() < most(Game.level):
		Game.company.append(id)
	Game.save_game()
	return true


## Someone who has fought beside the hero joins for nothing, and comes along if there is room.
static func welcome(id: String) -> void:
	if is_recruited(id):
		return
	Game.allies[id] = fresh(joining_level(Game.level))
	if Game.company.size() < most(Game.level):
		Game.company.append(id)


static func take_along(id: String) -> bool:
	if not is_recruited(id) or id in Game.company or why_not_join(id) != "":
		return false
	Game.company.append(id)
	Game.save_game()
	return true


static func leave_behind(id: String) -> void:
	Game.company.erase(id)
	Game.save_game()


static func joining_level(hero_level: int) -> int:
	return maxi(int(hero_level * JOINS_AT), 1)


# --- Levels ------------------------------------------------------------------

## What Game.allies holds for someone of this level with nothing but their own old things.
static func fresh(at_level: int) -> Dictionary:
	var worn_now := {}
	for slot in SLOTS:
		worn_now[slot] = {}
	return {"level": at_level, "xp": 0, "worn": worn_now}


static func level(id: String) -> int:
	return Game.allies[id].level if is_recruited(id) else joining_level(Game.level)


## Returns how many levels were gained.
static func gain_xp(id: String, amount: int) -> int:
	var them: Dictionary = Game.allies[id]
	var before: int = them.level
	them.xp += amount
	while them.xp >= Game.xp_needed(them.level):
		them.xp -= Game.xp_needed(them.level)
		them.level += 1
	return them.level - before


static func hitpoints(id: String) -> int:
	var total: int = calling(id).hitpoints + HITPOINTS_PER_LEVEL * (level(id) - 1) + int(bonus(id, "hitpoints"))
	return roundi(total * (1.0 + Rooms.ALE_HITPOINTS)) if Game.today.brew == Rooms.ALE else total


static func power(id: String) -> float:
	var aid := 0.0 if item(id, "weapon").is_empty() else Items.aid(item(id, "weapon").id, worn(id, "weapon").plus)
	return calling(id).power * (1.0 + calling(id).grows * (level(id) - 1)) * (1.0 + aid) * (1.0 + bonus(id, "damage_bonus"))


static func every(id: String) -> float:
	return calling(id).every / (1.0 + (Rooms.MEAD_HASTE if Game.today.brew == Rooms.MEAD else 0.0) + FASTER_PER_LEVEL * (level(id) - 1) + bonus(id, "speed_bonus") + bonus(id, "swing_bonus"))


static func protection(id: String) -> float:
	var upgrades := 0.0
	for slot: String in ["armor", "helmet", "gloves", "boots"]:
		upgrades += Items.UPGRADES[slot].adds * worn(id, slot).get("plus", 0)
	return minf(bonus(id, "protection") + upgrades, Game.MOST_PROTECTION)


## What someone can do now, in a line for each number.
static func describe(id: String) -> String:
	var does := "Heals %.1f" % power(id) if Adventurers.ALL[id].ally == "healer" else "%d damage" % roundi(power(id))
	return "%s every %.1f seconds\n%d hitpoints, %d%% of damage stopped" % [does, every(id), hitpoints(id), roundi(protection(id) * 100)]


static func describe_level(id: String) -> String:
	return "Level %d, %d of %d experience" % [level(id), Game.allies[id].xp, Game.xp_needed(level(id))]


# --- Equipment ---------------------------------------------------------------

## The stack in one of their slots, or {}.
static func worn(id: String, slot: String) -> Dictionary:
	return Game.allies[id].worn[slot] if is_recruited(id) else {}


static func item(id: String, slot: String) -> Dictionary:
	var it := worn(id, slot)
	return {} if it.is_empty() else Items.ALL[it.id].merged({"id": it.id})


## What everything they wear adds up to, such as "hitpoints".
static func bonus(id: String, what: String) -> float:
	return SLOTS.reduce(func(sum: float, slot: String): return sum + item(id, slot).get(what, 0.0), 0.0)


## Why someone can't use a piece of gear, or "".
static func why_not_wear(id: String, gear: String) -> String:
	var it: Dictionary = Items.ALL[gear]
	var name: String = Adventurers.ALL[id].name
	if it.slot == "weapon" and it.model != calling(id).model and not it.model in calling(id).get("blades", []):
		return "%s fights with a %s." % [name, "sword in one hand" if calling(id).has("shield") else calling(id).model]
	if it.slot == "shield" and calling(id).has("shield"):
		return "%s never changes his shield, only its straps." % name
	if not it.slot in SLOTS:
		return "%s has no hand free for that." % name
	return ""


## Their worn slots filled with gear of a quality from 0 to 3.
static func outfit(id: String, weapon_tier: int, armor_tier: int) -> Dictionary:
	var out: Dictionary = fresh(1).worn
	for piece: Array in [["weapon", calling(id).model, weapon_tier], ["armor", "armor", armor_tier]]:
		var what: String = TIERS[piece[1]][clampi(piece[2], 0, 3)]
		if what != "":
			out[piece[0]] = Stash.stack(what)
	return out


# --- Saving ------------------------------------------------------------------

## Saved numbers come back as floats, and people or items may have been taken out of the game since.
static func from_data(data: Dictionary, hero_level: int) -> Dictionary:
	var out := {}
	for id: String in data:
		if not id in candidates():
			continue
		var them: Dictionary = data[id]
		if not them.has("level"):
			out[id] = _from_bought(id, them, hero_level)
			continue
		out[id] = fresh(maxi(int(them.level), 1))
		out[id].xp = int(them.xp)
		for slot in SLOTS:
			var it: Dictionary = them.worn.get(slot, {})
			if not it.is_empty() and Items.exists(it.id):
				out[id].worn[Items.ALL[it.id].slot] = Stash.stack(it.id, 1, int(it.plus)) # Swift boots were once a charm.
	return out


## Older saves have what money bought them: up to 8 steps of training in each of three things, one for every 5 of the
## hero's levels, and gear of a quality from 0 to 3. That becomes a level and real gear at least as good.
static func _from_bought(id: String, them: Dictionary, hero_level: int) -> Dictionary:
	var steps := 0
	for what: String in ["vigor", "power", "haste"]:
		steps += int(them.get(what, 0))
	var out := fresh(clampi(roundi(steps * 5 / 3.0), joining_level(hero_level), hero_level))
	out.worn = outfit(id, int(them.get("weapon", 0)), int(them.get("armor", 0)))
	return out
