extends Node
## Saves a picture of each screen: godot res://tests/screenshots.tscn -- <out dir> <screen>
## Screens: title, dream, crawl, fight, chest, town, house

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_detach.call_deferred()
	_run.call_deferred(args[0], args[1])


func _run(out: String, screen: String) -> void:
	Game.save_path = "user://screenshots_%s.json" % screen
	for r in [[Vector2i(2, 2), "skeleton"], [Vector2i(1, 2), "treasure"], [Vector2i(2, 1), "skeleton"]]:
		Game.layout.place(r[0], r[1])
	Game.gold = 135
	var scene: String = {"fight": "crawl", "chest": "crawl", "house": "town"}.get(screen, screen)
	Game.house_built = false
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene)
	await _frames(8)
	var s = get_tree().current_scene
	match screen:
		"fight":
			s.hero.position = Vector3(2.6, 0, -11.5)
			s._camera.snap()
			await get_tree().create_timer(0.5).timeout
			var foe: Skeleton = get_tree().get_first_node_in_group("enemies")
			while foe.state != Skeleton.State.WINDUP or foe._timer > 0.25:
				await get_tree().process_frame
		"chest":
			s.hero.position = Vector3(-12, 0, -10.8)
			s._camera.snap()
			await get_tree().create_timer(0.5).timeout
			s._open(s.chests[0])
			await get_tree().create_timer(0.6).timeout
		"house":
			s.hero.position = Vector3(2.2, 0, 3.2)
			s._camera.snap()
			s._build_house()
			await get_tree().create_timer(3.4).timeout
	if screen != "fight":
		await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, screen])
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Stops being the current scene, so that scene changes don't remove this node.
func _detach() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
