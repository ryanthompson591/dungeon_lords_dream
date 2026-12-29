class_name QuestLevel
extends "res://scripts/crawl.gd"
## A quest in the valley: fought through like his own dungeon, but there is nothing to claim. Beating its boss wins it,
## and he can dream that boss and its followers from then on. What each quest brings is in valley.gd.

## The monsters keep up with the hero, as he may come here early or late.
const LEVELS_PER_DEPTH := 3
const AFTERMATH := 5.0 # Seconds from the boss's fall to the way home.

@export var quest := "iron_mines"
@export_multiline var greeting := ""

var _goes_back := false # He has won here already, and is only looking around.

@onready var about: Dictionary = Valley.QUESTS[quest]


func _ready() -> void:
	layout = _map()
	_goes_back = quest in Game.quests_won
	if _goes_back:
		for tile: Vector2i in layout.things.keys():
			if layout.things[tile] == about.boss:
				layout.things.erase(tile)
	slain = {} # Everything he killed is back each time he comes.
	super()
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		m.worth.coins = 0
		m.worth.danger = 0
		if not m is Boss:
			m.worth.reverie = 0


func _map() -> DungeonLayout:
	return QuestMap.new(quest)


func _greeting() -> String:
	return "%s is gone. What else is there to find here?" % DungeonLayout.MONSTERS[about.boss].name if _goes_back else greeting


func _track_hero() -> void:
	super()
	for tile: Vector2i in rooms:
		if Rooms.covers(tile, DungeonView.tile_at(hero.global_position)) and not Game.is_unlocked(layout.things[tile]):
			_find_room(rooms[tile])


## Seeing it once is enough. He keeps this even if he is beaten back.
func _find_room(room: Chamber) -> void:
	var about_it: Dictionary = Rooms.ALL[room.kind]
	Game.unlock([room.kind])
	Music.sting("level_up")
	Fx.burst(self, room.position + Vector3.UP * 1.5, about_it.color, 40, 8.0)
	_hud.say("You found a %s!\nYou can dream one in your own dungeon now." % about_it.name.to_lower(), 7.0)


func _depth(_steps_away: int) -> int:
	return about.depth + maxi(Game.level - about.fair_level, 0) / LEVELS_PER_DEPTH


func _exit_prompt() -> String:
	return "E   Go back to town"


## Beating the boss ends the level by itself, so there is nothing to clear.
func _is_cleared() -> bool:
	return false


## Nobody built one here.
func _place_altar() -> void:
	pass


func _tally() -> String:
	return "%d %s" % [Game.reverie, Game.REVERIE]


## Nothing stays lying here.
func _add_old_drops() -> void:
	pass


func _on_boss_beaten(boss: Boss) -> void:
	super(boss)
	_hud.say(_victory(), AFTERMATH)
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m != boss:
			_put_out(m)
	await get_tree().create_timer(AFTERMATH, false).timeout
	if not _ending:
		_pick_up_all()
		_ending = true
		hero.lock()
		_win()


## He has won, so nothing may spoil it.
func _put_out(m: Monster) -> void:
	m.process_mode = PROCESS_MODE_DISABLED


func _victory() -> String:
	return "%s falls!\nYou can place it in your dungeon now." % DungeonLayout.MONSTERS[about.boss].name


func _is_won() -> bool:
	return not get_tree().get_nodes_in_group("enemies").any(func(m: Monster): return m.kind == about.boss)


func _win() -> void:
	Game.win_quest(quest)


func _leave() -> void:
	_ending = true
	hero.lock()
	if _is_won():
		_win()
	else:
		Game.return_from_valley(false, quest)


func _lose() -> void:
	if _is_won() and not _goes_back:
		_win()
	else:
		Game.return_from_valley(true, quest)
