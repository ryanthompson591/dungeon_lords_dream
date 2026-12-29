extends Node
## Everything that outlives a scene: money, the day, the dungeon, saving, fades and pausing.

signal gear_changed

## The dungeon's own currency, spent on tunnels, monsters and chests. A day's worth, nightly plus
## what the crawl and the altar earn, should buy about 15 tunnels, 2 monsters and a chest.
const REVERIE := "Reverie"
const FIRST_NIGHT_REVERIE := 30
const NIGHTLY_REVERIE := 30 # Always the same. Sacrifices bring the rest: see Items.SACRIFICES.
const REVERIE_PER_CHEST := 2

const HITPOINTS := 100
const HITPOINTS_PER_LEVEL := 10
const MILITIA_HITPOINTS := 20
const DAMAGE_PER_LEVEL := 1
const BREWING_HEALS := 25
const INTEREST_PERCENT := 2 # What the bank adds each night to what he keeps there,
const MOST_INTEREST := 5 * Money.SILVER # up to this much.
const SHRINE_REVERIE := 2 # More for each thing sacrificed.
const SAVE_VERSION := 6
const MOST_PROTECTION := 0.75 # Of damage, however much armor someone wears.
const PACK_SLOTS := 27
const PACK_WEIGHT := 50 # The most he can carry, besides what he wears.
const PACK_WEIGHT_PER_LEVEL := 1
const TREASURY_SLOTS := 36
const SOUTH_PATH_LEVEL := 5 # The path to the burning town opens at this level, once he has a house.
const VERSION_3_MOUTH := Vector2i(15, 18) # Where the cave mouth was on the smaller map.

const NO_STAIRS := Vector2i(-1, -1)

var save_path := "user://save.json"

var day := 1
var money := 0 # What he carries, in copper. See money.gd.
var banked := 0 # What he keeps in the bank. Only what he carries can be spent.
var reverie := FIRST_NIGHT_REVERIE
var level := 1
var xp := 0 # Toward the next level.
var dungeon := Dungeon.new()
var layout: DungeonLayout: # The first level of it.
	get: return dungeon.levels[0]
	set(first): dungeon.levels[0] = first
var town := TownLayout.new()
var worn := {} # Place of Items.PLACES -> the stack he wears there, as in a Stash, or {}. It weighs nothing on him.
var pack := Stash.new(PACK_SLOTS)
var treasury := Stash.new(TREASURY_SLOTS)
var shelves := Stash.new(GeneralStore.SHELVES, true) # What the store has for sale.
var store_opened := false # The storekeeper has filled the shelves for the first time.
var trap_xp := 0 # What traps that hurt him have taught him. See Skills.ALL.disarm.
var goblin_wins := 0 # Goblin levels beaten, which bring new traps. See Traps.GOBLIN_STEPS.
var ore := 0 # Iron ore the blacksmith has bought and not used yet.
var offered := {} # Item id -> how many have been sacrificed on the altar. These can turn up in it.
var drop_chance := 0.25 # That a beaten monster drops a piece of its gear. The tests change it.
var slain := 0
var bosses_beaten: Array = [] # Kinds of boss beaten at least once.
var deaths := 0
var saw_fire := false # He has seen the cutscene that leads to the burning town.
var beat_own_boss := false # He has beaten a boss in his own dungeon. The burning town's doesn't count.
var met_edric := false # The cutscene after that has played.
var met_tobin: bool: # Tobin has told him who took the harvest.
	get: return town.tobin_came
var heard_of_gold := false # He has seen the cutscene about the town's stolen gold.
var lord_has_come: bool: # Lord Goldworth has been, and left his men across the river.
	get: return town.lord_visited
var tales: Array = [] # Stories of the valley he has been told: see "tale" in valley.gd.
var quests_won: Array = [] # Quests of the valley he has won. See valley.gd.
var unlocked: Array = [] # What he can dream of: monsters, bosses, chests and doors, in the order they came to him.
var laura_home := false # He has carried Laura home from it. True once the cutscene after Cinderbone is over.
var laura_up := false # She has rested, and is about the house and the town. True once "A Seat Facing the Door" is over.
var friends := {} # Adventurer -> {"heard": how many of their stories, "day": when he last heard one}. See adventurers.gd.
var allies := {} # Recruited adventurer -> {"level", "xp", "worn": slot -> stack}. See allies.gd.
var company: Array = [] # The recruits who come along.
var captives: Array = [] # Allies who fell in his own dungeon, and are locked up in its prison until he frees them. See rooms.gd.
var hoard := 0 # The gold in the dungeon's treasury, in copper.
var brewed := {} # Potion -> how many more of it the tavern has made from his mushrooms. They stay until he buys them.
var mushrooms_sold := 0
var found_this_run: Array = [] # Items that are lost if the hero dies before leaving.
var dungeon_level := 1 # The level of the dungeon he is on, or about to enter.
var carried := 0 # Money he has picked up on this trip and takes along to another level.
var came_by := NO_STAIRS # The tile of the stairs he has just taken.

## What has happened in the dungeon since the hero last slept. He can come and go, and it stays as he left it.
## Tiles on deeper levels have the level before them: see tile_key.
## slain: tile -> how many of what stood there are dead. opened: tiles of opened chests. left: tile -> what he left in that chest. doors: tiles of open doors. wounds: hitpoints lost.
## traps: tiles of traps that went off or were disarmed. beat_goblins: whether he has cleared the second level.
## picked: mushrooms picked in the garden. brew: what was drunk in the brewery, or "".
## sold: potions the tavern has sold. ally_wounds: the same for each ally.
const FRESH_DAY := {"slain": {}, "opened": [], "left": {}, "dropped": [], "doors": [], "traps": [], "beat_goblins": false, "chest_coins": 0, "danger": 0, "wounds": 0, "guard_used": 0, "mana_used": 0, "blessing_used": false, "sold": {}, "picked": 0, "brew": "", "ally_wounds": {}, "visits": 0, "fell": false}
var today := FRESH_DAY.duplicate(true)

var phase := "dream" # The scene to resume: dream, crawl or town.
var town_message := "" # Shown once on arriving in town.
var news: Array = [] # What the night brought, for the town to tell in the morning. See _tell().
var announced: Array = [] # What the dream has told the player can be placed or turn up in the dungeon.
var inside := "" # The building the hero is in, or has just come out of.
var from_cave := false # True when he has just walked out of the dungeon.
var from_south := false # The same for the burning town.
var from_bridge := false # And for the raid across the river.
var hero_died := false # True when the hero was carried back to town.

