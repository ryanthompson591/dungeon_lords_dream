class_name Ally
extends CharacterBody3D
## An adventurer who follows the hero, keeps out of the way and helps: heals him, or shoots at what he fights. A knight
## goes to meet it with his sword instead.
## They never start a fight. Monsters hunt only the hero, but whatever they hit on the way hurts allies too.
## Their numbers are in allies.gd.

signal changed
signal fell

const WALK := 5.8
const HURRY := 9.6 # When the hero has got ahead.
const TOO_CLOSE := 3.4 # They back away from monsters nearer than this.
const STAYS_WITHIN := 7.0 # In a fight they stand their ground this close to the hero.
const ELBOW_ROOM := 0.8
const LOST := 17.0 # Further away than this, or stuck this long, they catch up at once.
const LOST_FOR := 2.5
const ACT_TIME := 0.7
const ACT_POINT := 0.45 # How far through it the arrow flies or the spell comes.
const INVINCIBLE := 0.8
const SHOT_SPEED := {"ranger": 24.0, "mage": 14.0}
const FIRE_SPREADS := 2.0
const FROST_EVERY := 3 # Every third spell is frost, which does half the damage.
const FROST_SECONDS := 2.5
const SWEEP := 75.0 # Degrees to either side that a knight's blow reaches.
const BASH_EVERY := 3 # Every third blow of his comes with the shield, and makes them stagger.
const BASH_PUSH := 6.0
const COLORS := {"healer": Color("8dffb0"), "ranger": Color("d8c08a"), "mage": Color("ff9a4a")}
const FROST := Color("8fdcff")
const MOVES := {"healer": "hero/Spellcast_Raise", "ranger": "hero/2H_Ranged_Shoot", "mage": "hero/Spellcast_Shoot", "knight": "hero/1H_Melee_Attack_Slice_Diagonal"}

var id := ""
var calling := ""
var hitpoints := 1
var max_hitpoints := 1

var _company: Company
var _place := 0
var _model: Node3D
var _hand := BoneAttachment3D.new()
var _anim: AnimationPlayer
var _facing := Vector3.FORWARD
var _wait := 1.0 # Until the next arrow or spell.
var _acting := 0.0
var _acted := true
var _target: Monster
var _casts := 0
var _healed := 0.0 # Parts of a hitpoint still owed.
var _walking := false
var _invincible := 0.0
var _stuck := 0.0


func setup(who: String, place: int, company: Company) -> void:
	id = who
	calling = Adventurers.ALL[who].ally
	_place = place
	_company = company
	max_hitpoints = Allies.hitpoints(who)
	hitpoints = maxi(max_hitpoints - Allies.wounds(who), 1)
	_wait = 0.6 + 0.5 * place


func _ready() -> void:
	add_to_group("allies")
	collision_layer = 0 # Nobody bumps into them.
	collision_mask = 1
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.35
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)
	_model = Townsfolk.model_of(Adventurers.ALL[id].model)
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false)
	# Everyone has the hero's skeleton, so his moves fit them. Their own models keep only what is used in town.
	_anim.add_animation_library("hero", _company.hero._anim.get_animation_library(""))
	Fx.loop(_anim, ["hero/Idle", "hero/Running_A", "hero/Walking_Backwards"])
	_anim.play("hero/Idle")
	_hand.bone_name = "handslot.l" if calling == "ranger" else "handslot.r"
	_model.find_child("Skeleton3D", true, false).add_child(_hand)
	if Allies.calling(id).has("shield"):
		var arm := BoneAttachment3D.new()
		arm.bone_name = "handslot.l"
		_model.find_child("Skeleton3D", true, false).add_child(arm)
		HeroGear.hold(arm, Allies.calling(id).shield)
	_take_up_weapon()
	Game.gear_changed.connect(_on_gear_changed)


func move_up(place: int) -> void:
	_place = place


func is_down() -> bool:
	return hitpoints <= 0


func _take_up_weapon() -> void:
	var weapon := Allies.item(id, "weapon")
	HeroGear.hold(_hand, weapon.get("model", Allies.calling(id).model), weapon.get("shade", Color.WHITE))


## He may hand them something at any time.
func _on_gear_changed() -> void:
	_take_up_weapon()
	_match_hitpoints()


## Better or worse hitpoints leave their wounds as they were.
func _match_hitpoints() -> void:
	var more := Allies.hitpoints(id) - max_hitpoints
	max_hitpoints += more
	if not is_down():
		hitpoints = maxi(hitpoints + more, 1)
	changed.emit()


func on_level_up() -> void:
	_match_hitpoints()
	Fx.float_text(get_parent(), global_position + Vector3.UP * 2.9, "%s is level %d" % [Adventurers.ALL[id].name, Allies.level(id)], Ui.GOLD, 0.9)
	Fx.burst(get_parent(), global_position + Vector3.UP, Ui.GOLD, 24, 6.0)


