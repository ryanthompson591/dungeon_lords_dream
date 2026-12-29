extends Node3D
## Day: the hero fights through the dungeon he dreamed. Leave alive to keep what he finds.

const INTERACT_RANGE := 2.4
const PICKUP_RANGE := 1.5 # What monsters drop is his when he walks over it.
const CLEARED_FOR := 0.5 # Seconds before L leaves, since L also blocks and may be in use as the last monster falls.
const LID_OPEN := deg_to_rad(-105)
const MONSTER_SCENES := {
	"skeleton": preload("res://scenes/monsters/skeleton.tscn"),
	"warrior": preload("res://scenes/monsters/warrior.tscn"),
	"mage": preload("res://scenes/monsters/mage.tscn"),
	"boneling": preload("res://scenes/monsters/boneling.tscn"),
	"burster": preload("res://scenes/monsters/burster.tscn"),
	"ghoul": preload("res://scenes/monsters/ghoul.tscn"),
	"guard": preload("res://scenes/monsters/guard.tscn"),
	"gravecaller": preload("res://scenes/monsters/gravecaller.tscn"),
	"kobold": preload("res://scenes/monsters/kobold.tscn"),
	"goblin": preload("res://scenes/monsters/goblin.tscn"),
	"orc": preload("res://scenes/monsters/orc.tscn"),
	"goblin_archer": preload("res://scenes/monsters/goblin_archer.tscn"),
	"orc_shaman": preload("res://scenes/monsters/orc_shaman.tscn"),
	"captain": preload("res://scenes/monsters/captain.tscn"),
	"archmage": preload("res://scenes/monsters/archmage.tscn"),
	"king": preload("res://scenes/monsters/king.tscn"),
	"cinderbone": preload("res://scenes/monsters/cinderbone.tscn"),
	"bone_king": preload("res://scenes/monsters/bone_king.tscn"),
	"raider": preload("res://scenes/monsters/raider.tscn"),
	"raider_archer": preload("res://scenes/monsters/raider_archer.tscn"),
	"grave_lord": preload("res://scenes/monsters/grave_lord.tscn"),
	"raid_captain": preload("res://scenes/monsters/raid_captain.tscn"),
	"goblin_lord": preload("res://scenes/monsters/goblin_lord.tscn"),
	"troll": preload("res://scenes/monsters/troll.tscn"),
	"orc_chief": preload("res://scenes/monsters/orc_chief.tscn"),
	"orc_general": preload("res://scenes/monsters/orc_general.tscn"),
	"cavern_troll": preload("res://scenes/monsters/cavern_troll.tscn"),
}

var layout: DungeonLayout = Game.dungeon.level(Game.dungeon_level)
var slain: Dictionary = Game.today.slain # What has died here since the hero last slept.
var carried := Game.carried
var chest_coins := 0 # In every chest. Kills add to it; opening any chest empties them all.
var danger_slain := 0 # Since a chest was last opened. Improves the gear inside.
var hero: Hero
var company := Company.new()
var chests: Array[Dictionary] = []
var doors: Array[Door] = []
var traps: Array[Trap] = []
var rooms := {} # The middle tile of a special room -> its Chamber. See rooms.gd.
var drops: Array[Drop] = [] # Gear lying where monsters fell.
var paths := {} # Tile -> next tile toward the hero.
var steps := {} # Tile -> how many tiles from the hero.
var _hero_tile := Vector2i(-1, -1)
var _ending := false
var _cleared := 0.0 # Seconds since nothing was left to do here.
var _rng := RandomNumberGenerator.new()
var _chest_panel := ChestPanel.new()
var _altar_panel := AltarPanel.new()
var _altar := Vector3.INF # Where it stands, or INF if there is none.
var _left_elsewhere := {"monsters": 0, "chests": 0} # What is still to do on the other levels.

@onready var _view: DungeonView = $DungeonView
@onready var _hud: Hud = $Hud
@onready var _camera: FollowCamera = $Camera


func _ready() -> void:
	_view.build(layout)
	hero = preload("res://scenes/hero.tscn").instantiate()
	var by_stairs := _is_own() and Game.came_by != Game.NO_STAIRS
	hero.position = _view.beside_stairs(Game.came_by) if by_stairs else Vector3(0, 0, 2)
	add_child(hero)
	hero.hitpoints = Game.hitpoints_now()
	hero.guard_used = int(Game.today.guard_used)
	hero.blessed = Game.town.is_working("church") and not Game.today.blessing_used
	chest_coins = int(Game.today.chest_coins)
	danger_slain = int(Game.today.danger)
	hero.hitpoints_changed.connect(_show_hero)
	hero.guard_changed.connect(_show_hero)
	hero.drank_potion.connect(_show_hero)
	hero.mana_used = int(Game.today.mana_used)
	_hud.show_skills_of(hero)
	hero.died.connect(_on_hero_died)
	company.setup(hero, _way_behind() if by_stairs else Vector3.BACK)
	company.fell.connect(_on_ally_fell)
	add_child(company)
	_hud.show_company(company)
	_camera.target = hero
	_camera.snap()
	var from_mouth: Dictionary = Game.dungeon.steps_from_mouth()[layout.number - 1] if _is_own() else {}
	if _is_own():
		_look_elsewhere()
	for tile: Vector2i in layout.things:
		_add_thing(tile, layout.things[tile], _depth(from_mouth.get(tile, 0)))
	_add_old_drops()
	add_child(_chest_panel)
	add_child(_altar_panel)
	_chest_panel.closed.connect(_show_hero)
	_altar_panel.closed.connect(_on_altar_left)
	_altar_panel.sacrificed.connect(_on_sacrificed)
	if layout.number == 1:
		_place_altar()
		_add_exit_glow()
	_add_lantern()
	_add_sounds()
	_show_hero()
	_show_money()
	_track_hero()
	_hud.say(_greeting())


