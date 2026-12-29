class_name GraveLord
extends Brute
## The Gravecaller in his crypt. Rows of graves burst open toward the hero, green souls drift after him, and he sinks into
## the ground to come up under the hero's feet. He is slow to move again after that.

const GRAVE_GREEN := Color("6fe0a0")
const ROWS: Array[float] = [0.0, -0.5, 0.5, -1.0, 1.0] # Angles. The last two only in anger.
const GRAVES := 6 # In a row.
const GRAVE_STEP := 1.9
const SOULS := 3
const SOULS_ANGRY := 5
const SINKS_FOR := 0.5
const HUNTS_FOR := 1.3 # Below the ground, right under the hero.
const RISES_AFTER := 0.55 # Once he has chosen his place.
const RISE_REACH := 2.3
const DEEP := 4.5
const SPENT := 2.4

var _below := 0.0 # Seconds since he began to sink.
var _chosen := false
var _mark: MeshInstance3D


func _strike(hero: Hero) -> void:
	match _move:
		"graves": _open_graves()
		"souls": _send_souls()
		"sink":
			state = State.SPECIAL
			_warning.visible = false
			_below = 0.0
			_chosen = false
			collision_layer = 0
			Sfx.play_at("summon", global_position)
		_: super(hero)


func take_hit(from: Vector3, amount: int, push_by: float) -> void:
	if state == State.SPECIAL and _below > SINKS_FOR * 0.6:
		return # Out of reach.
	super(from, amount, push_by)


func _open_graves() -> void:
	Sfx.play_at("slam", global_position)
	for row in (5 if _enraged() else 3):
		var way := _facing.rotated(Vector3.UP, ROWS[row])
		for i in GRAVES:
			var at := Hero._flat(global_position) + way * (i + 1) * GRAVE_STEP
			if not get_parent().layout.is_floor(DungeonView.tile_at(at)):
				break
			var e := _blast(at, 0.95, 0.45 + i * 0.16)
			e.color = GRAVE_GREEN
			e.quiet = row > 0
	_rest(recover_time)


func _send_souls() -> void:
	Sfx.play_at("bolt", global_position)
	var souls := SOULS_ANGRY if _enraged() else SOULS
	for i in souls:
		var soul := Soul.new()
		soul.damage = roundi(damage * 0.8)
		soul.velocity = _facing.rotated(Vector3.UP, (i - (souls - 1) / 2.0) * 0.6) * Soul.SPEED
		get_parent().add_child(soul)
		soul.global_position = global_position + soul.velocity.normalized() * 0.9 + Vector3.UP * 1.1
	_rest(recover_time)


func _special(hero: Hero, delta: float) -> Vector3:
	if _move != "sink":
		return super(hero, delta)
	_below += delta
	_model.position.y = -DEEP * minf(_below / SINKS_FOR, 1.0)
	if _below < SINKS_FOR:
		if fmod(_below, 0.12) < delta:
			Fx.burst(get_parent(), Hero._flat(global_position) + Vector3.UP * 0.2, GRAVE_GREEN, 8, 4.0)
		return Vector3.ZERO
	if not _chosen:
		if _mark == null:
			_mark = MeshInstance3D.new()
			_mark.mesh = _wedge(RISE_REACH, 180.0)
			_mark.material_override = Fx.flat(Color(0.3, 1.0, 0.55, 0.3))
			get_parent().add_child(_mark)
		if get_parent().layout.is_floor(DungeonView.tile_at(hero.global_position)):
			global_position = Hero._flat(hero.global_position)
		_mark.global_position = global_position + Vector3.UP * 0.13
		if _below > SINKS_FOR + HUNTS_FOR:
			_chosen = true
			_below = 0.0
			_mark.material_override = Fx.flat(Color(1, 0.12, 0.08, 0.4))
			_timer = RISES_AFTER
			_below = SINKS_FOR + 0.01
		return Vector3.ZERO
	if _timer <= 0.0:
		_rise()
	return Vector3.ZERO


func _rise() -> void:
	_clear_mark()
	_model.position.y = 0.0
	collision_layer = 4
	Sfx.play_at("slam", global_position)
	get_tree().call_group("camera", "shake", 0.45)
	Fx.burst(get_parent(), global_position + Vector3.UP * 0.5, GRAVE_GREEN, 40, 9.0, 0.2)
	for target: Node3D in _caught(global_position, RISE_REACH):
		target.take_hit(global_position - _facing * 0.1, roundi(damage * 1.2))
	_rest(SPENT, "Spent")


func _clear_mark() -> void:
	if _mark != null:
		_mark.queue_free()
		_mark = null


func _die() -> void:
	_clear_mark()
	_model.position.y = 0.0
	super()