func _physics_process(delta: float) -> void:
	_invincible -= delta
	if is_down():
		return
	_wait -= delta
	var move := Vector3.ZERO
	if _acting > 0.0:
		_acting -= delta
		if is_instance_valid(_target) and _target.state != Monster.State.DEAD:
			_face(_target.global_position)
		if not _acted and _acting <= ACT_TIME * (1.0 - ACT_POINT):
			_acted = true
			_act()
	elif _company.hero.state != Hero.State.DEAD:
		move = _choose_step(delta)
		if _wait <= 0.0:
			_try_to_act()
	velocity = move + _elbow_room()
	velocity.y = 0.0 if is_on_floor() else -12.0
	Hero.slide(self)
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(_facing.x, _facing.z), 1.0 - exp(-14.0 * delta))


# --- Keeping up --------------------------------------------------------------

func _choose_step(delta: float) -> Vector3:
	var hero := _company.hero
	var away := Hero._flat(hero.global_position - global_position).length()
	var threat := _closest_foe()
	if calling == "knight" and threat != null and Hero._flat(hero.global_position - threat.global_position).length() < STAYS_WITHIN:
		return _close_in(threat)
	if threat != null and away < STAYS_WITHIN * 1.5:
		var from := Hero._flat(global_position - threat.global_position)
		if from.length() < TOO_CLOSE:
			_face(threat.global_position)
			_anim.play("hero/Walking_Backwards", 0.15)
			return from.normalized() * WALK * 0.7
	var fighting := not _company.foes.is_empty() and away < STAYS_WITHIN
	var helps := fighting and _can_help()
	# If the fight is round a corner, they come right up to him to see it.
	var spot := hero.global_position if fighting and not helps else _company.spot(_place)
	var gap := Hero._flat(spot - global_position).length()
	_walking = not helps and gap > (0.35 if _walking or fighting else 1.0)
	if not _walking:
		_stuck = 0.0
		_anim.play("hero/Idle", 0.2)
		if threat != null:
			_face(threat.global_position)
		return Vector3.ZERO
	# Lost behind a door, or caught on something: he looks round and there they are.
	_stuck = _stuck + delta if Hero._flat(get_real_velocity()).length() < 1.0 else 0.0
	if gap > LOST or _stuck > LOST_FOR:
		global_position = spot
		_stuck = 0.0
		return Vector3.ZERO
	var way := Hero._flat(DungeonView.way_to(self, spot, _company.paths) - global_position)
	if way.length() < 0.05:
		return Vector3.ZERO
	_facing = way.normalized()
	var pace := HURRY if gap > 3.0 or hero.is_running() else WALK
	_anim.play("hero/Running_A", 0.15, pace / WALK * 1.15)
	return _facing * minf(pace, gap * 6.0)


## A knight walks up to whatever is nearest and stands there.
func _close_in(foe: Monster) -> Vector3:
	_stuck = 0.0
	_face(foe.global_position)
	var gap := Hero._flat(foe.global_position - global_position).length()
	if gap < Allies.calling(id).reach * 0.8 and _can_see(foe):
		_anim.play("hero/Idle", 0.2)
		return Vector3.ZERO
	# The paths all lead to the hero, so round a corner he goes back to him first.
	var way := Hero._flat(DungeonView.way_to(self, foe.global_position, _company.paths) - global_position)
	if way.length() > 0.05:
		_facing = way.normalized()
	_anim.play("hero/Running_A", 0.15, 1.15)
	return _facing * WALK


## Steps aside for the hero and each other, as they don't bump into anyone.
func _elbow_room() -> Vector3:
	var out := Vector3.ZERO
	for other: Node3D in [_company.hero] + _company.allies:
		var gap := Hero._flat(global_position - other.global_position)
		if other != self and gap.length() < ELBOW_ROOM and not (other is Ally and other.is_down()):
			out += (gap.normalized() if gap.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, _place * 2.0)) * (ELBOW_ROOM - gap.length()) * 5.0
	return out


func _closest_foe() -> Monster:
	var best: Monster = null
	for m in _company.foes:
		if is_instance_valid(m) and m.state != Monster.State.DEAD and (best == null or m.global_position.distance_squared_to(global_position) < best.global_position.distance_squared_to(global_position)):
			best = m
	return best


func _can_see(other: Node3D, aside := Vector3.ZERO) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + aside + Vector3.UP, other.global_position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _face(point: Vector3) -> void:
	var d := Hero._flat(point - global_position)
	if d.length() > 0.05:
		_facing = d.normalized()


# --- Helping -----------------------------------------------------------------

func _in_reach(other: Node3D) -> bool:
	return other.global_position.distance_to(global_position) < Allies.calling(id).reach and _can_see(other)


## Room for an arrow or a spell to fly past the corners.
func _clear_shot(other: Node3D) -> bool:
	var aside := Hero._flat(other.global_position - global_position).normalized().rotated(Vector3.UP, PI / 2) * 0.3
	return _in_reach(other) and _can_see(other, aside) and _can_see(other, -aside)


## Whether they can do their part in a fight from where they stand.
func _can_help() -> bool:
	return _can_see(_company.hero) if calling == "healer" else _quarry() != null


