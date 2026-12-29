class_name QuestLevel
extends "res://scripts/crawl.gd"
## A quest in the valley: fought through like his own dungeon, but there is nothing to claim. Beating its boss wins it,
## and he can dream that boss and its followers from then on. What each quest brings is in valley.gd.

## The monsters keep up with the hero, as he may come here early or late.
const LEVELS_PER_DEPTH := 3
const AFTERMATH := 5.0 # Seconds from the boss's fall to the way home.

@export var quest := "iron_mines"
@export_multiline var greeting := ""

@onready var about: Dictionary = Valley.QUESTS[quest]


func _ready() -> void:
	layout = _map()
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
	return greeting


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
	if _is_won():
		_win()
	else:
		Game.return_from_valley(true, quest)