# --- What another place to fight may do differently: see quest_level.gd -------

func _greeting() -> String:
	if Game.came_by != Game.NO_STAIRS:
		return "This is %s. What lives here is far stronger than bones." % Dungeon.name_of(layout.number) if layout.number > 1 else "Back on %s." % Dungeon.name_of(1)
	return "Kills fill the loot bar. The fuller it is, the better the next chest." if Game.today.visits <= 1 else "Everything is as you left it."


func _depth(steps_away: int) -> int:
	return DungeonLayout.depth_at(steps_away)


func _add_sounds() -> void:
	add_child(CaveSounds.new())


func _exit_prompt() -> String:
	return "E   Leave with %s" % Money.text(carried) if carried > 0 else "E   Leave with nothing"


func _cleared_words() -> String:
	if _is_done_elsewhere():
		return "Dungeon cleared - L to exit"
	return "This level is cleared. %s %s." % ["More are waiting" if _left_elsewhere.monsters > 0 else "A chest is still shut", "below" if layout.number == 1 else "above"]


## What is said under the money he carries.
func _tally() -> String:
	return "%d %s" % [Game.reverie, Game.REVERIE]


func _place_altar() -> void:
	_altar = _view.altar_spot()[0]


func _lose() -> void:
	Game.die_in_dungeon(carried)


# --- Other levels ------------------------------------------------------------

## False on a quest, which is no part of his dungeon.
func _is_own() -> bool:
	return layout in Game.dungeon.levels


func _look_elsewhere() -> void:
	for other in Game.dungeon.levels:
		if other == layout:
			continue
		for tile: Vector2i in other.things:
			var kind: String = other.things[tile]
			var key := Game.tile_key(tile, other.number)
			if DungeonLayout.MONSTERS.has(kind):
				_left_elsewhere.monsters += maxi(DungeonLayout.MONSTERS[kind].get("pack", 1) - int(slain.get(key, 0)), 0)
			elif kind == DungeonLayout.CHEST and not key in Game.today.opened:
				_left_elsewhere.chests += 1


## Where there is floor for his company to stand on, seen from the stairs he came by.
func _way_behind() -> Vector3:
	for side: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if layout.is_floor(Game.came_by + side):
			return Vector3(side.x, 0, side.y)
	return Vector3.ZERO


## The tile of the stairs he stands at, or Game.NO_STAIRS.
func _stairs_in_reach() -> Vector2i:
	for tile: Vector2i in layout.stairs():
		if _near(_view.stairs_spot(tile)[0]):
			return tile
	return Game.NO_STAIRS


func _take_stairs(tile: Vector2i) -> void:
	_ending = true
	hero.lock()
	_remember()
	Sfx.play("place")
	Game.take_stairs(tile, layout.things[tile], carried)


# --- Filling the dungeon -----------------------------------------------------


func _add_thing(tile: Vector2i, kind: String, depth: int) -> void:
	var key := Game.tile_key(tile, layout.number)
	if DungeonLayout.is_stairs(kind):
		return # The view builds them.
	if kind == DungeonLayout.CHEST:
		var spot := _view.chest_spot(tile)
		var node := _view.piece("chest", spot[0], spot[1])
		node.scale = Vector3.ONE * 1.25
		_view._solid(spot[0] + Vector3(0, 0.6, 0), Vector3(1.7, 1.2, 1.1), spot[1])
		var opened: bool = key in Game.today.opened
		if opened:
			node.find_child("chest_lid", true, false).rotation.x = LID_OPEN
		var left := Stash.new(9) # Items he hasn't taken.
		left.fill(Game.today.left.get(key, []))
		chests.append({"node": node, "open": opened, "key": key, "left": left})
		return
	if kind == DungeonLayout.DOOR:
		var door := Door.new()
		door.setup(true)
		door.position = DungeonView.tile_center(tile)
		door.rotation.y = layout.door_turn(tile)
		door.set_meta("key", key)
		add_child(door)
		doors.append(door)
		if key in Game.today.doors:
			door.open(Vector3.ZERO, true)
		return
	if Traps.is_trap(kind):
		_add_trap(tile, kind, depth, key)
		return
	if Rooms.is_room(kind):
		_add_room(tile, kind)
		return
	var pack: int = DungeonLayout.MONSTERS[kind].get("pack", 1)
	for i in range(int(slain.get(key, 0)), pack):
		var m: Monster = MONSTER_SCENES[kind].instantiate()
		m.position = DungeonView.tile_center(tile) + (Vector3(0.9, 0, 0).rotated(Vector3.UP, TAU * i / pack) if pack > 1 else Vector3.ZERO)
		m.deepen(depth)
		m.worth = DungeonLayout.MONSTERS[kind].duplicate()
		m.worth.coins = roundi(m.worth.coins * DungeonLayout.worth_at(depth))
		m.worth.xp = roundi(m.worth.xp * DungeonLayout.worth_at(depth))
		if i > 0: # A pack gives this once.
			m.worth.danger = 0
			m.worth.reverie = 0
		m.key = key
		_add_monster(m)
		if m is Boss:
			m.called_for_help.connect(_on_boss_called)


