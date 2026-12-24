extends Node
## Checks the dungeon rules and saving: godot --headless res://tests/rules.tscn

var _failed := 0


func _ready() -> void:
	var d := DungeonLayout.new()
	check(not d.place(Vector2i(0, 0), DungeonLayout.SKELETON), "first room must touch the cave mouth")
	check(not d.place(DungeonLayout.ENTRANCE, DungeonLayout.SKELETON), "cave mouth can't be replaced")
	check(not d.place(Vector2i(2, 4), DungeonLayout.SKELETON), "rooms stay on the grid")
	check(d.place(Vector2i(2, 2), DungeonLayout.SKELETON), "room next to the cave mouth")
	check(d.place(Vector2i(2, 1), DungeonLayout.TREASURE), "room next to a room")
	check(d.place(Vector2i(1, 1), DungeonLayout.TREASURE), "third room")
	check(not d.place(Vector2i(0, 1), DungeonLayout.SKELETON), "no fourth room")
	check(d.chest_gold() == 30 and d.total_gold() == 65, "one skeleton and two chests are worth 65")
	check(not d.remove(Vector2i(2, 1)), "can't cut off a room")
	check(d.next_step(Vector2i(1, 1), DungeonLayout.ENTRANCE) == Vector2i(2, 1), "path home")
	check(d.place(Vector2i(2, 1), DungeonLayout.SKELETON), "contents can be swapped at the limit")
	check(d.remove(Vector2i(1, 1)) and d.rooms.size() == 2, "end room can be removed")
	check(DungeonLayout.from_data(JSON.parse_string(JSON.stringify(d.to_data()))).rooms == d.rooms, "layout survives saving")

	Game.save_path = "user://rules_test.json"
	Game.layout = d
	Game.gold = 120
	Game.day = 4
	Game.phase = "town"
	check(Game.build_house() and Game.gold == 20 and Game.max_hearts() == 4, "house costs 100 and adds a heart")
	check(not Game.build_house(), "house is only built once")
	Game.gold = 0
	Game.day = 1
	Game.house_built = false
	Game.layout = DungeonLayout.new()
	check(Game.load_game() and Game.gold == 20 and Game.day == 4 and Game.house_built and Game.layout.rooms == d.rooms, "save and load")
	for bad: String in ["", "not json", "[]", "{}"]:
		FileAccess.open(Game.save_path, FileAccess.WRITE).store_string(bad)
		check(not Game.load_game(), "damaged save is refused: '%s'" % bad)
	DirAccess.remove_absolute(Game.save_path)
	print("RULES: ", "PASS" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(mini(_failed, 1))


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("  ok    " if ok else "  FAIL  ", what)
