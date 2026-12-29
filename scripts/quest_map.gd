class_name QuestMap
extends DungeonLayout
## The valley's underground quests, drawn as text. Change the maps here: one character is one tile.
## They use the same rules as his own dungeon. The bottom three rows are where the hero arrives.

## .  floor   #  rock   A letter is a monster, and a number a trap: see DWELLERS. ROOMS has the letters
## for the middles of special rooms.
const MAPS := {
	"iron_mines": [
		"#########.......#########",
		"#########.......#########",
		"##...####...C...#########",
		"##.M.####.......#########",
		"##...####.......#########",
		"####.######...###########",
		"####.######.m.###########",
		"###....####...####....###",
		"###.b.......s.......s.###",
		"###....####...####....###",
		"####..############.######",
		"####..############.######",
		"##......########......###",
		"##.s..m.########.m..b.###",
		"##......########......###",
		"####.##############.#####",
		"####.##############.#####",
		"####.....#####......#####",
		"####..s........b....#####",
		"####.....#.#.#......#####",
		"##########...############",
		"##########.s.############",
		"##########...############",
		"##########...############",
		"##########...############",
		"##########...############",
	],
	"bone_hoard": [
		"########.........########",
		"########.........########",
		"##...###....K....########",
		"##.T.###.........########",
		"##...###.........########",
		"####.######...###########",
		"####d#####d...d##########",
		"####.######...###########",
		"###.....###...###.....###",
		"###..g.............g..###",
		"###.....###.m.###.....###",
		"####...####...####...####",
		"#####.############.######",
		"#####.############.######",
		"##......########......###",
		"##..d.s.########.g..b.###",
		"##......########......###",
		"#####.############.######",
		"#####.....####.......####",
		"#######.g..##..d.###.####",
		"#######.........####s####",
		"##########...######...###",
		"##########.s.######.P.###",
		"##########...######...###",
		"##########...############",
		"##########...############",
		"##########...############",
	],
	"goblin_hall": [
		"#######...........#######",
		"#######...........#######",
		"##...##.....L.....#######",
		"##.B.##...........#######",
		"##...##...........#######",
		"####.#####.....##########",
		"####k#####a...a##########",
		"####.#####.....##########",
		"###.....###...###.....###",
		"###.o.......k.......s.###",
		"###.....###...###.....###",
		"####...###########...####",
		"#####.#############.#####",
		"#####.#############.#####",
		"##.......#######.......##",
		"##.g...g.#######.k...a.##",
		"##.......#######.......##",
		"#####.#############.#####",
		"#####...............#####",
		"#########..g.k..#########",
		"##########.....##########",
		"##########...############",
		"##########...############",
		"##########...############",
		"##########...############",
	],
}
const ARRIVAL_COLUMN := 10 # Where the bottom three rows, which are the dungeon's cave mouth, begin.
## In the goblin quests some letters mean others.
const GOBLINS := {"k": "kobold", "g": "goblin", "a": "goblin_archer", "o": "orc", "s": "orc_shaman", "L": "goblin_lord",
	"1": "darts", "2": "jaws", "3": "spikes", "4": "rockfall", "5": "gas", "6": "flames", "7": "acid", "8": "lightning"}
const DWELLERS := {"s": "skeleton", "m": "mage", "b": "boneling", "g": "ghoul", "d": "guard", "C": "captain", "K": "bone_king",
	"1": "darts", "2": "jaws", "3": "spikes", "4": "rockfall", "5": "gas", "6": "flames", "7": "acid", "8": "lightning"}

const ROOMS := {"T": Rooms.TREASURY, "M": Rooms.GARDEN, "B": Rooms.BREWERY, "P": Rooms.PRISON}


func _init(quest: String) -> void:
	var map: Array = MAPS[quest]
	var dwellers := (GOBLINS if Valley.QUESTS[quest].get("goblins", false) else DWELLERS).merged(ROOMS)
	for y in map.size():
		for x in map[y].length():
			var letter: String = map[y][x]
			var tile := Vector2i(x, y) + corner(quest)
			if letter == "#" or ENTRANCE.has_point(tile):
				continue
			tunnels[tile] = true
			if dwellers.has(letter):
				things[tile] = dwellers[letter]


## Where a map's top left tile lies among the dungeon's.
static func corner(quest: String) -> Vector2i:
	return ENTRANCE.position - Vector2i(ARRIVAL_COLUMN, MAPS[quest].size() - ENTRANCE.size.y)
