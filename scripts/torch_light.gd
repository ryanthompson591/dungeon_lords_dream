class_name TorchLight
extends OmniLight3D
## Warm firelight that wavers.

@export var strength := 4.5

var _time := randf() * 100.0


func _init() -> void:
	light_color = Color("ffa65c")
	omni_range = 8.5
	omni_attenuation = 1.1


func _process(delta: float) -> void:
	_time += delta
	# Mostly a gentle waver, now and then a gutter that lets the dark in.
	var gutter := maxf(0.0, sin(_time * 0.9) * sin(_time * 0.37 + 2.0) - 0.75) * 1.6
	light_energy = strength * (1.0 + 0.09 * sin(_time * 9.0) + 0.07 * sin(_time * 23.0 + 1.3) - gutter)
