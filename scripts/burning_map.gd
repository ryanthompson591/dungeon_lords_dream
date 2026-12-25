class_name BurningMap
extends DungeonLayout
## The burning town's streets, drawn as text. Change the map here: one letter is one tile, 4 metres across.
## The town uses the same rules as a dungeon, so monsters find their way through it in the same way.

## .  street             "  trees            ,  burnt junk
## A capital letter is the top left corner of a building 2 by 2 tiles big, and # is the rest of it.
## A small letter is a monster in the street, and X is the boss. The bottom three rows are where the hero arrives.
const MAP := [
	'""""H#T#C#K#I#H#C#"""""',
	'""""##############"""""',
	'""""""C#.......I#""""""',
	'""""""##.......##""""""',
	'""""""B#.......H#""""""',
	'""""""##...X...##""""""',
	'""""""T#.......G#""""""',
	'""""""##.......##""""""',
	'""""""",,,...,,,"""""""',
	'"""C#H#,C#...H#,C#H#"""',
	'"""####,##.m.##,####"""',
	'"C#...r....d......w..H#',
	'"##...s..............##',
	'"H#..C#H#,I#,H#C#,..C#"',
	'"##..####,##,####,..##"',
	'"T#........u........C#"',
	'"##....s........g...##"',
	'"C#g.H#C#,B#,C#H#,..I#"',
	'"##..####,##,####,.u##"',
	'"H#.................C#"',
	'"##.b......s......w.##"',
	'",C#H#C#H#...C#H#T#,,""',
	'",########...######,,""',
	'"""""",,C#...H#,,""""""',
	'"""""",,##.s.##,,""""""',
	'"""""""",,...,"""""""""',
	'"""""""",,...,"""""""""',
	'""""""""",...,"""""""""',
	'""""""""",...,"""""""""',
	'""""""""",...,"""""""""',
]
const ARRIVAL := Vector2i(10, 27) # The top left tile of the bottom three rows, which are the dungeon's cave mouth.
const WIDTH := 23

const BUILDINGS := {"C": "cottage", "H": "house", "I": "inn", "T": "tavern", "K": "church", "B": "blacksmith", "G": "guild"}
const DWELLERS := {"s": "skeleton", "m": "mage", "w": "warrior", "b": "boneling", "u": "burster", "g": "ghoul", "d": "guard", "r": "gravecaller", "X": "cinderbone"}

var buildings := {} # The top left tile of each -> which building.
var trees: Array[Vector2i] = []
var junk: Array[Vector2i] = []


func _init() -> void:
	for y in MAP.size():
		for x in WIDTH:
			var letter: String = MAP[y][x]
			var tile := Vector2i(x, y) + corner()
			if letter == "." or DWELLERS.has(letter):
				if not ENTRANCE.has_point(tile):
					tunnels[tile] = true
				if DWELLERS.has(letter):
					things[tile] = DWELLERS[letter]
			elif BUILDINGS.has(letter):
				buildings[tile] = BUILDINGS[letter]
			elif letter == '"':
				trees.append(tile)
			elif letter == ",":
				junk.append(tile)


## Where the map's top left tile lies among the dungeon's.
static func corner() -> Vector2i:
	return ENTRANCE.position - ARRIVAL


## The side of a building that its door is on: whichever has most street, and south if it is even.
func front_of(building: Vector2i) -> Vector2i:
	var best := Vector2i.DOWN
	var most := 0
	for side: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
		var along := Vector2i(absi(side.y), absi(side.x))
		var first := building + side.max(Vector2i.ZERO) + side
		var street := int(is_floor(first)) + int(is_floor(first + along))
		if street > most:
			most = street
			best = side
	return best
