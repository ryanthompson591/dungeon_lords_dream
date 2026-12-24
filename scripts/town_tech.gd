class_name TownTech
## What the town can learn, as three branches. Each step needs the one before it, gold and enough residents.
## Read one anywhere with Game.town.knows("forge").

const BRANCHES := {"Building": ["paving", "masonry", "lofts"], "Trade": ["signposts", "market", "brewing"], "Dungeon": ["forge", "militia", "shrine"]}

const ALL := {
	"paving": {"name": "Paved roads", "cost": 60, "people": 2, "does": "You move 30% faster on roads."},
	"masonry": {"name": "Masonry", "cost": 160, "people": 6, "does": "Buildings cost 15% less."},
	"lofts": {"name": "Lofts", "cost": 260, "people": 12, "does": "Room for 2 more people in every cottage."},
	"signposts": {"name": "Signposts", "cost": 50, "people": 1, "does": "2 more people arrive each night."},
	"market": {"name": "Market day", "cost": 140, "people": 6, "does": "Everyone pays twice the tax."},
	"brewing": {"name": "Strong brews", "cost": 240, "people": 12, "does": "Potions heal 25 more."},
	"forge": {"name": "Hotter forge", "cost": 90, "people": 3, "does": "The blacksmith can improve gear one level further."},
	"militia": {"name": "Training yard", "cost": 180, "people": 8, "does": "+20 hitpoints."},
	"shrine": {"name": "Dream shrine", "cost": 300, "people": 14, "does": "+10 Reverie every night."},
}


## The step that must come first, or "".
static func before(id: String) -> String:
	for branch: Array in BRANCHES.values():
		var i := branch.find(id)
		if i > 0:
			return branch[i - 1]
	return ""


static func why_not(id: String, town: TownLayout, gold: int) -> String:
	var tech: Dictionary = ALL[id]
	var first := before(id)
	if town.knows(id):
		return "Already learned."
	if first != "" and not town.knows(first):
		return "Learn %s first." % ALL[first].name
	if town.people.size() < tech.people:
		return "Needs %d residents. You have %d." % [tech.people, town.people.size()]
	if gold < tech.cost:
		return "Costs %d gold. You have %d." % [tech.cost, gold]
	return ""
