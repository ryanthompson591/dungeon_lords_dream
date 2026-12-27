class_name Saves
## The files beside the game in play. The game in play is always Game.save_path; these are copies of it.
##   slot: saved by the player.   morning: made each time he wakes.   left: the game in play when another was started or loaded.

const MOST := {"slot": 8, "morning": 5, "left": 10}
const ROLLING: Array[String] = ["morning", "left"] # Number 1 is the newest, and the oldest makes way.
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


static func path(kind: String, number: int) -> String:
	return "%s-%s%d.json" % [Game.save_path.get_basename(), kind, number]


static func exists(kind: String, number: int) -> bool:
	return FileAccess.file_exists(path(kind, number))


## Copies the game in play to one of the player's own slots.
static func save_to_slot(number: int) -> bool:
	return Game.save_game() and DirAccess.copy_absolute(Game.save_path, path("slot", number)) == OK


## Keeps a copy of the game in play as it was last saved, unless there already is one just like it.
static func keep(kind: String) -> void:
	var now := read(Game.save_path)
	if now.is_empty():
		return
	for k: String in MOST:
		for n in range(1, MOST[k] + 1):
			if (k == kind or k == "slot") and _same(read(path(k, n)), now):
				return
	for n in range(MOST[kind] - 1, 0, -1):
		if exists(kind, n):
			DirAccess.rename_absolute(path(kind, n), path(kind, n + 1))
	DirAccess.copy_absolute(Game.save_path, path(kind, 1))


static func read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(file)) == OK and json.data is Dictionary else {}


## For the tests.
static func remove_all() -> void:
	DirAccess.remove_absolute(Game.save_path)
	for kind: String in MOST:
		for n in range(1, MOST[kind] + 1):
			DirAccess.remove_absolute(path(kind, n))


static func _same(a: Dictionary, b: Dictionary) -> bool:
	a = a.duplicate()
	b = b.duplicate()
	a.erase("saved_at")
	b.erase("saved_at")
	return a == b


## How far along a saved game is, and when it was saved.
static func describe(file: String) -> String:
	var data := read(file)
	if data.is_empty():
		return "Can't be read"
	var out := "Day %d, level %d" % [int(data.get("day", 1)), int(data.get("level", 1))]
	out += {"dream": ", dreaming", "crawl": ", in the dungeon"}.get(data.get("phase", ""), ", in town")
	var at: Dictionary = data.get("saved_at", {})
	if not at.is_empty():
		out += "\n%s %d, %d:%02d" % [MONTHS[int(at.month) - 1], int(at.day), int(at.hour), int(at.minute)]
	return out
