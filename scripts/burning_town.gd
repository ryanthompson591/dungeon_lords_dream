extends OutdoorLevel
## The burning town. Cinderbone waits in the square, and Laura is carried home once it falls. The path south of his
## town leads here. The streets, buildings and monsters are drawn in burning_map.gd.

func _map() -> DungeonLayout:
	return BurningMap.new()


func _exit_prompt() -> String:
	return "E   Leave the burning town"


## Also true for an older save that beat it before there was a cutscene.
func _is_won() -> bool:
	return Game.burning_town_is_beaten()


func _win() -> void:
	Game.rescue_laura()
