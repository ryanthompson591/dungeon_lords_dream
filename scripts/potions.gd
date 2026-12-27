class_name Potions
## Every potion: what it costs at the tavern, what it does and how heavy it is. TownLayout.BUILDINGS.tavern says which
## are sold at each of its levels, and how many a day.

const ALL := {
	"potion": {"name": "Minor healing potion", "cost": 150, "heals": 40, "weight": 1, "most": 8, "color": Color("5fe08a")},
	"major_potion": {"name": "Major healing potion", "cost": 450, "heals": 120, "weight": 1, "most": 4, "color": Color("ff6b5e")},
	"mana_potion": {"name": "Mana potion", "cost": 300, "mana": 30, "weight": 1, "most": 4, "color": Color("5f9bff")},
}


static func is_healing(id: String) -> bool:
	return ALL[id].has("heals")


## How much hitpoints or mana it gives back.
static func strength(id: String) -> int:
	return ALL[id].heals + (Game.BREWING_HEALS if Game.town.knows("brewing") else 0) if is_healing(id) else ALL[id].mana


static func describe(id: String) -> String:
	return "%s %d %s" % ["Heals" if is_healing(id) else "Gives back", strength(id), "hitpoints" if is_healing(id) else "mana"]


## The healing potion to drink with this many hitpoints missing: the weakest he has that is enough, or else the
## strongest. "" if he has none.
static func for_wounds(missing: int) -> String:
	var had := ALL.keys().filter(func(id: String): return is_healing(id) and Game.potion_count(id) > 0)
	had.sort_custom(func(a: String, b: String): return strength(a) < strength(b))
	for id: String in had:
		if strength(id) >= missing:
			return id
	return "" if had.is_empty() else had[-1]