func _add_trap(tile: Vector2i, kind: String, depth: int, key: String) -> void:
	var trap := Trap.new()
	trap.setup(kind, depth)
	trap.position = DungeonView.tile_center(tile)
	trap.rotation.y = layout.trap_turn(tile)
	trap.set_meta("key", key)
	trap.set_meta("depth", depth)
	add_child(trap)
	traps.append(trap)
	trap.sprung.connect(_on_trap_done.bind(trap))
	trap.hurt_hero.connect(_on_hurt_by_trap.bind(trap))
	if _is_own() and key in Game.today.traps:
		trap.disarm(true)


func _add_monster(m: Monster) -> void:
	m.paths = paths
	m.steps = steps
	m.died.connect(_on_monster_died)
	if m is Gravecaller:
		m.raising.connect(_on_raising)
	add_child(m)


## A gravecaller puts a fallen monster back on its feet, once each. It is worth nothing the second time.
func _on_raising(corpse: Monster) -> void:
	var m: Monster = MONSTER_SCENES[corpse.kind].instantiate()
	m.position = corpse.position
	m.health = m.health / 2
	m.risen = true
	corpse.queue_free()
	_add_monster(m)
	m.wake()


## Skeletons rise beside a boss that calls them. They are worth nothing.
func _on_boss_called(boss: Boss, how_many: int) -> void:
	var at := DungeonView.tile_at(boss.global_position)
	var spots := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].filter(func(side: Vector2i): return layout.is_floor(at + side) and not layout.things.has(at + side))
	for side: Vector2i in spots.slice(0, how_many):
		_send_help(boss, boss.helper, at + side)


func _send_help(boss: Boss, kind: String, tile: Vector2i) -> void:
	var m: Monster = MONSTER_SCENES[kind].instantiate()
	m.health = roundi(m.health * boss.helper_health)
	m.position = DungeonView.tile_center(tile)
	m.risen = true
	_add_monster(m)
	m.wake()
	boss.helpers.append(m)


func _process(delta: float) -> void:
	_track_hero()
	_cleared = _cleared + delta if _is_cleared() and not _ending else 0.0
	_hud.set_banner(_cleared_words() if _cleared > 0.0 else "")
	_show_boss()
	if not _ending:
		_pick_up_near()
	var chest := _chest_in_reach()
	if _ending:
		_hud.set_prompt("")
	elif not chest.is_empty():
		_hud.set_prompt("E   Look in the chest" if chest.open else ("E   Open the chest" if chest_coins > 0 else "Empty. Kills fill the loot bar, and a chest pays it out."))
	elif _at_altar():
		_hud.set_prompt("E   Sacrifice something on the altar")
	elif _door_in_reach() != null:
		_hud.set_prompt("E   Open the door")
	elif _trap_in_reach() != null:
		var trap := _trap_in_reach()
		_hud.set_prompt("E   Disarm the %s" % trap.about.name.to_lower() if trap.can_disarm() else "%s. Disarming it takes rank %d of Disarm traps." % [trap.about.name, trap.about.tier])
	elif _stairs_in_reach() != Game.NO_STAIRS:
		var stairs: String = layout.things[_stairs_in_reach()]
		_hud.set_prompt("E   Go %s to %s" % ["down" if stairs == DungeonLayout.STAIRS_DOWN else "up", Dungeon.name_of(Dungeon.beyond(stairs, layout.number))])
	elif _room_in_reach() != null:
		_hud.set_prompt(_room_prompt(_room_in_reach()))
	elif _at_exit():
		_hud.set_prompt(_exit_prompt())
	else:
		_hud.set_prompt("")


## Every monster on this level is dead and every chest claimed. Chests left over when the coins are gone can't be opened, so
## they don't count.
func _is_cleared() -> bool:
	return layout.things.values().any(func(kind: String): return DungeonLayout.MONSTERS.has(kind)) \
			and get_tree().get_nodes_in_group("enemies").is_empty() \
			and (chest_coins == 0 or chests.all(func(c: Dictionary): return c.open))


