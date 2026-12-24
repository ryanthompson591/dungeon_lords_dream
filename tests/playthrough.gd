extends Node
## A bot plays the game with real key presses.
##   godot --headless --fixed-fps 60 res://tests/playthrough.tscn -- <mode>
## loop:   dream, crawl, return, build the house, sleep, repeat until the house stands
## death:  stand still and die; the gold already banked must be kept, the run's lost
## mouse:  build, wake and swing with mouse clicks only, then pause and resume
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
		"duels": await _duels()
	DirAccess.remove_absolute(Game.save_path)
	print("%s: %s" % [mode.to_upper(), "FAILED" if _failed else "PASS"])
	get_tree().quit(1 if _failed else 0)


func _loop() -> void:
	Game.new_game()
	await _scene("Dream")
	# Skeleton room ahead, treasure either side of it.
	await _tap(KEY_1)
	await _tap(KEY_SPACE)
	await _tap(KEY_A)
	await _tap(KEY_2)
	await _tap(KEY_SPACE)
	await _tap(KEY_D)
	await _tap(KEY_D)
	await _tap(KEY_SPACE)
	_expect(Game.layout.rooms.size() == 3 and Game.layout.total_gold() == 65, "dreamed three rooms with the keyboard")
	for i in 8:
		await _tap(KEY_ENTER)
		await _scene("Crawl")
		var had := Game.gold
		await _crawl()
		await _scene("Town")
		print("  day %d: gold %d -> %d%s" % [Game.day, had, Game.gold, " (died)" if Game.hero_died else ""])
		if Game.hero_died:
			_expect(Game.gold == had, "death keeps banked gold")
			await _seconds(2.6)
		if Game.gold >= Game.HOUSE_COST:
			await _walk(Vector3(6, 0, 3.4))
			await _tap(KEY_E)
			await _seconds(5.5)
			_expect(Game.house_built, "built the house")
			await _tap(KEY_E)
			await _scene("Dream")
			_expect(Game.layout.rooms.size() == 3, "last night's dungeon is remembered")
			await _tap(KEY_ENTER)
			await _scene("Crawl")
			_expect(get_tree().current_scene.hero.hearts == 4, "the house gives a fourth heart")
			return
		await _walk(Vector3(-2, 0, 2.6))
		await _walk(Vector3(-4.2, 0, 2.6))
		await _tap(KEY_E)
		await _scene("Dream")
	_expect(false, "house built within 8 days")


func _death() -> void:
	Game.gold = 40
	Game.layout.place(Vector2i(2, 2), DungeonLayout.SKELETON)
	Game.wake_up()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	crawl._gain(25, crawl.hero.position)
	await _walk(DungeonView.cell_center(Vector2i(2, 2)) + Vector3(2, 0, 3))
	await _scene("Town")
	_expect(Game.hero_died and Game.gold == 40, "death loses the run's gold and keeps the rest")
	await _seconds(2.6)
	var before: Vector3 = get_tree().current_scene.hero.position
	await _walk(before + Vector3(2, 0, 2))
	_expect(get_tree().current_scene.hero.position.distance_to(before) > 1.5, "hero can walk after waking in town")


func _mouse() -> void:
	Game.new_game()
	await _scene("Dream")
	var dream = get_tree().current_scene
	await _click(_on_screen(Vector2i(2, 2)))
	await _click(dream._buttons[DungeonLayout.TREASURE].get_global_rect().get_center())
	await _click(_on_screen(Vector2i(2, 1)))
	_expect(Game.layout.rooms == {Vector2i(2, 2): "skeleton", Vector2i(2, 1): "treasure"}, "clicking places the chosen rooms")
	await _click(_on_screen(Vector2i(2, 2)), MOUSE_BUTTON_RIGHT)
	_expect(Game.layout.rooms.size() == 2, "right-click can't cut off a room")
	await _click(_on_screen(Vector2i(2, 1)), MOUSE_BUTTON_RIGHT)
	_expect(Game.layout.rooms.size() == 1, "right-click removes a room")
	await _click(dream._wake.get_global_rect().get_center())
	await _scene("Crawl")
	var hero: Hero = get_tree().current_scene.hero
	await _click(get_viewport().get_visible_rect().size * Vector2(0.9, 0.5))
	_expect(hero.state == Hero.State.ATTACK and hero._facing.x > 0.8, "clicking swings toward the cursor")
	await _tap(KEY_ESCAPE)
	_expect(get_tree().paused, "Esc pauses")
	await _click(Game._pause_menu.find_child("Resume", true, false).get_global_rect().get_center())
	_expect(not get_tree().paused, "Resume resumes")


