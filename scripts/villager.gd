class_name Villager
extends Node3D
## Someone from the town's list of people, out for a walk along the roads. They stop to chat, to
## look at the hero, and to spend a while indoors. TownCrowd tells them where the roads go.

const SPEED := 1.4
const STRIDE := 0.92 # Metres a second that the walking animation covers, so that feet don't slide.
const NOTICE := 2.2 # How close the hero comes before they stop and look at him.
const PATIENCE := 4.0 # Seconds they stand and look before going on their way.
const SIDE := 0.7 # They keep to the right side of the road.

var person: Dictionary
var crowd: TownCrowd

var _path: Array[Vector3] = []
var _wait := 0.0
var _looked := 0.0
var _indoors := false
var _model: Node3D
var _anim: AnimationPlayer
var _name := Label3D.new()


func _ready() -> void:
	_model = Townsfolk.make_model(person)
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false)
	Fx.loop(_anim, ["Idle", "Walking_A"])
	_name.text = "%s\n%s" % [person.name, Townsfolk.JOBS[person.job].one]
	_name.font = Ui.TITLE_FONT
	_name.font_size = 56
	_name.outline_size = 16
	_name.modulate = Ui.PARCHMENT
	_name.outline_modulate = Ui.INK
	_name.pixel_size = 0.007
	_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name.no_depth_test = true
	_name.position.y = 2.75
	_name.visible = false
	add_child(_name)
	_wait = randf_range(0.0, 5.0)
	_play("Idle")
	_anim.advance(randf() * 2.0)


func _process(delta: float) -> void:
	var to_hero := Hero._flat(crowd.hero.position - position)
	if to_hero.length() > NOTICE * 1.5:
		_looked = 0.0
	elif not _indoors and to_hero.length() < NOTICE and _looked < PATIENCE:
		_looked += delta
		_turn(to_hero, delta)
		_play("Idle")
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0 and _indoors:
			_indoors = false
			visible = true
		return
	if _path.is_empty():
		_choose()
		return
	var way := Hero._flat(_path[0] - position)
	var step := SPEED * delta
	if way.length() <= step:
		_path.pop_front()
		if _path.is_empty():
			_arrive()
		return
	position = crowd.on_ground(position + way.normalized() * step)
	_turn(way, delta)
	_play("Walking_A")


func show_name(on: bool) -> void:
	_name.visible = on


## Picks somewhere to go: usually a building's door or the fire.
func _choose() -> void:
	_path = crowd.way(position, crowd.somewhere(person), SIDE)
	if _path.is_empty():
		_wait = randf_range(2.0, 5.0)


func _arrive() -> void:
	_wait = randf_range(2.0, 7.0)
	if randf() < 0.3 and crowd.at_a_door(position):
		_indoors = true
		visible = false
		_wait = randf_range(6.0, 16.0)
	else:
		_play(["Idle", "Idle", "Interact", "Cheer"].pick_random())


func _turn(to: Vector3, delta: float) -> void:
	if to.length() > 0.05:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))


func _play(anim: String) -> void:
	if _anim.current_animation != anim:
		_anim.play(anim, 0.25, SPEED / STRIDE if anim == "Walking_A" else 1.0)
		if not anim in ["Idle", "Walking_A"]:
			_anim.queue("Idle")