## The same for all levels. Then he can leave from wherever he is.
func _is_all_cleared() -> bool:
	return _cleared > CLEARED_FOR and _is_done_elsewhere()


func _is_done_elsewhere() -> bool:
	return _left_elsewhere.monsters == 0 and (chest_coins == 0 or _left_elsewhere.chests == 0)


func _leave() -> void:
	_ending = true
	hero.lock()
	_remember()
	Game.return_with_money(carried)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("leave") and _is_all_cleared() and not _ending and not hero.state in [Hero.State.LOCKED, Hero.State.DEAD]:
		_leave()
		return
	if not event.is_action_pressed("interact") or _ending or hero.state != Hero.State.MOVE:
		return
	var chest := _chest_in_reach()
	if not chest.is_empty():
		if chest.open:
			if not _take_from(chest):
				_chest_panel.look_in(chest.left)
		elif chest_coins > 0:
			_open(chest)
		else:
			Sfx.play("deny")
	elif _at_altar():
		_altar_panel.open()
	elif _door_in_reach() != null:
		_open_door(_door_in_reach())
	elif _trap_in_reach() != null:
		if _trap_in_reach().can_disarm():
			_disarm(_trap_in_reach())
		else:
			Sfx.play("deny")
	elif _stairs_in_reach() != Game.NO_STAIRS:
		_take_stairs(_stairs_in_reach())
	elif _room_in_reach() != null:
		_use_room(_room_in_reach())
	elif _at_exit():
		_leave()


## Leaves this level as it is until he comes back or sleeps. What is remembered of the others stays.
func _remember() -> void:
	Game.today.chest_coins = chest_coins
	Game.today.danger = danger_slain
	for c in chests:
		Game.today.left.erase(c.key)
		if not c.left.is_empty():
			Game.today.left[c.key] = c.left.to_data()
	Game.today.dropped = Game.today.dropped.filter(func(it: Dictionary): return int(it.get("level", 1)) != layout.number) \
			+ drops.map(func(d: Drop): return {"id": d.id, "x": d.position.x, "z": d.position.z, "level": layout.number})
	for d in doors:
		if d.is_open and not d.get_meta("key") in Game.today.doors:
			Game.today.doors.append(d.get_meta("key"))
	Game.today.wounds = hero.max_hitpoints - hero.hitpoints
	Game.today.guard_used = hero.guard_used
	Game.today.mana_used = hero.mana_used
	Game.today.ally_wounds = company.wounds()
	Game.today.blessing_used = Game.today.blessing_used or (Game.town.is_working("church") and not hero.blessed)


## Monsters can't pass these. When the hero stands at a shut door, that is what lies behind it.
func _shut_tiles() -> Dictionary:
	var out := {}
	for d in doors:
		if d.is_open:
			continue
		var tile := DungeonView.tile_at(d.position)
		if tile == _hero_tile:
			var behind := d.to_global(Vector3(0, 0, -signf(d.to_local(hero.global_position).z) * DungeonView.TILE))
			tile = DungeonView.tile_at(behind)
		out[tile] = true
	for tile: Vector2i in rooms: # What stands in the middle of a room is in the way.
		out[tile] = true
	return out


func _track_hero() -> void:
	var tile := _beside_room(DungeonView.tile_at(hero.global_position), hero.global_position)
	if tile == _hero_tile or not layout.is_floor(tile):
		return
	_hero_tile = tile
	_view.focus(hero.global_position)
	steps = {}
	paths = layout.paths_to(tile, steps, _shut_tiles())
	for middle: Vector2i in rooms: # Whoever brushes past it still has to know where to go.
		for side in DungeonLayout.SIDES:
			if steps.has(middle + side) and steps[middle + side] + 1 < steps.get(middle, 1000):
				paths[middle] = middle + side
				steps[middle] = steps[middle + side] + 1
	company.paths = paths
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		m.paths = paths
		m.steps = steps


## A shut chest, or one with something left in it.
func _chest_in_reach() -> Dictionary:
	for c in chests:
		if (not c.open or not c.left.is_empty()) and _near(c.node.position):
			return c
	return {}


func _door_in_reach() -> Door:
	for d in doors:
		if not d.is_open and _near(d.position):
			return d
	return null


func _open_door(door: Door) -> void:
	door.open(hero.global_position)
	Sfx.play_at("place", door.global_position)
	_hero_tile = Vector2i(-1, -1) # The way through is open to monsters now, so find paths again.


# --- Traps -------------------------------------------------------------------

## The closest trap he has found and not dealt with.
func _trap_in_reach() -> Trap:
	var best: Trap = null
	for t in traps:
		if t.found and t.is_armed() and _near(t.position) and (best == null or hero.global_position.distance_to(t.position) < hero.global_position.distance_to(best.position)):
			best = t
	return best


