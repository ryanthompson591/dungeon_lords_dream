class_name Villager
extends Node3D
## Someone from the town's list of people. They spend most of their time in their own building, and now
## and then come out for a walk along the roads. On the way they stop at decorations beside the road,
## look at the hero and speak to him. TownCrowd tells them where everything is.

const SPEED := 1.4
const STRIDE := 0.92 # Metres a second that the walking animation covers, so that feet don't slide.
const TIME_OUT := 0.2 # The share of their time that they spend outside.
const NOTICE := 2.4 # How close the hero comes before they stop and look at him.
const PATIENCE := 4.0 # Seconds they stand and look before going on their way.
const FORGET := 9.0 # How far away the hero goes before they will speak to him again.
const SIDE := 0.7 # They keep to the right side of the road.
const CURIOSITY := 0.6 # How often they stop at a decoration they pass.
const BLOW := 1.5 # Seconds from one blow of a builder's hammer to the next.
const REST := 2.6 # And how long they look at it after three.
const HEAD := 3.35 # Where speech comes from.

var person: Dictionary
var crowd: TownCrowd
var indoors := true
var stop := {} # The decoration they are heading for or busy with. See TownCrowd.stop_beside.
var site := {} # Where a builder works today: "at", and which way to "look". See TownCrowd.

var _path: Array[Vector3] = []
var _errands := 0 # Places still to visit before going home.
var _going_home := false
var _busy := false # At the stop, rather than on the way there.
var _out_for := 0.0 # Seconds since they came out.
var _wait := 0.0
var _looked := 0.0
var _spoken := false
var _last_stop := Vector2i(-1, -1)
var _clock := 0.0 # Seconds of hammering, counted over and over.
var _hammer: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _name := Label3D.new()


func _ready() -> void:
	visible = not indoors
	_name.text = "%s\n%s" % [person.name, person.get("calling", Townsfolk.JOBS[person.job].one)]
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
	if not indoors:
		_dress()
		_anim.advance(randf() * 2.0)


## Starts them off inside, about to come out after some seconds, or already on a walk.
func begin(outside: bool, seconds: float) -> void:
	indoors = not outside
	_wait = seconds
	_errands = randi_range(1, 2)


func _process(delta: float) -> void:
	if indoors:
		_wait -= delta
		if _wait <= 0.0 or not site.is_empty():
			_come_out()
		return
	_out_for += delta
	var to_hero := Hero._flat(crowd.hero.position - position)
	if to_hero.length() > FORGET:
		_spoken = false
		_looked = 0.0
	if _busy:
		_wait -= delta
		_turn(stop.look, delta)
		if _wait <= 0.0:
			_leave_stop()
		return
	if to_hero.length() < NOTICE and _looked < PATIENCE:
		_looked += delta
		_turn(to_hero, delta)
		_play("Idle")
		return
	if at_site():
		_build(delta)
		return
	if _wait > 0.0:
		_wait -= delta
		return
	if _path.is_empty():
		_choose()
		return
	var way := Hero._flat(_path[0] - position)
	var step := SPEED * delta
	if way.length() <= step:
		_path.pop_front()
		if not stop.is_empty():
			_use_stop()
		elif _going_home and _path.is_empty():
			_go_in()
		elif not site.is_empty():
			pass
		elif _look_around():
			pass
		elif _path.is_empty():
			_errands -= 1
			_wait = randf_range(2.0, 6.0)
			_play(["Idle", "Idle", "Interact", "Cheer"].pick_random())
		return
	position = crowd.on_ground(position + way.normalized() * step)
	_turn(way, delta)
	_play("Walking_A")


func show_name(on: bool) -> void:
	_name.visible = on


## Forgets where they were going, because the roads or decorations changed.
func rethink() -> void:
	_path.clear()
	_going_home = false
	if not site.is_empty():
		_wait = 0.0
	_hold_hammer()
	if _busy:
		_model.position = Vector3.ZERO
		_play("Idle")
	_busy = false
	stop = {}


## Whether they have something to say to the hero as he passes.
func can_speak() -> bool:
	return visible and not _spoken


func speak(layer: Node) -> void:
	_spoken = true
	SpeechBubble.say(layer, self, crowd.site_line(person) if at_site() else SmallTalk.line(person, stop.kind if _busy else ""), HEAD)


# --- Coming and going --------------------------------------------------------

func _come_out() -> void:
	if not crowd.has_door(person.home):
		_wait = 5.0
		return
	position = crowd.on_ground(crowd.door(person.home)[1])
	indoors = false
	visible = true
	_dress()
	_out_for = 0.0
	_errands = randi_range(1, 2)
	_last_stop = Vector2i(-1, -1)


## Stays in for long enough that the walk was the right share of their time.
func _go_in() -> void:
	_going_home = false
	indoors = true
	visible = false
	_anim.active = false
	_wait = _out_for * (1.0 / TIME_OUT - 1.0) * randf_range(0.85, 1.15)