var sheet: CharacterSheet
var _fade: ColorRect
var _fade_label: Label
var _pause_menu: Control
var _save_button: Button
var saves: SavesPanel
var _changing := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	pack.most_weight = pack_weight
	_reset()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_build_pause_menu(layer)
	sheet = CharacterSheet.new()
	layer.add_child(sheet)
	saves = SavesPanel.new()
	layer.add_child(saves)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.05)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)
	_fade_label = Ui.label("", 34, Ui.PARCHMENT, true)
	_fade_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade.add_child(_fade_label)


# --- The hero ----------------------------------------------------------------

func item(place: String) -> Dictionary:
	return {} if worn[place].is_empty() else Items.ALL[worn[place].id]


## What everything he wears adds up to, such as "hitpoints" or "speed_bonus".
func bonus(what: String) -> float:
	return worn.keys().reduce(func(sum: float, place: String): return sum + item(place).get(what, 0.0), 0.0)


func max_hitpoints() -> int:
	var total := HITPOINTS + HITPOINTS_PER_LEVEL * (level - 1) + int(bonus("hitpoints"))
	total += (int(TownLayout.at_level("house", town.level_of("house"), "hitpoints")) if town.is_working("house") else 0) + (int(TownLayout.BUILDINGS.farm.hitpoints) if town.is_working("farm") else 0) + (MILITIA_HITPOINTS if town.knows("militia") else 0)
	return roundi(total * (1.0 + Rooms.ALE_HITPOINTS)) if today.brew == Rooms.ALE else total


## Wounds last until he sleeps.
func hitpoints_now() -> int:
	return maxi(max_hitpoints() - int(today.wounds), 1)


func skill(id: String) -> int:
	return Skills.rank(id, trap_xp if Skills.is_from_traps(id) else level)


## How far away he finds hidden traps, in metres.
func trap_sight() -> float:
	return Skills.number("disarm", "sees", skill("disarm")) if skill("disarm") > 0 else 0.0


## Being hurt by a trap teaches him. True if that makes him better at disarming them.
func learn_from_trap(kind: String) -> bool:
	var before := skill("disarm")
	trap_xp += int(Traps.ALL[kind].tier)
	return skill("disarm") > before


func max_mana() -> int:
	var total := Skills.MANA + Skills.MANA_PER_LEVEL * (level - 1) + int(bonus("mana"))
	return roundi(total * (1.0 + Rooms.MEAD_MANA)) if today.brew == Rooms.MEAD else total


func xp_needed(at_level := level) -> int:
	return 40 + 20 * (at_level - 1)


## Returns how many levels were gained. Experience is kept even if the hero dies.
func gain_xp(amount: int) -> int:
	var before := level
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
	return level - before


## How many of a potion the tavern still has today.
func potions_for_sale(id: String) -> int:
	return _daily_potions(id) + (int(brewed.get(id, 0)) if town.best_level("tavern") > 0 else 0)


## Those it makes every day.
func _daily_potions(id: String) -> int:
	return maxi(int(tavern_sells().get(id, 0)) - int(today.sold.get(id, 0)), 0)


## Potion -> how many the tavern makes a day.
func tavern_sells() -> Dictionary:
	var tavern := town.best_level("tavern")
	return TownLayout.at_level("tavern", tavern, "sells") if tavern > 0 else {}


## Sells the tavern all the mushrooms he carries. It makes one more potion from each, of every kind it knows in turn.
## Returns how many went.
func sell_mushrooms() -> int:
	var kinds := tavern_sells().keys()
	var sold := 0
	while not kinds.is_empty() and pack.remove("mushroom"):
		found_this_run.erase("mushroom")
		var id: String = kinds[mushrooms_sold % kinds.size()]
		brewed[id] = int(brewed.get(id, 0)) + 1
		mushrooms_sold += 1
		sold += 1
	money += sold * Items.worth("mushroom")
	save_game()
	return sold


## Buys one from the tavern. False if it has none left, or he lacks the money or the room.
func buy_potion(id: String) -> bool:
	if potions_for_sale(id) == 0 or money < Potions.ALL[id].cost or not add_potion(id):
		return false
	money -= Potions.ALL[id].cost
	if _daily_potions(id) > 0:
		today.sold[id] = int(today.sold.get(id, 0)) + 1
	else: # Those from his mushrooms go last, as they keep.
		brewed[id] -= 1
	save_game()
	return true


func weapon_damage() -> int:
	return roundi((item("weapon").damage + int(_upgrade_bonus("weapon")) + DAMAGE_PER_LEVEL * (level - 1)) * (1.0 + bonus("damage_bonus")))


## Hits the shield soaks up per day. Two-handed weapons leave no hand for it.
func guard() -> int:
	return 0 if item("weapon").get("two_handed", false) or item("shield").is_empty() else item("shield").guard + int(_upgrade_bonus("shield"))


## The share of damage stopped by all he wears.
func protection() -> float:
	var upgrades := 0.0
	for place: String in ["armor", "helmet", "gloves", "boots"]:
		if not worn[place].is_empty():
			upgrades += _upgrade_bonus(place)
	return minf(bonus("protection") + upgrades, MOST_PROTECTION)


func _upgrade_bonus(slot: String) -> float:
	return Items.UPGRADES[slot].adds * worn[slot].plus


# --- The blacksmith's trade --------------------------------------------------

## Depends on the blacksmith's level. Shields take fewer.
func most_upgrades(id: String) -> int:
	return smith_upgrades(id, town.best_level("blacksmith")) + (1 if town.knows("forge") else 0)


func smith_upgrades(id: String, smith_level: int) -> int:
	var most: int = TownLayout.at_level("blacksmith", smith_level, "upgrades")
	return mini(most, maxi(smith_level, 1)) if Items.ALL[id].slot == "shield" else most


## A stack here is one the hero wears or carries, so what is done to it lasts.
func upgrade_cost(it: Dictionary) -> int:
	return Items.UPGRADES[Items.ALL[it.id].slot].cost * (it.plus + 1)


## The first upgrade takes none.
func upgrade_ore(it: Dictionary) -> int:
	return it.plus


func can_upgrade(it: Dictionary) -> bool:
	return it.plus < most_upgrades(it.id) and _why_not_pay(upgrade_cost(it), upgrade_ore(it)) == ""


func upgrade(it: Dictionary) -> bool:
	if not can_upgrade(it):
		return false
	_hand_over_ore(upgrade_ore(it) - ore)
	money -= upgrade_cost(it)
	ore -= upgrade_ore(it)
	it.plus += 1
	save_game()
	gear_changed.emit()
	return true


## Sells the blacksmith up to n of the ore he carries. Returns how many went.
func sell_ore(n: int) -> int:
	var sold := _hand_over_ore(n)
	save_game()
	return sold