func _disarm(trap: Trap) -> void:
	hero.face(trap.position)
	hero.lock("Interact")
	Sfx.play_at("sharpen", trap.position, -4.0)
	await get_tree().create_timer(Skills.number("disarm", "wait", Game.skill("disarm")), false).timeout
	if _ending or not trap.is_armed():
		return
	hero.unlock()
	trap.disarm()
	Sfx.play_at("put", trap.position)
	_on_trap_done(trap)
	var worth := DungeonLayout.worth_at(trap.get_meta("depth"))
	var pay: Dictionary = Traps.PAY[trap.about.tier]
	if _is_own(): # A quest has no chests to fill.
		chest_coins += roundi(pay.coins * worth)
		danger_slain += pay.danger
	Fx.float_text(self, trap.position + Vector3.UP * 1.4, "Disarmed", Ui.GOLD)
	_earn_xp(roundi(pay.xp * worth))
	_show_hero()


## It stays harmless until he sleeps.
func _on_trap_done(trap: Trap) -> void:
	if _is_own():
		Game.today.traps.append(trap.get_meta("key"))


func _on_hurt_by_trap(trap: Trap) -> void:
	var better := Game.learn_from_trap(trap.kind)
	if hero.state == Hero.State.DEAD:
		return
	Fx.float_text(self, hero.global_position + Vector3(0, 2.9, 0), "+%d trap experience" % trap.about.tier, trap.about.color, 0.8)
	if not better:
		return
	Music.sting("level_up")
	var rank := Game.skill("disarm")
	_hud.say("%s: Disarm traps%s\n%s" % ["New skill" if rank == 1 else "Improved", "" if rank == 1 else ", rank %d" % rank, Skills.ALL.disarm.does[rank - 1]], 6.0)
	for t in traps:
		t.look_again()


# --- Special rooms -----------------------------------------------------------

func _add_room(tile: Vector2i, kind: String) -> void:
	var room := Chamber.new()
	room.setup(kind, layout.free_corners(tile))
	room.position = DungeonView.tile_center(tile)
	add_child(room)
	rooms[tile] = room
	match kind:
		Rooms.TREASURY: room.show_gold(Game.hoard if _is_own() else Rooms.FULL_TREASURY)
		Rooms.GARDEN: room.show_picked(int(Game.today.picked) if _is_own() else 0)
		Rooms.BREWERY: room.show_brew(Game.today.brew)
		Rooms.PRISON: room.show_captives(Game.captives if _is_own() else [])


## Nobody can stand in the middle of a room, so whoever is on that tile counts as on the closest one beside it.
func _beside_room(tile: Vector2i, at: Vector3) -> Vector2i:
	if not rooms.has(tile):
		return tile
	var off := at - DungeonView.tile_center(tile)
	return tile + (Vector2i(1 if off.x > 0 else -1, 0) if absf(off.x) > absf(off.z) else Vector2i(0, 1 if off.z > 0 else -1))


func _room_in_reach() -> Chamber:
	for room: Chamber in rooms.values():
		if Hero._flat(hero.global_position - room.position).length() < Rooms.REACH and _room_prompt(room) != "":
			return room
	return null


## What he can do in a room now, or why not. "" if there is nothing to say.
func _room_prompt(room: Chamber) -> String:
	if room.kind == Rooms.BREWERY:
		if Game.today.brew != "":
			return "The kettle is cold. The next brew is ready after you sleep."
		var brew := Chamber.brew_beside(room, hero)
		return "E   Drink a round of %s. %s" % [Rooms.BREWS[brew].name, Rooms.BREWS[brew].does]
	if not _is_own(): # The rest is only for his own dungeon.
		return ""
	match room.kind:
		Rooms.TREASURY: return "E   Take %s" % Money.text(Game.hoard) if Game.hoard > 0 else "Empty. Every kill in the dungeon adds gold to it."
		Rooms.GARDEN: return "E   Pick the mushrooms" if Game.today.picked < Rooms.MUSHROOMS else "All picked. More will grow while you sleep."
		Rooms.PRISON: return "E   Free %s" % _names(Game.captives) if not Game.captives.is_empty() else "Nobody is locked up here."
	return ""


func _names(who: Array) -> String:
	return " and ".join(who.map(func(id: String): return Adventurers.ALL[id].name))


func _use_room(room: Chamber) -> void:
	match room.kind:
		Rooms.BREWERY when Game.today.brew == "": _drink_round(room, Chamber.brew_beside(room, hero))
		Rooms.TREASURY when Game.hoard > 0: _empty_treasury(room)
		Rooms.GARDEN when Game.today.picked < Rooms.MUSHROOMS: _pick_mushrooms(room)
		Rooms.PRISON when not Game.captives.is_empty(): _free_captives(room)
		_: Sfx.play("deny")


## A share of every kill goes there, wherever in the dungeon it is.
func _add_to_treasury(coins: int) -> void:
	if not _is_own() or not Game.dungeon.has_room(Rooms.TREASURY):
		return
	Game.hoard += roundi(coins * Rooms.TREASURY_SHARE)
	for room: Chamber in rooms.values():
		if room.kind == Rooms.TREASURY:
			room.show_gold(Game.hoard)


