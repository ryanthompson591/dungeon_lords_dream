extends QuestLevel
## The burning town. Cinderbone waits in the square, and Laura is carried home once it falls. The path south of his
## town leads here. The streets, buildings and monsters are drawn in burning_map.gd.

const VIEW := Vector3(0, 14.0, 15.6) # Lower than in the tunnels, to see the buildings.


func _ready() -> void:
	super()
	_camera.offset = VIEW
	_camera.snap()
	_camera.aim()


func _process(delta: float) -> void:
	super(delta)
	(_view as BurningView).keep_in_sight(hero.global_position)


func _map() -> DungeonLayout:
	return BurningMap.new()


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


## Also true for an older save that beat it before there was a cutscene.
func _is_won() -> bool:
	return Game.burning_town_is_beaten()


func _win() -> void:
	Game.rescue_laura()
