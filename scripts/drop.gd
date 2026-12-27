class_name Drop
extends Node3D
## A piece of gear a monster dropped, shown as its picture over a glow until the hero walks over it.

const SETTLES := 0.6 # Seconds before it can be picked up, so that he sees it fall.
const HEIGHT := 0.75

var id: String
var refused := false # He has been told that he can't carry it.
var _age := SETTLES
var _picture := Sprite3D.new()


func _init(item: String) -> void:
	id = item
	_picture.texture = Items.picture(id)
	_picture.pixel_size = 0.0075
	_picture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_picture.position.y = HEIGHT
	add_child(_picture)
	var light := OmniLight3D.new()
	light.light_color = Ui.GOLD
	light.light_energy = 1.2
	light.omni_range = 3.0
	light.position.y = 0.8
	add_child(light)


## Springs out of the monster that carried it.
func fall() -> void:
	_age = 0.0
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.6, Ui.GOLD, 24, 4.0, 0.12)
	Fx.float_text(get_parent(), global_position + Vector3.UP * 2.4, Items.info(id).name)
	Sfx.play("summon")


func is_ready() -> bool:
	return _age >= SETTLES


func _process(delta: float) -> void:
	_age += delta
	var hop := sin(clampf(_age / SETTLES, 0.0, 1.0) * PI) * 0.8
	_picture.position.y = HEIGHT + hop + sin(_age * 2.5) * 0.06