func _empty_treasury(room: Chamber) -> void:
	var coins := Game.hoard
	Game.hoard = 0
	hero.face(room.position)
	room.show_gold(0)
	Fx.burst(self, room.position + Vector3.UP, Ui.GOLD, 40, 9.0, 0.2)
	_gain(coins, room.position)


func _pick_mushrooms(room: Chamber) -> void:
	hero.face(room.position)
	var got := 0
	while Game.today.picked < Rooms.MUSHROOMS and Game.gain_item("mushroom"):
		Game.today.picked += 1
		got += 1
	room.show_picked(Game.today.picked)
	Sfx.play("equip" if got > 0 else "deny")
	if got > 0:
		Fx.burst(self, room.position + Vector3.UP * 0.6, Rooms.ALL[Rooms.GARDEN].color, 18, 4.0)
	var words := "Found: Cave mushroom%s. The tavern buys them." % (" x%d" % got if got > 1 else "") if got > 0 else ""
	_hud.say(words + ("" if Game.today.picked == Rooms.MUSHROOMS else "%sYour pack is too full for the rest." % ("\n" if got > 0 else "")), 4.0)


func _drink_round(room: Chamber, brew: String) -> void:
	hero.face(room.position)
	var before := hero.max_hitpoints
	Game.drink_brew(brew) # The allies grow stronger by themselves when they hear of it.
	hero.heal(hero.max_hitpoints - before)
	hero.mana_changed.emit()
	room.show_brew(brew)
	Sfx.play("potion")
	for who: Node3D in [hero] + company.allies.filter(func(a: Ally): return not a.is_down()):
		Fx.burst(self, who.global_position + Vector3.UP, Rooms.BREWS[brew].color, 18)
	_hud.say("You all drink. %s" % Rooms.BREWS[brew].does if not company.allies.is_empty() else "You drink. %s" % Rooms.BREWS[brew].does, 4.0)
	_show_hero()


func _free_captives(room: Chamber) -> void:
	hero.face(room.position)
	hero.lock("Interact")
	room.open_door()
	Sfx.play_at("place", room.position)
	await get_tree().create_timer(0.6, false).timeout
	if _ending or hero.state == Hero.State.DEAD:
		return
	hero.unlock()
	var stays := []
	var freed := Game.captives.duplicate()
	for id: String in freed:
		if Game.free_captive(id):
			company.join(id, room.position + Vector3((freed.find(id) - (freed.size() - 1) / 2.0) * 0.9, 0, 2.2))
		else:
			stays.append(id)
	room.show_captives([])
	Fx.burst(self, room.position + Vector3(0, 1, 1.6), Ui.GOLD, 24, 6.0)
	Music.sting("level_up")
	_hud.say("%s %s free!%s" % [_names(freed), "is" if freed.size() == 1 else "are", "" if stays.is_empty() else "\nYou have company enough, so %s will wait at the guild." % _names(stays)], 5.0)


## Whoever falls in his own dungeon is dragged off to its prison, if it has one.
func _on_ally_fell(ally: Ally) -> void:
	if not _is_own() or not Game.dungeon.has_room(Rooms.PRISON) or not Allies.is_recruited(ally.id):
		return
	Game.capture(ally.id)
	await get_tree().create_timer(1.6, false).timeout
	if not is_instance_valid(ally) or not ally.is_inside_tree():
		return
	Fx.burst(self, ally.global_position + Vector3.UP * 0.4, Rooms.ALL[Rooms.PRISON].color, 30, 5.0)
	Sfx.play_at("dread", ally.global_position, -6.0)
	company.lose(ally)
	for room: Chamber in rooms.values():
		if room.kind == Rooms.PRISON:
			room.show_captives(Game.captives)
	_hud.say("The dungeon drags %s off to your prison. Go there to open the cage." % Adventurers.ALL[ally.id].name, 5.0)


func _at_altar() -> bool:
	return _altar.is_finite() and _near(_altar)


func _on_sacrificed() -> void:
	Sfx.play_at("slam", _altar)
	_show_money()


## The altar flares once for all he gave it, when he can see it again.
func _on_altar_left() -> void:
	_show_hero()
	if _altar_panel.gained > 0:
		Fx.burst(self, _altar + Vector3.UP * 1.3, Color("b070ff"), 60, 9.0, 0.25)
		Fx.float_text(self, _altar + Vector3.UP * 2.0, "+%d %s" % [_altar_panel.gained, Game.REVERIE], Ui.REVERIE)
		_camera.shake(0.4)


func _at_exit() -> bool:
	return layout.number == 1 and _near(DungeonView.exit_point() + Vector3(0, 0, -0.9))


func _near(point: Vector3) -> bool:
	return Hero._flat(hero.global_position - point).length() < INTERACT_RANGE


func _chest_value() -> int:
	return roundi(chest_coins * (1.0 + Game.charm_bonus("gold_bonus")))


