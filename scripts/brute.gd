class_name Brute
extends Boss
## What the bosses of the goblin levels share. Each has attacks nobody else has: see goblin_lord.gd, orc_chief.gd,
## orc_general.gd and cavern_troll.gd. None does the same thing twice running, and each leaves an opening after its worst.

var _last := "" # The special before this one.


func _is_ready_for(special: String) -> bool:
	return (special != _last or specials.size() == 1) and super(special)


func _begin(special: String) -> void:
	_last = special
	super(special)


## Everyone it could hurt who is this close to a point.
func _caught(at: Vector3, reach: float) -> Array:
	var all: Array = [_hero()] + get_tree().get_nodes_in_group("allies")
	return all.filter(func(t: Node3D): return Hero._flat(t.global_position - at).length() <= reach)


func _hero() -> Hero:
	return get_tree().get_first_node_in_group("hero")


func _way_to_hero() -> Vector3:
	var gap := Hero._flat(_hero().global_position - global_position)
	return gap.normalized() if gap.length() > 0.1 else _facing


## The moment to hit back.
func _rest(seconds: float, says := "") -> void:
	state = State.RECOVER
	_timer = seconds
	_warning.visible = false
	_anim.play("Hit_A" if says != "" else "Idle_Combat", 0.15, 0.4 if says != "" else 1.0)
	_anim.queue("Idle_Combat")
	if says != "":
		Fx.float_text(get_parent(), global_position + Vector3.UP * 3.8, says, Ui.GOLD, 1.2)


## A patch of floor that bursts after a while.
func _blast(at: Vector3, radius: float, delay: float, length := 0.0, way := Vector3.BACK) -> Eruption:
	var e := Eruption.new()
	e.damage = damage
	e.delay = delay
	e.radius = radius
	e.length = length
	e.way = way
	e.position = Hero._flat(at)
	get_parent().add_child(e)
	return e
