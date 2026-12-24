extends Node
## Saves a picture of each screen: godot res://tests/screenshots.tscn -- <out dir> <screen>
## Screens: title, dream, tunneling, crawl, tunnel, fight, warriors, mages, chest, sheet, camp, town, build

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_detach.call_deferred()
	_run.call_deferred(args[0], args[1])


func _run(out: String, screen: String) -> void:
	Game.save_path = "user://screenshots_%s.json" % screen
	Game.reverie = 14
	Game.room_limit = 6
	for r: Array in [[Vector2i(15, 11), 5, "skeleton"], [Vector2i(7, 12), 3, "treasure"], [Vector2i(24, 11), 4, "mage"], [Vector2i(15, 3), 6, "warrior"], [Vector2i(5, 4), 5, "treasure"]]:
		Game.layout.add_room(DungeonLayout.room_rect(r[0], r[1]), r[2], 6)
	for t: Array in [[Vector2i(15, 18), Vector2i(15, 11)], [Vector2i(15, 11), Vector2i(7, 12)], [Vector2i(15, 11), Vector2i(24, 11)], [Vector2i(24, 11), Vector2i(15, 3)], [Vector2i(7, 12), Vector2i(5, 4)]]:
		Game.layout.dig(Game.layout.plan_tunnel(t[0], t[1]))
	Game.gold = 340
	Game.gain_item("round_shield")
	Game.gain_item("sword")
	Game.gain_item("lucky_coin")
	Game.potions = 2
	if screen in ["town", "build"]:
		for x in range(3, 13):
			Game.town.roads[Vector2i(x, 5)] = true
		Game.town.roads[Vector2i(7, 3)] = true
		Game.town.buildings = {"house": Vector2i(8, 3), "blacksmith": Vector2i(9, 6), "tavern": Vector2i(4, 6), "church": Vector2i(4, 3), "guild": Vector2i(11, 3), "inn": Vector2i(1, 1)}
	var scene: String = {"fight": "crawl", "warriors": "crawl", "mages": "crawl", "chest": "crawl", "tunnel": "crawl", "sheet": "crawl", "build": "town", "camp": "town", "tunneling": "dream"}.get(screen, screen)
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene)
	await _frames(8)
	var s = get_tree().current_scene
	match screen:
		"fight", "warriors", "mages":
			var foe: Monster = null
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				if m.kind == {"fight": "skeleton", "warriors": "warrior", "mages": "mage"}[screen]:
					foe = m
			await _stand(DungeonView.rect_center(Game.layout.rooms[foe.room].rect) + Vector3(1, 0, 4))
			while foe.state != Monster.State.WINDUP or foe._timer > 0.25:
				await get_tree().process_frame
			for m: Monster in get_tree().get_nodes_in_group("enemies"):
				if m.global_position.distance_to(s.hero.global_position) < 5.0:
					m.take_hit(s.hero.global_position, 3, 5.0)
			await get_tree().create_timer(0.25).timeout
		"chest":
			await _stand(s.chests[0].node.position + Vector3(0, 0, 1.6))
			s._open(s.chests[0])
			await get_tree().create_timer(0.7).timeout
		"tunnel":
			await _stand(DungeonView.tile_center(Vector2i(15, 15)))
			await get_tree().create_timer(0.5).timeout
		"sheet":
			Game.sheet.open()
		"build":
			s.start_building()
			s.choose_tool("road")
			s._move_cursor(Vector2i(7, 7))
			await get_tree().create_timer(1.5).timeout
		"town":
			await _stand(Vector3(3, 0, 4))
		"camp":
			await _stand(Vector3(0, 0, -4))
		"tunneling":
			Game.layout.erase(Vector2i(20, 11))
			s._refresh()
			s.choose_tool("tunnel")
			s._tunnel_from = Vector2i(7, 12)
			s._move_cursor(Vector2i(15, 3))
	if not screen in ["fight", "warriors", "mages"]:
		await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, screen])
	get_tree().quit()


func _stand(at: Vector3) -> void:
	var s = get_tree().current_scene
	s.hero.position = at
	s._camera.snap()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Stops being the current scene, so that scene changes don't remove this node.
func _detach() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
