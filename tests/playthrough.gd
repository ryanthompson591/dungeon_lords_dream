extends Node
## A bot plays the game with real key presses.
##   godot --headless --fixed-fps 60 res://tests/playthrough.tscn -- <mode>
## loop:   dream, crawl, return, build a house and road, sleep, until a fourth room is dreamed
## death:  stand still and die; the gold already banked must be kept, the run's lost
## mouse:  dream, build a town and change gear with mouse clicks
## chase:  monsters must be able to reach the hero across a whole dungeon
## duels:  fight many skeletons skilfully and by mashing, and report how each goes

var _held := {}
var _failed := false


func _ready() -> void:
	_detach.call_deferred()
	Game.save_path = "user://bot_%d.json" % OS.get_process_id()
	_run.call_deferred(OS.get_cmdline_user_args()[0])


func _run(mode: String) -> void:
	await _frames(2)
	match mode:
		"loop": await _loop()
		"death": await _death()
		"mouse": await _mouse()
		"chase": await _chase()
		"duels": await _duels()
	DirAccess.remove_absolute(Game.save_path)
	print("%s: %s" % [mode.to_upper(), "FAILED" if _failed else "PASS"])
	get_tree().quit(1 if _failed else 0)


func _loop() -> void:
	Game.new_game()
	await _scene("Dream")
	var dream = get_tree().current_scene
	# A skeleton room ahead of the cave mouth, treasure to its left, more skeletons to its right.
	await _place(KEY_1, Vector2i(15, 12))
	await _place(KEY_4, Vector2i(8, 12))
	await _place(KEY_1, Vector2i(22, 12))
	_expect(Game.layout.room_count() == 3, "placed three rooms with the keyboard")
	await _tap(KEY_ENTER)
	_expect(not Game.is_changing() and dream._hint.text != "", "can't wake with rooms unconnected")
	await _tunnel(Vector2i(15, 18), Vector2i(15, 12))
	await _tunnel(Vector2i(15, 12), Vector2i(8, 12))
	await _tunnel(Vector2i(15, 12), Vector2i(22, 12))
	_expect(Game.layout.unreachable_rooms().is_empty(), "joined them with tunnels")
	for i in 12:
		await _tap(KEY_ENTER)
		await _scene("Crawl")
		var had := Game.gold
		await _crawl()
		await _scene("Town")
		print("  day %d: gold %d -> %d, %d reverie, gear %s%s" % [Game.day, had, Game.gold, Game.reverie, Game.gear, " (died)" if Game.hero_died else ""])
		if Game.hero_died:
			_expect(Game.gold == had, "death keeps banked gold")
			await _seconds(2.6)
		if Game.gold >= 104 and not Game.town.is_working("house"):
			var town = get_tree().current_scene
			await _tap(KEY_B)
			_expect(town.building, "B opens building")
			var before := Game.gold
			await _tap(KEY_2)
			await _cursor_to(town, Vector2i(10, 4))
			await _tap(KEY_SPACE)
			_expect(Game.max_hearts() - int(Game.item("charm").get("hearts", 0)) == 3, "the house does nothing without a road")
			await _tap(KEY_1)
			for x: int in [9, 8]:
				await _cursor_to(town, Vector2i(x, 4))
				await _tap(KEY_SPACE)
			_expect(Game.town.is_working("house") and Game.gold == before - 102, "house and two road tiles cost 102")
			await _tap(KEY_B)
			await _frames(5)
		await _walk(Vector3(1.8, 0, -1.8))
		await _tap(KEY_E)
		await _scene("Dream")
		_expect(Game.layout.room_count() >= 3, "last night's dungeon is remembered")
		if Game.reverie >= Game.next_room_cost():
			get_tree().current_scene.grow()
		if Game.town.is_working("house") and Game.room_limit > 3:
			await _place(KEY_3, Vector2i(15, 5))
			await _tunnel(Vector2i(15, 12), Vector2i(15, 5))
			_expect(Game.layout.room_count() == 4 and Game.layout.unreachable_rooms().is_empty(), "reverie allowed a fourth room")
			return
	_expect(false, "house and fourth room within 12 days")


func _place(kind: Key, tile: Vector2i) -> void:
	await _tap(kind)
	await _cursor_to(get_tree().current_scene, tile)
	await _tap(KEY_SPACE)


func _tunnel(from: Vector2i, to: Vector2i) -> void:
	await _place(KEY_5, from)
	await _cursor_to(get_tree().current_scene, to)
	await _tap(KEY_SPACE)