## Picks somewhere to go: to work if there is any, or else a few places first, and then home.
func _choose() -> void:
	if not site.is_empty():
		_path = crowd.way_to_spot(position, site.at, SIDE)
		return
	if _errands <= 0 and crowd.has_door(person.home):
		var door := crowd.door(person.home)
		_path = crowd.way(position, door[0], SIDE)
		_path.append(door[1])
		_going_home = true
		return
	_path = crowd.way(position, crowd.somewhere(), SIDE)
	if _path.is_empty():
		_wait = randf_range(2.0, 5.0)
		_errands -= 1


# --- Building ----------------------------------------------------------------

func at_site() -> bool:
	return not site.is_empty() and not indoors and Hero._flat(site.at - position).length() < 0.1


## Three blows, then a look at the result.
func _build(delta: float) -> void:
	_turn(site.look, delta)
	var before := _clock
	_clock = fmod(_clock + delta, BLOW * 3 + REST)
	if _clock >= BLOW * 3:
		_play("Idle")
		return
	if before > _clock or floori(before / BLOW) != floori(_clock / BLOW) or before == 0.0:
		_anim.play("1H_Melee_Attack_Chop", 0.15, 0.8)
	elif fmod(before, BLOW) < BLOW / 2 and fmod(_clock, BLOW) >= BLOW / 2:
		var at: Vector3 = position + site.look * 0.8 + Vector3.UP * 1.1
		Fx.burst(crowd, at, Color("d9c7a0"), 6, 2.4, 0.06)
		if position.distance_to(crowd.hero.position) < 12.0:
			Sfx.play_at("hammer", at, -12.0)


## Builders carry a hammer while there is work for them.
func _hold_hammer() -> void:
	if _hammer == null and _model and not site.is_empty():
		_hammer = load("res://assets/weapons/smith_hammer.glb").instantiate()
		_model.find_child("handslot_r", true, false).add_child(_hammer)
	if _hammer:
		_hammer.visible = not site.is_empty()


# --- Decorations -------------------------------------------------------------

## At each tile of the road, sees whether there is something beside it worth stopping for. Returns whether they stop.
func _look_around() -> bool:
	var found := crowd.stop_beside(TownLayout.tile_at(position), _last_stop)
	if found.is_empty():
		return false
	_last_stop = found.tile
	if randf() < CURIOSITY:
		stop = found
		_path.push_front(position) # Where they pick up their way again afterwards.
		_path.push_front(found.at)
	return not stop.is_empty()


func _use_stop() -> void:
	_busy = true
	match stop.kind:
		"bench":
			_wait = randf_range(9.0, 18.0)
			_play("Sit_Chair_Idle")
			var tween := create_tween()
			tween.tween_property(_model, "position", (Vector3.UP * 0.46 + Townsfolk.SITTING).rotated(Vector3.UP, atan2(stop.look.x, stop.look.z)), 0.25)
		"fountain":
			_wait = randf_range(4.0, 6.0)
			_play("Interact")
			_toss_coin()
		"tree":
			_wait = randf_range(5.0, 9.0)
			_play("Interact")
		_:
			_wait = randf_range(3.0, 5.0)
			_play("Idle")


func _toss_coin() -> void:
	var here := stop
	await get_tree().create_timer(0.7, false).timeout
	if stop != here:
		return
	var coin := MeshInstance3D.new()
	coin.mesh = CylinderMesh.new()
	coin.mesh.top_radius = 0.06
	coin.mesh.bottom_radius = 0.06
	coin.mesh.height = 0.02
	coin.material_override = Fx.flat(Ui.GOLD)
	crowd.add_child(coin)
	var from := position + Vector3.UP * 1.3
	var to: Vector3 = position + here.look.normalized() * 0.75 + Vector3.UP * 0.48
	var tween := coin.create_tween()
	tween.tween_method(func(t: float) -> void:
		coin.position = from.lerp(to, t) + Vector3.UP * 1.1 * sin(PI * t)
		coin.rotation.x = t * 22.0, 0.0, 1.0, 0.6)
	tween.tween_callback(func() -> void:
		Fx.burst(crowd, to, Color("bfe6ea"), 10, 2.6, 0.05)
		if position.distance_to(crowd.hero.position) < 12.0:
			Sfx.play_at("drip", to, -4.0)
		coin.queue_free())


func _leave_stop() -> void:
	_busy = false
	stop = {}
	create_tween().tween_property(_model, "position", Vector3.ZERO, 0.25)


# --- Looks -------------------------------------------------------------------

## Most people are indoors, so nobody gets a body until they first come out.
func _dress() -> void:
	if _model:
		_anim.active = true
		_hold_hammer()
		return
	_model = Townsfolk.make_model(person)
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false)
	Fx.loop(_anim, ["Idle", "Walking_A", "Sit_Chair_Idle"])
	_play("Idle")
	_hold_hammer()


func _turn(to: Vector3, delta: float) -> void:
	if to.length() > 0.05:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))


func _play(anim: String) -> void:
	if _anim.current_animation != anim:
		_anim.play(anim, 0.25, SPEED / STRIDE if anim == "Walking_A" else 1.0)
		if not anim in ["Idle", "Walking_A", "Sit_Chair_Idle"]:
			_anim.queue("Idle")
