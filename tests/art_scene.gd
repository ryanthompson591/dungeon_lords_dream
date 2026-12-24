extends Node
## Pictures of the crawl without the HUD, as a new hero sees it: godot res://tests/art_scene.tscn -- <out dir>

const JUNCTION := DungeonLayout.ENTRANCE.position + Vector2i(1, -5)


func _ready() -> void:
	reparent.call_deferred(get_tree().root)
	_run.call_deferred(OS.get_cmdline_user_args()[0])


func _run(out: String) -> void:
	get_tree().current_scene = null
	Game.save_path = "user://art_scene.json"
	for i in range(-6, 7):
		Game.layout.dig(JUNCTION + Vector2i(i, 0))
		if i < 5:
			Game.layout.dig(JUNCTION + Vector2i(0, i))
	Game.layout.place("chest", JUNCTION + Vector2i.RIGHT)
	Game.layout.place("skeleton", JUNCTION + Vector2i(-2, 0))
	Game.layout.place("skeleton", JUNCTION + Vector2i(0, -2))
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
	for shot: Array in [["play", Vector3(0, 13.5, 9.5), Vector3(0, 0.8, 0), 42.0], ["close", Vector3(-1.6, 3.6, 6.4), Vector3(-0.4, 0.9, 0), 42.0], ["hero", Vector3(-1.9, 2.1, 2.7), Vector3(0, 1.2, 0), 36.0]]:
		await _shoot(s, "%s/%s.png" % [out, shot[0]], s.hero.position, shot[1], shot[2], shot[3])
	# Every outfit side by side, in the cave mouth.
	s._view._rock._set_sink(100.0)
	var outfits := ["rags", "leather", "chain", "plate"]
	for i in outfits.size():
		var m: Node3D = load("res://assets/characters/dreamer.glb").instantiate()
		m.scale = Vector3.ONE * 1.18
		m.position = Vector3((i - 1.5) * 1.5, 0, -1.5)
		m.rotation.y = (1.5 - i) * 0.12
		s.add_child(m)
		for o: Node3D in m.find_children("Outfit_*", "", true, false):
			o.visible = o.name == "Outfit_" + outfits[i]
		_pose(m, "Idle", 0.2)
	for x: float in [-2.5, 2.5]:
		var light := OmniLight3D.new()
		light.position = Vector3(x, 3.2, 2.0)
		light.light_color = Color("ffd2a0")
		light.light_energy = 3.0
		light.omni_range = 9.0
		light.shadow_enabled = x < 0
		s.add_child(light)
	await _shoot(s, out + "/outfits.png", Vector3(0, 0, -1.5), Vector3(0, 2.0, 6.6), Vector3(0, 1.12, 0), 34.0)
	get_tree().quit()


func _shoot(s: Node, path: String, at: Vector3, from: Vector3, to: Vector3, fov: float) -> void:
	s._camera.fov = fov
	s._camera.look_at_from_position(at + from, at + to)
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


func _pose(who: Node, anim: String, at: float) -> void:
	var player: AnimationPlayer = who.find_child("AnimationPlayer", true, false)
	player.play(anim)
	player.seek(at, true)
	player.pause()