func _cursor_to(scene: Node, tile: Vector2i) -> void:
	for i in 60:
		var d: Vector2i = tile - scene.cursor
		if d == Vector2i.ZERO:
			return
		await _tap((KEY_D if d.x > 0 else KEY_A) if d.x != 0 else (KEY_S if d.y > 0 else KEY_W))
	_expect(false, "cursor reached %s" % tile)


## A cave mouth joined to one room.
func _one_room(kind: String, size: int) -> void:
	Game.layout = DungeonLayout.new()
	Game.layout.add_room(DungeonLayout.room_rect(Vector2i(15, 11), size), kind, 3)
	Game.layout.dig(Game.layout.plan_tunnel(Vector2i(15, 18), Vector2i(15, 11)))


func _death() -> void:
	Game._reset()
	Game.gold = 40
	_one_room("warrior", 4)
	Game.wake_up()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	crawl._gain(25, crawl.hero.position)
	Game.gain_item("sword")
	await _travel(1)
	await _scene("Town")
	_expect(Game.hero_died and Game.gold == 40, "death loses the run's gold and keeps the rest")
	_expect(Game.gear == ["dagger"] and Game.equipped.weapon == "dagger", "death loses the run's gear")
	await _seconds(2.6)
	var before: Vector3 = get_tree().current_scene.hero.position
	await _walk(before + Vector3(2, 0, 2))
	_expect(get_tree().current_scene.hero.position.distance_to(before) > 1.5, "hero can walk after waking in town")


## Monsters must find their way from their room to a hero waiting back at the cave mouth.
func _chase() -> void:
	for kind: String in DungeonLayout.MONSTERS:
		Game._reset()
		Game.layout.add_room(Rect2i(4, 3, 6, 6), kind, 3)
		Game.layout.add_room(Rect2i(20, 6, 5, 5), "treasure", 3)
		Game.layout.dig(Game.layout.plan_tunnel(Vector2i(15, 18), Vector2i(22, 8)))
		Game.layout.dig(Game.layout.plan_tunnel(Vector2i(22, 8), Vector2i(6, 6)))
		get_tree().change_scene_to_file("res://scenes/crawl.tscn")
		await _scene("Crawl")
		var hero: Hero = get_tree().current_scene.hero
		hero.hearts = 999
		var foes := get_tree().get_nodes_in_group("enemies")
		for m: Monster in foes:
			m.state = Monster.State.CHASE
		var hit := [false]
		hero.hearts_changed.connect(func(_n: int): hit[0] = true)
		var frames := 0
		while not hit[0] and frames < 60 * 70:
			await get_tree().physics_frame
			frames += 1
		_expect(hit[0], "%ss cross the whole dungeon and attack (%d s)" % [kind, frames / 60])
		await _frames(60 * 12)
		var near := 0
		for m: Monster in foes:
			near += int(m.global_position.distance_to(hero.global_position) < 13.0)
		_expect(near == foes.size(), "all %d arrive" % foes.size())


