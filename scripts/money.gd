class_name Money
## Copper, silver and gold. Every price and purse in the game is one whole number, counted in copper.

const SILVER := 100
const GOLD := 100 * SILVER
const OLD_GOLD := 10 # What one gold in a save from before there was copper and silver is worth now. Prices changed alike.

## Name, worth and colour of each coin, the dearest first.
const COINS: Array[Dictionary] = [
	{"name": "gold", "worth": GOLD, "color": Color("ffcf4a")},
	{"name": "silver", "worth": SILVER, "color": Color("d3dbe8")},
	{"name": "copper", "worth": 1, "color": Color("d9854c")},
]


## How many of each coin an amount comes to, in the order of COINS.
static func split(amount: int) -> Array[int]:
	var out: Array[int] = []
	for coin in COINS:
		out.append(amount / coin.worth)
		amount %= coin.worth
	return out


## "1 gold 20 silver 5 copper", without the coins there are none of.
static func text(amount: int) -> String:
	return _join(amount, func(n: int, coin: String): return "%d %s" % [n, coin])


## "1g 20s 5c", for where there is little room.
static func short(amount: int) -> String:
	return _join(amount, func(n: int, coin: String): return "%d%s" % [n, coin[0]])


static func _join(amount: int, say: Callable) -> String:
	var parts: Array[String] = []
	var counts := split(amount)
	for i in COINS.size():
		if counts[i] > 0:
			parts.append(say.call(counts[i], COINS[i].name))
	return " ".join(parts) if not parts.is_empty() else say.call(0, "copper")
