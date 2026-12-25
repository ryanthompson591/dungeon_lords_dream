extends Node
## Background music and ambience, one piece for each part of the game, and the volume settings.
## tools/make_music.py composes the tracks.

const VOLUME := -6.0 # Under the sound effects.
const SILENT := -60.0
const FADE := 1.6
const DUCKED := -9.0 # How far the music drops under a sting.
const AIR := {"title": "dungeon_air", "crawl": "dungeon_air", "boss": "dungeon_air", "town": "town_air"}
const SETTINGS := "user://settings.cfg"

var playing := ""

var _player: AudioStreamPlayer
var _air: AudioStreamPlayer
var _air_name := ""
var _sting := AudioStreamPlayer.new()
var _crawl := AudioStreamSynchronized.new() # The crawl, with the fight laid over it.
var _danger := false
var _fight_db := SILENT
var _fight_tween: Tween
var _duck: Tween


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_sting.bus = "Music"
	add_child(_sting)
	_crawl.stream_count = 2
	_crawl.set_sync_stream(0, _track("crawl"))
	_crawl.set_sync_stream(1, _track("fight"))
	_set_fight(SILENT)
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	for bus in ["Music", "Sfx"]:
		_apply_volume(saved.get_value("volume", bus, 1.0), bus)


## Fades to another track: title, dream, crawl, boss or town. An empty name fades to silence.
func play(track: String, echo := true) -> void:
	Sfx.set_echo(echo and track in ["crawl", "boss"])
	if track == playing:
		return
	playing = track
	_fade_out(_player)
	_player = null
	if track != "":
		if track == "crawl":
			_danger = false
			_set_fight(SILENT)
		_player = _fade_in(_crawl if track == "crawl" else _track(track), VOLUME)
	var air: String = AIR.get(track, "")
	if air != _air_name:
		_air_name = air
		_fade_out(_air)
		_air = _fade_in(load("res://assets/audio/%s.ogg" % air), 0.0) if air != "" else null


## Brings the drums in over the crawl while something is hunting the hero.
func danger(on: bool) -> void:
	if on == _danger:
		return
	_danger = on
	if _fight_tween:
		_fight_tween.kill()
	_fight_tween = create_tween()
	_fight_tween.tween_method(_set_fight, maxf(_fight_db, -30.0), 0.0 if on else SILENT, 0.7 if on else 5.0)


## Plays a short piece once, over the music: level_up, built, fallen, asleep or boss_wakes.
func sting(piece: String) -> void:
	_sting.stream = load("res://assets/music/%s.ogg" % piece)
	_sting.volume_db = VOLUME + 3.0
	_sting.play()
	if _player == null:
		return
	if _duck:
		_duck.kill()
	_duck = _player.create_tween()
	_duck.tween_property(_player, "volume_db", VOLUME + DUCKED, 0.25)
	_duck.tween_interval(2.0)
	_duck.tween_property(_player, "volume_db", VOLUME, 2.0)


func volume(bus: String) -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)))


func set_volume(level: float, bus: String) -> void:
	_apply_volume(level, bus)
	var saved := ConfigFile.new()
	for b in ["Music", "Sfx"]:
		saved.set_value("volume", b, volume(b))
	saved.save(SETTINGS)


func _apply_volume(level: float, bus: String) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(level, 0.0001)))


func _track(track: String) -> AudioStream:
	return load("res://assets/music/%s.ogg" % track)


func _set_fight(db: float) -> void:
	_fight_db = db
	_crawl.set_sync_stream_volume(1, db)


func _fade_in(stream: AudioStream, to: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "Music" if to == VOLUME else "Sfx"
	p.volume_db = -30.0
	add_child(p)
	p.play()
	p.create_tween().tween_property(p, "volume_db", to, FADE)
	return p


func _fade_out(p: AudioStreamPlayer) -> void:
	if p == null:
		return
	if _duck:
		_duck.kill()
	var tween := p.create_tween()
	tween.tween_property(p, "volume_db", SILENT, FADE)
	tween.tween_callback(p.queue_free)