func _mouse() -> void:
	Game.new_game()
	await _scene("Dream")
	var dream = get_tree().current_scene
	await _click(dream._size_buttons[4].get_global_rect().get_center())
	await _click(_on_screen(Vector2i(15, 11)))
	await _click(dream._tool_buttons["treasure"].get_global_rect().get_center())
	await _click(_on_screen(Vector2i(8, 12)))
	_expect(Game.layout.rooms.size() == 3 and Game.layout.rooms[1].rect.size.x == 4 and Game.layout.rooms[2].kind == "treasure", "clicking places the chosen rooms")
	await _click(dream._tool_buttons["tunnel"].get_global_rect().get_center())
	await _drag(_on_screen(Vector2i(15, 18)), _on_screen(Vector2i(15, 12)))
	_expect(Game.layout.unreachable_rooms().size() == 1, "dragging digs a tunnel")
	await _click(_on_screen(Vector2i(15, 12)))
	await _click(_on_screen(Vector2i(8, 12)))
	_expect(Game.layout.unreachable_rooms().is_empty(), "clicking both ends digs a tunnel")
	await _click(_on_screen(Vector2i(8, 12)), MOUSE_BUTTON_RIGHT)
	_expect(Game.layout.room_count() == 1, "right-click erases a room")
	await _click(dream._wake.get_global_rect().get_center())
	await _scene("Crawl")
	var hero: Hero = get_tree().current_scene.hero
	await _click(get_viewport().get_visible_rect().size * Vector2(0.9, 0.5))
	_expect(hero.state == Hero.State.ATTACK and hero._facing.x > 0.8, "clicking swings toward the cursor")
	await _tap(KEY_ESCAPE)
	_expect(get_tree().paused, "Esc pauses")
	await _click(Game._pause_menu.find_child("Resume", true, false).get_global_rect().get_center())
	_expect(not get_tree().paused, "Resume resumes")
	Game.gain_item("greatsword")
	Game.equip("dagger")
	await _tap(KEY_C)
	_expect(Game.sheet.visible and get_tree().paused, "C opens the character sheet")
	for b: Button in Game.sheet._gear.find_children("*", "Button", true, false):
		if "Greatsword" in b.text:
			await _click(b.get_global_rect().get_center())
			break
	_expect(Game.equipped.weapon == "greatsword", "clicking gear wears it")
	await _tap(KEY_C)
	_expect(not Game.sheet.visible and not get_tree().paused, "C closes it")
	Game.gold = 500
	Game.return_with_gold(0)
	await _scene("Town")
	var town = get_tree().current_scene
	await _tap(KEY_B)
	await _seconds(1.5)
	await _drag(_on_town(Vector2i(8, 4)), _on_town(Vector2i(12, 4)))
	_expect(Game.town.roads.size() == 5 and Game.gold == 495, "dragging lays road at 1 gold a tile")
	await _click(town._tool_buttons["blacksmith"].get_global_rect().get_center())
	await _click(_on_town(Vector2i(10, 5)))
	_expect(Game.town.is_working("blacksmith"), "clicking builds on the road")
	await _tap(KEY_B)
	await _walk(_in_front_of(Vector2i(10, 5)))
	await _tap(KEY_E)
	_expect(Game.weapon_damage() == 5, "the blacksmith sharpens")


func _in_front_of(corner: Vector2i) -> Vector3:
	return Vector3(corner.x - 7 + 0.5, 0, corner.y - 4 - 1) * 3.0


func _on_town(tile: Vector2i) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(Vector3(tile.x - 7, 0, tile.y - 4) * 3.0)


func _on_screen(tile: Vector2i) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(DungeonView.tile_center(tile))


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_point(at)
	await _frames(2)
	for down: bool in [true, false]:
		_button(at, button, down)
		await _frames(2)


func _drag(from: Vector2, to: Vector2) -> void:
	_point(from)
	await _frames(1)
	_button(from, MOUSE_BUTTON_LEFT, true)
	for i in 41:
		_point(from.lerp(to, i / 40.0), MOUSE_BUTTON_MASK_LEFT)
		await _frames(1)
	_button(to, MOUSE_BUTTON_LEFT, false)
	await _frames(2)


