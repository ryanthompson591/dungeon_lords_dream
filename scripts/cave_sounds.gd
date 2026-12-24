class_name CaveSounds
extends Node
## Makes the crawl uneasy. Listens for danger to drive the music, and in the quiet plays far-off noises
## somewhere in the dark. When the hero is badly hurt, all he hears clearly is his own heart.

const CALM_AFTER := 3.0 # Seconds without an awake monster before the drums leave.
const FAR := 11.0
const HEART_BELOW := 0.3 # Share of hitpoints.

var _calm := CALM_AFTER
var _next_dread := randf_range(6.0, 12.0)
var _next_drip := 2.0
var _next_beat := 0.0
var _boss_awake := false


func _ready() -> void:
	Music.play("crawl")


func _process(delta: float) -> void:
	var hero: Hero = get_tree().get_first_node_in_group("hero")
	if hero == null or hero.state == Hero.State.DEAD:
		return
	var hunted := false
	var boss := false
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m.state != Monster.State.DORMANT:
			hunted = true
			boss = boss or m.is_in_group("boss")
	_calm = 0.0 if hunted else _calm + delta
	if boss != _boss_awake:
		_boss_awake = boss
		Music.play("boss" if boss else "crawl")
		if boss:
			Music.sting("boss_wakes")
	Music.danger(_calm < CALM_AFTER)

	_next_drip -= delta
	if _next_drip <= 0.0:
		_next_drip = randf_range(3.0, 9.0)
		_somewhere("drip", hero, 5.0)
	_next_dread -= delta * float(_calm >= CALM_AFTER)
	if _next_dread <= 0.0:
		_next_dread = randf_range(13.0, 28.0)
		_somewhere("dread", hero, FAR)
	_next_beat -= delta
	if _next_beat <= 0.0 and hero.hitpoints < hero.max_hitpoints * HEART_BELOW:
		_next_beat = 1.1
		Sfx.play("heartbeat", 0.0, 0.0)


func _somewhere(sound: String, hero: Hero, away: float) -> void:
	Sfx.play_at(sound, hero.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * away, 0.0, 0.12)
