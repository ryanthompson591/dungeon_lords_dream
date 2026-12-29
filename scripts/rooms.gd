class_name Rooms
## The special rooms of the dungeon: what each costs and does. Each fills a hall of 3 by 3 tiles, and stands on its middle
## tile. He finds one on a quest in the valley, and from then on he can dream one of his own: see "holds" in valley.gd.
## chamber.gd is how they look, and crawl.gd what he can do in them.

const TREASURY := "treasury"
const GARDEN := "garden"
const BREWERY := "brewery"
const PRISON := "prison"

const ALL := {
	TREASURY: {"name": "Treasury", "cost": 25, "color": Color("ffc83a"), "does": "Every kill in the dungeon adds to its gold, night after night, until he comes to take it."},
	GARDEN: {"name": "Mushroom garden", "cost": 15, "color": Color("5fe8b8"), "does": "Grows mushrooms each night. The tavern buys them and brews potions from them."},
	BREWERY: {"name": "Brewery", "cost": 20, "color": Color("e8913a"), "does": "One round a day: ale for more hitpoints, or mead for more mana."},
	PRISON: {"name": "Prison", "cost": 20, "color": Color("8fa6d8"), "does": "Allies who fall are locked up here. Free them, and they fight on the same day."},
}

const APART := 3 # Middles of two rooms are at least this many tiles apart, so that they share no hall.
const REACH := 3.0 # How close to the middle he must be to use one, in metres.

## The share of what a kill puts in the chests that goes to the treasury as well, and how much gold makes the biggest heap.
const TREASURY_SHARE := 0.25
const FULL_TREASURY := 10000

const MUSHROOMS := 4 # That grow each night.

const ALE := "ale"
const MEAD := "mead"
const BREWS := {
	ALE: {"name": "red ale", "color": Color("ff7a4a"), "does": "A quarter more hitpoints for everyone, until you sleep."},
	MEAD: {"name": "blue mead", "color": Color("6fa8ff"), "does": "A quarter more mana, and your allies act faster, until you sleep."},
}
const ALE_HITPOINTS := 0.25
const MEAD_MANA := 0.25
const MEAD_HASTE := 0.15

const FREED_WITH := 0.5 # The share of their hitpoints someone has who fell today and is let out.


static func is_room(kind: String) -> bool:
	return ALL.has(kind)


## Whether a tile lies in the hall around a room's middle.
static func covers(middle: Vector2i, tile: Vector2i) -> bool:
	return _apart(middle, tile) <= 1


static func overlap(a: Vector2i, b: Vector2i) -> bool:
	return _apart(a, b) < APART


static func _apart(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## The quest where one can be found.
static func quest_with(kind: String) -> String:
	for id: String in Valley.QUESTS:
		if kind in Valley.QUESTS[id].get("holds", []):
			return id
	return ""


## The rooms of a quest he hasn't seen yet. He can go back for them after he has won it.
static func unseen(quest: String) -> Array:
	return Valley.QUESTS[quest].get("holds", []).filter(func(kind: String): return not Game.is_unlocked(kind))