func _open(chest: Dictionary) -> void:
	chest.open = true
	Game.today.opened.append(chest.key)
	var at: Vector3 = chest.node.position
	hero.face(at)
	hero.lock("Interact")
	Sfx.play_at("chest", at)
	var lid: Node3D = chest.node.find_child("chest_lid", true, false)
	create_tween().tween_property(lid, "rotation:x", LID_OPEN, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.4).timeout
	Fx.burst(self, at + Vector3.UP, Ui.GOLD, 26, 8.0, 0.2)
	var reverie: int = Game.REVERIE_PER_CHEST + int(Game.charm_bonus("chest_reverie"))
	var coins := _chest_value()
	var danger := danger_slain
	chest_coins = 0
	danger_slain = 0
	_gain(coins, at)
	_gain_reverie(reverie, at)
	var find := Items.roll(Game.offered, danger, _rng, Game.gear().size() <= 1)
	await get_tree().create_timer(0.3).timeout
	hero.unlock()
	if find != "" and not _ending:
		chest.left.add(find, Items.how_many(find, danger, _rng))
		_take_from(chest)


## He takes all he can carry. The rest stays in the chest. False if he couldn't take anything.
func _take_from(chest: Dictionary) -> bool:
	var left: Stash = chest.left
	var took: Array[String] = []
	for i in left.slots.size():
		while not left.slots[i].is_empty() and Game.gain_item(left.slots[i].id, left.slots[i].plus):
			took.append(left.slots[i].id)
			left.take(i, 1)
	var words := "Found: %s." % _list(took) if not took.is_empty() else ""
	if not left.is_empty():
		var stays: Array[String] = []
		for it in left.slots:
			for each in it.get("n", 0):
				stays.append(it.id)
		words += "%sNo room to carry: %s. It stays in the chest." % [" " if words != "" else "", _list(stays)]
	_hud.say(words)
	Sfx.play("equip" if not took.is_empty() else "deny")
	_show_hero()
	return not took.is_empty()


## "Wolf pelt x3, Ruby"
func _list(ids: Array[String]) -> String:
	var names: Array[String] = []
	for id in ids:
		var called: String = Items.info(id).name + (" x%d" % ids.count(id) if ids.count(id) > 1 else "")
		if not called in names:
			names.append(called)
	return ", ".join(names)


func _gain(amount: int, at: Vector3) -> void:
	carried += amount
	Sfx.play("coin")
	Fx.float_text(self, at + Vector3.UP * 2, "+" + Money.text(amount))
	_show_money()


## Reverie is kept even if the hero dies: the dungeon remembers.
func _gain_reverie(amount: int, at: Vector3) -> void:
	if amount == 0:
		return
	Game.reverie += amount
	Fx.float_text(self, at + Vector3(1.4, 1.2, 0), "+%d" % amount, Ui.REVERIE)
	_show_money()


func _show_money() -> void:
	if not chests.is_empty():
		_hud.show_loot(danger_slain)
	_hud.show_money(carried, "Carrying", _tally())


func _show_hero() -> void:
	_hud.set_hero(hero.hitpoints, hero.max_hitpoints, hero.guard_left())
	_show_money()


## The bar for whichever woken boss is closest.
func _show_boss() -> void:
	var closest: Boss = null
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m is Boss and m.state != Monster.State.DORMANT and (closest == null or m.global_position.distance_to(hero.global_position) < closest.global_position.distance_to(hero.global_position)):
			closest = m
	if closest == null:
		_hud.set_boss("", 0, 1)
	else:
		_hud.set_boss(DungeonLayout.MONSTERS[closest.kind].name, closest.health, closest.full_health)


func _on_monster_died(m: Monster) -> void:
	var worth := m.worth
	_camera.shake(0.7 if m is Boss else 0.3)
	Game.slain += 1
	danger_slain += worth.danger
	if m.key != "":
		slain[m.key] = int(slain.get(m.key, 0)) + 1
	chest_coins += worth.coins
	_add_to_treasury(worth.coins)
	var at := m.global_position
	if m is Boss:
		_on_boss_beaten(m)
	if m.risen:
		return
	_drop(m)
	_gain_reverie(worth.reverie + int(worth.reverie > 0 and Game.town.is_working("guild")), at)
	_earn_xp(worth.xp, not m is Boss)
	_show_hero()
	if layout.number == 2 and _is_own() and get_tree().get_nodes_in_group("enemies").is_empty():
		var learned := Game.clear_second_level()
		if learned != "":
			_hud.say_also("A goblin level is beaten!\n" + learned, 7.0)


func _earn_xp(amount: int, aloud := true) -> void:
	company.gain_xp(amount)
	var before := Game.level
	if Game.gain_xp(amount) > 0:
		hero.on_level_up()
		Music.sting("level_up")
		Fx.burst(self, hero.global_position + Vector3.UP, Ui.GOLD, 40, 9.0)
		if aloud:
			_hud.say(_level_up_words(before), 6.0)


## A monster's gear falls where it stood, if he is lucky.
func _drop(m: Monster) -> void:
	var id := Game.roll_drop(m.kind, _rng)
	if id != "":
		var at := m.global_position
		_lay_down(id, Vector3(at.x, 0, at.z)).fall()