func _on_screen(cell: Vector2i) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(DungeonView.cell_center(cell))


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	at = get_viewport().get_final_transform() * at # Events arrive in window pixels.
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	await _frames(2)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


func _duels() -> void:
	Engine.max_fps = 0
	for style: String in ["dodging", "mashing"]:
		var wins := 0
		var hearts := 0
		var rounds := 12
		var time := 0.0
		for i in rounds:
			Game.layout = DungeonLayout.new()
			Game.layout.place(Vector2i(2, 2), DungeonLayout.SKELETON)
			Game.phase = "crawl"
			get_tree().change_scene_to_file("res://scenes/crawl.tscn")
			await _scene("Crawl")
			seed(i)
			var began := Engine.get_physics_frames()
			var hero: Hero = get_tree().current_scene.hero
			await _walk(DungeonView.cell_center(Vector2i(2, 2)) + Vector3(randf_range(-2, 2), 0, 3.5))
			await _fight(style == "dodging")
			time += (Engine.get_physics_frames() - began) / 60.0
			if hero.hearts > 0:
				wins += 1
				hearts += hero.hearts
			else:
				await _scene("Town")
		print("  %s: won %d of %d, %.1f hearts left on a win, %.0f s each" % [style, wins, rounds, float(hearts) / maxi(wins, 1), time / rounds])
		if style == "dodging":
			_expect(wins >= rounds - 2, "a careful player usually wins")


func _crawl() -> void:
	var crawl = get_tree().current_scene
	var layout: DungeonLayout = Game.layout
	var stops: Array = layout.rooms.keys()
	for cell: Vector2i in stops:
		await _travel(cell)
		if layout.rooms[cell] == DungeonLayout.SKELETON:
			await _fight(true)
		else:
			await _walk(DungeonView.cell_center(cell) + Vector3(0, 0, 0.9))
			await _tap(KEY_E)
			await _seconds(1.0)
		if crawl.hero.state == Hero.State.DEAD:
			return
	_expect(crawl.carried == layout.total_gold(), "collected all %d gold" % layout.total_gold())
	await _travel(DungeonLayout.ENTRANCE)
	await _walk(Vector3(0, 0, 4.4))
	await _tap(KEY_E)


## Walks cell to cell, lining up with each doorway.
func _travel(to: Vector2i) -> void:
	var hero: Hero = get_tree().current_scene.hero
	while true:
		var here := DungeonView.cell_at(hero.position)
		if here == to or hero.state == Hero.State.DEAD:
			return
		var a := DungeonView.cell_center(here)
		var way := (DungeonView.cell_center(Game.layout.next_step(here, to)) - a).normalized()
		var side := Vector3(0, 0, 2.0) if way.x != 0 else Vector3.ZERO
		if way.x != 0 or absf(hero.position.x - a.x) > 0.5:
			await _walk(a + way * 3.6 + side)
		await _walk(a + way * 4.6)
		await _walk(a + way * 7.6)


func _fight(careful: bool) -> void:
	var hero: Hero = get_tree().current_scene.hero
	var frames := 0
	while hero.hearts > 0 and frames < 3600:
		var foe: Skeleton = null
		for e: Skeleton in get_tree().get_nodes_in_group("enemies"):
			if e.state != Skeleton.State.DORMANT and (foe == null or e.position.distance_to(hero.position) < foe.position.distance_to(hero.position)):
				foe = e
		if foe == null:
			break
		var gap := Hero._flat(foe.position - hero.position)
		if careful and foe.state == Skeleton.State.WINDUP and gap.length() < 3.4:
			_steer(-gap)
			if foe._timer < 0.3:
				await _tap(KEY_SPACE)
		elif gap.length() > 2.0:
			_steer(gap)
		else:
			_steer(Vector3.ZERO)
			if foe.state != Skeleton.State.RISING:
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
