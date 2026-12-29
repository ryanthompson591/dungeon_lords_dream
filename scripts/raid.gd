extends OutdoorLevel
## Lord Goldworth's raiders, on the far bank of the river. Crossing the town's bridge leads here. Ser Osric fights beside
## the hero, and joins the guild once their captain falls. The camp and its men are drawn in raid_map.gd.

const FRIEND := "osric"
const HEAD := 2.6 # How high over Osric's feet his words hang.
const FIRST_WAVE := 7 # Those within this many steps of the bridge come for the hero at once,
const WAVE_AFTER := 2.0 # after this many seconds.
const ON_ARRIVAL: Array[String] = [
	"I'll fight beside you. Ser Osric Vane, if we've not met.",
	"I held a bridge once with eleven men. Tonight there are two of us.",
]
const FLIGHT := 6.0 # Metres a second.
const AT_CAPTAIN := "That's their captain. Keep clear while he spins. It makes him dizzy."
const AFTER := "Nobody rode away this time. If your guild has a bed, I'll stay."

var _captain_seen := false
var _bubble: SpeechBubble # What Osric is saying.


func _ready() -> void:
	company.guests = [FRIEND]
	super()
	_begin()


func _process(delta: float) -> void:
	super(delta)
	if not _captain_seen and get_tree().get_nodes_in_group("enemies").any(func(m: Monster): return m is Boss and m.state != Monster.State.DORMANT):
		_captain_seen = true
		_osric_says(AT_CAPTAIN)


func _map() -> DungeonLayout:
	return RaidMap.new()


func _exit_prompt() -> String:
	return "E   Go back over the bridge"


## It is night here, and the bridge shows the way out.
func _add_exit_glow() -> void:
	pass


## The nearest men have seen him cross.
func _begin() -> void:
	await get_tree().create_timer(0.8, false).timeout
	_osric_says(ON_ARRIVAL[0])
	await get_tree().create_timer(WAVE_AFTER - 0.8, false).timeout
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m.state == Monster.State.DORMANT and m.steps.get(DungeonView.tile_at(m.position), 1000) <= FIRST_WAVE:
			m.wake()
	await get_tree().create_timer(2.8, false).timeout
	_osric_says(ON_ARRIVAL[1])


func _osric() -> Ally:
	for a in company.allies:
		if a.id == FRIEND:
			return a
	return null


func _osric_says(words: String) -> void:
	var osric := _osric()
	if osric != null and not osric.is_down() and not _ending:
		if is_instance_valid(_bubble):
			_bubble.queue_free()
		_bubble = SpeechBubble.say(_hud, osric, words, HEAD)


## The captain's men come out of the tents closest to him.
func _on_boss_called(boss: Boss, how_many: int) -> void:
	var doors := (layout as RaidMap).tents.map(func(tent: Vector2i): return _doorstep(tent)).filter(func(t: Vector2i): return steps.has(t))
	var from := DungeonView.tile_at(boss.global_position)
	doors.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(from) < b.distance_squared_to(from))
	for tile: Vector2i in doors.slice(0, how_many):
		_send_help(boss, "raider", tile)


## The walkable tile beside a tent, or Game.NO_STAIRS if it stands apart.
func _doorstep(tent: Vector2i) -> Vector2i:
	for step: Vector2i in [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(-1, 0)]:
		if layout.is_floor(tent + step):
			return tent + step
	return Game.NO_STAIRS


## Without their captain they take to their heels, away from the hero and into the dark.
func _put_out(m: Monster) -> void:
	m.remove_from_group("enemies")
	m.set_physics_process(false)
	m._warning.visible = false
	var away := Hero._flat(m.position - hero.position).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD
	m._model.rotation.y = atan2(away.x, away.z)
	m._anim.speed_scale = 1.0
	m._anim.play("Running_C", 0.15, 1.6)
	var run := m.create_tween()
	run.tween_property(m, "position", m.position + away * FLIGHT * AFTERMATH, AFTERMATH)
	run.tween_callback(m.queue_free)


func _victory() -> String:
	return "The captain falls, and the rest of them run!"


func _on_boss_beaten(boss: Boss) -> void:
	var osric := _osric()
	if osric != null and osric.is_down():
		osric.get_up()
	super(boss)
	await get_tree().create_timer(1.2, false).timeout
	_osric_says(AFTER)
