extends Node
## Plays short sound effects from assets/audio by name: Sfx.play("hit"). Sounds that repeat a lot have several
## versions (hit_1.wav, hit_2.wav...) and one is picked at random. tools/make_sfx.py makes them.

const COUNTS := {
	"swing": 4, "swing_heavy": 3, "hit": 5, "hurt": 3, "block": 3, "dodge": 3, "step": 5, "step_grass": 5,
	"potion": 1, "equip": 2, "heartbeat": 1,
	"parry": 2, "spell_bolt": 2, "spell_frost": 2, "spell_mend": 1, "spell_star": 1, "whirl": 2, "learn": 1,
	"bones": 3, "shatter": 3, "alert": 4, "charge": 2, "bolt": 2, "bolt_hit": 2, "roar": 3, "slam": 3,
	"chest": 1, "coin": 2, "dig": 5, "summon": 3, "put": 1, "erase": 2, "deny": 1,
	"place": 3, "hammer": 1, "sharpen": 1, "click": 1, "dread": 8, "drip": 3,
}
const VOICES := 14
const REPEAT_GAP := 50 # Milliseconds before the same sound may play again, so fast drags don't roar.

var _streams := {}
var _last := {} # Name -> the version played last, so it isn't picked twice running.
var _played_at := {}
var _flat: Array[Node] = []
var _placed: Array[Node] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for n: String in COUNTS:
		_streams[n] = range(1, COUNTS[n] + 1).map(func(i: int): return load("res://assets/audio/%s_%d.wav" % [n, i]))
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_flat.append(p)
		var q := _placed_player()
		add_child(q)
		_placed.append(q)


func play(sound: String, volume_db := 0.0, pitch_spread := 0.05) -> void:
	_start(_flat, sound, volume_db, pitch_spread)


## Plays a sound somewhere in the world, so it is heard from that side of the hero.
func play_at(sound: String, at: Vector3, volume_db := 0.0, pitch_spread := 0.05) -> void:
	var p: AudioStreamPlayer3D = _start(_placed, sound, volume_db, pitch_spread)
	if p:
		p.global_position = at


## A sound that never stops, such as a fire. Add the returned player to the scene.
func loop_at(sound: String, at: Vector3) -> AudioStreamPlayer3D:
	var p := _placed_player()
	p.unit_size = 3.0
	p.stream = load("res://assets/audio/%s.ogg" % sound)
	p.position = at
	p.autoplay = true
	return p


## The echo of stone walls, on in the dungeon.
func set_echo(on: bool) -> void:
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Sfx"), 0, on)


func _placed_player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "Sfx"
	p.unit_size = 9.0
	p.attenuation_filter_cutoff_hz = 20500 # Off.
	return p


func _start(players: Array[Node], sound: String, volume_db: float, pitch_spread: float) -> Node:
	var now := Time.get_ticks_msec()
	if now - _played_at.get(sound, -REPEAT_GAP) < REPEAT_GAP:
		return null
	_played_at[sound] = now
	var which := randi() % int(COUNTS[sound])
	if which == _last.get(sound, -1):
		which = (which + 1) % int(COUNTS[sound])
	_last[sound] = which
	# The front of the list has been playing longest.
	var p: Node = players.pop_front()
	players.append(p)
	p.stream = _streams[sound][which]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	p.play()
	return p
