class_name QuestMap
extends DungeonLayout
## The valley's underground quests, drawn as text. Change the maps here: one character is one tile.
## They use the same rules as his own dungeon. The bottom three rows are where the hero arrives.

## .  floor   #  rock   A letter is a monster, and a number a trap: see DWELLERS.
const MAPS := {
	"iron_mines": [
		"#########.......#########",
		"#########.......#########",
		"#########...C...#########",
		"#########.......#########",
		"#########.......#########",
		"###########...###########",
		"###########.m.###########",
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
		"########....K....########",
		"########.........########",
		"########.........########",
		"###########...###########",
		"##########d...d##########",
		"###########...###########",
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
		"#####.....####.....######",
		"#######.g..##..d.########",
		"#######.........#########",
		"##########...############",
		"##########.s.############",
		"##########...############",
		"##########...############",
		"##########...############",
		"##########...############",
	],
}
const ARRIVAL_COLUMN := 10 # Where the bottom three rows, which are the dungeon's cave mouth, begin.
const DWELLERS := {"s": "skeleton", "m": "mage", "b": "boneling", "g": "ghoul", "d": "guard", "C": "captain", "K": "bone_king",
	"1": "darts", "2": "jaws", "3": "spikes", "4": "rockfall", "5": "gas", "6": "flames", "7": "acid", "8": "lightning"}


func _init(quest: String) -> void:
	var map: Array = MAPS[quest]
	for y in map.size():
		for x in map[y].length():
			var letter: String = map[y][x]
			var tile := Vector2i(x, y) + corner(quest)
			if letter == "#" or ENTRANCE.has_point(tile):
				continue
			tunnels[tile] = true
			if DWELLERS.has(letter):
				things[tile] = DWELLERS[letter]


## Where a map's top left tile lies among the dungeon's.
static func corner(quest: String) -> Vector2i:
	return ENTRANCE.position - Vector2i(ARRIVAL_COLUMN, MAPS[quest].size() - ENTRANCE.size.y)
