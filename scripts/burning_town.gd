extends "res://scripts/crawl.gd"
## The burning town: fought through like a dungeon, but there is nothing to claim. Cinderbone waits in the
## square, and beating it lets the hero place it in his own dungeon. The path south of his town leads here.
## The streets, buildings and monsters are drawn in burning_map.gd.

const BOSS := "cinderbone"
## The monsters keep up with the hero, as he may come here early or late.
const LEVELS_PER_DEPTH := 3
const VIEW := Vector3(0, 14.0, 15.6) # Lower than in the tunnels, to see the buildings.
const AFTERMATH := 5.0 # Seconds from the boss's fall to the cutscene.
const FAIR_LEVEL := 5 # Past this level of his, they begin to get stronger.


func _init() -> void:
	layout = BurningMap.new()
	slain = {} # Everything he killed is back each time he comes.


func _ready() -> void:
	super()
	_camera.offset = VIEW
	_camera.snap()
	_camera.aim()
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		m.worth.coins = 0
		m.worth.danger = 0
		if not m is Boss:
			m.worth.reverie = 0


func _process(delta: float) -> void:
	super(delta)
	(_view as BurningView).keep_in_sight(hero.global_position)


func _greeting() -> String:
	return "The town is burning. Fight your way to the square."


func _depth(_steps_away: int) -> int:
	return 1 + maxi(Game.level - FAIR_LEVEL, 0) / LEVELS_PER_DEPTH


## The fires give light enough. This only picks him out of the dark.
func _add_lantern() -> void:
	super()
	(hero.get_child(-1) as TorchLight).strength = 1.3


func _add_sounds() -> void:
	var sounds := CaveSounds.new()
	sounds.outdoors = true
	add_child(sounds)


func _exit_prompt() -> String:
	return "E   Leave the burning town"


## Beating the boss ends the level by itself, so there is nothing to clear.
func _is_cleared() -> bool:
	return false


## Nobody built one here.
func _place_altar() -> void:
	pass


func _tally() -> String:
	return "%d %s" % [Game.reverie, Game.REVERIE]


## Only his own dungeon absorbs anything.
func _absorb(_kind: String) -> String:
	return ""


func _on_boss_beaten(boss: Boss) -> void:
	super(boss)
	_hud.say("%s falls!\nYou can place it in your dungeon now, and every night brings %d more %s." % [DungeonLayout.MONSTERS[BOSS].name, Game.NIGHTLY_PER_BOSS, Game.REVERIE], AFTERMATH)
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m != boss:
			m.process_mode = PROCESS_MODE_DISABLED # He has won, so nothing may spoil it.
	await get_tree().create_timer(AFTERMATH, false).timeout
	if not _ending:
		_ending = true
		hero.lock()
		Game.rescue_laura()


func _leave() -> void:
	_ending = true
	hero.lock()
	if Game.burning_town_is_beaten():
		Game.rescue_laura()
	else:
		Game.return_from_burning_town()


func _lose() -> void:
	if Game.burning_town_is_beaten():
		Game.rescue_laura()
	else:
		Game.return_from_burning_town(true)