func _hand_over_ore(n: int) -> int:
	var sold := 0
	while sold < n and pack.remove("iron"):
		found_this_run.erase("iron")
		sold += 1
	ore += sold
	money += sold * Items.worth("iron")
	return sold


## Work that takes more ore than the blacksmith has uses what the hero carries. He is paid for that first, as when he sells it.
func _why_not_pay(cost: int, ore_needed: int) -> String:
	var short := maxi(ore_needed - ore, 0)
	if short > pack.count("iron"):
		return "Needs %d more ore" % (short - pack.count("iron"))
	if money + short * Items.worth("iron") < cost:
		return "Costs %s" % Money.text(cost)
	return ""


## Why the blacksmith can't make something now, or "".
func why_not_make(id: String) -> String:
	var made: Dictionary = Items.MADE[id]
	if town.best_level("blacksmith") < made.level:
		return "Needs a level %d smith" % made.level
	return _why_not_pay(made.cost, made.ore)


## Has the blacksmith make something. False if he can't, or if it is too heavy to carry.
func make(id: String) -> bool:
	if why_not_make(id) != "":
		return false
	var handed := _hand_over_ore(Items.MADE[id].ore - ore)
	if not gain_item(id):
		pack.add("iron", handed)
		ore -= handed
		money -= handed * Items.worth("iron")
		return false
	found_this_run.erase(id)
	ore -= Items.MADE[id].ore
	money -= Items.MADE[id].cost
	save_game()
	return true


## The weapons the blacksmith always has ready, cheapest first. How good they get depends on his level: see why_not_buy.
func smith_sells() -> Array:
	var out := Items.ALL.keys().filter(func(id: String): return Items.ALL[id].slot == "weapon" and Items.ALL[id].tier > 0 and not Items.ALL[id].has("never_sold"))
	out.sort_custom(func(a: String, b: String): return Items.cost(a) < Items.cost(b))
	return out


## Why he can't buy a weapon from the blacksmith now, or "".
func why_not_buy(id: String) -> String:
	if town.best_level("blacksmith") < Items.ALL[id].tier:
		return "Needs a level %d smith" % Items.ALL[id].tier
	return "Costs %s" % Money.text(Items.cost(id)) if money < Items.cost(id) else ""


## Buys a weapon from the blacksmith. False if he can't, or if it is too heavy to carry.
func buy_weapon(id: String) -> bool:
	if why_not_buy(id) != "" or not gain_item(id):
		return false
	found_this_run.erase(id)
	money -= Items.cost(id)
	save_game()
	return true


func can_sell(it: Dictionary) -> bool:
	return Items.worth(it.id, it.plus) > 0


func sell(it: Dictionary) -> void:
	if not can_sell(it):
		return
	money += Items.worth(it.id, it.plus)
	for stash: Stash in [pack, treasury]:
		for i in stash.slots.size():
			if is_same(stash.slots[i], it):
				stash.take(i, 1)
				break
	_take_from_someone(is_same.bind(it))
	save_game()
	gear_changed.emit()


# --- What he wears and carries -----------------------------------------------

func pack_weight() -> int:
	return PACK_WEIGHT + PACK_WEIGHT_PER_LEVEL * (level - 1)


func owns(id: String) -> bool:
	return pack.count(id) > 0 or worn.values().any(func(it: Dictionary): return it.get("id", "") == id)


## Everything he has with him that can be worn, worn ones first.
func gear() -> Array:
	return _only_gear(worn.values() + pack.slots)


## The same, and then what his allies have on.
func everyones_gear() -> Array:
	return gear() + _only_gear(allies.values().reduce(func(sum: Array, them: Dictionary): return sum + them.worn.values(), []))


## All that, and what he has put in the treasury. The blacksmith can work on any of it.
func all_gear() -> Array:
	return everyones_gear() + _only_gear(treasury.slots)


func _only_gear(stacks: Array) -> Array:
	return stacks.filter(func(it: Dictionary): return not it.is_empty() and Items.is_gear(it.id))


## Place -> stack for the hero, or for an ally.
func worn_by(who := "") -> Dictionary:
	return worn if who == "" else allies[who].worn


## Whether the hero's level has opened a place yet.
func is_open(place: String) -> bool:
	return level >= Items.PLACES[place]


## Where someone would put on a piece of gear: a place that is free, or else the first of its kind.
func place_for(id: String, who := "") -> String:
	var places := worn_by(who).keys().filter(func(place: String): return Items.kind_of(place) == Items.ALL[id].slot and (who != "" or is_open(place)))
	for place: String in places:
		if worn_by(who)[place].is_empty():
			return place
	return "" if places.is_empty() else places[0]


## A second charm of the same kind would do nothing, so he can't wear one beside the first.
func _wears_another(id: String, place: String) -> bool:
	return Items.ALL[id].slot == "charm" and worn.keys().any(func(other: String): return other != place and worn[other].get("id", "") == id)


## What a charm does for everyone, when the hero or anyone with him wears one. A second of the same adds nothing.
func charm_bonus(what: String) -> float:
	var best := bonus(what)
	for id: String in company:
		if not Allies.is_down(id):
			best = maxf(best, Allies.bonus(id, what))
	return best


## Puts what is in a slot of the pack on the hero, or on an ally. What they had on goes there instead. It
## goes where it fits best if no place is named. Returns why not, or "".
func wear(i: int, who := "", place := "") -> String:
	var it := pack.slots[i]
	if it.is_empty():
		return ""
	if not Items.is_gear(it.id):
		return "He can't wear that." if who == "" else "%s has no use for that." % Adventurers.ALL[who].name
	var why := Allies.why_not_wear(who, it.id) if who != "" else ("" if Items.is_for_hero(it.id) else "Only a ranger can use that.")
	if why != "":
		return why
	var has := worn_by(who)
	if place == "":
		place = place_for(it.id, who)
	if Items.kind_of(place) != Items.ALL[it.id].slot:
		return "That doesn't go there."
	if who == "" and not is_open(place):
		return "That place for a charm opens at level %d." % Items.PLACES[place]
	if who == "" and _wears_another(it.id, place):
		return "He wears one of those already, and a second would do nothing."
	if not pack.can_swap(has[place], it):
		return "The %s is too heavy to carry with the rest." % Items.info(has[place].id).name.to_lower()
	pack.slots[i] = has[place]
	has[place] = it
	_gear_changed()
	return ""


