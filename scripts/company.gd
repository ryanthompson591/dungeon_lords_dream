class_name Company
extends Node3D
## The allies who came along. Keeps the trail they follow, so that they walk where the hero walked.

signal changed
signal fell(ally: Ally)

const TRAIL_STEP := 0.4 # Metres between points of the trail.
const TRAIL_POINTS := 40
const FIRST_BEHIND := 1.9 # How far back along the trail the first one walks.
const NEXT_BEHIND := 1.3
const FIGHT_RANGE := 14.0 # A woken monster this close to the hero makes it a fight.

var guests: Array[String] = [] # Those who fight here whether or not they are with him otherwise. They count toward no limit.
var hero: Hero
var allies: Array[Ally] = []
var paths := {} # Tile -> next tile toward the hero, shared with the monsters.
var foes: Array[Monster] = [] # Awake and close, the nearest to the hero first.

var _trail: Array[Vector3] = [] # The newest point is last.


## Call once the hero stands in the scene. They start behind him.
func setup(leader: Hero, behind := Vector3.BACK) -> void:
	hero = leader
	for i in range(9, -1, -1):
		_trail.append(hero.position + behind * i * TRAIL_STEP)
	for id: String in guests + Game.company.filter(func(who: String): return not who in guests):
		if Allies.is_down(id) and not id in guests:
			continue
		join(id, spot(allies.size()) + Vector3(0.9 if allies.size() % 2 else -0.9, 0, 0))


func join(id: String, at: Vector3) -> void:
	var a := Ally.new()
	a.setup(id, allies.size(), self)
	a.position = at
	a.changed.connect(changed.emit)
	a.fell.connect(fell.emit.bind(a))
	allies.append(a)
	add_child(a)
	changed.emit()


## Someone is taken out of the line. Those behind move up.
func lose(a: Ally) -> void:
	allies.erase(a)
	for i in allies.size():
		allies[i].move_up(i)
	a.queue_free()
	changed.emit()


func _physics_process(_delta: float) -> void:
	if allies.is_empty():
		return
	var at := Hero._flat(hero.global_position)
	if at.distance_to(_trail[-1]) >= TRAIL_STEP:
		_trail.append(at)
		if _trail.size() > TRAIL_POINTS:
			_trail.pop_front()
	foes.clear()
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if not m.state in [Monster.State.DORMANT, Monster.State.RISING] and m.global_position.distance_to(hero.global_position) < FIGHT_RANGE:
			foes.append(m)
	foes.sort_custom(func(a: Monster, b: Monster): return a.global_position.distance_squared_to(hero.global_position) < b.global_position.distance_squared_to(hero.global_position))


## Where the one at this place in the line should walk.
func spot(place: int) -> Vector3:
	var back := roundi((FIRST_BEHIND + NEXT_BEHIND * place) / TRAIL_STEP)
	return _trail[maxi(_trail.size() - 1 - back, 0)]


## Everyone still standing learns from a kill as much as the hero does, once they are his to teach.
func gain_xp(amount: int) -> void:
	for a in allies:
		if not a.is_down() and Allies.is_recruited(a.id) and Allies.gain_xp(a.id, amount) > 0:
			a.on_level_up()


## Wounds last until the hero sleeps, like his own.
func wounds() -> Dictionary:
	var out: Dictionary = Game.today.ally_wounds.duplicate()
	for a in allies:
		out[a.id] = a.max_hitpoints - a.hitpoints
	return out
