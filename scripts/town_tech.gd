class_name TownTech
## The town's one tech tree. Some steps are buildings, which unlock by themselves once their needs are met.
## The rest are lessons, which are paid for and learned on the town screen; read one anywhere with
## Game.town.knows("forge").
##   after: the step that comes first. A building counts once it stands open on a road.
##   waits_for: for a step that a cutscene unlocks, what the town must have seen. story: how to get there.
##   people: residents needed.   at: column and row on the town screen.

const SOUTH_FIRST := "Needs the burning town beaten. The path south opens at level 5, once you have a house."

## At first there are only the cottage and the house. The rest waits for the burning town or for a later cutscene.
const ALL := {
	"cottage": {"after": "", "people": 0, "at": Vector2i(0, 0)},
	"paving": {"name": "Paved roads", "after": "cottage", "cost": 600, "people": 2, "at": Vector2i(1, 0), "does": "You move 30% faster on roads."},
	"masonry": {"name": "Masonry", "after": "paving", "cost": 1600, "people": 6, "at": Vector2i(2, 0), "does": "Buildings cost 15% less."},
	"lofts": {"name": "Lofts", "after": "masonry", "cost": 2600, "people": 12, "at": Vector2i(3, 0), "does": "Room for 2 more people in every cottage."},
	"tavern": {"after": "cottage", "people": 2, "waits_for": "laura_saved", "story": SOUTH_FIRST, "at": Vector2i(1, 1)},
	"signposts": {"name": "Signposts", "after": "tavern", "cost": 500, "people": 4, "at": Vector2i(2, 1), "does": "2 more people arrive each night."},
	"market": {"name": "Market day", "after": "signposts", "cost": 1400, "people": 6, "at": Vector2i(3, 1), "does": "Everyone pays twice the tax."},
	"brewing": {"name": "Strong brews", "after": "market", "cost": 2400, "people": 12, "at": Vector2i(4, 1), "does": "Potions heal 25 more."},
	"store": {"after": "", "people": 3, "waits_for": "laura_saved", "story": SOUTH_FIRST, "at": Vector2i(0, 2)},
	"bank": {"after": "cottage", "people": 4, "waits_for": "laura_saved", "story": SOUTH_FIRST, "at": Vector2i(1, 2)},
	"inn": {"after": "", "people": 0, "waits_for": "laura_saved", "story": SOUTH_FIRST, "at": Vector2i(2, 2)},
	"guild": {"after": "inn", "people": 0, "waits_for": "lord_visited", "story": "Needs the Bone King's Hoard won, an open inn and a boss in your dungeon. Then sleep.", "at": Vector2i(3, 2)},
	"blacksmith": {"after": "cottage", "people": 0, "waits_for": "smith_came", "story": "Needs a smith. Beat a boss in your own dungeon, and one will come.", "at": Vector2i(1, 3)},
	"forge": {"name": "Hotter forge", "after": "blacksmith", "cost": 900, "people": 4, "at": Vector2i(2, 3), "does": "The blacksmith can improve gear one level further."},
	"militia": {"name": "Training yard", "after": "forge", "cost": 1800, "people": 8, "at": Vector2i(3, 3), "does": "+20 hitpoints."},
	"shrine": {"name": "Dream shrine", "after": "militia", "cost": 3000, "people": 14, "at": Vector2i(4, 3), "does": "Everything sacrificed gives 2 more Reverie."},
	"house": {"after": "", "people": 0, "at": Vector2i(0, 4)},
	"treasury": {"after": "", "people": 4, "waits_for": "laura_saved", "story": SOUTH_FIRST, "at": Vector2i(2, 4)},
	"farm": {"after": "", "people": 0, "waits_for": "tobin_came", "story": "Needs a farmer. One comes to the tavern in the second act.", "at": Vector2i(3, 4)},
	"mill": {"after": "farm", "people": 0, "waits_for": "harvest_won", "story": "Needs Tobin's harvest. The Goblin Lord has it.", "at": Vector2i(4, 4)},
	"church": {"after": "house", "people": 6, "waits_for": "graves_closed", "story": "Needs Sister Anwen. The Gravecaller tore down her church: beat him in his crypt.", "at": Vector2i(1, 4)},
}


static func is_building(id: String) -> bool:
	return TownLayout.BUILDINGS.has(id)


static func name_of(id: String) -> String:
	return TownLayout.BUILDINGS[id].name if is_building(id) else ALL[id].name


static func what_it_does(id: String) -> String:
	return TownLayout.BUILDINGS[id].does if is_building(id) else ALL[id].does


## Unlocked, for a building. Learned, for a lesson.
static func has(id: String, town: TownLayout) -> bool:
	return town.unlocked.has(id) if is_building(id) else town.knows(id)


## Whether the steps after this one may begin.
static func is_done(id: String, town: TownLayout) -> bool:
	return town.has_open(id) if is_building(id) else town.knows(id)


## What is still missing besides money, or "".
static func missing(id: String, town: TownLayout) -> String:
	var step: Dictionary = ALL[id]
	if step.after != "" and not is_done(step.after, town):
		if not is_building(step.after):
			return "Learn %s first." % name_of(step.after).to_lower()
		var place := name_of(step.after).to_lower().trim_prefix("your ")
		if town.has_any(step.after) and not town.buildings.keys().any(func(k: String): return TownLayout.kind_of(k) == step.after and town.level_of(k) > 0):
			return "Your %s is still being built." % place
		return ("Join your %s to the campfire by road first." if town.has_any(step.after) else "Build the %s first.") % place
	if step.has("waits_for") and not town.get(step.waits_for):
		return step.story
	if town.people.size() < step.people:
		return "Needs %d residents. You have %d." % [step.people, town.people.size()]
	return ""


## Why a lesson can't be learned now, or "".
static func why_not(id: String, town: TownLayout, money: int) -> String:
	if town.knows(id):
		return "Already learned."
	var why := missing(id, town)
	if why == "" and money < ALL[id].cost:
		return "Costs %s. You have %s." % [Money.text(ALL[id].cost), Money.text(money)]
	return why