## Puts what the hero or an ally wears into a slot of the pack, or wherever there is room. Returns why not, or "".
func take_off(place: String, i := -1, who := "") -> String:
	var has := worn_by(who)
	var it: Dictionary = has[place]
	if it.is_empty():
		return ""
	if i >= 0 and not pack.slots[i].is_empty():
		var other := pack.slots[i]
		return wear(i, who, place) if Items.is_gear(other.id) and Items.ALL[other.id].slot == Items.kind_of(place) else "Something is already there."
	if place == "weapon" and who == "":
		return "He won't go bare-handed. Drag another weapon here instead."
	if pack.can_bear(it.id) == 0:
		return "That is too heavy to carry with the rest."
	if i >= 0:
		pack.slots[i] = it
	elif pack.add(it.id, 1, it.plus) == 0:
		return "His pack is full."
	has[place] = {}
	_gear_changed()
	return ""


## Wears something from the pack by name.
func equip(id: String) -> void:
	if pack.find(id) >= 0:
		wear(pack.find(id))


func _gear_changed() -> void:
	if phase == "town":
		save_game()
	gear_changed.emit()


## Gives him an item found on this trip. Gear goes straight on if he has nothing there, or only the first dagger.
## False if he can't carry it.
func gain_item(id: String, plus := 0) -> bool:
	var place := place_for(id) if Items.is_for_hero(id) else ""
	if place != "" and (worn[place].is_empty() or worn[place].id == Items.STARTING_WEAPON) and not _wears_another(id, place) and pack.can_swap(worn[place], {}):
		var old: Dictionary = worn[place]
		worn[place] = Stash.stack(id, 1, plus)
		if not old.is_empty() and pack.add(old.id, 1, old.plus) == 0:
			worn[place] = old
			return false
	elif pack.add(id, 1, plus) == 0:
		return false
	found_this_run.append(id)
	gear_changed.emit()
	return true


func potion_count(id := "potion") -> int:
	return pack.count(id)


## False if he can't carry it.
func add_potion(id := "potion") -> bool:
	return pack.add(id) == 1


func take_potion(id := "potion") -> bool:
	return pack.remove(id)


## Dying costs him what he found on this trip, wherever he has put it since, or whoever he has given it to.
func _lose_finds() -> void:
	for id: String in found_this_run:
		if not pack.remove(id):
			_take_from_someone(func(it: Dictionary): return it.get("id", "") == id)
	gear_changed.emit()


## Takes the first thing like this that the hero or an ally has on.
func _take_from_someone(is_it: Callable) -> void:
	for who: String in [""] + allies.keys():
		for slot: String in worn_by(who):
			if is_it.call(worn_by(who)[slot]):
				if who == "":
					_bare(slot)
				else:
					allies[who].worn[slot] = {}
				return


## Empties what he wears in a slot. He is never without a weapon: he draws another, or finds his old dagger.
func _bare(slot: String) -> void:
	worn[slot] = {}
	if slot != "weapon":
		return
	var spare := pack.find(Items.STARTING_WEAPON)
	if spare < 0:
		spare = pack.slots.find_custom(func(it: Dictionary): return not it.is_empty() and Items.is_for_hero(it.id) and Items.ALL[it.id].slot == "weapon")
	if spare < 0:
		worn[slot] = Stash.stack(Items.STARTING_WEAPON)
		return
	worn[slot] = pack.slots[spare]
	pack.slots[spare] = {}


# --- Special rooms -----------------------------------------------------------

## Everyone drinks one round. What it does lasts until he sleeps. Whoever is down stays down.
func drink_brew(brew: String) -> void:
	var down := allies.keys().filter(Allies.is_down)
	today.brew = brew
	for id: String in down:
		today.ally_wounds[id] = Allies.hitpoints(id)
	gear_changed.emit()


## An ally who fell is locked up until the hero comes for them, today or another day. Somebody else can take their place.
func capture(id: String) -> void:
	today.ally_wounds[id] = Allies.hitpoints(id)
	company.erase(id)
	captives.append(id)


## Lets someone out. True if there is room for them to come along.
func free_captive(id: String) -> bool:
	captives.erase(id)
	if Allies.is_down(id):
		today.ally_wounds[id] = roundi(Allies.hitpoints(id) * (1.0 - Rooms.FREED_WITH))
	if company.size() >= Allies.most(level):
		return false
	company.append(id)
	return true


## Without a prison in the dungeon nobody can be kept there.
func _let_captives_go() -> void:
	if captives.is_empty() or dungeon.has_room(Rooms.PRISON):
		return
	town_message += "\nWith the prison gone, %s found the way home." % " and ".join(captives.map(func(id: String): return Adventurers.ALL[id].name))
	captives = []


## Everything that can be placed in the dungeon now, and then every item that can turn up in its chests.
func known_to_dungeon() -> Array:
	return (DungeonLayout.MONSTERS.keys() + [DungeonLayout.CHEST, DungeonLayout.DOOR, DungeonLayout.STAIRS_DOWN, DungeonLayout.STAIRS_UP] + Traps.ALL.keys() + Rooms.ALL.keys()).filter(is_unlocked) + offered.keys().map(func(id): return String(id))


## What the dungeon has learned since this was last asked, for the dream to announce.
func new_to_dungeon() -> Array:
	var new := known_to_dungeon().filter(func(id: String): return not id in announced)
	announced.append_array(new)
	return new


## Gives something to the dungeon. From now on it can turn up there. Returns the Reverie it brought.
func sacrifice(id: String, n := 1) -> int:
	offered[id] = int(offered.get(id, 0)) + n
	for each in n:
		found_this_run.erase(id)
	var gives := sacrifice_reverie(id) * n
	reverie += gives
	return gives


## What the altar gives for one.
func sacrifice_reverie(id: String) -> int:
	return Items.SACRIFICES[id] + (SHRINE_REVERIE if town.knows("shrine") else 0)


## What a beaten monster drops: a piece of its gear by chance, or "". A boss always drops one, if it has any. A pack shares one chance.
func roll_drop(kind: String, rng: RandomNumberGenerator) -> String:
	var it: Dictionary = DungeonLayout.MONSTERS[kind]
	if it.drops.is_empty() or not it.get("boss", false) and rng.randf() >= drop_chance / it.get("pack", 1):
		return ""
	return it.drops[rng.randi() % it.drops.size()]


## The first boss beaten in his own dungeon makes iron ore turn up in it. Returns what to tell him, or "".
func learn_iron() -> String:
	if offered.has("iron"):
		return ""
	offered.iron = 1
	return "Iron ore can turn up in the dungeon's chests from now on."


func _start_run() -> void:
	found_this_run = []
	dungeon_level = 1
	carried = 0
	came_by = NO_STAIRS


## The name of a dungeon tile in `today`.
static func tile_key(tile: Vector2i, number: int) -> String:
	return ("" if number == 1 else "%d:" % number) + "%d,%d" % [tile.x, tile.y]


