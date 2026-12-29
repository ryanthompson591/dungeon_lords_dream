class_name OutdoorLevel
extends QuestLevel
## A quest fought under the sky.

const VIEW := Vector3(0, 14.0, 15.6) # Lower than in the tunnels, to see what stands around him.


func _ready() -> void:
	super()
	_camera.offset = VIEW
	_camera.snap()
	_camera.aim()


func _process(delta: float) -> void:
	super(delta)
	(_view as OutdoorView).keep_in_sight(hero.global_position)


## The fires give light enough. This only picks him out of the dark.
func _add_lantern() -> void:
	super()
	(hero.get_child(-1) as TorchLight).strength = 1.3


func _add_sounds() -> void:
	var sounds := CaveSounds.new()
	sounds.outdoors = true
	add_child(sounds)
