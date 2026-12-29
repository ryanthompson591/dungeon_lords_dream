class_name GeneralStore
## The store's trade: what adventurers and traders bring in, what other people buy, and what the hero buys and sells there.
## It buys anything. Its shelves are Game.shelves, where all of the same thing share one slot.

const SHELVES := 36 # More than there are kinds of things. Upgraded ones take a slot of their own.
const SELLS_TODAY := 0.6 # The chance that an adventurer who lives in town has something to sell on any day.
const TREASURE_SHARE := 0.6 # How often new stock is a treasure and not gear.
const LEVELS_PER_TIER := 5 # They bring better things to a stronger hero's town.
const FIRST_STOCK: Array[String] = ["goblet", "pelt", "axe", "swift_boots"]
const MOST_DELIVERED := 3 # A trader brings from 1 to this many things each day.
const LEAST_PRICE := 40 # Asked for what is worth nothing elsewhere, such as a rusty dagger. The store pays half.

## The chance that each single thing on a shelf is sold on any day. It grows with how many of the same there are.
const SOLD_ALONE := 0.12
const SOLD_IN_SURPLUS := 0.5
const SURPLUS := 10 # This many of the same sell as fast as anything does.


## Call when a day begins. Returns what to tell the hero: a line for each kind of trade there was.
static func open_day(town: TownLayout, shelves: Stash, level: int, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	if not town.has_open("store"):
		return out
	var sold := _sell_to_others(shelves, rng) # Before anything new comes, so that the hero sees all of that.
	var sellers: Array[String] = []
	for p: Dictionary in town.people_with("adventurer"):
		if p in town.arrived or rng.randf() < SELLS_TODAY:
			var id := _something(level, rng)
			_put(shelves, id)
			sellers.append("%s sold the store %s." % [p.name, with_article(id)])
	if sellers.size() <= 2:
		out.append_array(sellers)
	else:
		out.append("%d adventurers sold things there." % sellers.size())
	var brought: Array[String] = []
	for i in rng.randi_range(1, MOST_DELIVERED):
		var id := _something(level, rng)
		_put(shelves, id)
		brought.append(with_article(id))
	out.append("A trader brought %s." % _list(brought))
	if not sold.is_empty():
		out.append(_tell_sold(sold))
	return out


## The chance that each of this many like things is sold today.
static func chance_sold(n: int) -> float:
	return lerpf(SOLD_ALONE, SOLD_IN_SURPLUS, clampf(float(n - 1) / (SURPLUS - 1), 0.0, 1.0))


## Other people buy from the shelves. Returns [what, how many] for each kind that sold.
static func _sell_to_others(shelves: Stash, rng: RandomNumberGenerator) -> Array:
	var sold := []
	for i in shelves.slots.size():
		var it := shelves.slots[i]
		if it.is_empty():
			continue
		var chance := chance_sold(it.n)
		var n := 0
		for each in it.n:
			n += int(rng.randf() < chance)
		if n > 0:
			sold.append([Items.name_of(it).to_lower(), n])
			shelves.take(i, n)
	return sold


static func _tell_sold(sold: Array) -> String:
	sold.sort_custom(func(a: Array, b: Array): return a[1] > b[1])
	var words: Array[String] = []
	for s: Array in sold.slice(0, 2):
		words.append(s[0] + (" x%d" % s[1] if s[1] > 1 else ""))
	var rest: int = sold.slice(2).reduce(func(sum: int, s: Array): return sum + s[1], 0)
	if rest > 0:
		words.append("%d more" % rest)
	return "Others bought: %s." % _list(words)


static func _list(words: Array[String]) -> String:
	return words[0] if words.size() == 1 else ", ".join(words.slice(0, -1)) + " and " + words[-1]


## The storekeeper starts with a few things of their own.
static func first_stock(shelves: Stash) -> void:
	for id in FIRST_STOCK:
		shelves.add(id)


static func _something(level: int, rng: RandomNumberGenerator) -> String:
	var top := clampi(1 + level / LEVELS_PER_TIER, 1, 3)
	var treasure := rng.randf() < TREASURE_SHARE
	var pool := Items.ALL.keys().filter(func(id: String): return Items.ALL[id].tier in range(1, top + 1) and not Items.ALL[id].has("never_sold") and Items.is_gear(id) != treasure)
	return pool[rng.randi() % pool.size()]


static func _put(shelves: Stash, id: String, plus := 0) -> void:
	if shelves.add(id, 1, plus) == 0:
		_make_room(shelves)
		shelves.add(id, 1, plus)


## When every shelf is full, the pile worth least goes to a passing trader.
static func _make_room(shelves: Stash) -> void:
	var least := 0
	for i in shelves.slots.size():
		if price(shelves.slots[i]) * shelves.slots[i].n < price(shelves.slots[least]) * shelves.slots[least].n:
			least = i
	shelves.slots[least] = {}


## What the store asks for one of these.
static func price(it: Dictionary) -> int:
	return maxi(Items.cost(it.id, it.plus), LEAST_PRICE)


## What the store pays the hero for one of these.
static func pays(it: Dictionary) -> int:
	return maxi(Items.worth(it.id, it.plus), LEAST_PRICE / 2)


static func with_article(id: String) -> String:
	var what: String = Items.info(id).name.to_lower()
	if id in ["swift_boots", "leather", "copper_plate", "chain", "plate", "iron", "iron_armor", "leather_gloves", "fencer_gloves", "iron_gauntlets", "leather_boots", "iron_boots", "orc_boots"]:
		return what
	return ("an " if what[0] in "aeiou" else "a ") + what


## Buys one from a shelf into a slot of the pack, or wherever there is room. Returns why not, or "".
static func buy(i: int, slot := -1) -> String:
	var it: Dictionary = Game.shelves.slots[i]
	if it.is_empty():
		return ""
	var asked := price(it)
	if Game.money < asked:
		return "That costs %s. You have %s." % [Money.text(asked), Money.text(Game.money)]
	if Game.pack.can_bear(it.id) == 0:
		return "That is too heavy to carry with the rest."
	var there: Dictionary = Game.pack.slots[slot] if slot >= 0 else {}
	var went: int = Game.shelves.move(i, Game.pack, slot, 1) if slot >= 0 and (there.is_empty() or Stash.same(there, it)) else Game.shelves.send(i, Game.pack, 1)
	if went <= 0:
		return "Your pack has no room for that."
	Game.money -= asked
	return ""


## Sells up to n from a slot of the pack.
static func sell(i: int, n: int) -> void:
	var it: Dictionary = Game.pack.slots[i]
	if it.is_empty():
		return
	n = mini(n, it.n)
	for each in n:
		_put(Game.shelves, it.id, it.plus)
	Game.money += n * pays(it)
	Game.pack.take(i, n)