# --- The bank ----------------------------------------------------------------

func deposit(amount: int) -> void:
	var moved := clampi(amount, 0, money)
	money -= moved
	banked += moved
	save_game()


func withdraw(amount: int) -> void:
	var moved := clampi(amount, 0, banked)
	banked -= moved
	money += moved
	save_game()


## What the bank will add tonight.
func interest() -> int:
	return mini(banked * INTEREST_PERCENT / 100, MOST_INTEREST) if town.is_working("bank") else 0


# --- The loop: dream -> town, in and out of the dungeon -> dream -------------------------------

func _reset() -> void:
	day = 1
	money = 0
	banked = 0
	reverie = FIRST_NIGHT_REVERIE
	level = 1
	xp = 0
	dungeon = Dungeon.new()
	town = TownLayout.new()
	worn = {}
	for place: String in Items.PLACES:
		worn[place] = {}
	worn.weapon = Stash.stack(Items.STARTING_WEAPON)
	pack.clear()
	treasury.clear()
	shelves.clear()
	store_opened = false
	ore = 0
	offered = {}
	trap_xp = 0
	goblin_wins = 0
	slain = 0
	bosses_beaten = []
	deaths = 0
	saw_fire = false
	laura_home = false
	heard_of_gold = false
	tales = []
	quests_won = []
	unlocked = Valley.START.duplicate()
	laura_up = false
	beat_own_boss = false
	met_edric = false
	friends = {}
	allies = {}
	company = []
	captives = []
	hoard = 0
	brewed = {}
	mushrooms_sold = 0
	town_message = ""
	news = []
	announced = []
	hero_died = false
	inside = ""
	from_cave = false
	from_south = false
	from_bridge = false
	today = FRESH_DAY.duplicate(true)
	_start_run()


## The game in play is kept among the saves.
func new_game() -> void:
	Saves.keep("left")
	_reset()
	_enter("dream", "The first night\n\nYou fall asleep in a mountain cave,\nand dream that you are a dungeon.")


func continue_game() -> void:
	if load_game():
		_enter(phase, "")


## Carries on from one of the other saves. The game in play is kept among them.
func load_from(path: String) -> bool:
	if _changing:
		return true
	if not load_game(path):
		return false
	Saves.keep("left")
	_enter(phase, "")
	return true


## Carries on from a ready-made start. See story_starts.gd.
func start_from(number: int) -> void:
	if _changing:
		return
	Saves.keep("left")
	StoryStarts.begin(number)
	_enter("town", "")


func wake_up() -> void:
	hero_died = false
	from_cave = false
	from_south = false
	from_bridge = false
	town_message = "Morning. The cave to the north is deeper than it was last night." + town_message
	_let_captives_go()
	if edric_is_coming():
		save_game() # Still as the end of the dream, as for the lord.
		change_scene("res://scenes/edric.tscn", "You wake.")
	elif gold_is_missing():
		save_game()
		change_scene("res://scenes/gold.tscn", "You wake.")
	elif goblins_are_coming():
		save_game()
		change_scene("res://scenes/act_2.tscn", "You wake.")
	elif tobin_is_coming():
		save_game()
		change_scene("res://scenes/turnip.tscn", "You wake.")
	elif lord_is_coming():
		save_game() # Still as the end of the dream, so that loading it brings the lord.
		change_scene("res://scenes/lord.tscn", "You wake.")
	elif Valley.next_tale() != "":
		save_game()
		change_scene("res://scenes/%s.tscn" % Valley.QUESTS[Valley.next_tale()].tale, "You wake.")
	else:
		_enter("town", "You wake.")
	Saves.keep("morning")


## Edric comes once, when the hero is back from the dungeon where he first beat a boss. If that was missed, as in an older
## save, he comes in the morning.
func edric_is_coming() -> bool:
	return beat_own_boss and not met_edric


func welcome_edric() -> void:
	met_edric = true
	town.smith_came = true
	town_message += "\nThe iron mines are open to you. Press %s to go to the valley." % Ui.key("valley")
	_enter("town", "")


## The town's gold is stolen some night after the iron mines are won. The news comes from a guest at the tavern.
func gold_is_missing() -> bool:
	return "iron_mines" in quests_won and not heard_of_gold and town.has_open("tavern")


func hear_of_hoard() -> void:
	heard_of_gold = true
	laura_up = true
	town_message += "\nThe Bone King's Hoard is open to you. Press %s to go to the valley." % Ui.key("valley")
	_enter("town", "")


## Out of the dungeon and into the town, with any cutscene that is due on the way.
func _come_back(words: String) -> void:
	if edric_is_coming():
		phase = "town"
		save_game()
		change_scene("res://scenes/edric.tscn", words)
	elif goblins_are_coming():
		phase = "town"
		save_game()
		change_scene("res://scenes/act_2.tscn", words)
	else:
		_enter("town", words)


## The lord comes once, on the morning after there is an open inn and a boss in the dungeon. In the story that is after
## the town has its gold back.
func lord_is_coming() -> bool:
	return not town.lord_visited and "bone_hoard" in quests_won and town.has_open("inn") and layout.things.values().any(DungeonLayout.is_boss)


func see_off_lord() -> void:
	town.lord_visited = true
	laura_up = true
	town_message += "\nTorches burn beyond the bridge. Lord Goldworth's men are waiting there: cross it when you are ready to fight."
	_enter("town", "")


## The second act begins when he is back from beating the Hollow King in his own dungeon, or the next morning.
func goblins_are_coming() -> bool:
	return Valley.OPENS_STAIRS in bosses_beaten and not town.goblins_came


## After the page that opens the act.
func hear_drums() -> void:
	change_scene("res://scenes/drums.tscn")


func meet_wren() -> void:
	town.goblins_came = true
	town_message += "\nYour house can become a manor now. Choose Upgrade while building."
	_enter("town", "")


## Tobin comes to the tavern some morning after the second act has begun.
func tobin_is_coming() -> bool:
	return town.goblins_came and not town.tobin_came and town.has_open("tavern")


func meet_tobin() -> void:
	town.tobin_came = true
	town_message += "\nThe Goblin Lord's hall is open to you. Press %s to go to the valley." % Ui.key("valley")
	_enter("town", "")


## After a story that opens a quest.
func hear_tale() -> void:
	var quest: Dictionary = Valley.QUESTS[Valley.next_tale()]
	tales.append(quest.tale)
	if quest.get("laura_sleeps", false):
		laura_up = false
	town_message += "\n%s: press %s to go to the valley." % [quest.name, Ui.key("valley")]
	_enter("town", "")