## Whatever they can hit that is closest to the hero, so that they help with his fight.
func _quarry() -> Monster:
	for m in _company.foes:
		if is_instance_valid(m) and m.state != Monster.State.DEAD and _clear_shot(m):
			return m
	return null


func _try_to_act() -> void:
	if calling == "healer":
		var patient := _patient()
		if patient == null:
			return
		_face(patient.global_position)
	else:
		_target = _quarry()
		if _target == null:
			return
		_face(_target.global_position)
	_wait = Allies.every(id)
	_acting = ACT_TIME
	_acted = false
	_anim.stop(true)
	_anim.play(MOVES[calling], 0.1, _anim.get_animation(MOVES[calling]).length / ACT_TIME)


## The hero if he is hurt, or else the ally who is worst off.
func _patient() -> Node3D:
	var hero := _company.hero
	if hero.hitpoints > 0 and hero.hitpoints < hero.max_hitpoints and hero.state != Hero.State.LOCKED:
		return hero if _in_reach(hero) else null
	var worst: Ally = null
	for a in _company.allies:
		if not a.is_down() and a.hitpoints < a.max_hitpoints and _in_reach(a) and (worst == null or a.hitpoints < worst.hitpoints):
			worst = a
	return worst


func _act() -> void:
	if calling == "healer":
		_heal(_patient())
	elif calling == "knight":
		_swing()
	elif is_instance_valid(_target) and _target.state != Monster.State.DEAD:
		_shoot()


func _heal(who: Node3D) -> void:
	if who == null:
		return
	_healed += Allies.power(id)
	var amount := mini(int(_healed), who.max_hitpoints - who.hitpoints)
	_healed -= int(_healed)
	who.heal(amount)
	Sfx.play_at("spell_mend", who.global_position, -14.0)
	Fx.float_text(get_parent(), who.global_position + Vector3.UP * 2.2, "+%d" % amount, COLORS.healer, 0.75)
	Fx.burst(get_parent(), who.global_position + Vector3.UP, COLORS.healer, 10, 3.0, 0.09)


## Hits everything in front of him that is awake.
func _swing() -> void:
	_casts += 1
	var bash := _casts % BASH_EVERY == 0
	Sfx.play_at("block" if bash else "swing", global_position, -6.0)
	for m: Monster in _company.foes.duplicate():
		if not is_instance_valid(m) or m.state == Monster.State.DEAD:
			continue
		var gap := Hero._flat(m.global_position - global_position)
		if gap.length() > Allies.calling(id).reach + 0.4 or _facing.angle_to(gap) > deg_to_rad(SWEEP) or not _can_see(m):
			continue
		var before := m.health
		m.take_hit(global_position, maxi(roundi(Allies.power(id) * randf_range(0.85, 1.15)), 1), BASH_PUSH if bash else 0.0)
		AllyShot.dealt += before - maxi(m.health, 0)


func _shoot() -> void:
	_casts += 1
	var shot := AllyShot.new()
	shot.target = _target
	shot.velocity = _facing * SHOT_SPEED[calling]
	shot.distance = Allies.calling(id).reach * 1.5
	shot.damage = maxi(roundi(Allies.power(id) * randf_range(0.85, 1.15)), 1)
	shot.color = COLORS[calling]
	if calling == "ranger":
		shot.is_arrow = true
		Sfx.play_at("swing", global_position, -8.0)
	elif _casts % FROST_EVERY == 0:
		shot.color = FROST
		shot.damage = maxi(shot.damage / 2, 1)
		shot.chills = FROST_SECONDS
		Sfx.play_at("spell_frost", global_position, -12.0)
	else:
		shot.spreads = FIRE_SPREADS
		Sfx.play_at("spell_bolt", global_position, -10.0)
	get_parent().add_child(shot)
	shot.global_position = global_position + _facing * 0.6 + Vector3.UP * 1.2


# --- Being hurt --------------------------------------------------------------

func take_hit(_from: Vector3, damage: int) -> void:
	if is_down() or _invincible > 0.0:
		return
	_invincible = INVINCIBLE
	damage = maxi(roundi(damage * (1.0 - Allies.protection(id))), 1)
	hitpoints = maxi(hitpoints - damage, 0)
	Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "-%d" % damage, Color("ff9a8e"), 0.8)
	Fx.flash(_model, Color("ff5050"))
	if is_down():
		remove_from_group("allies")
		_acting = 0.0
		_anim.stop(true)
		_anim.play("hero/Death_A", 0.1)
		Fx.float_text(get_parent(), global_position + Vector3.UP * 2.9, "%s is down" % Adventurers.ALL[id].name, Color("ff9a8e"), 0.9)
		fell.emit()
	changed.emit()


## Back on their feet, when the fighting is over.
func get_up() -> void:
	hitpoints = 1
	add_to_group("allies")
	_acting = 2.0
	_acted = true
	_target = null
	_anim.play("hero/Lie_StandUp", 0.2)
	changed.emit()


func heal(amount: int) -> void:
	hitpoints = mini(hitpoints + amount, max_hitpoints)
	changed.emit()