func _point(at: Vector2, held := 0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = get_viewport().get_final_transform() * at # Events arrive in window pixels.
	e.global_position = e.position
	e.button_mask = held
	Input.parse_input_event(e)


func _button(at: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = get_viewport().get_final_transform() * at
	e.global_position = e.position
	e.pressed = down
	Input.parse_input_event(e)


func _duels() -> void:
	# [room, size, weapon, whether a careful player should usually win]
	for match_up: Array in [["skeleton", 3, "dagger", true], ["skeleton", 4, "dagger", true], ["mage", 3, "dagger", true], ["warrior", 3, "dagger", false], ["warrior", 3, "sword", true], ["mage", 4, "sword", false], ["skeleton", 6, "greatsword", false]]:
		for careful: bool in [true, false]:
			var wins := 0
			var hearts := 0
			var rounds := 8
			var time := 0.0
			for i in rounds:
				Game._reset()
				if match_up[2] != "dagger":
					Game.gain_item(match_up[2])
				_one_room(match_up[0], match_up[1])
				Game.phase = "crawl"
				get_tree().change_scene_to_file("res://scenes/crawl.tscn")
				await _scene("Crawl")
				seed(i)
				var hero: Hero = get_tree().current_scene.hero
				await _travel(1)
				var began := Engine.get_physics_frames()
				await _fight(careful)
				time += (Engine.get_physics_frames() - began) / 60.0
				if hero.hearts > 0:
					wins += 1
					hearts += hero.hearts
				else:
					await _scene("Town")
			print("  %d %s, %s, %s: won %d of %d, %.1f hearts left, %.0f s" % [DungeonLayout.MONSTERS_BY_SIZE[match_up[1]], match_up[0], match_up[2], "dodging" if careful else "mashing", wins, rounds, float(hearts) / maxi(wins, 1), time / rounds])
			if careful and match_up[3]:
				_expect(wins >= rounds * 0.75, "a careful player usually wins that")


func _crawl() -> void:
	var crawl = get_tree().current_scene
	var layout: DungeonLayout = Game.layout
	var order := range(1, layout.rooms.size())
	order.sort_custom(func(a: int, b: int): return layout.rooms[a].kind != "treasure" and layout.rooms[b].kind == "treasure")
	for i: int in order:
		await _travel(i)
		if layout.monster_count(layout.rooms[i]) > 0:
			await _fight(true)
		else:
			await _walk(DungeonView.rect_center(layout.rooms[i].rect) + Vector3(0, 0, 0.9))
			await _tap(KEY_E)
			await _seconds(1.0)
		if crawl.hero.state == Hero.State.DEAD:
			return
	_expect(crawl.carried >= layout.total_gold(), "collected all %d gold" % layout.total_gold())
	await _travel(0)
	await _walk(DungeonView.exit_point() + Vector3(0, 0, -1.6))
	await _tap(KEY_E)


## Walks tile to tile until inside a room.
func _travel(room: int) -> void:
	var hero: Hero = get_tree().current_scene.hero
	var goal: Vector2i = Game.layout.rooms[room].rect.get_center()
	var paths: Dictionary = Game.layout.paths_to(goal)
	for i in 200:
		if hero.state == Hero.State.DEAD:
			return
		var here := DungeonView.tile_at(hero.position)
		if Game.layout.region_at(here) == room:
			return
		if DungeonView.tile_center(here).distance_to(hero.position) > 0.8 and i == 0:
			await _walk(DungeonView.tile_center(here))
		await _walk(DungeonView.tile_center(paths[here]))
	_expect(false, "travelled to room %d" % room)


func _fight(careful: bool) -> void:
	var hero: Hero = get_tree().current_scene.hero
	var frames := 0
	while hero.hearts > 0 and frames < 5400:
		var foe: Monster = null
		var threat: Monster = null
		for e: Monster in get_tree().get_nodes_in_group("enemies"):
			if e.state == Monster.State.DORMANT:
				continue
			if foe == null or e.position.distance_to(hero.position) < foe.position.distance_to(hero.position):
				foe = e
			var d := Hero._flat(hero.position - e.position)
			if e.state == Monster.State.WINDUP and e._timer < 0.3 and (e.bolt_range > 0 or d.length() < e.attack_range + 0.8):
				threat = e
		if foe == null:
			break
		var gap := Hero._flat(foe.position - hero.position)
		var weapon_reach: float = Game.item("weapon").reach
		if careful and threat != null:
			var away := Hero._flat(hero.position - threat.position)
			_steer(away.rotated(Vector3.UP, PI / 2) if threat.bolt_range > 0 else away)
			if threat._timer < 0.12 or threat.bolt_range <= 0:
				await _tap(KEY_SPACE)
		elif gap.length() > weapon_reach * 0.85:
			_steer(gap)
		else:
			_steer(Vector3.ZERO)
			if foe.state != Monster.State.RISING:
				await _tap(KEY_J)
		await get_tree().physics_frame
		frames += 1
	_steer(Vector3.ZERO)


func _walk(to: Vector3) -> void:
	var hero: Hero = get_tree().current_scene.hero
	for i in 600:
		if not is_instance_valid(hero) or hero.state == Hero.State.DEAD:
			break
		var d := Hero._flat(to - hero.position)
		if d.length() < 0.3:
			break
		_steer(d)
		await get_tree().physics_frame
		if i == 599:
			_expect(false, "walk to %s got stuck at %s" % [to, hero.position])
	_steer(Vector3.ZERO)
	await get_tree().physics_frame


## Holds real movement keys in the nearest of eight directions.
func _steer(d: Vector3) -> void:
	var n := d.normalized()
	_hold(KEY_A, n.x < -0.38)
	_hold(KEY_D, n.x > 0.38)
	_hold(KEY_W, n.z < -0.38)
	_hold(KEY_S, n.z > 0.38)


func _hold(key: Key, down: bool) -> void:
	if _held.get(key, false) != down:
		_held[key] = down
		_send(key, down)


func _tap(key: Key) -> void:
	_send(key, true)
	await _frames(2)
	_send(key, false)
	await _frames(1)


func _send(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)


func _scene(scene_name: String) -> void:
	for i in 1800:
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s != null and s.name == scene_name and not Game.is_changing():
			await _frames(3)
			return
	_expect(false, "reached %s" % scene_name)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	_failed = _failed or not ok
	print("  ok    " if ok else "  FAIL  ", what)


## Stops being the current scene, so that scene changes don't remove this node.
func _detach() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