## Why the hero can't go into the dungeon now, or "".
func why_not_enter() -> String:
	return "The dungeon has beaten you once today. Sleep before you try again." if today.fell else ""


func enter_dungeon() -> void:
	_start_run()
	today.visits += 1
	_enter("crawl", "")


## Up or down to another level, with what he carries so far. As with everything in the dungeon, nothing is saved until he is out.
func take_stairs(tile: Vector2i, stairs: String, with_money: int) -> void:
	dungeon_level = Dungeon.beyond(stairs, dungeon_level)
	came_by = tile
	carried = with_money
	change_scene("res://scenes/crawl.tscn", "You climb %s to %s." % ["down" if stairs == DungeonLayout.STAIRS_DOWN else "up", Dungeon.name_of(dungeon_level)])


func return_with_money(amount: int) -> void:
	from_cave = true
	from_south = false
	from_bridge = false
	money += amount
	hero_died = false
	town_message = "You made it out with %s." % Money.text(amount) if amount > 0 else "You made it out, but with empty pockets."
	if not found_this_run.is_empty():
		var names := found_this_run.map(func(id: String): return Items.info(id).name)
		town_message += "\nFound: %s" % ", ".join(names)
	_start_run()
	_come_back("")


func die_in_dungeon(lost: int) -> void:
	from_cave = false
	from_south = false
	from_bridge = false
	today.fell = true
	hero_died = true
	deaths += 1
	town_message = "You wake by the fire, aching."
	if lost > 0 or not found_this_run.is_empty():
		town_message += " Everything you found is gone."
	_lose_finds()
	_start_run()
	_come_back("The dungeon takes you...")


func sleep() -> void:
	day += 1
	unlock(Valley.SECOND_NIGHT)
	today = FRESH_DAY.duplicate(true)
	town_message = ""
	news = []
	var earned := interest()
	banked += earned
	money += town.new_day()
	for p: Dictionary in town.arrived:
		_tell("person", p.id, "A new townsperson has arrived", Townsfolk.introduction(p))
	for key: String in town.finished:
		_tell("building", TownLayout.kind_of(key), "The builders have finished", town.called(key))
	var sales := GeneralStore.open_day(town, shelves, level, _rng)
	if not sales.is_empty():
		_tell("building", "store", "Trade at the general store", "\n".join(sales))
	if earned > 0:
		_tell("building", "bank", "Interest from the bank", "%s added to your savings" % Money.text(earned))
	reverie += NIGHTLY_REVERIE
	_enter("dream", "Night falls, and the dungeon dreams.\n\n+%d %s" % [NIGHTLY_REVERIE, REVERIE])


## Adds a line to the morning news. The picture is of a building of some kind, or of the person with an id.
func _tell(picture: String, id: Variant, title: String, words: String) -> void:
	news.append({"picture": picture, "id": id, "title": title, "words": words})


# --- What he can dream of ----------------------------------------------------

func is_unlocked(kind: String) -> bool:
	return kind in unlocked


func unlock(kinds: Array) -> void:
	for kind: String in kinds:
		if not kind in unlocked:
			unlocked.append(kind)


## The Hollow King's fall opens the way down. Returns what to tell him, or "".
func learn_stairs() -> String:
	if not Valley.OPENS_STAIRS in bosses_beaten or is_unlocked(DungeonLayout.STAIRS_DOWN):
		return ""
	unlock(Valley.SECOND_LEVEL)
	return "You can dream stairs now, down to a second level."


## Every goblin level he beats shows him more of their traps. Returns what to tell him, or "".
func beat_goblin_level() -> String:
	var known := Traps.brought_by(goblin_wins)
	goblin_wins += 1
	var new := Traps.brought_by(goblin_wins).filter(func(kind: String): return not kind in known)
	unlock(new)
	if new.is_empty():
		return ""
	return "Goblin traps you can dream of now: %s." % ", ".join(new.map(func(kind: String): return Traps.ALL[kind].name.to_lower()))


## Clearing his own second level is beating one, once a day, if enough lived there. Returns what to tell him, or "".
func clear_second_level() -> String:
	if today.beat_goblins or dungeon.level(2).monster_count() < Traps.GOBLIN_LEVEL_HOLDS:
		return ""
	today.beat_goblins = true
	return beat_goblin_level()


## Saves from before the quests could place nearly everything. What such a save has in its dungeon, or has beaten there,
## it can still place. The rest comes with the quests.
func _recall_unlocked(data: Dictionary) -> void:
	if data.has("unlocked"):
		unlocked = data.unlocked
		quests_won = data.quests_won
		for quest: String in quests_won:
			unlock(Valley.QUESTS[quest].unlocks) # A quest may bring more than when he won it.
		if day > 1:
			unlock(Valley.SECOND_NIGHT)
		if is_unlocked(DungeonLayout.STAIRS_DOWN):
			unlock(Valley.SECOND_LEVEL)
		unlock(Traps.brought_by(goblin_wins))
		heard_of_gold = data.heard_of_gold
		tales = data.get("tales", [])
		return
	if day > 1:
		unlock(Valley.SECOND_NIGHT)
	if data.get("laura_home", false):
		quests_won.append("burning_town")
		unlock(Valley.QUESTS.burning_town.unlocks)
	if data.get("town", {}).get("lord_visited", false): # It once took no more than his visit.
		for quest: String in ["raid", "crypt", "hollow_throne"]:
			unlock(Valley.QUESTS[quest].unlocks)
	var known: Array = data.get("absorbed", []) + data.get("bosses_beaten", []).filter(func(kind: String): return kind != "cinderbone")
	if int(data.version) >= 3: # Before that, dungeons were made of rooms.
		known += data.dungeon.things.map(func(thing: Array): return thing[2])
	unlock(known.filter(func(kind: String): return DungeonLayout.MONSTERS.has(kind) or kind in Valley.SECOND_NIGHT))


# --- The valley --------------------------------------------------------------


## The way there is known once he has seen the town burning.
func valley_is_open() -> bool:
	return saw_fire or burning_town_is_beaten()


func go_to_valley(quest: String) -> void:
	if quest == "burning_town":
		go_to_burning_town()
		return
	_start_run()
	save_game()
	change_scene(Valley.QUESTS[quest].scene, "They came at nightfall." if quest == "raid" else "")


## Whether Lord Goldworth's men still hold the far end of the bridge.
func raid_is_on() -> bool:
	return "raid" in Valley.open_quests()


