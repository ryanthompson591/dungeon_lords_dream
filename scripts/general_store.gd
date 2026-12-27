class_name GeneralStore
## The store's trade: what adventurers bring in, and what the hero buys and sells there. Its shelves are Game.shelves.

const SHELVES := 18
const SELLS_TODAY := 0.6 # The chance that an adventurer who lives in town has something to sell on any day.
const TREASURE_SHARE := 0.6 # How often that is a treasure and not gear.
const LEVELS_PER_TIER := 5 # They bring better things to a stronger hero's town.
const FIRST_STOCK: Array[String] = ["goblet", "pelt", "axe", "swift_boots"]


## Call when a day begins. Returns what to tell the hero, a line for each sale.
static func open_day(town: TownLayout, shelves: Stash, level: int, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	if not town.has_open("store"):
		return out
	for p: Dictionary in town.people_with("adventurer"):
		if p in town.arrived or rng.randf() < SELLS_TODAY:
			var id := _something(level, rng)
			if shelves.add(id) == 0:
				_make_room(shelves)
				shelves.add(id)
			out.append("%s sold the store %s." % [p.name, with_article(id)])
	return out


## The storekeeper starts with a few things of their own.
static func first_stock(shelves: Stash) -> void:
	for id in FIRST_STOCK:
		shelves.add(id)


static func _something(level: int, rng: RandomNumberGenerator) -> String:
	var top := clampi(1 + level / LEVELS_PER_TIER, 1, 3)
	var treasure := rng.randf() < TREASURE_SHARE
	var pool := Items.ALL.keys().filter(func(id: String): return Items.ALL[id].tier in range(1, top + 1) and not Items.ALL[id].has("never_sold") and Items.is_gear(id) != treasure)
	return pool[rng.randi() % pool.size()]


## When every shelf is full, the oldest thing goes to a passing trader.
static func _make_room(shelves: Stash) -> void:
	shelves.slots.pop_front()
	shelves.slots.append({})


static func with_article(id: String) -> String:
	var what: String = Items.info(id).name.to_lower()
	if id in ["swift_boots", "leather", "copper_plate", "chain", "plate", "iron", "iron_armor"]:
		return what
	return ("an " if what[0] in "aeiou" else "a ") + what


## Buys one from a shelf into a slot of the pack, or wherever there is room. Returns why not, or "".
static func buy(i: int, slot := -1) -> String:
	var it: Dictionary = Game.shelves.slots[i]
	if it.is_empty():
		return ""
	var price := Items.cost(it.id, it.plus)
	if Game.money < price:
		return "That costs %s. You have %s." % [Money.text(price), Money.text(Game.money)]
	if Game.pack.can_bear(it.id) == 0:
		return "That is too heavy to carry with the rest."
	var there: Dictionary = Game.pack.slots[slot] if slot >= 0 else {}
	var went: int = Game.shelves.move(i, Game.pack, slot, 1) if slot >= 0 and (there.is_empty() or Stash.same(there, it)) else Game.shelves.send(i, Game.pack, 1)
	if went <= 0:
		return "Your pack has no room for that."
	Game.money -= price
	return ""


## Sells up to n from a slot of the pack. Returns why not, or "".
static func sell(i: int, n: int) -> String:
	var it: Dictionary = Game.pack.slots[i]
	if it.is_empty():
		return ""
	var price := Items.worth(it.id, it.plus)
	if price == 0:
		return "Nobody wants that."
	for each in mini(n, it.n):
		if Game.pack.send(i, Game.shelves, 1) == 0:
			_make_room(Game.shelves)
			Game.pack.send(i, Game.shelves, 1)
		Game.money += price
	return ""
