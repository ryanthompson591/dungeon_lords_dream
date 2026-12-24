extends Node
## Pictures of the crawl without the HUD, as a new hero sees it: godot res://tests/art_scene.tscn -- <out dir>

const JUNCTION := Vector2i(15, 11)


func _ready() -> void:
	reparent.call_deferred(get_tree().root)
	_run.call_deferred(OS.get_cmdline_user_args()[0])


func _run(out: String) -> void:
	get_tree().current_scene = null
	Game.save_path = "user://art_scene.json"
	for x in range(9, 22):
		Game.layout.dig(Vector2i(x, 11))
	for y in range(6, 16):
		Game.layout.dig(Vector2i(15, y))
	for x in range(15, 19):
		Game.layout.dig(Vector2i(x, 7))
	Game.layout.place("chest", Vector2i(16, 11))
	Game.layout.place("skeleton", Vector2i(13, 11))
	Game.layout.place("skeleton", Vector2i(15, 9))
	get_tree().change_scene_to_file("res://scenes/crawl.tscn")
	for i in 4:
		await get_tree().process_frame
	var s = get_tree().current_scene
	s._hud.visible = false
	s.process_mode = Node.PROCESS_MODE_DISABLED
	var at := DungeonView.tile_center(JUNCTION)
	s.hero.position = at + Vector3(0.2, 0, 0.5)
	s.hero.find_child("Model").rotation.y = -1.3
	s._view.focus(s.hero.position)
	var foes := get_tree().get_nodes_in_group("enemies")
	foes[0].position = at + Vector3(-2.6, 0, 0.1)
	foes[0].find_child("Model").rotation.y = 1.4
	foes[1].position = at + Vector3(0.3, 0, -6)
	_pose(s.hero, "1H_Melee_Attack_Slice_Diagonal", 0.3)
	_pose(foes[0], "Idle_Combat", 0.3)
	_pose(foes[1], "Walking_A", 0.3)
	s._view._rock._set_sink(at.z + 1.0)
	s._camera.set_process(false)
	for shot: Array in [["play", Vector3(0, 13.5, 9.5), Vector3(0, 0.8, 0), 42.0], ["close", Vector3(-1.6, 3.6, 6.4), Vector3(-0.4, 0.9, 0), 42.0], ["hero", Vector3(-2.0, 2.3, 2.9), Vector3(0, 1.15, 0), 36.0]]:
		s._camera.fov = shot[3]
		s._camera.look_at_from_position(s.hero.position + shot[1], s.hero.position + shot[2])
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot[0]])
	get_tree().quit()


func _pose(who: Node, anim: String, at: float) -> void:
	var player: AnimationPlayer = who.find_child("AnimationPlayer", true, false)
	player.play(anim)
	player.seek(at, true)
	player.pause()