## Brings him home with whatever it pays. From now on he can dream what it unlocks.
func win_quest(id: String) -> void:
	var quest: Dictionary = Valley.QUESTS[id]
	if not id in quests_won:
		quests_won.append(id)
		unlock(quest.unlocks)
		money += quest.get("pays", 0)
		ore += quest.get("ore", 0)
		if quest.has("pays"):
			town_message = quest.thanks % Money.text(quest.pays)
		if quest.has("brings"): # Something the town has been waiting for.
			town.set(quest.brings, true)
		if quest.has("ore"):
			town_message = "You bring %d iron ore home for the blacksmith." % quest.ore
		if quest.has("joins"):
			Allies.welcome(quest.joins)
			town_message += "\n%s has joined the adventurers guild%s." % [Adventurers.ALL[quest.joins].name, " and comes with you" if quest.joins in company else ""]
		if quest.has("befriends") and not Allies.is_recruited(quest.befriends):
			Allies.welcome(quest.befriends)
			town_message += "\n%s has joined the adventurers guild." % Adventurers.ALL[quest.befriends].name
		town_message = (town_message + "\n" + learn_stairs()).strip_edges()
		if quest.get("goblins", false):
			town_message = (town_message + "\n" + beat_goblin_level()).strip_edges()
		if quest.has("ends_with"):
			from_cave = false
			from_south = true
			from_bridge = false
			hero_died = false
			phase = "town"
			save_game() # Closing the game during the comic loses nothing but the comic.
			change_scene("res://scenes/%s.tscn" % quest.ends_with)
			return
	return_from_valley(false, id)


## After the comic that ends a quest. The Hollow King's fall also ends the first act.
func finish_quest() -> void:
	if goblins_are_coming():
		change_scene("res://scenes/act_2.tscn")
	else:
		_enter("town", "")


## He comes back as fit as he went, and can try again as often as he likes.
func return_from_valley(beaten_back := false, quest := "") -> void:
	from_cave = false
	from_south = quest != "raid"
	from_bridge = quest == "raid"
	hero_died = false
	if beaten_back:
		town_message = "You were beaten back. Try again when you are ready."
	_enter("town", "")


# --- The burning town, down the path to the south ----------------------------

func south_path_is_open() -> bool:
	return burning_town_is_beaten() or (town.level_of("house") > 0 and level >= SOUTH_PATH_LEVEL)


func burning_town_is_beaten() -> bool:
	return "cinderbone" in bosses_beaten


## The first time, a cutscene leads there. If the boss is already beaten, only the end of the story is left to see.
func go_to_burning_town() -> void:
	_start_run()
	save_game()
	if burning_town_is_beaten():
		rescue_laura()
	elif saw_fire:
		enter_burning_town()
	else:
		change_scene("res://scenes/burning_intro.tscn")


func enter_burning_town() -> void:
	saw_fire = true
	change_scene("res://scenes/burning_town.tscn")


## The cutscene after Cinderbone falls.
func rescue_laura() -> void:
	save_game()
	change_scene("res://scenes/rescue.tscn")


func bring_laura_home() -> void:
	laura_home = true
	town.laura_saved = true
	win_quest("burning_town")


func go_inside(building: String) -> void:
	inside = building
	from_cave = false
	from_south = false
	from_bridge = false
	hero_died = false # He is up and about, so he shouldn't wake sore by the fire again.
	save_game()
	change_scene("res://scenes/interior.tscn")


func go_outside() -> void:
	save_game()
	change_scene("res://scenes/town.tscn")


func _enter(next_phase: String, words: String) -> void:
	if _changing:
		return
	inside = ""
	phase = next_phase
	save_game()
	change_scene("res://scenes/%s.tscn" % next_phase, words)


func change_scene(path: String, words := "") -> void:
	if _changing:
		return
	_changing = true
	_fade_label.text = words
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween().set_ignore_time_scale()
	tween.tween_property(_fade, "modulate:a", 1.0, 0.5)
	if words != "":
		tween.tween_interval(1.0 + words.length() * 0.02)
	await tween.finished
	Engine.time_scale = 1.0
	set_paused(false)
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	_changing = false
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.6)


func is_changing() -> bool:
	return _changing


# --- Saving ------------------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return false
	return file.store_string(JSON.stringify({
		"version": SAVE_VERSION, "saved_at": Time.get_datetime_dict_from_system(), "phase": phase, "day": day, "money": money, "banked": banked, "reverie": reverie,
		"level": level, "xp": xp, "dungeon": layout.to_data(), "deeper": dungeon.deeper_data(), "town": town.to_data(),
		"worn": worn, "pack": pack.to_data(), "treasury": treasury.to_data(), "shelves": shelves.to_data(),
		"store_opened": store_opened, "ore": ore, "trap_xp": trap_xp, "goblin_wins": goblin_wins, "offered": offered,
		"slain": slain, "bosses_beaten": bosses_beaten, "deaths": deaths, "today": today,
		"friends": friends, "saw_fire": saw_fire, "laura_home": laura_home, "laura_up": laura_up,
		"unlocked": unlocked, "quests_won": quests_won, "heard_of_gold": heard_of_gold, "tales": tales,
		"beat_own_boss": beat_own_boss, "met_edric": met_edric,
		"allies": allies, "company": company, "captives": captives, "hoard": hoard, "brewed": brewed, "mushrooms_sold": mushrooms_sold, "news": news, "announced": announced,
	}))