func _lay_down(id: String, at: Vector3) -> Drop:
	var d := Drop.new(id)
	d.position = at
	add_child(d)
	drops.append(d)
	return d


## What he left lying in his own dungeon earlier today.
func _add_old_drops() -> void:
	for it: Dictionary in Game.today.dropped:
		if int(it.get("level", 1)) == layout.number:
			_lay_down(it.id, Vector3(it.x, 0, it.z))


func _pick_up_near() -> void:
	for d: Drop in drops.duplicate():
		var is_near := Hero._flat(hero.global_position - d.global_position).length() < PICKUP_RANGE
		if is_near and d.is_ready():
			_pick_up(d)
		elif not is_near:
			d.refused = false


## Once told that it is too heavy, he isn't told again until he has walked away from it.
func _pick_up(d: Drop) -> void:
	var called: String = Items.info(d.id).name
	if Game.gain_item(d.id):
		drops.erase(d)
		d.queue_free()
		Sfx.play("equip")
		Fx.burst(self, d.global_position + Vector3.UP * 0.6, Ui.GOLD, 16, 4.0)
		_hud.say("Found: %s.%s" % [called, "" if Game.offered.has(d.id) else " Sacrifice it on the altar in your dungeon,\nand more can turn up in the chests."], 5.0)
		_show_hero()
	elif not d.refused:
		d.refused = true
		Sfx.play("deny")
		_hud.say("%s is too heavy to carry. Make room in your pack, and come back for it." % called)


## For a level that ends by itself, so that he loses nothing he had no time to fetch.
func _pick_up_all() -> void:
	for d: Drop in drops.duplicate():
		_pick_up(d)


func _level_up_words(before: int) -> String:
	var words := "Level %d!" % Game.level
	var better: Array[String] = []
	for id: String in Skills.gained(before, Game.level):
		if id == "roll" or Skills.rank(id, before) > 0: # He could always roll.
			better.append(Skills.ALL[id].name)
		else:
			words += "\nNew %s: %s. Press %s." % ["spell" if Skills.is_spell(id) else "skill", Skills.ALL[id].name, "and hold the right mouse button" if id == "block" else Skills.key_name(id)]
	if not better.is_empty():
		words += "\nImproved: %s." % ", ".join(better)
	elif Skills.gained(before, Game.level).is_empty():
		words += "  More hitpoints and harder hits."
	if Items.PLACES.values().any(func(opens: int): return opens > before and opens <= Game.level):
		words += "\nYou can wear another charm now."
	if Allies.most(Game.level) > Allies.most(before):
		words += "\n%s" % ("Someone could fight beside you now. " if Allies.most(before) == 0 else "One more ally can come with you now. ")
		words += "Go to the adventurers guild." if Game.town.is_working("guild") else "You need an adventurers guild to recruit them."
	return words


func _on_boss_beaten(boss: Boss) -> void:
	Music.sting("level_up")
	Game.beat_own_boss = Game.beat_own_boss or _is_own() # Not on a quest in the valley.
	var words := "The %s falls!" % DungeonLayout.MONSTERS[boss.kind].name
	if not boss.kind in Game.bosses_beaten:
		Game.bosses_beaten.append(boss.kind)
	if _is_own():
		words += "\n" + Game.learn_iron()
		words = words.strip_edges() + "\n" + Game.learn_stairs()
	_hud.say(words.strip_edges(), 6.0)


func _on_hero_died() -> void:
	_ending = true
	_camera.shake(0.4)
	Music.play("")
	Music.sting("fallen")
	_hud.hide_money()
	await get_tree().create_timer(1.6).timeout
	_lose()


func _add_exit_glow() -> void:
	var glow := MeshInstance3D.new()
	glow.mesh = PlaneMesh.new()
	glow.mesh.size = Vector2(4.4, 4.4)
	var daylight := GradientTexture2D.new()
	daylight.fill = GradientTexture2D.FILL_RADIAL
	daylight.fill_from = Vector2(0.5, 0.5)
	daylight.fill_to = Vector2(0.5, 0.0)
	daylight.gradient = Gradient.new()
	daylight.gradient.colors = PackedColorArray([Color(1.0, 0.95, 0.75, 0.8), Color(1.0, 0.95, 0.75, 0.0)])
	var mat := Fx.flat(Color(1, 1, 1, 0.99))
	mat.albedo_texture = daylight
	glow.material_override = mat
	glow.position = DungeonView.exit_point() + Vector3(0, 0.13, 1.2)
	add_child(glow)
	var light := OmniLight3D.new()
	light.position = DungeonView.exit_point() + Vector3(0, 1.6, -0.4)
	light.light_color = Color("fff0c8")
	light.light_energy = 2.0
	light.omni_range = 5.0
	add_child(light)


## Most of a tunnel has no torch, so the hero brings a little light with him.
func _add_lantern() -> void:
	var light := TorchLight.new()
	light.position = Vector3(0, 2.6, 0.6)
	light.light_color = Color("ffc890")
	light.strength = 2.8
	light.omni_range = 7.5
	light.shadow_enabled = true
	hero.add_child(light)
