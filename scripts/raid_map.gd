class_name RaidMap
extends OutdoorMap
## The far bank of the river, where Lord Goldworth's raiders have camped. Change the map here: one letter is one tile,
## 4 metres across. The hero comes off the bridge at the bottom and fights his way north to their captain.

## .  trodden road       ,  grass he can walk on        "  trees
## T is the top left corner of a tent 2 by 2 tiles big, and # is the rest of it.
## t  a torch            F  a campfire                  o  barrels and crates
## s  a raider           a  an archer                   X  their captain
## The bottom three rows are where the hero arrives.
const MAP := [
	'"""""""""""""""""""""""',
	'"""""""T#"T#"T#""""""""',
	'"""""""##o##o##""""""""',
	'"""T#"t,,,,,,,,t"T#""""',
	'"""##,,,.....,,,,##""""',
	'"""""F,,..X..,,,F""""""',
	'"""T#,,,.....,,,,T#""""',
	'"""##o,a,...,,a,o##""""',
	'"""""""",s...s,""""""""',
	'""""""""""...t"""""""""',
	'"""""""""t...""""""""""',
	'""""""""""...""""""""""',
	'""""""o,,,...,,,F""""""',
	'"""T#,,,,s...s,,,,"""""',
	'"""##,a,,...,,,a,,T#"""',
	'"""""F,,...,,,s,,,##"""',
	'""""""",...,,,,,,o"""""',
	'""""""t...,,"""""""""""',
	'"""""""..."""""""""""""',
	'"""""""...,,,,t""""""""',
	'""""""",.....,,,,""""""',
	'"""T#",,,s....,,,a"""""',
	'"""##,,,,,,...s,,,,T#""',
	'""""",,s,,,,...,,,,##""',
	'"""""F,,,,,,...,,,o""""',
	'""""""""",,s...,"""""""',
	'"""""""""t...."""""""""',
	'""""""""""...""""""""""',
	'""""""""""...t"""""""""',
	'"""""""""t...""""""""""',
	'""""""""""...""""""""""',
]
const ARRIVAL := Vector2i(10, 28) # The top left tile of the bottom three rows, which are the dungeon's cave mouth.
const WIDTH := 23
const DWELLERS := {"s": "raider", "a": "raider_archer", "X": "raid_captain"}
const RIVER := 3 # Rows of tiles that the river takes up, just south of the map.

var tents: Array[Vector2i] = [] # The top left tile of each.
var torches: Array[Vector2i] = []
var fires: Array[Vector2i] = []
var junk: Array[Vector2i] = []
var road := {}


func _init() -> void:
	area = Rect2i(corner(), Vector2i(WIDTH, MAP.size()))
	for y in MAP.size():
		for x in WIDTH:
			var letter: String = MAP[y][x]
			var tile := Vector2i(x, y) + corner()
			if letter in [".", ","] or DWELLERS.has(letter):
				if letter != ",":
					road[tile] = true
				if not ENTRANCE.has_point(tile):
					tunnels[tile] = true
				if DWELLERS.has(letter):
					things[tile] = DWELLERS[letter]
				continue
			match letter:
				"T": tents.append(tile)
				"t": torches.append(tile)
				"F": fires.append(tile)
				"o": junk.append(tile)
				'"': trees.append(tile)


func is_wooded(tile: Vector2i) -> bool:
	return tile.y < area.end.y or tile.y > area.end.y + RIVER


func is_road(tile: Vector2i) -> bool:
	return road.has(tile)


## Where the map's top left tile lies among the dungeon's.
static func corner() -> Vector2i:
	return ENTRANCE.position - ARRIVAL