func load_game(path := save_path) -> bool:
	var data := Saves.read(path)
	if not data.get("phase") in ["dream", "crawl", "town"]:
		return false
	_reset()
	day = int(data.day)
	_recall_unlocked(data)
	if not data.has("money"):
		_count_in_copper(data)
	money = int(data.money)
	banked = int(data.get("banked", 0))
	trap_xp = int(data.get("trap_xp", 0))
	goblin_wins = int(data.get("goblin_wins", 0))
	if int(data.version) < 2:
		# The first version had a square-grid dungeon and a fixed house plot. Neither fits the
		# new maps, so pay the house back and start both afresh.
		money += TownLayout.BUILDINGS.house.cost if data.house_built else 0
		phase = "dream"
		return true
	phase = data.phase
	town = TownLayout.from_data(data.town)
	money += town.refund
	if town.refund > 0:
		town_message = "The campfire is closer to the dungeon now. What no longer fit was cleared, and you got %s back." % Money.text(town.refund)
	if data.has("pack"):
		_load_items(data)
	else:
		_pack_old_gear(data)
	for id: String in data.get("friends", {}):
		friends[id] = {"heard": int(data.friends[id].heard), "day": int(data.friends[id].day)}
	slain = int(data.slain)
	deaths = int(data.deaths)
	if int(data.version) < 3:
		# The second version had rooms, which tunnels can't be made from. Pay back any rooms bought.
		reverie = FIRST_NIGHT_REVERIE + int(data.reverie) + 15 * (int(data.room_limit) - 3)
		phase = "dream"
		return true
	reverie = int(data.reverie)
	level = int(data.level)
	xp = int(data.xp)
	if int(data.version) < 4:
		layout = DungeonLayout.from_data(data.dungeon, VERSION_3_MOUTH)
		return true
	bosses_beaten = data.bosses_beaten
	if _is_from_before_absorbing(data) and bosses_beaten.any(func(kind: String): return kind != "cinderbone"): # That one may have fallen in the burning town.
		offered.iron = 1
	saw_fire = data.get("saw_fire", false)
	laura_home = data.get("laura_home", false)
	laura_up = data.get("laura_up", town.lord_visited) # She stands beside him when the lord comes.
	# Older saves only have the list, where Cinderbone may be the one from the burning town.
	beat_own_boss = data.get("beat_own_boss", bosses_beaten.any(func(kind: String): return kind != "cinderbone"))
	met_edric = data.get("met_edric", false)
	allies = Allies.from_data(data.get("allies", {}), level)
	company = data.get("company", []).filter(func(id: String): return allies.has(id)).slice(0, Allies.most(level))
	captives = data.get("captives", []).filter(func(id: String): return allies.has(id) and not id in company)
	hoard = int(data.get("hoard", 0))
	mushrooms_sold = int(data.get("mushrooms_sold", 0))
	for id: String in data.get("brewed", {}):
		brewed[id] = int(data.brewed[id])
	town.laura_saved = laura_home
	town.smith_came = met_edric
	today.merge(data.get("today", {}), true)
	dungeon = Dungeon.from_data(data.dungeon, data.get("deeper", []))
	learn_stairs() # For whoever beat that boss before there were any.
	news = data.get("news", [])
	announced = data.get("announced", known_to_dungeon()) # Whoever plays an older save knows what they have.
	return true


func _load_items(data: Dictionary) -> void:
	for place: String in worn:
		var it: Dictionary = data.worn.get(place, {})
		if not it.is_empty() and Items.exists(it.id):
			# Swift boots were once a charm.
			worn[place if Items.kind_of(place) == Items.ALL[it.id].slot else Items.ALL[it.id].slot] = Stash.stack(it.id, 1, int(it.plus))
	pack.fill(data.pack)
	treasury.fill(data.treasury)
	shelves.fill(data.shelves)
	store_opened = data.store_opened
	ore = int(data.get("ore", 0))
	offered = {}
	for id: String in data.offered:
		offered[id] = int(data.offered[id])
	if _is_from_before_absorbing(data):
		# The dungeon once knew these from the start.
		for id: String in ["sword", "round_shield", "leather"]:
			offered[id] = int(offered.get(id, 0)) - 1
			if offered[id] <= 0:
				offered.erase(id)


## For a while the dungeon absorbed gear from the monsters beaten in it, and saves listed which. What it learned that
## way it still knows.
static func _is_from_before_absorbing(data: Dictionary) -> bool:
	return int(data.version) < 6 and not data.has("absorbed")


## Before there was a pack, he owned one of each thing at most, and it could all turn up in the dungeon without being
## offered. What he had already found there still can.
func _pack_old_gear(data: Dictionary) -> void:
	for id: String in data.gear:
		var it := Stash.stack(id, 1, int(data.sharpened.get(id, 0)))
		var slot: String = Items.ALL[id].slot
		if data.equipped.values().has(id):
			worn[slot] = it
		else:
			pack.slots[pack.slots.find({})] = it # However heavy it all is.
		if id != Items.STARTING_WEAPON:
			offered[id] = maxi(offered.get(id, 0), 1)
	var had: Dictionary = data.potions if data.potions is Dictionary else {"potion": data.potions} # There was once only one kind.
	for id: String in had:
		if int(had[id]) > 0:
			pack.slots[pack.slots.find({})] = Stash.stack(id, int(had[id]))


## Older saves count in whole gold. Everything costs as many times more as they get now, so they buy what they did.
func _count_in_copper(data: Dictionary) -> void:
	data.money = int(data.gold) * Money.OLD_GOLD
	var paid: Dictionary = data.get("town", {}).get("paid", {})
	for key: String in paid:
		paid[key] = int(paid[key]) * Money.OLD_GOLD
	var was: Dictionary = data.get("today", {})
	was.chest_coins = int(was.get("chest_gold", 0)) * Money.OLD_GOLD
	was.erase("chest_gold")


# --- Pausing -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _changing:
		return
	var scene := get_tree().current_scene
	var page := "Skills" if event.is_action_pressed("skills") else ("Gear" if event.is_action_pressed("sheet") else "")
	if page != "" and scene != null and scene.name in ["Crawl", "BurningTown", "Raid", "Town", "Interior"] and not get_tree().paused:
		sheet.open(page)
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("pause"):
		return
	# In the dream, a gamepad's Start button wakes up instead.
	if scene == null or scene.name == "Title" or (scene.name == "Dream" and event is InputEventJoypadButton):
		return
	set_paused(not get_tree().paused)
	get_viewport().set_input_as_handled()


func set_paused(on: bool) -> void:
	get_tree().paused = on
	sheet.visible = false
	saves.visible = false
	_pause_menu.visible = on
	if on:
		# In the dungeon and the cutscenes there is nothing to come back to but the way in.
		_save_button.disabled = not get_tree().current_scene.name in ["Town", "Interior", "Dream"]
		_save_button.text = "Save in town or dream" if _save_button.disabled else "Save game"
		_pause_menu.find_child("Resume", true, false).grab_focus()


func _build_pause_menu(layer: CanvasLayer) -> void:
	_pause_menu = ColorRect.new()
	_pause_menu.color = Color(0, 0, 0, 0.6)
	_pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.visible = false
	layer.add_child(_pause_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size.x = 340
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 60)
	halves.add_child(box)
	halves.add_child(Ui.label(Ui.CONTROLS, 20))
	center.add_child(halves)
	box.add_child(Ui.label("Paused", 48, Ui.PARCHMENT, true))
	var resume := Ui.button("Resume", set_paused.bind(false))
	resume.name = "Resume"
	box.add_child(resume)
	_save_button = Ui.button("Save game", func(): saves.open_to_save())
	_save_button.add_theme_color_override("font_disabled_color", Color("8a84a0"))
	box.add_child(_save_button)
	box.add_child(Ui.button("Load game", func(): saves.open_to_load()))
	box.add_child(Ui.volume("Music", "Music"))
	box.add_child(Ui.volume("Sounds", "Sfx"))
	box.add_child(Ui.button("Quit to title", change_scene.bind("res://scenes/title.tscn")))
	box.add_child(Ui.button("Quit game", get_tree().quit))
