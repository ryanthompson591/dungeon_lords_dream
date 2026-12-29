extends Node
## A bot plays the game with real key presses.
##   godot --headless --fixed-fps 60 res://tests/playthrough.tscn -- <mode>
## intro:  play, step through and skip the opening comic, then start the first night
## loop:   dream, crawl, return, build a house and road, sleep, and grow the dungeon
## saves:  save to a slot with the keyboard, load it, play each ready-made start, and lose nothing on the way
## corners: let a crowd walk along the walls of the far bank, and see that nobody sticks to a corner
## death:  stand still and die; the money already his must be kept, the run's lost
## mouse:  dream, build a town and change gear with mouse clicks
## trips:  leave the dungeon and come back: the dead stay dead, wounds stay, and sleep resets it all
## doors:  only the hero opens them, and then they stay open for monsters too
## things: drag things between a chest, the altar, the store, the treasury and the pack
## drops:  what monsters drop: pick it up, leave some lying, and sacrifice it on the altar
## chests: kills fill the chests and opening one empties them
## chase:  monsters must be able to reach the hero across a whole dungeon
## bosses: fight each boss in its hall with good gear
## land:   walk over the hills and the bridge, and push against the river and the map's edges
## people: build for people, watch them walk the roads, and learn a town tech
## indoors: go into every building, trade with the smith, talk to an adventurer and sleep in bed
## allies: recruit and train allies with the keyboard, and see them follow, help, get hurt and stay down
## ally_fights: the same fights with and without allies, and who did the damage
## burning: open the path south, take it to the burning town, leave, die there, and beat its boss to unlock it
## news: be told what is new to the dungeon at night, and who has come to town in the morning
## lord: wake with an inn, a boss and Laura home, see the lord, and get the guild
## act2: come home from beating the Hollow King, see the second act open, make the house a manor and go in
## valley: go to the dungeon and the valley with their keys, win the iron mines and the Bone King's Hoard, and unlock what they bring
## valley_fights: fight through both with heroes of different levels
## burning_fights: fight through the burning town with heroes of different levels
## duels:  fight many skeletons skilfully and by mashing, and report how each goes
## rooms: find a special room on a quest, go back for one after it is won, and place one in the dream
## rooms_used: drink, pick mushrooms, take the gold and free a captive in his own dungeon, and sell the mushrooms
## skills: use every skill and spell with its key, and the skills page
## gifted: the same fights with and without using what a hero of that level can do, to see how much it helps
## newfoes: the same for the other kinds of monster
## stairs: build stairs and a second level with the keys, go down and up, fight there, and find everything as he left it
## moves: every special attack of the goblins, kobolds and orcs, and that archers shoot arrows
## lower_fights: fight what lives on the second level with heroes of different levels. A new hero must lose, and a strong one win

const MISSES := 0.25
## [monsters, weapon, whether a careful player should usually win]
const OLD_FOES := [[["skeleton"], "dagger", true], [["skeleton", "skeleton"], "dagger", true], [["mage"], "dagger", true], [["warrior"], "dagger", false], [["warrior"], "sword", true], [["skeleton", "mage", "skeleton"], "sword", false], [["warrior", "mage", "warrior", "skeleton", "mage"], "greatsword", false]]
const NEW_FOES := [[["boneling"], "dagger", true], [["burster"], "dagger", true], [["ghoul"], "dagger", true], [["guard"], "dagger", true], [["skeleton", "gravecaller"], "sword", true]]

var _held := {}
var _pointer := Vector2.ZERO
var _failed := false
var _gifted := false # Whether the bot uses his skills and spells in fights.
var _spotted := {} # Monster -> whether the bot noticed its current wind-up. Like a person, it misses some.


func _ready() -> void:
	_detach.call_deferred()
	Game.save_path = "user://bot_%d.json" % OS.get_process_id()
	_run.call_deferred(OS.get_cmdline_user_args()[0])


func _run(mode: String) -> void:
	Game.drop_chance = 0.0 # So that only the test of drops has any, besides those of bosses.
	await _frames(2)
	match mode:
		"intro": await _intro()
		"loop": await _loop()
		"saves": await _saves()
		"death": await _death()
		"mouse": await _mouse()
		"run": await _run_about()
		"corners": await _corners()
		"chase": await _chase()
		"trips": await _trips()
		"doors": await _doors()
		"chests": await _chests()
		"drops": await _drops()
		"things": await _things()
		"bosses": await _bosses()
		"land": await _land()
		"duels": await _duels(OLD_FOES)
		"newfoes": await _duels(NEW_FOES)
		"skills": await _skills()
		"stairs": await _stairs()
		"traps": await _traps()
		"moves": await _moves()
		"rooms": await _rooms()
		"rooms_used": await _rooms_used()
		"lower_fights": await _lower_fights()
		"gifted": await _compare_gifted()
		"people": await _people()
		"burning": await _burning()
		"news": await _news()
		"lord": await _lord()
		"raid": await _raid()
		"raid_fights": await _raid_fights()
		"edric": await _edric()
		"act2": await _act_2()
		"turnip": await _turnip()
		"goblin_fights": await _goblin_fights()
		"goblin_levels": await _goblin_levels()
		"crypt": await _crypt()
		"crypt_fights": await _crypt_fights()
		"valley": await _valley()
		"valley_fights": await _valley_fights()
		"burning_fights": await _burning_fights()
		"indoors": await _indoors()
		"allies": await _allies()
		"ally_fights": await _ally_fights()
	Saves.remove_all()
	print("%s: %s" % [mode.to_upper(), "FAILED" if _failed else "PASS"])
	get_tree().quit(1 if _failed else 0)


func _intro() -> void:
	# Skipping, with a save that must survive until the intro is over.
	Game.money = 7
	Game.save_game()
	var intro := await _open_intro()
	Game.money = 0
	_expect(Game.load_game() and Game.money == 7, "the old save is kept during the intro")
	await _tap(KEY_ESCAPE)
	await _scene("Dream")
	_expect(Game.money == 0 and Game.day == 1, "Esc skips to a new game")
	# Stepping: one press shows the rest of a panel, the next brings another. Clicks work too.
	intro = await _open_intro()
	await _tap(KEY_SPACE)
	_expect(intro._panel == 0 and intro._texts.get_child(0).modulate.a == 1.0, "a press finishes the panel")
	await _click(Vector2(640, 360))
	_expect(intro._panel == 1, "a click brings the next panel")
	for i in 600:
		if get_tree().current_scene != intro or Game.is_changing():
			break
		await _tap(KEY_SPACE)
	await _scene("Dream")
	# Left alone, it plays every panel by itself.
	intro = await _open_intro()
	var seen := {}
	var frames := 0
	while is_instance_valid(intro) and not Game.is_changing() and frames < 60 * 120:
		seen[intro._pages[intro._page].panels[intro._panel].id] = true
		frames += 1
		await get_tree().process_frame
	await _scene("Dream")
	print("  %d panels in %d seconds" % [seen.size(), frames / 60])
	_expect(seen.size() == 16 and Music.playing == "dream", "all 16 panels play")


func _open_intro() -> Node:
	Game.change_scene("res://scenes/title.tscn")
	await _scene("Title")
	var title := get_tree().current_scene
	title._start()
	await _scene("Intro")
	return get_tree().current_scene


func _saves() -> void:
	Game.new_game()
	await _scene("Dream")
	# Every start opens, in town and in its dungeon.
	for i in StoryStarts.ALL.size():
		Game.start_from(i)
		await _scene("Town")
		_expect(Game.level == StoryStarts.ALL[i].level, "start: %s" % StoryStarts.ALL[i].name)
		Game.enter_dungeon()
		await _scene("Crawl")
		await _frames(20)
	await _tap(KEY_ESCAPE)
	_expect(get_tree().paused and Game._save_button.disabled, "he can't save inside the dungeon")
	await _tap(KEY_ESCAPE)
	Game.start_from(1)
	await _scene("Town")
	# Saving, with the keyboard.
	Game.money = 777
	await _tap(KEY_ESCAPE)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_expect(Game.saves.visible, "the save page opens")
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_expect(int(Saves.read(Saves.path("slot", 2)).get("money", 0)) == 777, "a slot is saved")
	Game.money = 888
	await _tap(KEY_ENTER)
	_expect(int(Saves.read(Saves.path("slot", 2)).money) == 777, "a used slot asks first")
	await _tap(KEY_ENTER)
	_expect(int(Saves.read(Saves.path("slot", 2)).money) == 888, "and is replaced on the second press")
	await _tap(KEY_ESCAPE)
	_expect(not Game.saves.visible and get_tree().paused, "Esc goes back to the pause menu")
	await _tap(KEY_ESCAPE)
	_expect(not get_tree().paused, "and then back to the game")
	# A new game keeps the old one, and the slot loads from the title.
	Game.money = 999
	Game.save_game()
	Game.new_game()
	await _scene("Dream")
	_expect(int(Saves.read(Saves.path("left", 1)).money) == 999, "the game he left is kept")
	Game.change_scene("res://scenes/title.tscn")
	await _scene("Title")
	Game.saves.open_to_load()
	await _tap(KEY_ENTER)
	await _scene("Town")
	_expect(Game.money == 888 and Game.level == 5 and not Game.saves.visible, "a slot loads from the title")
	# Every morning is kept, up to a number.
	for i in 7:
		Game.sleep()
		await _scene("Dream")
		Game.wake_up()
		await _scene("Town")
	_expect(int(Saves.read(Saves.path("morning", 1)).day) == Game.day and Saves.exists("morning", 5) and not Saves.exists("morning", 6), "the last 5 mornings are kept")
	# The lord still comes when that morning is loaded.
	Game.start_from(4)
	await _scene("Town")
	Game.town.lord_visited = false
	Game.sleep()
	await _scene("Dream")
	Game.wake_up()
	await _scene("Lord")
	_expect(Game.load_from(Saves.path("morning", 1)), "the lord's morning loads")
	await _scene("Dream")
	_expect(Game.lord_is_coming(), "and he is still coming")


func _loop() -> void:
	Game.new_game()
	await _scene("Dream")
	# A tunnel north from the cave mouth, digging with the keys.
	await _tap(KEY_1)
	for y in range(16, 8, -1):
		await _cursor_to(_at(15, y))
		await _tap(KEY_SPACE)
	await _dream_up(KEY_1, KEY_1, _at(15, 13))
	await _dream_up(KEY_1, KEY_1, _at(15, 10))
	await _dream_up(KEY_3, KEY_1, _at(15, 9))
	_expect(Game.layout.tunnels.size() == 8 and Game.layout.things.size() == 3 and Game.reverie == 30 - 8 - 15, "dug and placed with the keyboard")
	var next_y := 8
	for i in 14:
		await _tap(KEY_ENTER)
		await _scene("Town")
		await _into_cave()
		var had := Game.money
		var reverie_before := Game.reverie
		await _crawl()
		await _scene("Town")
		if Game.hero_died:
			_expect(Game.money == had, "death keeps the money he had")
			await _seconds(2.6)
		if Game.money >= 1040 and not Game.town.has_any("house"):
			await _build_house()
		await _walk(Vector3(1.8, 0, -1.8))
		await _tap(KEY_E)
		await _scene("Dream")
		print("  day %d: %s, +%d reverie, level %d, %d monsters, gear %s%s" % [Game.day - 1, Money.text(Game.money), Game.reverie - reverie_before, Game.level, Game.layout.monster_count(), _owned(), " (died)" if Game.hero_died else ""])
		if Game.town.is_working("house") and Game.level >= 3:
			return
		# Grow the dungeon with the night's reverie.
		for n in 6:
			if next_y > 1 and Game.reverie >= 1:
				await _dream_up(KEY_4, KEY_1, _at(15, next_y))
				next_y -= 1
		if Game.reverie >= 5:
			await _dream_up(KEY_1, KEY_1, _at(15, next_y + 1))
		if Game.reverie >= 5:
			await _dream_up(KEY_3, KEY_1, _at(15, next_y + 2))
	_expect(false, "house and level 3 within 14 days")


## A dungeon tile, counted so that the middle of the cave mouth is (15, 18).
func _at(x: int, y: int) -> Vector2i:
	return DungeonLayout.ENTRANCE.get_center() + Vector2i(x - 15, y - 18)


func _build_house() -> void:
	var town = get_tree().current_scene
	await _tap(KEY_B)
	_expect(town.building, "B opens building")
	var before := Game.money
	await _place(KEY_2, TownLayout.CAMPFIRE + Vector2i(3, 0))
	_expect(not Game.town.is_working("house"), "the house does nothing without a road")
	await _place(KEY_1, TownLayout.CAMPFIRE + Vector2i(2, 0))
	await _place(KEY_1, TownLayout.CAMPFIRE + Vector2i(1, 0))
	_expect(Game.money == before - 1020, "house and two road tiles cost 10 silver 20 copper")
	_expect(not Game.town.is_working("house") and Game.town.days_left("house") == 3, "and it will take three days")
	await _tap(KEY_B)
	await _frames(5)


## Chooses a tool by its number key and uses it on a tile.
func _place(tool: Key, tile: Vector2i) -> void:
	await _tap(tool)
	await _cursor_to(tile)
	await _tap(KEY_SPACE)


## The same in the dream, where Shift and a number first opens the tool's category.
func _dream_up(category: Key, tool: Key, tile: Vector2i) -> void:
	_send(category, true, true)
	await _frames(2)
	_send(category, false, true)
	await _place(tool, tile)


func _cursor_to(tile: Vector2i) -> void:
	for i in 60:
		var d: Vector2i = tile - get_tree().current_scene.cursor
		if d == Vector2i.ZERO:
			return
		await _tap((KEY_D if d.x > 0 else KEY_A) if d.x != 0 else (KEY_S if d.y > 0 else KEY_W))
	_expect(false, "cursor reached %s" % tile)


## A straight tunnel north with these things at its far end, two tiles apart.
func _simple_dungeon(kinds: Array) -> void:
	Game.layout = DungeonLayout.new()
	for y in range(3, 17):
		Game.layout.dig(_at(15, y))
	for i in kinds.size():
		Game.layout.place(kinds[i], _at(15, 12 - i * 2))


func _into_cave() -> void:
	if get_tree().current_scene.hero.position.z > -6:
		await _walk(Vector3(3.5, 0, -6))
	await _walk(TownLand.CAVE + Vector3(1, 0, 4))
	await _tap(KEY_E)
	await _scene("Crawl")


func _trips() -> void:
	Game._reset()
	_simple_dungeon(["skeleton", "boneling", "chest", "chest"])
	Game.enter_dungeon()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	var foes := get_tree().get_nodes_in_group("enemies")
	_expect(foes.size() == 4, "a skeleton and three bonelings")
	for i in 2: # The skeleton and one boneling.
		foes[i].take_hit(crawl.hero.position, 999, 1.0)
	crawl._open(crawl.chests[0])
	await _seconds(1.0)
	_expect(not crawl._chest_panel.visible and not get_tree().paused and crawl.chests.all(func(c): return c.left.is_empty()), "what was in the chest is his at once")
	foes[2].take_hit(crawl.hero.position, 999, 1.0)
	var held: int = crawl.chest_coins
	var carried: int = crawl.carried
	_expect(held > 0 and carried > 0, "money in his pockets and in the other chest")
	crawl.hero.guard_used = 99 # The chest may have held a shield, or armor that softens the blow.
	crawl.hero.take_hit(Vector3.ZERO, 30)
	var lost: int = crawl.hero.max_hitpoints - crawl.hero.hitpoints
	await _seconds(1.0)
	await _leave()
	_expect(Game.money == carried and get_tree().current_scene.hero.position.distance_to(TownLand.CAVE) < 6.0, "he comes out of the cave with the money")
	await _into_cave()
	crawl = get_tree().current_scene
	_expect(get_tree().get_nodes_in_group("enemies").size() == 1 and crawl.chests[0].open and not crawl.chests[1].open and crawl.chest_coins == held, "the dungeon is as he left it")
	_expect(lost > 0 and crawl.hero.hitpoints == crawl.hero.max_hitpoints - lost, "his wounds came with him")
	crawl.hero.guard_used = 99
	crawl.hero.take_hit(Vector3.ZERO, 9999)
	await _scene("Town")
	_expect(Game.why_not_enter() != "", "after dying he must sleep before going back")
	Game.sleep()
	await _scene("Dream")
	Game.wake_up()
	await _scene("Town")
	_expect(Game.why_not_enter() == "" and Game.hitpoints_now() == Game.max_hitpoints() and Game.today.slain.is_empty(), "sleep heals him and refills the dungeon")


func _doors() -> void:
	for kind: String in ["skeleton", "mage", "archmage"]:
		Game._reset()
		for y in range(8, 17):
			Game.layout.dig(_at(15, y))
		Game.layout.place("door", _at(15, 13))
		Game.layout.things[_at(15, 11)] = kind
		Game.enter_dungeon()
		await _scene("Crawl")
		var crawl = get_tree().current_scene
		var hero: Hero = crawl.hero
		var door: Door = crawl.doors[0]
		var foe: Monster = get_tree().get_nodes_in_group("enemies")[0]
		foe.position = DungeonView.tile_center(_at(15, 12))
		var before := door.position + Vector3(0, 0, 1.6)
		await _walk(before)
		_steer(Vector3.FORWARD)
		await _frames(60)
		_steer(Vector3.ZERO)
		_expect(hero.position.z > door.position.z and foe.state == Monster.State.DORMANT, "a shut door stops the hero, and the %s right behind it sleeps on" % kind)
		foe.state = Monster.State.CHASE
		hero.hitpoints = 99999
		var hit := [false]
		hero.hitpoints_changed.connect(func(): hit[0] = true)
		await _frames(60 * 8)
		_expect(not door.is_open and not hit[0] and foe.position.z < door.position.z, "even an awake %s can't open it or reach him" % kind)
		hero.position = before
		await _frames(2)
		await _tap(KEY_E)
		_expect(door.is_open, "E opens it")
		hero.position = DungeonView.tile_center(_at(15, 16))
		for i in 60 * 25:
			await get_tree().physics_frame
			if hit[0]:
				break
		_expect(hit[0], "and then the %s comes through" % kind)
		foe.queue_free()
		hero.position = before
		await _frames(2)
		await _tap(KEY_E)
		_expect(door.is_open, "it stays open")


func _leave() -> void:
	await _walk(DungeonView.exit_point() + Vector3(0, 0, -1.6))
	await _tap(KEY_E)
	await _scene("Town")


func _death() -> void:
	Game._reset()
	Game.money = 40
	_simple_dungeon(["warrior", "skeleton"])
	Game.enter_dungeon()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	crawl._gain(25, crawl.hero.position)
	Game.gain_item("sword")
	await _travel(_at(15, 13))
	await _scene("Town")
	_expect(Game.hero_died and Game.money == 40, "death loses the run's money and keeps the rest")
	_expect(_owned() == ["dagger"] and Game.worn.weapon.id == "dagger", "death loses the run's gear")
	await _seconds(2.6)
	var before: Vector3 = get_tree().current_scene.hero.position
	await _walk(before + Vector3(2, 0, 2))
	_expect(get_tree().current_scene.hero.position.distance_to(before) > 1.5, "hero can walk after waking in town")


func _things() -> void:
	# A chest: dragging, leaving things behind, and coming back for them.
	Game._reset()
	_simple_dungeon(["skeleton", "chest"])
	Game.enter_dungeon()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	var chest: Dictionary = crawl.chests[0]
	chest.open = true
	Game.today.opened.append(chest.key)
	chest.left.add("ruby")
	chest.left.add("pelt", 3)
	crawl.hero.position = chest.node.position + Vector3(0.8, 0, 0.8)
	await _frames(3)
	await _tap(KEY_E)
	var panel: ChestPanel = crawl._chest_panel
	_expect(not panel.visible and chest.left.is_empty() and Game.pack.count("ruby") == 1 and Game.pack.count("pelt") == 3 and Game.found_this_run.size() == 4, "E takes all of it at once")
	Game.pack.clear()
	Game.found_this_run.clear()
	chest.left.add("pelt", 2)
	Game.pack.add("ruby", Game.pack_weight() - Items.info("pelt").weight)
	await _tap(KEY_E)
	_expect(not panel.visible and Game.pack.count("pelt") == 1 and chest.left.count("pelt") == 1 and "stays in the chest" in crawl._hud._message.text, "what is too heavy stays there, and he is told")
	await _tap(KEY_E)
	_expect(panel.visible and get_tree().paused, "E then looks inside, to make room")
	Game.pack.clear()
	Game.found_this_run.clear()
	chest.left.clear()
	chest.left.add("ruby")
	chest.left.add("pelt", 3)
	panel.refresh()
	await _frames(2)
	await _drag(_slot(panel.other, 0), _slot(panel.pack.grid, 13), 4)
	_expect(Game.pack.slots[13].get("id", "") == "ruby" and Game.found_this_run == ["ruby"] and chest.left.count("ruby") == 0, "dragging takes the ruby")
	await _click(_slot(panel.other, 1), MOUSE_BUTTON_RIGHT)
	_expect(Game.pack.count("pelt") == 1 and chest.left.count("pelt") == 2, "right-click takes one")
	await _drag(_slot(panel.pack.grid, 13), _slot(panel.other, 4), 4)
	_expect(chest.left.slots[4].get("id", "") == "ruby" and Game.found_this_run == ["pelt"], "and it can be put back")
	await _drag(_slot(panel.other, 4), _slot(panel.pack.grid, 2), 4)
	await _tap(KEY_E)
	_expect(not panel.visible and not get_tree().paused, "E closes the chest")
	# The altar.
	crawl.hero.position = crawl._altar + (Vector3(0, 0, 1.6) if crawl._view.altar_spot()[1] == 0.0 else Vector3.ZERO)
	await _frames(3)
	_expect("altar" in crawl._hud._prompt.text, "the altar is inside the cave mouth")
	await _tap(KEY_E)
	var altar: AltarPanel = crawl._altar_panel
	await _frames(2)
	var before := Game.reverie
	await _click(_slot(altar.pack.grid, Game.pack.find("ruby")))
	_expect(Game.offered.get("ruby", 0) == 1 and Game.pack.count("ruby") == 0 and Game.found_this_run == ["pelt"], "one click sacrifices the ruby")
	_expect(Game.reverie == before + 11 and "11 Reverie" in altar._said.text and "%d Reverie" % Game.reverie == altar._reverie.text, "and gives Reverie at once")
	Game.pack.add("goblet", 3)
	altar.refresh()
	await _click(_slot(altar.pack.grid, Game.pack.find("goblet")))
	_expect(Game.pack.count("goblet") == 2 and Game.offered.goblet == 1, "a click takes one of a stack")
	await _click(_slot(altar.pack.grid, Game.pack.find("goblet")))
	await _click(_slot(altar.pack.grid, Game.pack.find("goblet")))
	_expect(Game.pack.count("goblet") == 0 and Game.offered.goblet == 3 and Game.pack.count("pelt") == 1, "and the rest stays until it is clicked too")
	await _tap(KEY_E)
	await _leave()
	await _into_cave()
	crawl = get_tree().current_scene
	_expect(crawl.chests[0].left.count("pelt") == 2 and Game.pack.count("pelt") == 1, "what he left in the chest is still there")
	# Too heavy.
	Game.pack.add("idol", 7)
	Game.pack.add("ruby", 99)
	crawl.hero.position = crawl.chests[0].node.position + Vector3(0.8, 0, 0.8)
	await _frames(3)
	await _tap(KEY_E)
	panel = crawl._chest_panel
	await _frames(2)
	await _drag(_slot(panel.other, 1), _slot(panel.pack.grid, 20), 4)
	_expect("heavy" in panel._said.text and crawl.chests[0].left.count("pelt") == 2 and Game.pack.weight() == Game.pack_weight(), "a full pack takes no more, and says why")
	await _tap(KEY_E)
	# The store and the treasury.
	Game._reset()
	Game.money = 1000
	for x in range(-2, 5):
		Game.town.roads[TownLayout.CAMPFIRE + Vector2i(x, 1)] = true
	Game.town.buildings["store"] = TownLayout.CAMPFIRE + Vector2i(1, 2)
	Game.town.buildings["treasury"] = TownLayout.CAMPFIRE + Vector2i(3, 2)
	Game.town.settle(9)
	Game.phase = "town"
	Game.go_inside("store")
	await _scene("Interior")
	var inside = get_tree().current_scene
	_expect((await _unreachable(inside)).is_empty(), "everything in the store can be reached")
	inside.hero.position = inside.room.things.staff
	await _frames(3)
	await _tap(KEY_E)
	await _tap(KEY_ENTER)
	var store: StorePanel = inside._store
	_expect(store.visible and Game.shelves.count("goblet") == 1, "the shopkeeper has something to sell")
	await _frames(2)
	await _drag(_slot(store.other, Game.shelves.find("goblet")), _slot(store.pack.grid, 5), 4)
	_expect(Game.pack.slots[5].get("id", "") == "goblet" and Game.money == 840, "dragging it down buys it")
	await _drag(_slot(store.pack.grid, 5), _slot(store.other, 12), 4)
	_expect(Game.pack.is_empty() and Game.money == 920, "and dragging it up sells it")
	await _tap(KEY_ESCAPE)
	Game.pack.add("goblet", 4)
	Game.go_inside("treasury")
	await _scene("Interior")
	inside = get_tree().current_scene
	_expect((await _unreachable(inside)).is_empty(), "everything in the treasury can be reached")
	inside.hero.position = inside.room.things.hoard
	await _frames(3)
	await _tap(KEY_E)
	var vault: StashPanel = inside._treasury
	await _frames(2)
	await _drag(_slot(vault.pack.grid, 0), _slot(vault.other, 30), 4)
	await _tap(KEY_ESCAPE)
	Game._reset()
	_expect(Game.load_game() and Game.treasury.slots[30] == Stash.stack("goblet", 4) and Game.pack.is_empty(), "the treasury keeps things, and is saved")


## Gear from monsters is his once he walks over it, and his dungeon's once he sacrifices it.
func _drops() -> void:
	Game._reset()
	Game.drop_chance = 1.0
	_simple_dungeon(["skeleton", "chest", "skeleton", "boneling", "captain"])
	Game.enter_dungeon()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	var skeletons := get_tree().get_nodes_in_group("enemies").filter(func(m): return m.kind == "skeleton")
	for m: Monster in skeletons:
		m.take_hit(crawl.hero.position, 999, 1.0)
	_expect(crawl.drops.size() == 2 and crawl.drops[0].id == "copper_sword" and Game.offered.is_empty() and Game.found_this_run.is_empty(), "two skeletons drop two copper swords")
	await _seconds(1.0)
	crawl.hero.position = crawl.drops[0].position + Vector3(0.5, 0, 0.5)
	await _frames(4)
	_expect(crawl.drops.size() == 1 and Game.worn.weapon.id == "copper_sword" and "Found: Copper sword" in crawl._hud._message.text and "altar" in crawl._hud._message.text, "walking over one picks it up, and he hears what it is for")
	# Too heavy for him.
	Game.pack.most_weight = func(): return 1
	crawl.hero.position = crawl.drops[0].position + Vector3(0.5, 0, 0.5)
	await _frames(4)
	_expect(crawl.drops.size() == 1 and "too heavy" in crawl._hud._message.text, "one he can't carry stays there")
	var lies: Vector3 = crawl.drops[0].position
	crawl.hero.position = Vector3(0, 0, 2)
	await _frames(3)
	await _leave()
	Game.pack.most_weight = Game.pack_weight
	Game._reset()
	_expect(Game.load_game(), "the game is saved")
	Game.enter_dungeon()
	await _scene("Crawl")
	crawl = get_tree().current_scene
	_expect(crawl.drops.size() == 1 and crawl.drops[0].position.distance_to(lies) < 0.01, "it still lies there when he comes back")
	crawl.hero.position = lies
	await _frames(4)
	_expect(crawl.drops.is_empty() and Game.pack.count("copper_sword") == 1, "and now he can take it")
	# The altar.
	crawl._altar_panel.open()
	crawl._altar_panel._sacrifice(Game.pack.find("copper_sword"), 1)
	crawl._altar_panel.close()
	_expect(Game.offered == {"copper_sword": 1}, "only the altar makes it loot")
	# A boss always drops something, and the first one brings iron.
	Game.drop_chance = 0.0
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		m.take_hit(crawl.hero.position, 99999, 1.0)
	_expect(crawl.drops.size() == 1 and crawl.drops[0].id in DungeonLayout.MONSTERS.captain.drops and Game.offered.has("iron") and "Iron ore" in crawl._hud._message.text, "a boss always drops its gear, and makes iron loot")


## Kills fill every chest, opening one empties them all, and more kills fill them again.
func _chests() -> void:
	Game._reset()
	_simple_dungeon(["skeleton", "chest", "chest", "mage"])
	Game.enter_dungeon()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	var foes := get_tree().get_nodes_in_group("enemies")
	foes.sort_custom(func(a, b): return a.position.z > b.position.z)
	_expect(crawl.chest_coins == 0, "chests start empty")
	crawl.hero.position = crawl.chests[0].node.position + Vector3(0.8, 0, 0.8)
	await _frames(3)
	await _tap(KEY_E)
	_expect(not crawl.chests[0].open, "an empty chest stays shut")
	foes[0].take_hit(crawl.hero.position, 999, 1.0)
	_expect(crawl.chest_coins == 150, "a skeleton puts 1 silver 50 copper in the chests")
	_expect(Game.offered.is_empty() and crawl.drops.is_empty(), "and the dungeon learns nothing from it")
	await _tap(KEY_E)
	await _seconds(1.0)
	_expect(not crawl._chest_panel.visible and not get_tree().paused and crawl.chests.all(func(c): return c.left.is_empty()), "what was in the chest is his at once")
	_expect(crawl.chests[0].open and crawl.carried == 150 and crawl.chest_coins == 0, "opening one empties them all")
	foes[1].take_hit(crawl.hero.position, 999, 1.0)
	_expect(crawl.chest_coins == 300, "the next kill fills them again, and a deeper mage is worth more")
	_expect(Game.xp == 30 and Game.reverie == 30 + 2 + 2 + 2 * int(Game.worn.charm.get("id", "") == "dream_shard"), "kills give experience, kills and chests give reverie")
	await _seconds(1.0)
	await _tap(KEY_L)
	_expect(crawl._hud._banner.text == "" and not Game.is_changing(), "with a chest still to claim, the dungeon isn't cleared and L does nothing")
	crawl.hero.position = crawl.chests[1].node.position + Vector3(0.8, 0, 0.8)
	await _frames(3)
	await _tap(KEY_E)
	await _seconds(1.0)
	_expect(not crawl._chest_panel.visible and not get_tree().paused and crawl.chests.all(func(c): return c.left.is_empty()), "what was in the chest is his at once")
	await _seconds(1.0)
	_expect(crawl._hud._banner.text == "Dungeon cleared - L to exit", "claiming the last one clears it")
	var carried: int = crawl.carried
	await _tap(KEY_L)
	await _scene("Town")
	_expect(carried >= 450 and Game.money == carried and Game.phase == "town", "and L takes him out with his %s (he has %s)" % [Money.text(carried), Money.text(Game.money)])
	Game.enter_dungeon()
	await _scene("Crawl")
	crawl = get_tree().current_scene
	_expect(crawl._hud._banner.text != "", "coming back, it is still cleared")

	Game._reset()
	_simple_dungeon(["skeleton", "chest", "chest"])
	Game.enter_dungeon()
	await _scene("Crawl")
	crawl = get_tree().current_scene
	get_tree().get_nodes_in_group("enemies")[0].take_hit(crawl.hero.position, 999, 1.0)
	await _seconds(0.2)
	_expect(crawl._hud._banner.text == "", "money still waits in the chests")
	crawl.hero.position = crawl.chests[0].node.position + Vector3(0.8, 0, 0.8)
	await _frames(3)
	await _tap(KEY_E)
	await _seconds(1.0)
	_expect(crawl._hud._banner.text != "", "a chest that can't be opened any more doesn't stop it being cleared")


## Monsters must find their way through winding tunnels to a hero waiting at the cave mouth.
func _chase() -> void:
	for kind: String in DungeonLayout.MONSTERS.keys().filter(func(k): return not DungeonLayout.is_boss(k)):
		Game._reset()
		var at := _at(15, 16)
		Game.layout.dig(at)
		for leg: Array in [[Vector2i.UP, 4], [Vector2i.LEFT, 6], [Vector2i.UP, 5], [Vector2i.RIGHT, 9], [Vector2i.UP, 3]]:
			for i: int in leg[1]:
				at += leg[0]
				Game.layout.dig(at)
				if i == 2:
					Game.layout.place("chest", at)
		for i in 3:
			Game.layout.place(kind, at - Vector2i(0, -i))
		get_tree().change_scene_to_file("res://scenes/crawl.tscn")
		await _scene("Crawl")
		var hero: Hero = get_tree().current_scene.hero
		hero.hitpoints = 99999
		var foes := get_tree().get_nodes_in_group("enemies")
		for m: Monster in foes:
			m.health = 99999
			m.state = Monster.State.CHASE
		var hit := [false]
		hero.hitpoints_changed.connect(func(): hit[0] = true)
		var frames := 0
		while not hit[0] and frames < 60 * 70:
			await get_tree().physics_frame
			frames += 1
		_expect(hit[0], "%ss cross the whole dungeon, past chests, and attack (%d s)" % [kind, frames / 60])
		await _frames(60 * 12)
		var near := 0
		for m: Monster in foes:
			near += int(m.global_position.distance_to(hero.global_position) < 14.0)
		_expect(near == foes.size(), "all %d arrive" % foes.size())


## Lets a crowd wander about the far bank. None of them may come to a stop with nothing but the ground in the way.
func _corners() -> void:
	var map := RaidMap.new()
	var view := RaidView.new()
	add_child(view)
	view.build(map)
	var tiles := map.floor_tiles()
	var bodies: Array[CharacterBody3D] = []
	for i in 200:
		var body := CharacterBody3D.new()
		body.collision_layer = 0
		var shape := CollisionShape3D.new()
		shape.shape = CapsuleShape3D.new()
		shape.shape.radius = 0.45
		shape.shape.height = 1.8
		shape.position.y = 0.9
		body.add_child(shape)
		add_child(body)
		# The first stands where the engine once stopped the hero for good.
		body.position = Vector3(5.550642, 0.000941, -69.49996) if i == 0 else DungeonView.tile_center(tiles[randi() % tiles.size()])
		body.set_meta("way", Vector3(-1, 0, -1).normalized())
		bodies.append(body)
	var stood := {}
	for frame in 3000:
		await get_tree().physics_frame
		for body in bodies:
			if frame % 60 == 59:
				body.set_meta("way", Vector3.FORWARD.rotated(Vector3.UP, (randi() % 8) * PI / 4))
			var before := body.position
			body.velocity = body.get_meta("way") * 5.8 + (Vector3.ZERO if body.is_on_floor() else Vector3.DOWN * 12)
			Hero.slide(body)
			var walls := range(body.get_slide_collision_count()).any(func(k): return body.get_slide_collision(k).get_normal().y < 0.5)
			var still := not walls and Hero._flat(body.position - before).length() < 0.001
			stood[body] = stood.get(body, 0) + 1 if still else 0
			if stood[body] == 5:
				_expect(false, "someone walking %s sticks at %s" % [body.get_meta("way"), body.position])
	for body in bodies:
		body.queue_free()
	view.queue_free()


func _run_about() -> void:
	Game._reset()
	for y in range(6, 17):
		Game.layout.dig(_at(15, y))
	Game.layout.things[_at(15, 6)] = "skeleton"
	Game.return_with_money(0)
	await _scene("Town")
	var walked := await _pace(KEY_S)
	_hold(KEY_SHIFT, true)
	var ran := await _pace(KEY_W)
	_hold(KEY_SHIFT, false)
	_expect(ran > walked * 1.4 and ran < walked * 1.6, "Shift runs in town: %.1f m a second, not %.1f" % [ran, walked])
	Game.enter_dungeon()
	_expect(Game._fade_label.text == "", "he walks into the dungeon with no words in the way")
	await _scene("Crawl")
	var hero: Hero = get_tree().current_scene.hero
	walked = await _pace(KEY_W)
	_hold(KEY_SHIFT, true)
	ran = await _pace(KEY_W)
	_expect(ran > walked * 1.4, "and in the dungeon: %.1f, not %.1f" % [ran, walked])
	_send(KEY_J, true)
	await _frames(3)
	_send(KEY_J, false)
	_expect(hero.state == Hero.State.ATTACK, "he can strike with Shift held")
	await _seconds(1.0)
	await _tap(KEY_SPACE)
	_expect(hero.state == Hero.State.DODGE, "and dodge")
	await _seconds(1.0)
	_hold(KEY_SHIFT, false)
	_expect(absf(await _pace(KEY_S) - walked) < 0.3, "letting go walks again")


## The ids of all the gear he has with him.
func _owned() -> Array:
	return Game.gear().map(func(it: Dictionary): return it.id)


## The middle of a slot on the screen.
func _slot(grid: StashGrid, i: int) -> Vector2:
	return grid.slots[i].get_global_rect().get_center()


## Metres a second with this key held.
func _pace(key: Key) -> float:
	var hero: Hero = get_tree().current_scene.hero
	_hold(key, true)
	await _seconds(0.2)
	var from := hero.position
	for i in 30:
		await get_tree().physics_frame
	var gone := Hero._flat(hero.position - from).length() * 2.0
	_hold(key, false)
	await _seconds(0.2)
	return gone


func _mouse() -> void:
	Game.new_game()
	await _scene("Dream")
	var dream = get_tree().current_scene
	await _drag(_on_screen(_at(15, 16)), _on_screen(_at(15, 11)), 3)
	_expect(Game.layout.tunnels.size() == 6 and Game.reverie == 24, "a quick drag digs without gaps")
	var panel: DreamPanel = dream._panel
	_expect(panel.open_category == "Digging" and panel.buttons.keys().filter(func(t: String): return panel.buttons[t].visible) == ["dig", "erase"], "only the open category's icons show")
	_point(panel.tabs["Bosses"].get_global_rect().get_center())
	await _frames(2)
	_expect(panel._name_tag.visible and panel._name.text.begins_with("Bosses"), "pointing at a category says its name")
	await _click(panel.tabs["Bosses"].get_global_rect().get_center())
	_expect(dream.tool == "captain" and "Beat the Bone Captain in the valley" in panel._tip.text and panel._tip.modulate.a == 1.0, "a locked boss says how to unlock it")
	_point(panel.buttons["king"].get_global_rect().get_center())
	await _frames(2)
	_expect(panel._name.text == "Hollow King  (locked)", "and its name says it is locked")
	await _click(panel.tabs["Monsters"].get_global_rect().get_center())
	await _click(panel.buttons["mage"].get_global_rect().get_center())
	_point(_on_screen(_at(15, 12)))
	await _frames(2)
	_expect(not panel._name_tag.visible, "the name goes when the pointer does")
	_expect(panel.after("erase", 1) == "darts" and panel.after("lightning", 1) == "treasury" and panel.after("prison", 1) == "skeleton" and panel.after("skeleton", -1) == "prison", "shoulder buttons go through every category")
	await _click(_on_screen(_at(15, 12)))
	await _click(panel.tabs["Special"].get_global_rect().get_center())
	await _click(panel.buttons["chest"].get_global_rect().get_center())
	await _click(_on_screen(_at(15, 11)))
	_expect(Game.layout.things == {_at(15, 12): "mage", _at(15, 11): "chest"} and Game.reverie == 12, "clicking places monsters and chests")
	await _click(_on_screen(_at(15, 11)), MOUSE_BUTTON_RIGHT)
	_expect(Game.layout.things.size() == 1 and Game.reverie == 17, "right-click erases and pays back")
	await _click(dream._wake.get_global_rect().get_center())
	await _scene("Town")
	await _into_cave()
	var hero: Hero = get_tree().current_scene.hero
	await _walk(Vector3(0, 0, -4))
	var foe: Monster = get_tree().get_nodes_in_group("enemies")[0]
	foe.global_position = hero.global_position + Vector3(-3, 0, 2)
	await _frames(2)
	await _click(get_viewport().get_visible_rect().size * Vector2(0.9, 0.3))
	_expect(hero.state == Hero.State.ATTACK and hero._facing.x < -0.5, "clicking swings at the closest enemy, not the cursor")
	foe.queue_free()
	await _tap(KEY_ESCAPE)
	_expect(get_tree().paused, "Esc pauses")
	await _click(Game._pause_menu.find_child("Resume", true, false).get_global_rect().get_center())
	_expect(not get_tree().paused, "Resume resumes")
	Game.gain_item("greatsword")
	Game.equip("dagger")
	await _tap(KEY_C)
	_expect(Game.sheet.visible and get_tree().paused, "C opens the character sheet")
	await _drag(_slot(Game.sheet._gear_view.pack.grid, Game.pack.find("greatsword")), _slot(Game.sheet._gear_view.worn, 0), 4)
	_expect(Game.worn.weapon.id == "greatsword" and Game.pack.count("dagger") == 1, "dragging gear onto him wears it")
	await _drag(_slot(Game.sheet._gear_view.pack.grid, Game.pack.find("dagger")), _slot(Game.sheet._gear_view.pack.grid, 20), 4)
	_expect(Game.pack.find("dagger") == 20, "and things can be moved about in the pack")
	await _tap(KEY_C)
	_expect(not Game.sheet.visible and not get_tree().paused, "C closes it")
	Game.money = 5000
	Game.return_with_money(0)
	await _scene("Town")
	var town = get_tree().current_scene
	Game.town.unlocked["blacksmith"] = true
	await _tap(KEY_B)
	await _seconds(1.5)
	await _drag(_on_town(Vector2i(1, 0)), _on_town(Vector2i(5, 0)), 3)
	_expect(Game.town.roads.size() == 5 and Game.money == 4950, "a quick drag lays road without gaps, at 10 copper a tile")
	await _click(town._panel.buttons["blacksmith"].get_global_rect().get_center())
	await _click(_on_town(Vector2i(3, 1)))
	_expect(Game.town.works.size() == 1, "clicking builds on the road")
	Game.town.finish_all()
	town._show_town()
	await _tap(KEY_B)
	await _walk(Vector3(3.5, 0, 0) * 3.0)
	var damage := Game.weapon_damage()
	await _tap(KEY_E)
	await _scene("Interior")
	var smithy = get_tree().current_scene
	await _walk(Vector3(-1.2, 0, 0.3))
	await _tap(KEY_E)
	await _click(smithy._talk._answers.get_child(0).get_global_rect().get_center())
	await _click(smithy.find_child("upgrade_" + Game.worn.weapon.id, true, false).get_global_rect().get_center())
	_expect(Game.weapon_damage() == damage + 5, "the blacksmith sharpens")


## A tile's place on the screen, counted from the campfire.
func _on_town(tile: Vector2i) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(get_tree().current_scene.land.on_ground(TownLayout.tile_center(TownLayout.CAMPFIRE + tile)))


func _people() -> void:
	Game._reset()
	Game.money = 10000
	Game.return_with_money(0)
	await _scene("Town")
	var town = get_tree().current_scene
	Game.town.unlocked["blacksmith"] = true
	await _tap(KEY_B)
	_expect(town._panel.tools() == ["road", "house", "cottage", "blacksmith", "upgrade", "erase"], "the panel shows only what is unlocked")
	_expect(town._panel.tools().map(func(t: String): return town._panel._keys[t].text) == ["1", "2", "3", "4", "5", "6"], "numbered in order")
	await _seconds(1.5)
	await _drag(_on_town(Vector2i(1, 0)), _on_town(Vector2i(6, 0)), 5)
	await _click(town._panel.buttons["blacksmith"].get_global_rect().get_center())
	await _click(_on_town(Vector2i(2, 1)))
	await _click(town._panel.buttons["cottage"].get_global_rect().get_center())
	for x: int in [2, 5]:
		await _click(_on_town(Vector2i(x, -2)))
	_expect(Game.town.buildings.size() == 3 and Game.money == 10000 - 60 - 1200 - 1200, "picture cards build, and cottages can be repeated")
	_expect(Game.town.people.is_empty(), "nobody moves in while building")
	await _click(town._panel.find_children("*", "Button", true, false)[-1].get_global_rect().get_center())
	_expect(not town.building and Game.town.people.is_empty() and Game.town.works.size() == 3, "all three are building sites")
	Game.town.finish_all()
	town.start_building()
	town._changed()
	await _seconds(0.5)
	await _click(town._panel.buttons["upgrade"].get_global_rect().get_center())
	var paid := Game.money
	await _click(_on_town(Vector2i(2, -2)))
	_expect(Game.money == paid - 800 and Game.town.work_on("cottage").left == 3 and Game.town.is_working("cottage"), "the upgrade tool raises a cottage a level")
	await _click(_on_town(Vector2i(2, -2)), MOUSE_BUTTON_RIGHT)
	town.choose_tool("cottage")
	await _click(_on_town(Vector2i(2, -2)))
	Game.town.finish_all()
	town._changed()
	town.stop_building()
	_expect(Game.town.people_with("smith").size() == 1 and town._crowd.size() == 1, "the smith moves in when building ends")
	Game.town.new_day()
	Game.town.new_day()
	Game.town.new_day()
	town._crowd.refresh(Game.town)
	_expect(Game.town.people.size() == 7 and town._crowd.size() == 7, "the cottages fill up over a few nights")
	town.start_building()
	town.stop_building()
	await _frames(2)
	_expect(not Game.town.unlocked.has("tavern") and not town._banner.visible, "but no tavern before the burning town is beaten")
	Game.town.laura_saved = true
	town.start_building()
	town.stop_building()
	await _frames(2)
	_expect(Game.town.unlocked.has("tavern") and town._banner.visible, "the tavern unlocks, with an announcement")
	town.start_building()
	_expect("tavern" in town._panel.tools(), "the tavern is in the build panel now")
	town.stop_building()
	town.start_building()
	await _click(town._panel.tabs["Decorations"].get_global_rect().get_center())
	_expect(town._panel.tools() == ["road", "fountain", "tree", "sign", "bench", "upgrade", "erase"] and town.tool == "fountain", "decorations have their own tab")
	var before := Game.money
	var spots := {"fountain": Vector2i(4, 1), "tree": Vector2i(1, 1), "sign": Vector2i(7, 0), "bench": Vector2i(4, -1)}
	await _seconds(0.3)
	for kind: String in spots:
		await _click(town._panel.buttons[kind].get_global_rect().get_center())
		await _click(_on_town(spots[kind]))
		_expect(Game.town.decorations.get(TownLayout.CAMPFIRE + spots[kind], "") == kind, "a %s is put down" % kind)
	_expect(Game.money == before - 580, "decorations are paid for")
	await _click(_on_town(spots.sign), MOUSE_BUTTON_RIGHT)
	_expect(Game.money == before - 530 and Game.town.decorations.size() == 3, "clearing one gives the money back")
	await _click(town._panel.buttons["sign"].get_global_rect().get_center())
	await _click(_on_town(spots.sign))
	town.choose_tool("bench")
	await _tap(KEY_1)
	_expect(town.tool == "road" and town._panel.after("fountain", -1) in TownLayout.BUILDINGS and town._panel.after("erase", 1) == "road", "keys and shoulder buttons go through both tabs")
	town.stop_building()

	# Builders go to whatever is being built, and back to their old ways when it is done.
	Game.town.raise("blacksmith")
	town._show_town()
	var sent: Dictionary = Game.town.builders_at_work()
	_expect(sent.size() == 2, "both builders have work")
	for id: int in sent:
		var b: Villager = town._crowd._walkers[id]
		for i in 6000:
			if b.at_site():
				break
			b._process(0.05)
		_expect(b.at_site() and b._hammer.visible, "%s walks to the building site, hammer in hand" % b.person.name)
		b._build(0.05)
		_expect(b._anim.current_animation == "1H_Melee_Attack_Chop", "and works")
	_expect(town._crowd.site_line(Game.town.builders()[0]) == SmallTalk.BUILDING_HINT, "a builder at work gives the hint first")
	town._show_town()
	_expect(sent.keys().all(func(id: int): return town._crowd._walkers[id].at_site()), "building something else doesn't send them away")
	Game.town.finish_all()
	town._show_town()
	_expect(sent.keys().all(func(id: int): return town._crowd._walkers[id].site.is_empty() and not town._crowd._walkers[id]._hammer.visible), "they stop when it is finished")
	for id: int in sent: # Back on the road, as the walk from the site to it would count as straying below.
		town._crowd._walkers[id].position = town._crowd._start()

	# Twenty minutes of village life, as fast as it will go.
	town.hero.position = TownLand.CAVE + Vector3(0, 0, 4)
	var walkers: Array = town._crowd._walkers.values()
	var fine: Dictionary = Game.town.joined_roads()
	fine[TownLayout.CAMPFIRE] = true
	var strayed := 0
	var outside := 0
	var came_out := {}
	var used := {}
	const STEPS := 20 * 60 * 20
	for i in STEPS:
		for v: Villager in walkers:
			v._process(1.0 / 20)
			if v.indoors:
				continue
			outside += 1
			came_out[v] = true
			if v._busy:
				used[v.stop.kind] = used.get(v.stop.kind, 0) + 1
			var tile := TownLayout.tile_at(v.position)
			strayed += int(v.stop.is_empty() and v._last_stop != tile and not fine.has(tile) and Game.town.building_at(tile) != v.person.home)
	var share := float(outside) / STEPS / walkers.size()
	_expect(share > 0.15 and share < 0.25, "people are outside a fifth of the time (%.2f)" % share)
	_expect(came_out.size() == walkers.size(), "everyone comes out now and then")
	_expect(used.size() == 4, "they use every kind of decoration: %s" % used)
	_expect(strayed == 0, "and otherwise keep to the roads (%d)" % strayed)

	# Walking past someone.
	for other: Villager in walkers:
		other._spoken = true # Or whoever happens to be closer would speak instead.
	var v: Villager = walkers[0]
	v._come_out()
	v.person.says = ["Mind the goose."]
	v._spoken = false
	town.hero.position = v.position + Vector3(0, 0, 2)
	town._crowd._hush = 0.0
	await _frames(3)
	var bubbles: Array = town._crowd._bubbles.get_children()
	_expect(v._spoken and bubbles.size() == 1 and bubbles[0].find_children("*", "Label", true, false)[0].text == "Mind the goose.", "someone speaks as the hero walks by")
	await _seconds(6)
	_expect(town._crowd._bubbles.find_children("*", "Label", true, false).all(func(l: Label): return l.text != "Mind the goose."), "the words fade")
	await _tap(KEY_T)
	_expect(town._screen.visible and get_tree().paused, "T opens the town screen")
	await _click(town._screen.tabs["Tech tree"].get_global_rect().get_center())
	var money := Game.money
	await _click(town._screen.tech_buttons["masonry"].get_global_rect().get_center())
	_expect(Game.money == money, "a tech needs the one before it")
	await _click(town._screen.tech_buttons["paving"].get_global_rect().get_center())
	_expect(Game.town.knows("paving") and Game.money == money - 600, "clicking learns a tech")
	await _tap(KEY_T)
	_expect(not town._screen.visible and not get_tree().paused, "T closes it")
	town.hero.position = town.land.on_ground(TownLayout.tile_center(TownLayout.CAMPFIRE + Vector2i(1, 0)))
	await _frames(3)
	_expect(town.hero.speed > 7.0, "paved roads are faster")


## Walks the town: over the hills and the bridge, but never into the river or off the map.
func _land() -> void:
	Game._reset()
	Game.return_with_money(0)
	await _scene("Town")
	var town = get_tree().current_scene
	var hero: Hero = town.hero
	var worst := 0.0
	for stop: Vector3 in [Vector3(3, 0, 3), Vector3(27, 0, 3), Vector3(43, 0, 3), Vector3(27, 0, 3), Vector3(17, 0, -13), Vector3(-20, 0, -11), Vector3(-15, 0, 15), Vector3(0, 0, 10)]:
		await _walk(stop)
		var floor_y: float = TownLand.deck_height(hero.position.x) if TownLand.bridge_rect().has_point(Vector2(hero.position.x, hero.position.z)) else town.land.ground(hero.position.x, hero.position.z)
		worst = maxf(worst, absf(hero.position.y - floor_y))
	_expect(worst < 0.2, "the hero's feet stay on the ground (off by %.2f m at most)" % worst)
	for push: Array in [[Vector3(26, 0, 10), Vector3.RIGHT], [Vector3(26, 0, 6), Vector3(1, 0, -0.4)], [Vector3(0, 0, -13), Vector3(0.6, 0, -1)], [Vector3(-60, 0, 5), Vector3.LEFT], [Vector3(-10, 0, 74), Vector3.BACK]]:
		hero.position = push[0]
		town._free_hero()
		for i in 240:
			_steer(push[1])
			await get_tree().physics_frame
		_steer(Vector3.ZERO)
		var at := Vector2(hero.position.x, hero.position.z)
		var dry := TownLand.bridge_rect().has_point(at) or TownLand.river_distance(at.x, at.y) > TownLand.RIVER_HALF - 1.0
		_expect(dry and TownLayout.world_rect().grow(TownScenery.WALK_MARGIN + 1).has_point(at) and hero.position.y < 12, "pushing %s from %s stops at %s" % [push[1], push[0], hero.position])


func _on_screen(tile: Vector2i) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(DungeonView.tile_center(tile))


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_point(at)
	await _frames(2)
	for down: bool in [true, false]:
		_button(at, button, down)
		await _frames(2)


func _drag(from: Vector2, to: Vector2, moves: int) -> void:
	_point(from)
	await _frames(1)
	_button(from, MOUSE_BUTTON_LEFT, true)
	for i in moves + 1:
		_point(from.lerp(to, float(i) / moves), MOUSE_BUTTON_MASK_LEFT)
		await _frames(1)
	_button(to, MOUSE_BUTTON_LEFT, false)
	await _frames(2)


func _point(at: Vector2, held := 0) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = get_viewport().get_final_transform().basis_xform(at - _pointer) # Dragging out of a slot begins once it has moved far enough.
	_pointer = at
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


func _indoors() -> void:
	Game._reset()
	var fire := TownLayout.CAMPFIRE
	for x in range(-8, 7):
		Game.town.roads[fire + Vector2i(x, 1)] = true
	var kinds := ["blacksmith", "tavern", "house", "inn", "church", "guild", "bank"]
	for i in kinds.size():
		Game.town.build(kinds[i], fire + Vector2i(i * 2 - 8, 2))
	Game.town.build("cottage", fire + Vector2i(1, -1))
	Game.town.build("cottage", fire + Vector2i(3, -1))
	Game.town.finish_all()
	Game.town.settle(99)
	Game.gain_item("sword")
	Game.gain_item("chain")
	Game.money = 2000
	Game._start_run()
	Game.die_in_dungeon(0)
	await _scene("Town")
	await _seconds(2.6)
	for kind: String in Game.town.buildings:
		var town = get_tree().current_scene
		town.hero.position = town._doorstep(kind)
		town._free_hero()
		await _frames(3)
		_expect(town._spot() == kind, "standing at the door of the %s" % kind)
		await _tap(KEY_E)
		await _scene("Interior")
		var inside = get_tree().current_scene
		var lost := await _unreachable(inside)
		_expect(lost.is_empty(), "everything in the %s can be reached %s" % [kind, lost])
		_expect(inside.find_children("*", "Sleeper", true, false).is_empty(), "nobody is asleep there yet")
		if kind == "blacksmith":
			await _trade(inside)
		elif kind == "tavern":
			await _chat(inside)
		elif kind == "bank":
			await _save_money(inside)
		inside.hero.position = inside.room.door()
		await _frames(2)
		await _tap(KEY_E)
		await _scene("Town")
		town = get_tree().current_scene
		_expect(town._spot() == kind and town.hero.state == Hero.State.MOVE, "and out by the same door")
	var with_savings := get_tree().current_scene
	var had: int = Game.money + Game.banked + Game.town.paid.bank
	_expect(Game.banked > 0, "his savings wait in the bank")
	with_savings.start_building()
	with_savings.choose_tool("erase")
	with_savings.cursor = Game.town.buildings.bank
	with_savings.use_tool()
	with_savings.stop_building()
	_expect(Game.money == had and Game.banked == 0, "clearing the bank gives his savings back")
	_expect(not Game.laura_home, "Laura is not home before the burning town is beaten")
	Game.laura_home = true
	get_tree().current_scene.hero.position = get_tree().current_scene._doorstep("house")
	await _frames(2)
	await _tap(KEY_E)
	await _scene("Interior")
	_expect(not get_tree().current_scene.find_children("*", "Sleeper", true, false).is_empty(), "then she sleeps in his bed, and he still can")
	Game.laura_up = true
	Game.save_game()
	Game.go_inside("house")
	await _scene("Interior")
	var home = get_tree().current_scene
	_expect(home.find_children("*", "Sleeper", true, false).is_empty() and home._spots.any(func(p): return p.prompt == "Talk to Laura"), "once she is up, she stands in the house instead")
	_expect((await _unreachable(home)).is_empty(), "and is in nobody's way")
	home._talk_to(Townsfolk.laura())
	_expect(home._talk._name.text == "Laura" and home._talk._calling.text == "Your Wife", "she can be talked to")
	home._talk.close()
	Game.go_outside()
	await _scene("Town")
	_expect(get_tree().current_scene._crowd._walkers.has(-1) and not Game.town.people.any(func(p): return p.name == "Laura"), "she walks in the town too, but isn't counted among its people")
	_expect(Game.load_game() and Game.laura_up, "and it is remembered")
	Game.go_inside("house")
	await _scene("Interior")
	get_tree().current_scene.hero.position = get_tree().current_scene.room.things.bed
	await _frames(2)
	var day := Game.day
	await _tap(KEY_E)
	await _scene("Dream")
	_expect(Game.day == day + 1 and Game.inside == "", "sleeping in bed brings the dream")


## Everyone who can be recruited lives in a town with a guild.
func _town_with_guild() -> void:
	var fire := TownLayout.CAMPFIRE
	for x in range(-8, 5):
		Game.town.roads[fire + Vector2i(x, 1)] = true
	var kinds := ["tavern", "inn", "guild"]
	for i in kinds.size():
		Game.town.build(kinds[i], fire + Vector2i(i * 2 - 8, 2))
	Game.town.finish_all()
	Game.town.settle(99)


func _allies() -> void:
	Game._reset()
	_town_with_guild()
	Game.level = 9
	Game.money = 10000
	Game.phase = "town"
	Game.go_inside("guild")
	await _scene("Interior")
	var inside = get_tree().current_scene
	var lost := await _unreachable(inside)
	_expect(lost.is_empty(), "everything in the guild can be reached %s" % [lost])
	inside.hero.position = inside.room.things.roster
	await _frames(2)
	await _tap(KEY_E)
	_expect(inside._guild.visible and inside._guild.find_child("join", true, false).disabled, "the roster opens, but nobody follows at level 9")
	await _tap(KEY_ESCAPE)
	_expect(not inside._guild.visible and not get_tree().paused and inside.hero.state == Hero.State.MOVE, "Esc closes it")
	Game.level = 30
	await _tap(KEY_E)
	for id: String in ["sister_anwen", "wren", "maelis"]:
		await _press("card_" + id)
		await _press("join")
	_expect(Game.company == ["sister_anwen", "wren"] and Game.allies.size() == 3 and Game.money == 7000, "three recruits, and two of them come")
	await _press("card_wren")
	await _press("join")
	await _press("card_maelis")
	await _press("join")
	_expect(Game.company == ["sister_anwen", "maelis"], "they change places")
	Game.pack.add("ember_staff")
	Game.pack.add("yew_bow")
	inside._guild.refresh()
	var view: GearView = inside._guild._gear
	await _drag(_slot(view.pack.grid, Game.pack.find("yew_bow")), _slot(view.worn, 0), 4)
	_expect(Game.pack.count("yew_bow") == 1 and "staff" in inside._guild._said.text, "a mage won't take a bow, and says why")
	await _drag(_slot(view.pack.grid, Game.pack.find("ember_staff")), _slot(view.worn, 0), 4)
	_expect(Allies.worn("maelis", "weapon").get("id", "") == "ember_staff" and Game.pack.count("ember_staff") == 0 and Game.money == 7000, "but a better staff")
	await _tap(KEY_ESCAPE)
	# Down a long, winding tunnel after him.
	Game.layout = DungeonLayout.new()
	for y in range(8, 17):
		Game.layout.dig(_at(15, y))
	for x in range(16, 24):
		Game.layout.dig(_at(x, 8))
	for y in range(9, 14):
		Game.layout.dig(_at(23, y))
	Game.layout.place("skeleton", _at(23, 13))
	Game.layout.place("door", _at(19, 8))
	Game.enter_dungeon()
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	var hero: Hero = crawl.hero
	var allies: Array[Ally] = crawl.company.allies
	_expect(allies.map(func(a: Ally): return a.id) == ["sister_anwen", "maelis"], "both came along")
	var healer: Ally = allies[0]
	var mage: Ally = allies[1]
	Game.pack.add("vigor_ring")
	var tough := mage.max_hitpoints
	await _tap(KEY_C)
	Game.sheet._show_person("maelis")
	await _frames(2)
	await _drag(_slot(Game.sheet._gear_view.pack.grid, Game.pack.find("vigor_ring")), _slot(Game.sheet._gear_view.worn, Allies.SLOTS.find("charm")), 4)
	await _tap(KEY_C)
	_expect(mage.max_hitpoints == tough + 25 and mage.hitpoints == tough + 25 and not get_tree().paused, "he can hand over a ring in the dungeon")
	hero.hitpoints -= 20
	var before := hero.hitpoints
	await _seconds(13.0)
	_expect(hero.hitpoints > before and hero.hitpoints <= before + 12, "the healer heals him slowly: %d in 13 seconds" % (hero.hitpoints - before))
	for tile: Vector2i in [_at(15, 8), _at(18, 8)]:
		await _travel(tile)
	crawl._open_door(crawl.doors[0])
	await _travel(_at(23, 8))
	await _seconds(1.5)
	var gaps := allies.map(func(a: Ally): return snappedf(a.global_position.distance_to(hero.global_position), 0.1))
	_expect(gaps.max() < 5.5 and allies.all(func(a: Ally): return absf(a.global_position.y) < 0.3), "they keep up round corners and through the door: %s" % [gaps])
	var foe: Monster = get_tree().get_nodes_in_group("enemies")[0]
	_expect(foe.state == Monster.State.DORMANT, "they don't wake what sleeps")
	foe.health = 500
	foe.position = DungeonView.tile_center(_at(23, 10)) # Round the corner from the mage.
	foe.wake()
	await _seconds(1.4)
	foe.state = Monster.State.STAGGER
	foe._timer = 999.0
	await _seconds(8.0)
	_expect(foe.health < 500 and foe._timer > 900.0, "the mage hurts it without making it flinch: %d" % (500 - foe.health))
	foe._timer = 0.0
	var learned: int = Game.allies.maelis.xp
	crawl.company.gain_xp(foe.worth.xp)
	_expect(Game.allies.maelis.xp == learned + foe.worth.xp and Game.allies.wren.xp == 0, "those who came along learn from a kill")
	var well := healer.hitpoints
	healer.take_hit(foe.global_position, 10)
	_expect(healer.hitpoints == well - 10, "allies can be hurt")
	mage.take_hit(foe.global_position, 9999)
	await _seconds(1.0)
	_expect(mage.is_down() and not healer.is_down(), "and go down")
	hero.hitpoints = hero.max_hitpoints
	foe.free()
	await _travel(DungeonLayout.ENTRANCE.get_center())
	await _walk(DungeonView.exit_point() + Vector3(0, 0, -1.6))
	await _tap(KEY_E)
	await _scene("Town")
	_expect(Allies.is_down("maelis") and not Allies.is_down("sister_anwen"), "one who went down stays hurt")
	Game.enter_dungeon()
	await _scene("Crawl")
	_expect(get_tree().current_scene.company.allies.size() == 1, "and stays home the next time")
	Game.sleep()
	await _scene("Dream")
	_expect(not Allies.is_down("maelis"), "until he sleeps")
	Game.saw_fire = true
	Game.enter_burning_town()
	await _scene("BurningTown")
	_expect(get_tree().current_scene.company.allies.size() == 2, "they come to the burning town too")


## [level, weapon, armor, the allies' level, how good their gear is, monsters, allies]
func _ally_fights() -> void:
	var only := OS.get_cmdline_user_args().slice(1)
	for f: Array in [
			[10, "greatsword", "chain", 5, 0, ["warrior", "mage", "warrior", "skeleton", "mage"], ["sister_anwen"]],
			[10, "greatsword", "chain", 5, 0, ["warrior", "mage", "warrior", "skeleton", "mage"], ["wren"]],
			[10, "greatsword", "chain", 5, 0, ["warrior", "mage", "warrior", "skeleton", "mage"], ["maelis"]],
			[30, "greataxe", "plate", 25, 2, ["warrior", "gravecaller", "warrior", "guard", "mage"], ["maelis", "wren"]],
			[50, "greataxe", "plate", 45, 3, ["warrior", "gravecaller", "warrior", "guard", "mage"], ["sister_anwen", "maelis", "wren"]]]:
		if not only.is_empty() and not f[6][0] + str(f[0]) in only:
			continue
		for with_them: bool in [false, true]:
			var wins := 0
			var left := 0
			var share := 0.0
			var time := 0.0
			var rounds := 6
			for i in rounds:
				Game._reset()
				Game.level = f[0]
				Game.gain_item(f[1])
				Game.gain_item(f[2])
				if with_them:
					for id: String in f[6]:
						Game.allies[id] = Allies.fresh(f[3])
						Game.allies[id].worn = Allies.outfit(id, f[4], f[4])
						Game.company.append(id)
				_simple_dungeon(f[5])
				Game.phase = "crawl"
				get_tree().change_scene_to_file("res://scenes/crawl.tscn")
				await _scene("Crawl")
				seed(i)
				var crawl = get_tree().current_scene
				var hero: Hero = crawl.hero
				for m: Monster in get_tree().get_nodes_in_group("enemies"): # Deeper monsters for a stronger hero.
					m.deepen(1 + f[0] / 8)
				AllyShot.dealt = 0
				var full := 0
				for m: Monster in get_tree().get_nodes_in_group("enemies"):
					full += m.health
				var began := Engine.get_physics_frames()
				await _travel(_at(15, 3), true)
				time += (Engine.get_physics_frames() - began) / 60.0
				share += float(AllyShot.dealt) / full
				if hero.hitpoints > 0:
					wins += 1
					left += hero.hitpoints
				else:
					await _scene("Town")
			print("  level %d, %s: won %d of %d, %d of %d hitpoints left, %.0f s, allies did %d%% of the damage" % [f[0], "with " + " + ".join(f[6]) if with_them else "alone", wins, rounds, left / maxi(wins, 1), Game.max_hitpoints(), time / rounds, roundi(share / rounds * 100)])


func _trade(inside: Node) -> void:
	await _walk(Vector3(-1.2, 0, 0.3))
	await _tap(KEY_E)
	_expect(inside._talk.visible, "the smith talks")
	await _tap(KEY_ENTER)
	_expect(inside._smithy.visible, "and opens his trade")
	await _press("upgrade_sword")
	_expect(Game.worn.weapon == Stash.stack("sword", 1, 1) and Game.weapon_damage() == 25 and Game.money == 1600, "the sword gets better")
	Game.pack.add("iron", 3)
	Game.money = 1600 - 750
	inside._smithy.refresh()
	await _press("TabForge")
	await _press("SellAllOre")
	_expect(Game.ore == 3 and Game.money == 1600 and Game.pack.count("iron") == 0, "he sells the smith his ore")
	await _press("make_iron_axe")
	_expect(Game.ore == 0 and Game.money == 1100 and Game.owns("iron_axe"), "who forges an iron axe from it")
	Game.pack.remove("iron_axe")
	await _press("TabBuy")
	await _press("buy_yew_bow")
	_expect(Game.money == 650 and Game.pack.count("yew_bow") == 1, "he sells a bow for a ranger")
	Game.pack.remove("yew_bow")
	Game.money = 1600
	await _press("TabArmor")
	await _press("upgrade_chain")
	_expect(is_equal_approx(Game.protection(), 0.26) and Game.money == 1100, "so does the chainmail")
	await _press("TabWeapons")
	await _press("sell_sword")
	_expect(Game.owns("sword"), "one press doesn't sell")
	await _press("sell_sword")
	_expect(_owned() == ["dagger", "chain"] and Game.worn.weapon.id == "dagger" and Game.money == 1500, "two presses do")
	await _tap(KEY_ESCAPE)
	_expect(not inside._smithy.visible and not get_tree().paused and inside.hero.state == Hero.State.MOVE, "Esc ends the trade without pausing")


## Uses the bank with the keyboard and the mouse.
func _save_money(inside: Node) -> void:
	Game.money = 2345
	inside.hero.position = inside.room.things.staff
	await _frames(2)
	await _tap(KEY_E)
	await _tap(KEY_ENTER)
	_expect(inside._bank.visible, "the banker opens the bank")
	for called: String in ["put_1000", "put_1000", "put_100", "take_10"]:
		await _click(inside._bank.find_child(called, true, false).get_global_rect().get_center())
	_expect(Game.money == 255 and Game.banked == 2090, "money goes in and out by the coin")
	_expect(inside._bank.find_child("put_1000", true, false).disabled, "he can't put in more than he carries")
	await _click(inside._bank.find_child("take_all", true, false).get_global_rect().get_center())
	_expect(Game.money == 2345 and Game.banked == 0, "and he can take it all out")
	await _click(inside._bank.find_child("put_1000", true, false).get_global_rect().get_center())
	await _click(inside._bank.find_child("Done", true, false).get_global_rect().get_center())
	_expect(not inside._bank.visible and inside.hero.state == Hero.State.MOVE, "Done closes it")


func _chat(inside: Node) -> void:
	var seat: Dictionary = inside.room.seats[0]
	inside.hero.position = seat.at + Vector3(0, 0, 0.9)
	await _frames(2)
	await _tap(KEY_E)
	var id: String = inside._guests()[0].character
	_expect(inside._talk.visible and Game.friends[id].heard == 0, "meets %s" % Adventurers.ALL[id].name)
	var before := Game.money
	for i in 3: # A story for free, then two over drinks.
		await _tap(KEY_ENTER)
	_expect(Game.friends[id].heard == 3 and Game.money + Game.potion_count() * Potions.ALL.potion.cost >= before - 100, "hears the whole story and gets a gift")
	await _tap(KEY_ESCAPE)
	_expect(not inside._talk.visible and inside.hero.state == Hero.State.MOVE, "Esc ends the talk")


func _down_the_path() -> void:
	for z in [8, 20, 32, 44, 56, 68, 77]:
		if z > get_tree().current_scene.hero.position.z:
			await _walk(Vector3(TownLand.path_x(z), 0, z))


## Follows the path to its end, and takes it.
func _to_burning_town() -> void:
	await _down_the_path()
	await _tap(KEY_E)
	if not Game.saw_fire:
		await _scene("BurningIntro")
		await _watch(6)
	await _scene("BurningTown")


## Lets a cutscene play by itself to the end.
func _watch(panels: int) -> void:
	var comic := get_tree().current_scene
	var seen := {}
	while is_instance_valid(comic) and not Game.is_changing():
		seen[comic._pages[comic._page].panels[comic._panel].id] = true
		await get_tree().process_frame
	_expect(seen.size() == panels, "%d panels play" % panels)


func _arrive_in_town() -> Node:
	Game.wake_up()
	await _scene("Town")
	return get_tree().current_scene


func _burning() -> void:
	Game._reset()
	Game.money = 1500
	Game.level = 5
	for y in range(8, 17):
		for x in range(14, 17):
			Game.layout.dig(_at(x, y))
	Game.reverie = 500
	# The path needs a house and level 5.
	var home = await _arrive_in_town()
	_expect(not home._path_open and not "battle" in home._hud._message.text, "no path at level 5 without a house")
	home.hero.position = TownLand.PATH_END
	await _frames(3)
	_expect(home._spot() == "" , "and nothing to take where it would end")
	home.hero.position = Vector3(3.5, 0, 3.5)
	await _build_house()
	_expect(not home._path_open, "a house that is being built doesn't open it")
	Game.town.finish_all()
	home = await _arrive_in_town()
	_expect(home._path_open and "sounds of battle to the south" in home._hud._message.text, "the finished house does, and he hears the battle")
	Game.level = 4
	home = await _arrive_in_town()
	_expect(not home._path_open and not "battle" in home._hud._message.text, "no path at level 4")
	Game.level = 5
	Game.save_game()
	Game.continue_game()
	await _scene("Town")
	home = get_tree().current_scene
	_expect(home._path_open and "sounds of battle to the south" in home._hud._message.text, "a save that already has both finds it open")
	# The boss can't be dreamed yet, and sleeping at home leads to the dream.
	home.hero.position = home._doorstep("house")
	await _frames(2)
	await _tap(KEY_E)
	await _scene("Interior")
	get_tree().current_scene.hero.position = get_tree().current_scene.room.things.bed
	await _frames(2)
	await _tap(KEY_E)
	await _scene("Dream")
	var dream = get_tree().current_scene
	dream.choose_tool("cinderbone")
	await _cursor_to(_at(15, 10))
	await _tap(KEY_SPACE)
	_expect(not "cinderbone" in Game.layout.things.values() and "locked" in dream._hint.text, "Cinderbone can't be placed before it is beaten")
	dream.choose_tool("captain")
	await _tap(KEY_SPACE)
	_expect(not "captain" in Game.layout.things.values() and "locked" in dream._hint.text, "nor can any other boss")
	Game.layout.things[_at(15, 10)] = "captain"
	Game.save_game()
	_expect(Game.load_game() and "captain" in Game.layout.things.values(), "but one already placed in a save stays")
	Game.layout.things.erase(_at(15, 10))
	# There by the path, and out again by the gate.
	await _arrive_in_town()
	var day := Game.day
	var money := Game.money
	var reverie := Game.reverie
	await _to_burning_town()
	var town = get_tree().current_scene
	var lost := []
	var from_gate: Dictionary = town.layout.paths_to(DungeonLayout.ENTRANCE.get_center())
	for tile: Vector2i in town.layout.things:
		if not from_gate.has(tile):
			lost.append(tile)
	_expect(lost.is_empty() and town.layout.cut_off_tiles().is_empty(), "every monster can be reached %s" % [lost])
	_expect(town.chests.is_empty() and town._hud._banner.text == "", "there is nothing to open, and it isn't cleared")
	await _tap(KEY_L)
	await _seconds(0.7)
	_expect(not Game.is_changing(), "L doesn't leave while the boss stands")
	var foes := get_tree().get_nodes_in_group("enemies")
	var small: Monster = foes.filter(func(m): return m.kind == "skeleton")[0]
	small.take_hit(town.hero.position, 9999, 1.0)
	_expect(Game.xp == 10 and Game.reverie == reverie and Game.today.slain.is_empty(), "a kill gives experience, and his own dungeon is untouched")
	town.hero.guard_used = 99
	town.hero.take_hit(Vector3.ZERO, 30)
	var hurt: int = town.hero.max_hitpoints - town.hero.hitpoints
	await _seconds(1.0)
	await _walk(DungeonView.exit_point() + Vector3(0, 0, -1.6))
	await _tap(KEY_E)
	await _scene("Town")
	home = get_tree().current_scene
	_expect(Game.day == day and home.hero.position.distance_to(TownLand.PATH_END) < 8.0 and hurt > 0 and Game.hitpoints_now() == Game.max_hitpoints(), "leaving brings him back up the path the same day, as fit as he went")
	# Dying there.
	await _to_burning_town()
	town = get_tree().current_scene
	_expect(get_tree().get_nodes_in_group("enemies").size() == foes.size(), "everything he killed is back")
	town.hero.guard_used = 99
	town.hero.take_hit(Vector3.ZERO, 9999)
	await _scene("Town")
	home = get_tree().current_scene
	_expect(Game.money == money and Game.reverie == reverie and Game.day == day and Game.deaths == 0 and Game.why_not_enter() == "" and home.hero.position.distance_to(TownLand.PATH_END) < 8.0, "dying there brings him back up the path with all he had")
	_expect("beaten back" in home._hud._message.text, "and he is told so")
	await _to_burning_town()
	_expect(get_tree().current_scene.hero.hitpoints == Game.max_hitpoints(), "he can try again at once, unhurt")
	Game.return_from_valley()
	await _scene("Town")
	# Beating the boss.
	Game.sleep()
	await _scene("Dream")
	await _arrive_in_town()
	await _to_burning_town()
	town = get_tree().current_scene
	_expect(get_tree().get_nodes_in_group("enemies").size() == foes.size(), "and again the next day")
	var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
	town.hero.position = boss.position + Vector3(0, 0, 3)
	await _seconds(0.3)
	boss.take_hit(town.hero.position, 9999, 1.0)
	await _seconds(0.8)
	_expect(Game.bosses_beaten == ["cinderbone"] and not Game.is_changing(), "beating the boss is remembered, and there is a moment to see it")
	_expect(Game.offered.is_empty() and town.drops.size() == 1 and town.drops[0].id in ["chain", "spiked_shield"], "it drops a piece of its gear, which his dungeon doesn't know yet")
	var won: String = town.drops[0].id
	_expect(not Game.beat_own_boss, "but it isn't a boss of his own dungeon")
	await _scene("Rescue")
	_expect(Game.owns(won), "and he has it when the level ends, without fetching it")
	# Quitting here, or an older save that beat it before there was a cutscene.
	Game.continue_game()
	await _scene("Town")
	home = get_tree().current_scene
	_expect(not Game.laura_home and not "battle" in home._hud._message.text, "Laura isn't home until the cutscene is over")
	await _down_the_path()
	await _tap(KEY_E)
	await _scene("Rescue")
	await _watch(8)
	await _scene("Town")
	_expect(Game.laura_home and Game.day == day + 1, "then she is home, and so is he")
	home = get_tree().current_scene
	_expect(Game.town.unlocked.has("inn") and home._banner.visible and Game.quests_won == ["burning_town"], "the inn unlocks, with an announcement, and the quest is won")
	Game.town.unlocked.erase("inn")
	Game.town.laura_saved = false
	Game.save_game() # As a save from before the inn waited for her.
	Game.continue_game()
	await _scene("Town")
	home = get_tree().current_scene
	_expect(home._path_open and not "battle" in home._hud._message.text, "the path stays, but the battle is over")
	_expect(Game.town.unlocked.has("inn"), "an older save with Laura home gets the inn too")
	await _down_the_path()
	_expect(home._hud._message.text == "You don't feel like revisiting your old town.", "he turns back at its end")
	await _tap(KEY_E)
	await _seconds(0.3)
	_expect(not Game.is_changing(), "and can't go in again")
	Game.sleep()
	await _scene("Dream")
	dream = get_tree().current_scene
	dream.choose_tool("cinderbone")
	await _cursor_to(_at(15, 10))
	await _tap(KEY_SPACE)
	_expect("cinderbone" in Game.layout.things.values(), "now it can be placed")
	_expect(Game.is_unlocked("boneling") and Game.is_unlocked("warrior") and not Game.is_unlocked("captain") and not Game.is_unlocked("burster"), "and so can the bonelings and warriors from there, but nothing he hasn't met")
	Game.enter_dungeon()
	await _scene("Crawl")
	_expect(get_tree().get_nodes_in_group("enemies").any(func(m): return m is Cinderbone), "it waits in his own dungeon")
	# The rest of the way: the inn, the lord and the guild.
	Game.return_with_money(10000)
	await _scene("Town")
	home = get_tree().current_scene
	home.start_building()
	home.choose_tool("inn")
	home.cursor = TownLayout.CAMPFIRE + Vector2i(-3, 0)
	home.use_tool()
	home.choose_tool("road")
	home.cursor = TownLayout.CAMPFIRE + Vector2i(-1, 0)
	home.use_tool()
	home.stop_building()
	Game.town.finish_all()
	_expect(Game.town.has_open("inn") and not Game.lord_is_coming(), "he builds the inn, but the lord waits for the other quests")
	Game.quests_won.append_array(["iron_mines", "bone_hoard"])
	Game.heard_of_gold = true
	Game.sleep()
	await _scene("Dream")
	get_tree().current_scene.wake()
	await _scene("Lord")
	await _tap(KEY_ESCAPE)
	await _scene("Town")
	_expect(Game.town.unlocked.has("guild"), "waking brings the lord, and then the guild")


func _news() -> void:
	Game.new_game()
	await _scene("Dream", true)
	var dream = get_tree().current_scene
	var card: NewsCard = dream._news
	_expect(card.waiting and _words(card)[0] == "Your dungeon can hold" and "Skeleton" in _words(card) and "Chest" in _words(card) and not "Hollow King" in _words(card), "the first night says what the dungeon can hold")
	await _seconds(0.8)
	await _drag(_on_screen(_at(15, 16)), _on_screen(_at(15, 12)), 3)
	_expect(not card.waiting and Game.layout.tunnels.is_empty(), "a click closes it, and digs nothing")
	_simple_dungeon(["skeleton"])
	await _tap(KEY_ENTER)
	await _scene("Town")
	_expect(not get_tree().current_scene._news.visible, "nothing has happened by the first morning")

	# A new boss, something sacrificed, and a cottage with room for people.
	Game.unlock(["king"])
	Game.offered.ruby = 1
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	Game.town.build("cottage", TownLayout.CAMPFIRE + Vector2i(1, 1))
	Game.town.works[0].left = 1
	Game.sleep()
	await _scene("Dream", true)
	card = get_tree().current_scene._news
	_expect(_words(card)[0] == "New for your dungeon" and "Hollow King" in _words(card) and "Uncut ruby" in _words(card) and not "Skeleton" in _words(card), "later nights say only what is new")
	await _tap(KEY_ENTER)
	_expect(card.waiting, "it can't be closed by a key pressed as the night begins")
	await _seconds(0.8)
	await _tap(KEY_ENTER)
	_expect(not card.waiting and not Game.is_changing(), "a key closes it, and does nothing else")
	Game.save_game()
	Game.continue_game()
	await _scene("Dream", true)
	_expect(not get_tree().current_scene._news.visible, "it isn't told twice")
	Game.town.people[0].name = "Luke"
	Game.news[0].words = Townsfolk.introduction(Game.town.people[0])
	await _tap(KEY_ENTER)
	await _scene("Town")
	card = get_tree().current_scene._news
	_expect(card.visible and not card.waiting and _words(card).slice(0, 3) == ["Morning news", "A new townsperson has arrived", "Luke, apprentice builder"], "the morning says who has come, even after the game was closed for the night")
	_expect("The builders have finished" in _words(card) and "Cottage" in _words(card), "and what was built")
	await _hold(KEY_D, true)
	var x: float = get_tree().current_scene.hero.position.x
	await _seconds(0.5)
	await _hold(KEY_D, false)
	_expect(get_tree().current_scene.hero.position.x > x + 0.5, "he can walk meanwhile")
	await _seconds(20)
	_expect(not card.visible, "and it goes by itself")


func _words(card: NewsCard) -> Array:
	return card.find_children("*", "Label", true, false).map(func(l: Label): return l.text)


func _lord() -> void:
	Game._reset()
	var fire := TownLayout.CAMPFIRE
	for y in range(8, 17):
		for x in range(14, 17):
			Game.layout.dig(_at(x, y))
	Game.layout.things[_at(15, 13)] = "skeleton"
	Game.town.build("inn", fire + Vector2i(2, 1))
	Game.town.finish_all()
	Game.laura_home = true
	Game.layout.things[_at(15, 10)] = "captain"
	await _arrive_in_town()
	_expect(not Game.town.lord_visited, "no lord while no road leads to the inn")
	for x in range(1, 4):
		Game.town.roads[fire + Vector2i(x, 0)] = true
	Game.layout.things.erase(_at(15, 10))
	await _arrive_in_town()
	_expect(not Game.town.lord_visited and not Game.town.unlocked.has("guild"), "nor without a boss")
	Game.layout.things[_at(15, 10)] = "captain"
	Game.quests_won = ["burning_town", "iron_mines"]
	Game.heard_of_gold = true
	await _arrive_in_town()
	_expect(not Game.town.lord_visited, "nor before the town has its gold back")
	Game.quests_won.append("bone_hoard")
	# A guild that already stands keeps working, and he comes all the same.
	Game.town.build("guild", fire + Vector2i(4, 1))
	Game.town.finish_all()
	Game.town.roads[fire + Vector2i(4, 0)] = true
	Game.phase = "dream"
	Game.save_game()
	_expect(Game.load_game() and Game.town.is_working("guild") and Game.lord_is_coming(), "an older save with a guild keeps it, and the lord still comes")
	Game.town.demolish("guild")
	Game.town.unlocked.erase("guild")
	Game.wake_up()
	await _scene("Lord")
	await _watch(10)
	await _scene("Town")
	var town = get_tree().current_scene
	_expect(Game.town.unlocked.has("guild") and town._banner.visible and not Game.is_unlocked("burster") and "beyond the bridge" in town._hud._message.text, "then the guild unlocks, with an announcement, and raiders wait across the bridge")
	_expect(Game.laura_up, "and Laura is up")
	Game.continue_game()
	await _scene("Town")
	await _arrive_in_town()
	_expect(Game.town.lord_visited, "and he comes only once")


func _act_2() -> void:
	Game._reset()
	Game.level = 30
	Game.money = 40000
	var fire := TownLayout.CAMPFIRE
	for x in range(1, 7):
		Game.town.roads[fire + Vector2i(x, 0)] = true
	Game.town.build("house", fire + Vector2i(2, 1))
	Game.town.build("tavern", fire + Vector2i(4, 1))
	Game.town.finish_all()
	for level in 2:
		Game.town.raise("tavern")
		Game.town.finish_all()
	Game.met_edric = true
	Game.town.lord_visited = true
	Game.laura_home = true
	Game.laura_up = true
	Game.enter_dungeon()
	await _scene("Crawl")
	Game.return_with_money(0)
	await _scene("Town")
	_expect(not Game.town.goblins_came and "Hollow King" in Game.town.why_not_raise("house", Game.money), "no second act before the Hollow King falls")
	Game.enter_dungeon()
	await _scene("Crawl")
	Game.bosses_beaten = ["king"]
	Game.return_with_money(0)
	await _scene("Act2")
	# Quitting here must not lose it.
	_expect(Game.load_game() and Game.goblins_are_coming(), "a save from during it still has it to come")
	await _watch(1)
	await _scene("Drums")
	await _watch(9)
	await _scene("Town")
	var town = get_tree().current_scene
	_expect(Game.town.goblins_came and "manor" in town._hud._message.text, "then he is home, and hears of the manor")
	Game.go_inside("house")
	await _scene("Interior")
	Game.go_outside()
	await _scene("Town")
	town = get_tree().current_scene
	town.start_building()
	town.choose_tool("upgrade")
	town._move_cursor(Game.town.buildings.tavern)
	_expect("manor" in town._panel._tip.text, "the tavern can't go past level 3 yet")
	town._move_cursor(Game.town.buildings.house)
	_expect(town._panel._tip.text.begins_with("Your manor: +75"), "the tip tells what a manor brings")
	var money: int = Game.money
	await _tap(KEY_SPACE)
	_expect(money - Game.money == 10000 and Game.town.called("house") == "Your manor", "it costs a gold")
	await _tap(KEY_B)
	Game.town.finish_all()
	Game.go_inside("house")
	await _scene("Interior")
	var home = get_tree().current_scene
	_expect(home.room.size.x == 14.0 and home._spots.any(func(p): return p.prompt == "Talk to Laura") and home._spots.any(func(p): return "Sleep" in p.prompt), "the manor has its hall, with Laura and the bed in it")
	var lost := await _unreachable(home)
	_expect(lost.is_empty(), "and everything there can be reached %s" % [lost])
	Game.go_outside()
	await _scene("Town")
	_expect(Game.town.why_not_raise("tavern", Game.money) == "", "now the tavern can go on to level 4")
	Game.continue_game()
	await _scene("Town")
	Game.town.tobin_came = true # Or he would come this morning.
	await _arrive_in_town()
	_expect(Game.town.has_manor(), "and the second act opens only once")


## Onto the bridge from one side, and off it at the other.
func _cross(from: Vector3, to: Vector3) -> void:
	get_tree().current_scene.hero.position = from
	await _frames(3)
	var hero: Hero = get_tree().current_scene.hero
	for i in 600:
		if Game.is_changing() or absf(hero.position.x - to.x) < 0.4:
			break
		_steer(Vector3(to.x - hero.position.x, 0, 0))
		await get_tree().physics_frame
	_steer(Vector3.ZERO)
	await _frames(3)


func _raid() -> void:
	Game.start_from(4)
	await _scene("Town")
	var town = get_tree().current_scene
	var near: Vector3 = town._bridge_foot() + Vector3(-1.5, 0.3, 0)
	var far := near + Vector3(TownLand.bridge_rect().size.x + 4, 0, 0)
	_expect(Valley.open_quests() == ["raid"] and not Game.is_unlocked("burster") and not Allies.is_recruited("osric"), "after the lord's visit there is a raid to win")
	await _cross(far, near)
	_expect(not Game.is_changing() and town.hero.position.x < near.x + 1, "coming back over the bridge is no trouble")
	await _cross(near, near + Vector3(4, 0, 0))
	await _cross(town.hero.position, near)
	_expect(not Game.is_changing(), "nor is turning round on it")
	town.hero.position = near
	await _frames(3)
	_expect("Cross the bridge" in town._hud._prompt.text, "the bridge says what lies beyond it")
	await _cross(near, far)
	_expect(Game.is_changing(), "crossing it starts the raid")
	await _scene("Raid")
	var raid = get_tree().current_scene
	_expect(raid.layout.cut_off_tiles().is_empty() and raid.layout.cramped_bosses().is_empty(), "all of the far bank can be reached")
	var osric: Ally = raid.company.allies[0]
	_expect(raid.company.allies.size() == 1 and osric.id == "osric", "Ser Osric is there")
	await _seconds(3.5)
	_expect(get_tree().get_nodes_in_group("enemies").any(func(m): return m.state != Monster.State.DORMANT), "and the first raiders come at them")
	raid.hero.hitpoints = 9999
	AllyShot.dealt = 0
	await _seconds(10.0)
	_expect(AllyShot.dealt > 40, "he fights with his sword: %d damage in 10 seconds" % AllyShot.dealt)
	raid.hero.guard_used = 99
	raid.hero.blessed = false
	raid.hero._invincible = 0.0
	raid.hero.state = Hero.State.MOVE
	raid.hero.take_hit(Vector3.ZERO, 999999)
	await _scene("Town")
	town = get_tree().current_scene
	_expect("beaten back" in town._hud._message.text and Hero._flat(town.hero.position - near).length() < 2.0 and Game.raid_is_on(), "losing puts him back on the town's side, and the raiders stay")
	_expect(Game.why_not_enter() == "" and not Allies.is_recruited("osric") and not Game.is_unlocked("burster"), "with nothing lost and nothing won")
	await _cross(near, far)
	await _scene("Raid")
	await _walk(DungeonView.exit_point() + Vector3(0, 0, -1.6))
	await _tap(KEY_E)
	await _scene("Town")
	town = get_tree().current_scene
	_expect(Hero._flat(town.hero.position - near).length() < 2.0, "he can walk back over the bridge")
	Game.go_to_valley("raid")
	await _scene("Raid")
	raid = get_tree().current_scene
	raid.hero.max_hitpoints = 9999
	raid.hero.hitpoints = 9999
	osric = raid.company.allies[0]
	osric.take_hit(Vector3.ZERO, 9999)
	var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
	boss.wake()
	raid.hero.guard_used = 99
	raid.hero.blessed = false
	raid.hero.position = boss.position + Vector3(0, 0, 5)
	await _seconds(0.6)
	for special: String in ["whirl", "leap", "cuts"]:
		raid.hero._invincible = 0.0
		raid.hero.hitpoints = 9999
		boss._begin(special)
		while boss.state in [Monster.State.WINDUP, Monster.State.SPECIAL]:
			await _frames(1)
		_expect(boss.state == Monster.State.RECOVER and raid.hero.hitpoints < 9999 and boss._model.position.y == 0.0, "his %s hurts whoever stands still (%d), and leaves him open for %.1f s" % [special, 9999 - raid.hero.hitpoints, boss._timer])
		await _frames(2)
	raid.hero.position = boss.position + Vector3(0, 0, 4)
	boss._begin("leap")
	while boss.state == Monster.State.WINDUP:
		await _frames(1)
	raid.hero.hitpoints = 9999
	raid.hero.position += Vector3(0, 0, 4)
	while boss.state == Monster.State.SPECIAL:
		await _frames(1)
	_expect(raid.hero.hitpoints == 9999, "stepping off the mark gets him clear of the leap")
	raid._on_boss_called(boss, 2)
	_expect(boss.helpers.size() == 2 and boss.helpers.all(func(m): return m.kind == "raider" and raid.layout.is_floor(DungeonView.tile_at(m.position))), "the captain calls his men out of the tents")
	var money := Game.money
	boss.take_hit(raid.hero.position, 99999, 1.0)
	await _seconds(0.5)
	_expect(not osric.is_down(), "Osric is on his feet again when it is over")
	await _scene("Town")
	town = get_tree().current_scene
	_expect(Game.is_unlocked("archmage") and not Game.is_unlocked("king") and not Game.is_unlocked("raid_captain") and Game.money == money + Money.GOLD, "winning brings the Archmage, and gold")
	_expect(Allies.is_recruited("osric") and Game.company == ["osric"] and "Ser Osric Vane has joined" in town._hud._message.text, "and Ser Osric joins the guild")
	_expect(Game.load_game() and Allies.is_recruited("osric") and Game.quests_won.has("raid"), "and it is saved")
	await _cross(near, far)
	await _seconds(1.0)
	_expect(get_tree().current_scene == town and town.hero.position.x > near.x + 10, "from then on the bridge is only a bridge")
	Game.go_inside("guild")
	await _scene("Interior")
	var inside = get_tree().current_scene
	inside.hero.position = inside.room.things.roster
	await _frames(2)
	await _tap(KEY_E)
	_expect(inside._guild.find_child("card_osric", true, false) != null, "the guild lists him")
	await _tap(KEY_ESCAPE)
	Game.enter_dungeon()
	await _scene("Crawl")
	_expect(get_tree().current_scene.company.allies.map(func(a: Ally): return a.id) == ["osric"], "and he comes along to the dungeon")


## How far heroes who dodge get: [level, weapon, armor, shield, Osric fights].
func _raid_fights() -> void:
	var only := OS.get_cmdline_user_args().slice(1)
	for who: Array in [[9, "axe", "chain", "knight_shield", true], [10, "axe", "chain", "knight_shield", true], [10, "axe", "chain", "knight_shield", false], [14, "greataxe", "plate", "", true]]:
		if not only.is_empty() and not "%d%s" % [who[0], "" if who[4] else "alone"] in only:
			continue
		var wins := 0
		var met := 0
		var left := 0
		var down := 0
		var time := 0.0
		var rounds := int(OS.get_environment("ROUNDS")) if OS.has_environment("ROUNDS") else 5
		for i in rounds:
			while Game.is_changing():
				await _frames(1)
			Game._reset()
			Game.level = who[0]
			Game.pack.add("potion", 3)
			Game.town.lord_visited = true
			Game.town.build("house", TownLayout.CAMPFIRE + Vector2i(2, 0))
			Game.town.finish_all()
			Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
			for id: String in [who[1], who[2], who[3]]:
				if id != "":
					Game.gain_item(id)
			Game.go_to_valley("raid")
			await _scene("Raid")
			seed(i)
			var level = get_tree().current_scene
			var hero: Hero = level.hero
			var osric: Ally = level.company.allies[0]
			if not who[4]:
				osric.take_hit(Vector3.ZERO, 9999)
			var began := Engine.get_physics_frames()
			for stop: Vector2i in [Vector2i(11, 25), Vector2i(9, 20), Vector2i(8, 14), Vector2i(11, 9)]:
				await _travel(RaidMap.corner() + stop, true)
				if not is_instance_valid(level) or get_tree().current_scene != level or hero.hitpoints <= 0:
					break
			if is_instance_valid(level) and get_tree().current_scene == level and hero.hitpoints > 0:
				met += 1
				down += int(osric.is_down())
				await _travel(RaidMap.corner() + Vector2i(10, 5), true)
			time += (Engine.get_physics_frames() - began) / 60.0
			var health: int = hero.hitpoints if is_instance_valid(hero) else -1
			await _scene("Town")
			if "raid" in Game.quests_won:
				wins += 1
				left += maxi(health, 0)
		print("  level %d, %s, %s: reached the captain %d of %d (Osric down %d), won %d, %d of %d hitpoints left, %.0f s" % [who[0], who[1], "with Osric" if who[4] else "alone", met, rounds, down, wins, left / maxi(wins, 1), Game.max_hitpoints(), time / rounds])


func _turnip() -> void:
	Game.start_from(8)
	await _scene("Town")
	_expect(Valley.open_quests().is_empty() and "Sleep" in Valley.what_next(), "before Tobin the valley is quiet, and says to sleep")
	_expect("farm" not in Game.town.unlocked, "and nobody can build a farm")
	Game.sleep()
	await _scene("Dream")
	get_tree().current_scene.wake()
	await _scene("Turnip")
	_expect(Game.load_game() and Game.tobin_is_coming(), "a game left during the cutscene still has it to come")
	await _watch(9)
	await _scene("Town")
	var town = get_tree().current_scene
	_expect(Valley.open_quests() == ["goblin_hall"] and not Game.tobin_is_coming(), "Tobin opens the Goblin Lord's hall, once")
	_expect("farm" in Game.town.unlocked and "mill" not in Game.town.unlocked, "the farm can be built, the mill can't")
	var before: int = Game.max_hitpoints()
	Game.town.build("farm", TownLayout.CAMPFIRE + Vector2i(7, -1))
	Game.town.finish_all()
	Game.town.settle(1)
	_expect(Game.max_hitpoints() == before + 25, "a farm feeds him")
	_expect(Game.town.people.filter(func(p): return p.get("character", "") == "tobin").size() == 1, "there is one Tobin")
	await _tap(KEY_V)
	await _press("go_goblin_hall")
	await _scene("GoblinHall")
	var hall = get_tree().current_scene
	_expect(hall.layout.cut_off_tiles().is_empty() and hall.layout.cramped_bosses().is_empty(), "everything in the hall can be reached")
	var kinds: Array = get_tree().get_nodes_in_group("enemies").map(func(m): return m.kind)
	_expect(["goblin", "kobold", "goblin_archer", "orc", "orc_shaman", "goblin_lord"].all(func(k): return k in kinds) and "skeleton" not in kinds, "goblins, orcs and kobolds live there")
	var lord: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
	hall.hero.max_hitpoints = 99999
	hall.hero.hitpoints = 99999
	hall.hero.position = lord.position + Vector3(0, 0, 4)
	var count: int = kinds.size()
	lord.wake()
	await _seconds(0.5)
	lord._begin("summon")
	await _seconds(3.0)
	var now := get_tree().get_nodes_in_group("enemies")
	_expect(now.size() > count and now.filter(func(m): return m.kind == "goblin").size() > kinds.count("goblin"), "he calls goblins to his side")
	await _try_moves(hall, lord)
	var traps: int = Game.goblin_wins
	var money := Game.money
	await _slay_boss("Town")
	_expect(Game.is_unlocked("goblin_lord") and Game.town.harvest_won and Game.money >= money + 15000 and "harvest" in Game.town_message + get_tree().current_scene._hud._message.text, "beating him brings the harvest home, and gold")
	_expect(Game.goblin_wins == traps + 1, "and the next trap")
	_expect("mill" in Game.town.unlocked, "and now the mill can be built")
	Game.town.build("mill", TownLayout.CAMPFIRE + Vector2i(5, 2))
	Game.town.finish_all()
	Game.town.settle(9)
	for place: String in ["farm", "mill"]:
		Game.go_inside(place)
		await _scene("Interior")
		var inside = get_tree().current_scene
		_expect(inside._spots.size() > 1, "there is something to do in the %s %s" % [place, inside._spots.map(func(s): return s.prompt)])
		var lost := await _unreachable(inside)
		_expect(lost.is_empty(), "and everything there can be reached %s" % [lost])
		Game.go_outside()
		await _scene("Town")


## Has a boss of the goblin levels do each of its moves with the hero standing in the way, which must hurt him, and then once
## more against what beats it.
func _try_moves(level: Node, boss: Boss) -> void:
	var hero: Hero = level.hero
	boss.health = roundi(boss.full_health * 0.6)
	for move: String in boss.specials:
		if move in ["summon", "guard", "feast"]:
			continue
		for m: Monster in get_tree().get_nodes_in_group("enemies"):
			if m != boss:
				m.free()
		await _seconds(1.5)
		var near := 1.5 if move == "burp" else 4.6
		_square_up(level, boss, near)
		var before: int = hero.hitpoints
		boss._begin(move)
		boss._wait = 99.0
		for i in 330:
			await get_tree().physics_frame
			if hero.hitpoints < before:
				break
		_expect(hero.hitpoints < before, "%s: %s hurts whoever stands in the way" % [boss.kind, move])
		for i in 600:
			if boss.state == Monster.State.CHASE:
				break
			await get_tree().physics_frame
		_expect(boss.state != Monster.State.SPECIAL and absf(boss._model.position.y) < 0.01, "and it comes to an end")
	await _seconds(1.5)
	if boss is GoblinLord:
		_square_up(level, boss, 5.0)
		var hungry: int = boss.health
		boss._begin("feast")
		boss._wait = 99.0
		await _seconds(1.5)
		_expect(boss.health > hungry, "he heals while he eats")
		boss.take_hit(hero.position, roundi(boss.full_health * 0.06), 1.0)
		_expect(boss.state == Monster.State.RECOVER and boss._timer > 2.0, "and chokes when he is hit hard")
	elif boss is CavernTroll:
		_square_up(level, boss, 1.9)
		var before: int = hero.hitpoints
		boss._begin("sweep")
		boss._wait = 99.0
		await _seconds(1.25)
		_expect(hero.hitpoints == before, "right beside the troll the sweep misses")
	elif boss is HollowKing:
		_square_up(level, boss, 5.0)
		var before: int = hero.hitpoints
		boss._begin("kneel")
		boss._wait = 99.0
		for i in 200:
			await get_tree().physics_frame
			for wave: Node in level.get_children():
				if wave is Shockwave:
					hero.state = Hero.State.DODGE
					hero._timer = 0.3
		_expect(hero.hitpoints == before, "a roll takes him through the wave")
	elif boss is OrcGeneral:
		_square_up(level, boss, 2.5)
		boss._begin("guard")
		boss._wait = 99.0
		await _until(func(): return boss.state == Monster.State.SPECIAL)
		var health: int = boss.health
		boss.take_hit(boss.position + boss._facing, 100, 1.0)
		_expect(boss.health == health and boss.state == Monster.State.WINDUP, "he turns a blow from the front, and answers it")
		await _seconds(2.5)
		_square_up(level, boss, 2.5)
		boss._begin("guard")
		boss._wait = 99.0
		await _until(func(): return boss.state == Monster.State.SPECIAL)
		health = boss.health
		boss.take_hit(boss.position - boss._facing, 100, 1.0)
		_expect(boss.health == health - 100 and boss.state == Monster.State.RECOVER, "one from behind breaks his guard")


func _square_up(level: Node, boss: Boss, apart: float) -> void:
	for left: Node in level.get_children():
		if left is Eruption or left is Pumpkin or left is Stink or left is Bolt or left is Shockwave or left is FlyingCut:
			left.free() # From the move before.
	boss.state = Monster.State.CHASE
	boss._wait = 99.0
	boss.position = DungeonView.tile_center(DungeonView.tile_at(boss.position)) if not level.layout.is_floor(DungeonView.tile_at(boss.position)) else boss.position
	var out := Vector3(0, 0, apart)
	if not level.layout.is_floor(DungeonView.tile_at(boss.position + out)):
		out = -out
	level.hero.position = boss.position + out
	level.hero._invincible = 0.0
	level.hero.guard_used = 99
	level.hero.state = Hero.State.MOVE
	boss._facing = out.normalized()


## The three goblin levels after the Goblin Lord's, each opened by a story and won in turn.
func _goblin_levels() -> void:
	Game.start_from(4)
	await _scene("Town")
	_expect(Valley.still_ahead().is_empty(), "before the raid is won nothing is said of goblins")
	Game.quests_won.append("raid")
	_expect(Valley.still_ahead().size() == 4 and "Hollow King" in Valley.how_to_open("goblin_hall"), "after it, the valley shows four goblin levels and how the first opens")
	Game.start_from(8)
	await _scene("Town")
	await _tap(KEY_V)
	var panel: ValleyPanel = get_tree().current_scene._valley
	_expect(panel.find_children("locked_*", "", true, false).size() == 4 and "Sleep" in Valley.how_to_open("goblin_hall") and "Storm" in Valley.how_to_open("orc_camp"), "they are listed there with what each waits for")
	await _tap(KEY_ESCAPE)
	Game.town.tobin_came = true
	Game.win_quest("goblin_hall")
	await _scene("Town")
	for q: Array in [["orc_camp", "OrcCamp", "orc_chief", "GooseLady"], ["orc_fort", "OrcFort", "orc_general", "TheWall"], ["troll_cave", "TrollCave", "cavern_troll", "LongSleep"]]:
		_expect(Valley.open_quests().is_empty() and Valley.next_tale() == q[0] and "Sleep" in Valley.how_to_open(q[0]), "%s waits for the morning" % q[0])
		Game.sleep()
		await _scene("Dream")
		get_tree().current_scene.wake()
		await _scene(q[3])
		_expect(Game.load_game() and Valley.next_tale() == q[0], "a game left during the story still has it to come")
		await _watch(9)
		await _scene("Town")
		_expect(Valley.open_quests() == [q[0]] and Valley.next_tale() == "", "the story opens it, once")
		_expect(Game.laura_up == (q[0] != "troll_cave"), "Laura is %s" % ("up" if q[0] != "troll_cave" else "asleep"))
		_expect(Game.load_game() and Valley.open_quests() == [q[0]], "and it is saved")
		await _tap(KEY_V)
		await _press("go_" + q[0])
		await _scene(q[1])
		var level = get_tree().current_scene
		var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
		_expect(boss.kind == q[2] and level.layout.cut_off_tiles().is_empty() and level.layout.cramped_bosses().is_empty(), "its boss is there, and can be reached")
		level.hero.max_hitpoints = 999999
		level.hero.hitpoints = 999999
		level.hero.position = boss.position + Vector3(0, 0, 5)
		boss.wake()
		await _seconds(0.6)
		await _try_moves(level, boss)
		if boss is CavernTroll:
			boss.health = boss.full_health / 2
			boss.set_physics_process(false)
			boss._unhurt = 0.0
			boss._regrow(3.0)
			_expect(boss.health == boss.full_health / 2, "wounds stay open while it is being fought")
			boss._regrow(5.0)
			_expect(boss.health > boss.full_health / 2, "and close when it is left alone")
			boss.set_physics_process(true)
		var wins: int = Game.goblin_wins
		await _slay_boss("Town" if q[0] != "troll_cave" else "LongSleepEnding")
		if q[0] == "troll_cave":
			_expect(Game.load_game() and q[0] in Game.quests_won and Game.phase == "town", "the win is kept even if he leaves during the last comic")
			await _watch(3)
			await _scene("Town")
		_expect(q[0] in Game.quests_won and Game.is_unlocked(q[2]) and Game.goblin_wins == wins + 1, "winning brings %s and the next trap" % q[2])
	_expect(not Game.laura_up and Valley.still_ahead().is_empty(), "Laura still sleeps, and no goblin level is left")
	Game.start_from(9)
	await _scene("Town")
	_expect(Valley.open_quests() == ["goblin_hall", "orc_camp", "orc_fort", "troll_cave"], "one start has all four open")


## The end of the first act: the Gravecaller's crypt and the Hollow King's throne, each with a comic before and after it.
func _crypt() -> void:
	Game.start_from(5)
	await _scene("Town")
	Game.town.unlocked.erase("church")
	_expect(Valley.open_quests().is_empty() and Valley.next_tale() == "crypt" and "morning" in Valley.what_next(), "after the raid something is coming")
	for q: Array in [["crypt", "Crypt", "grave_lord", "OpenGraves", 8, "NewChurch", 1], ["hollow_throne", "HollowThrone", "king", "SealedDoor", 9, "HollowKingFalls", 6]]:
		Game.sleep()
		await _scene("Dream")
		get_tree().current_scene.wake()
		await _scene(q[3])
		_expect(Game.load_game() and Valley.next_tale() == q[0], "a game left during the story still has it to come")
		await _watch(q[4])
		await _scene("Town")
		_expect(Valley.open_quests() == [q[0]] and Valley.next_tale() == "", "the story opens it, once")
		await _tap(KEY_V)
		await _press("go_" + q[0])
		await _scene(q[1])
		var level = get_tree().current_scene
		var boss: Boss = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
		_expect(boss.kind == q[2] and level.layout.cut_off_tiles().is_empty() and level.layout.cramped_bosses().is_empty(), "its boss is there, and can be reached")
		level.hero.max_hitpoints = 999999
		level.hero.hitpoints = 999999
		level.hero.position = boss.position + Vector3(0, 0, 5)
		boss.wake()
		await _seconds(0.6)
		await _try_moves(level, boss)
		await _slay_boss(q[5])
		_expect(Game.load_game() and q[0] in Game.quests_won and Game.phase == "town", "the win is kept even if he leaves during the last comic")
		await _watch(q[6])
		if q[0] == "crypt":
			await _scene("Town")
			_expect(Game.is_unlocked("gravecaller") and Game.town.graves_closed and Allies.is_recruited("sister_anwen"), "the crypt brings Gravecallers, a church and Sister Anwen")
	await _scene("Act2")
	await _watch(1)
	await _scene("Drums")
	await _watch(9)
	await _scene("Town")
	_expect(Game.is_unlocked("king") and Game.is_unlocked("stairs_down") and Allies.is_recruited("maelis") and Game.town.goblins_came, "the Hollow King's fall brings him, stairs, Maelis and the second act")


func _edric() -> void:
	Game._reset()
	Game.level = 60
	for y in range(2, 17):
		for x in (range(12, 19) if y < 10 else [15]):
			Game.layout.dig(_at(x, y))
	Game.layout.place("captain", _at(15, 5))
	Game.bosses_beaten = ["cinderbone"]
	_expect(not Game.edric_is_coming(), "the burning town's boss doesn't bring him")
	Game.enter_dungeon()
	await _scene("Crawl")
	Game.return_with_money(0)
	await _scene("Town")
	_expect(not Game.met_edric, "nor does a visit to the dungeon without a win")
	Game.enter_dungeon()
	await _scene("Crawl")
	await _travel(_at(15, 6), true)
	_expect(Game.beat_own_boss and get_tree().current_scene.name == "Crawl", "a boss falls in his own dungeon, and he can stay to loot")
	Game.return_with_money(5)
	await _scene("Edric")
	_expect(Game.load_game() and Game.edric_is_coming(), "a game left during the cutscene still has it to come")
	await _watch(9)
	await _scene("Town")
	_expect(Game.met_edric and Game.load_game() and Game.met_edric, "he is back in town, and it is remembered")
	_expect("cottage" in TownTech.missing("blacksmith", Game.town), "and a blacksmith needs only a cottage now")
	Game.enter_dungeon()
	await _scene("Crawl")
	Game.return_with_money(0)
	await _scene("Town")
	_expect(not Game.edric_is_coming(), "and it plays only once")
	# A save from before this cutscene, with a boss already beaten.
	Game.met_edric = false
	Game.phase = "dream"
	Game.save_game()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path))
	data.erase("beat_own_boss")
	data.erase("met_edric")
	data.bosses_beaten = ["cinderbone"]
	var file := FileAccess.open(Game.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_expect(Game.load_game() and not Game.edric_is_coming(), "an older save with only the burning town beaten waits")
	data.bosses_beaten = ["cinderbone", "king"]
	file = FileAccess.open(Game.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_expect(Game.load_game() and Game.edric_is_coming(), "one with a boss beaten gets it in the morning")
	Game.wake_up()
	await _scene("Edric")
	await _tap(KEY_ESCAPE)
	await _scene("Town")


## Beats the boss of the quest he is on, and waits for the scene that follows.
func _stairs() -> void:
	Game._reset()
	Game.town.goblins_came = true # So that no cutscene comes between.
	Game.unlock(Valley.SECOND_NIGHT)
	Game.reverie = 200
	Game.announced = Game.known_to_dungeon()
	Game.new_to_dungeon()
	for y in range(8, 17):
		Game.layout.dig(_at(15, y))
	Game.layout.place("chest", _at(15, 8))
	Game.layout.place("skeleton", _at(15, 9))
	Game.phase = "dream"
	Game.save_game()
	Game.continue_game()
	await _scene("Dream")
	var dream = get_tree().current_scene
	await _tap(KEY_TAB)
	_expect(dream.level == 1 and not dream._other_level.visible, "there is no second level at first")
	await _dream_up(KEY_3, KEY_3, _at(15, 13))
	_expect(Game.layout.things.size() == 2 and "Hollow King" in dream._hint.text, "nor can stairs be built: %s" % dream._hint.text)
	Game.bosses_beaten = ["king"]
	_expect(Game.learn_stairs() != "" and Game.learn_stairs() == "", "the Hollow King's fall brings them")
	await _dream_up(KEY_3, KEY_3, _at(15, 13))
	_expect(Game.layout.things.get(_at(15, 13), "") == "stairs_down" and Game.reverie == 190 and dream._other_level.visible, "stairs are built with the keys")
	await _tap(KEY_TAB)
	_expect(dream.level == 2 and dream.cursor == _at(15, 13), "Tab goes below, to the foot of the stairs")
	await _dream_up(KEY_4, KEY_1, _at(15, 12))
	for y in [11, 10, 9, 8]:
		await _place(KEY_1, _at(15, y))
	await _dream_up(KEY_1, KEY_2, _at(15, 9))
	var low := Game.dungeon.level(2)
	_expect(low.tunnels.size() == 5 and low.things.get(_at(15, 9), "") == "goblin" and Game.layout.things.size() == 3, "and what is dug and placed there is on the second level")
	var before := Game.reverie
	dream.show_level(1)
	dream._move_cursor(_at(15, 13))
	dream._erase()
	_expect(low.things.size() == 1 and Game.reverie == before + 10, "erasing the stairs takes both ends")
	dream.wake()
	_expect(dream.level == 2 and "red" in dream._hint.text, "he can't wake while the second level is cut off, and is shown it")
	dream.show_level(1)
	await _dream_up(KEY_3, KEY_3, _at(15, 13))
	Game.level = 25
	Game.gain_item("sword")
	Game.save_game()
	Game.continue_game()
	await _scene("Dream")
	low = Game.dungeon.level(2)
	_expect(low.things.size() == 2 and low.tunnels.size() == 5, "both levels are saved")
	await _tap(KEY_ENTER)
	await _scene("Town")
	await _into_cave()
	var crawl = get_tree().current_scene
	# Down, with money from above and a wound.
	crawl.carried = 70
	crawl.hero.guard_used = 99
	crawl.hero.take_hit(Vector3.ZERO, 30)
	var hurt: int = crawl.hero.max_hitpoints - crawl.hero.hitpoints
	await _seconds(0.8)
	await _travel(_at(15, 14), false)
	await _walk(crawl._view.beside_stairs(_at(15, 13)))
	_expect(crawl._stairs_in_reach() == _at(15, 13), "he can reach the stairs")
	await _tap(KEY_E)
	crawl = await _next_level(2)
	_expect(crawl.carried == 70 and crawl.hero.max_hitpoints - crawl.hero.hitpoints == hurt and crawl._altar == Vector3.INF, "his money and wounds come along")
	_expect(crawl.layout.is_floor(DungeonView.tile_at(crawl.hero.position)), "he stands on the floor")
	var foes := get_tree().get_nodes_in_group("enemies")
	_expect(foes.size() == 1 and foes[0].kind == "goblin" and foes[0].health > 320, "a goblin lives there, stronger for being deep")
	await _walk(DungeonView.tile_center(_at(15, 12)))
	await _travel(_at(15, 10), true)
	_expect(get_tree().get_nodes_in_group("enemies").is_empty() and crawl.chest_coins > 520, "it falls, and pays well")
	await _seconds(1.0)
	_expect(not crawl._is_all_cleared() and crawl._cleared > 0.5, "this level is cleared, but not the dungeon")
	var coins: int = crawl.chest_coins
	crawl._lay_down("ruby", DungeonView.tile_center(_at(15, 8)))
	# Up again.
	await _travel(_at(15, 12), false)
	await _walk(crawl._view.beside_stairs(_at(15, 13)))
	await _tap(KEY_E)
	crawl = await _next_level(1)
	_expect(crawl.chest_coins == coins and crawl.drops.is_empty(), "what the goblin was worth is in the chest above")
	_expect(crawl.hero.position.distance_to(DungeonView.tile_center(_at(15, 13))) < 3.0, "and he is at the top of the stairs")
	await _travel(_at(15, 10), true)
	await _travel(_at(15, 8), true)
	await _tap(KEY_E)
	await _seconds(1.2)
	_expect(crawl.carried > coins, "he opens it")
	_expect(crawl._is_all_cleared(), "and now all is cleared")
	var carried: int = crawl.carried
	await _tap(KEY_L)
	await _scene("Town")
	_expect(Game.money >= carried and Game.dungeon_level == 1, "he leaves with the money")
	# Back the same day.
	await _into_cave()
	crawl = get_tree().current_scene
	_expect(get_tree().get_nodes_in_group("enemies").is_empty() and crawl.chests[0].open, "the first level is as he left it")
	await _travel(_at(15, 14), false)
	await _walk(crawl._view.beside_stairs(_at(15, 13)))
	await _tap(KEY_E)
	crawl = await _next_level(2)
	_expect(get_tree().get_nodes_in_group("enemies").is_empty() and crawl.drops.size() == 1 and crawl.drops[0].id == "ruby", "and so is the second")
	crawl.hero.guard_used = 99
	crawl.hero.take_hit(Vector3.ZERO, 99999)
	await _scene("Town")
	_expect(Game.hero_died and Game.dungeon_level == 1 and Game.carried == 0, "dying below ends the trip")
	Game.sleep()
	await _scene("Dream")
	_expect(Game.today.slain.is_empty() and Game.today.dropped.is_empty(), "sleep brings everything back")


## One trap after another along a tunnel: hurt by them, learning, disarming, and what they do to others.
func _traps() -> void:
	# In the dream.
	Game._reset()
	Game.unlock(Valley.SECOND_NIGHT)
	Game.reverie = 60
	for y in range(8, 17):
		Game.layout.dig(_at(15, y))
	Game.layout.place("skeleton", _at(15, 8))
	Game.phase = "dream"
	Game.save_game()
	Game.continue_game()
	await _scene("Dream")
	var dream = get_tree().current_scene
	await _dream_up(KEY_5, KEY_1, _at(15, 13))
	_expect(Game.layout.things.get(_at(15, 13), "") == "darts" and Game.reverie == 57, "a dart trap is placed with the keys")
	await _dream_up(KEY_5, KEY_6, _at(15, 12))
	_expect(not Game.layout.things.has(_at(15, 12)) and "3 more goblin levels" in dream._hint.text and "Flame trap" in dream._hint.text, "flames are locked: %s" % dream._hint.text)
	# Every kind hurts him once, and teaches him.
	for kind: String in Traps.ALL:
		var hero: Hero = await _trapped([kind])
		var crawl = get_tree().current_scene
		var trap: Trap = crawl.traps[0]
		await _walk(DungeonView.tile_center(_at(15, 14)))
		_expect(not trap.found and hero.hitpoints == hero.max_hitpoints and crawl._trap_in_reach() == null, "%s: he doesn't find it" % kind)
		await _walk(trap.position + Vector3(0, 0, 0.7))
		await _seconds(0.7)
		var lost := hero.max_hitpoints - hero.hitpoints
		_expect(absi(lost - trap.damage) <= trap.burns + 1 and Game.trap_xp == trap.about.tier, "%s hurts him for %d, and teaches him %d" % [kind, lost, Game.trap_xp])
		if kind == "jaws":
			var here := hero.position
			_steer(Vector3.FORWARD)
			await _seconds(0.3)
			_expect(hero.position.distance_to(here) < 0.05, "and it holds him")
			await _seconds(1.2)
			_expect(hero.position.distance_to(here) > 0.5, "for a while")
			_steer(Vector3.ZERO)
		if trap.about.has("lasts"):
			await _seconds(0.6)
			_expect(hero.max_hitpoints - hero.hitpoints > lost, "standing in it goes on hurting")
			await _walk(DungeonView.tile_center(_at(15, 15)))
			var now := hero.hitpoints
			await _seconds(trap.about.lasts)
			_expect(hero.hitpoints == now, "and stepping out of it helps")
		_expect(Game.trap_xp == trap.about.tier and trap.state == Trap.State.DONE and Game.today.traps.size() == 1, "it teaches him once, and is done for the day")
		await _walk(trap.position)
		await _seconds(0.5)
		_expect(Game.trap_xp == trap.about.tier, "stepping on it again does nothing")
	# Rolling over one.
	var roller: Hero = await _trapped(["spikes"])
	await _walk(DungeonView.tile_center(_at(15, 13)) + Vector3(0, 0, 1.2))
	_steer(Vector3.FORWARD)
	await _tap(KEY_SPACE)
	await _seconds(0.6)
	_steer(Vector3.ZERO)
	_expect(roller.hitpoints == roller.max_hitpoints and get_tree().current_scene.traps[0].state == Trap.State.DONE and Game.trap_xp == 0, "he can roll over a trap unhurt, and learns nothing")
	# Edging past one.
	roller = await _trapped(["acid"])
	for spot: Vector3 in [Vector3(1.1, 0, 2.5), Vector3(1.1, 0, -2.5)]:
		await _walk(DungeonView.tile_center(_at(15, 13)) + spot)
	_expect(get_tree().current_scene.traps[0].is_armed() and roller.position.z < DungeonView.tile_center(_at(15, 13)).z - 1.5, "there is room to edge past one")
	# Disarming.
	roller = await _trapped(["darts", "spikes"], 4)
	var place = get_tree().current_scene
	await _walk(DungeonView.tile_center(_at(15, 13)) + Vector3(0, 0, 1.8))
	_expect(place.traps[0].found and place._trap_in_reach() == place.traps[0], "with the skill he finds it in time")
	await _tap(KEY_E)
	await _seconds(1.7)
	_expect(place.traps[0].state == Trap.State.DONE and roller.state == Hero.State.MOVE and place.chest_coins == 30 and Game.xp == 3 and roller.hitpoints == roller.max_hitpoints, "he disarms it, and it pays")
	await _walk(DungeonView.tile_center(_at(15, 11)) + Vector3(0, 0, 1.8))
	await _tap(KEY_E)
	await _seconds(1.7)
	_expect(place.traps[1].is_armed() and place.traps[1].found and not place.traps[1].can_disarm(), "but spikes are beyond him")
	await _leave()
	await _into_cave()
	place = get_tree().current_scene
	_expect(not place.traps[0].is_armed() and place.traps[1].is_armed(), "the same day, the dungeon remembers which are done")
	# Monsters.
	roller = await _trapped(["lightning"])
	place = get_tree().current_scene
	var foes: Array = get_tree().get_nodes_in_group("enemies")
	foes[0].position = DungeonView.tile_center(_at(15, 12))
	_hold_still(foes)
	await _seconds(0.3)
	_expect(place.traps[0].is_armed(), "monsters don't set one off")
	await _walk(place.traps[0].position + Vector3(0, 0, 0.7))
	await _seconds(0.5)
	_expect(foes[0].health < 1000, "but lightning leaps on to them")
	# The goblins' lessons.
	Game._reset()
	Game.level = 40
	Game.gain_item("greataxe")
	Game.unlock(Valley.SECOND_LEVEL)
	for y in range(10, 17):
		Game.layout.dig(_at(15, y))
	Game.dungeon.place(1, "stairs_down", _at(15, 10))
	for y in range(5, 10):
		Game.dungeon.level(2).dig(_at(15, y))
	for y in [5, 6, 7, 8]:
		Game.dungeon.place(2, "goblin", _at(15, y))
	Game.dungeon_level = 2
	Game.came_by = _at(15, 10)
	Game.phase = "crawl"
	get_tree().change_scene_to_file("res://scenes/crawl.tscn")
	await _scene("Crawl")
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		_expect(Game.goblin_wins == 0, "not beaten yet")
		m.take_hit(Vector3.ZERO, 99999, 0.0)
	await _frames(3)
	_expect(Game.goblin_wins == 1 and Game.is_unlocked("spikes") and "Spike trap".to_lower() in get_tree().current_scene._hud._message.text, "clearing the second level brings new traps")


## Digs a hall of 3 by 3 tiles around a tile, and puts something in the middle.
func _hall_for(kind: String, middle: Vector2i) -> void:
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			Game.layout.tunnels[middle + Vector2i(x, y)] = true
	Game.layout.things[middle] = kind


func _rooms() -> void:
	# Finding them.
	Game.start_from(3)
	await _scene("Town")
	_expect(not Game.is_unlocked("garden"), "nobody starts with a garden")
	Game.go_to_valley("iron_mines")
	await _scene("IronMines")
	var mines = get_tree().current_scene
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m is not Boss:
			m.free()
	var garden: Vector2i = mines.layout.rooms()[0]
	await _travel(garden + Vector2i(1, 1))
	_expect(Game.is_unlocked("garden") and "mushroom garden" in mines._hud._message.text and mines._room_in_reach() == null, "walking into the garden in the mines is enough to dream of it")
	Game.quests_won.append("bone_hoard")
	Game.heard_of_gold = true
	Game.return_from_valley(true, "iron_mines")
	await _scene("Town")
	var town = get_tree().current_scene
	await _tap(KEY_V)
	town.find_child("go_bone_hoard", true, false).pressed.emit()
	await _scene("BoneHoard")
	var hoard = get_tree().current_scene
	_expect(not get_tree().get_nodes_in_group("enemies").any(func(m): return m is Boss), "he can go back to a level he has won, where the boss is gone")
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		m.free()
	for tile: Vector2i in hoard.layout.rooms():
		await _travel(tile + Vector2i(-1, 1))
		_expect(Game.is_unlocked(hoard.layout.things[tile]), "and finds the %s" % hoard.layout.things[tile])
	var money := Game.money
	hoard._leave()
	await _scene("Town")
	_expect(Game.money == money and Rooms.unseen("bone_hoard").is_empty(), "it doesn't pay twice")
	Game.unlock(["brewery"])
	# Placing one with the keys.
	Game._reset()
	Game.unlock(Rooms.ALL.keys())
	Game.reverie = 60
	for y in range(8, 17):
		Game.layout.dig(_at(15, y))
	for x in [14, 16]:
		for y in [11, 12, 13]:
			Game.layout.dig(_at(x, y))
	Game.layout.place("skeleton", _at(15, 8))
	Game.phase = "dream"
	Game.save_game()
	Game.continue_game()
	await _scene("Dream")
	await _dream_up(KEY_6, KEY_1, _at(15, 9))
	_expect(not Game.dungeon.has_room("treasury"), "a treasury doesn't fit in a tunnel")
	await _dream_up(KEY_6, KEY_1, _at(15, 12))
	_expect(Game.layout.things.get(_at(15, 12), "") == "treasury" and Game.reverie == 35, "but it does in a hall")


## All four, side by side up one tunnel.
func _rooms_used() -> void:
	Game._reset()
	Game.level = 30
	for y in range(-1, 17):
		Game.layout.tunnels[_at(15, y)] = true
	for i in 4:
		var kind: String = ["brewery", "garden", "treasury", "prison"][i]
		_hall_for(kind, _at(17 if i % 2 == 0 else 13, 14 - i * 4))
	Game.layout.place("skeleton", _at(15, -1))
	Game.layout.place("warrior", _at(15, 6))
	for id: String in ["maelis", "wren"]:
		Game.allies[id] = Allies.fresh(20)
		Game.company.append(id)
	Game.money = 0
	Game.phase = "crawl"
	get_tree().change_scene_to_file("res://scenes/crawl.tscn")
	await _frames(3)
	await _scene("Crawl")
	var crawl = get_tree().current_scene
	var hero: Hero = crawl.hero
	_expect(crawl.rooms.size() == 4, "all four stand")
	var mids := {}
	for tile: Vector2i in crawl.rooms:
		mids[crawl.rooms[tile].kind] = tile
	await _travel(mids.brewery + Vector2i(-1, 1))
	await _walk(DungeonView.tile_center(mids.brewery) + Vector3(-1.4, 0, 2.2))
	hero.hitpoints -= 100
	var had := hero.hitpoints
	var most := hero.max_hitpoints
	_expect("red ale" in crawl._room_prompt(crawl.rooms[mids.brewery]), "there is ale on the left")
	await _tap(KEY_E)
	_expect(Game.today.brew == "ale" and hero.max_hitpoints == roundi(most * 1.25) and hero.hitpoints == had + hero.max_hitpoints - most and crawl.company.allies[0].max_hitpoints == Allies.hitpoints("maelis"), "a round of ale strengthens everyone")
	await _tap(KEY_E)
	_expect(hero.max_hitpoints == roundi(most * 1.25) and "cold" in crawl._room_prompt(crawl.rooms[mids.brewery]), "but only once a day")
	await _travel(mids.garden + Vector2i(1, 1))
	await _walk(DungeonView.tile_center(mids.garden) + Vector3(1.5, 0, 1.5))
	await _tap(KEY_E)
	_expect(Game.pack.count("mushroom") == Rooms.MUSHROOMS and Game.today.picked == Rooms.MUSHROOMS, "he picks the mushrooms")
	# A woken monster finds its way round what stands in a room.
	await _travel(mids.treasury + Vector2i(1, 0))
	var foe: Monster = get_tree().get_nodes_in_group("enemies").filter(func(m): return m.kind == "warrior")[0]
	hero.max_hitpoints = 9999
	hero.hitpoints = 9999
	foe.wake()
	var frames := 0
	while Hero._flat(foe.global_position - hero.global_position).length() > 3.0 and frames < 900:
		await get_tree().physics_frame
		frames += 1
	_expect(frames < 900, "a monster comes round the gold to him")
	foe.take_hit(hero.position, 99999, 0.0)
	await _frames(3)
	var share := roundi(crawl.chest_coins * Rooms.TREASURY_SHARE)
	_expect(absi(Game.hoard - share) <= 1 and share > 0 and crawl.rooms[mids.treasury].coins_shown() > 0, "a kill adds to the gold, %d" % Game.hoard)
	await _walk(DungeonView.tile_center(mids.treasury) + Vector3(1.9, 0, 1.9))
	await _tap(KEY_E)
	_expect(crawl.carried > 0 and Game.hoard == 0 and crawl.rooms[mids.treasury].coins_shown() == 0, "and he takes it")
	# The prison.
	var mage: Ally = crawl.company.allies[0]
	mage.take_hit(Vector3.ZERO, 99999)
	_expect(Game.captives == ["maelis"] and Game.company == ["wren"], "whoever falls is a captive")
	await _seconds(2.0)
	_expect(crawl.company.allies.size() == 1 and crawl.rooms[mids.prison]._held.get_child_count() == 1, "and is dragged to the prison")
	await _travel(mids.prison + Vector2i(1, 1))
	await _walk(DungeonView.tile_center(mids.prison) + Vector3(0.5, 0, 2.3))
	await _tap(KEY_E)
	await _seconds(1.0)
	_expect(Game.captives.is_empty() and Game.company == ["wren", "maelis"] and crawl.company.allies.size() == 2 and crawl.company.allies[1].hitpoints == Allies.hitpoints("maelis") - roundi(Allies.hitpoints("maelis") * 0.5) and hero.state == Hero.State.MOVE, "he opens the cage, and she fights on")
	crawl.company.allies[1].take_hit(Vector3.ZERO, 99999)
	await _seconds(2.0)
	hero.hitpoints = hero.max_hitpoints
	crawl._leave()
	await _scene("Town")
	Game.sleep()
	await _scene("Dream")
	_expect(Game.captives == ["maelis"] and Game.today.brew == "" and Game.today.picked == 0, "she is still there after a night, and the rest is ready again")
	get_tree().current_scene.wake()
	await _scene("Town")
	await _into_cave()
	crawl = get_tree().current_scene
	_expect(crawl.company.allies.size() == 1 and crawl.rooms[mids.prison]._held.get_child_count() == 1, "waiting in the cage")
	# Selling the mushrooms.
	crawl._leave()
	await _scene("Town")
	Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
	Game.town.build("tavern", TownLayout.CAMPFIRE + Vector2i(1, 1))
	Game.town.finish_all()
	Game.town.settle(9)
	Game.go_inside("tavern")
	await _scene("Interior")
	var inside = get_tree().current_scene
	inside._talk_to(inside._who_runs_it())
	var money := Game.money
	var before := Game.potions_for_sale("potion")
	var sell: Array = inside._talk._answers.get_children().filter(func(b): return "mushroom" in b.text)
	_expect(sell.size() == 1, "the keeper asks for mushrooms")
	sell[0].pressed.emit()
	await _frames(2)
	_expect(Game.money == money + 4 * Items.worth("mushroom") and Game.potions_for_sale("potion") == before + 4 and Game.pack.count("mushroom") == 0, "she buys them, and has 4 more potions")


## In the crawl, with traps every other tile from (15, 13) on and a sleeping skeleton at the end.
func _trapped(kinds: Array, trap_xp := 0) -> Hero:
	Game._reset()
	Game.trap_xp = trap_xp
	Game.level = 12
	for y in range(6, 17):
		Game.layout.dig(_at(15, y))
	for i in kinds.size():
		Game.layout.place(kinds[i], _at(15, 13 - i * 2))
	Game.layout.place("skeleton", _at(15, 6))
	Game.phase = "crawl"
	get_tree().change_scene_to_file("res://scenes/crawl.tscn")
	await _frames(3)
	await _scene("Crawl")
	return get_tree().current_scene.hero


## Waits until he has come to another level of the dungeon.
func _next_level(number: int) -> Node:
	for i in 900:
		var scene := get_tree().current_scene
		if scene != null and scene.name == "Crawl" and scene.layout.number == number and not Game.is_changing():
			await _frames(5)
			return scene
		await get_tree().process_frame
	_expect(false, "came to level %d" % number)
	return get_tree().current_scene


## [monsters, hero's level, gear, the share of fights he should win at least, and at most]
func _lower_fights() -> void:
	var only := OS.get_cmdline_user_args().slice(1)
	for f: Array in [
			[["goblin"], 5, ["sword", "leather"], 0.0, 0.5],
			[["goblin", "orc"], 11, ["greatsword", "chain"], 0.0, 0.6],
			[["kobold"], 22, ["greataxe", "plate"], 0.7, 1.0],
			[["goblin"], 22, ["greataxe", "plate"], 0.8, 1.0],
			[["orc"], 22, ["greataxe", "plate"], 0.7, 1.0],
			[["goblin_archer", "orc_shaman"], 22, ["greataxe", "plate"], 0.7, 1.0],
			[["goblin", "kobold", "orc", "goblin_archer"], 30, ["greataxe", "plate"], 0.5, 1.0]]:
		var called := " + ".join(f[0])
		if not only.is_empty() and not str(f[1]) + ":" + called in only:
			continue
		var wins := 0
		var left := 0
		var rounds := 8
		for i in rounds:
			Game._reset()
			Game.level = f[1]
			for id: String in f[2]:
				Game.gain_item(id)
			if f[1] >= 30: # As in the start "The second level".
				Game.worn.weapon.plus = 3
				Game.worn.armor.plus = 3
			_gifted = true
			for y in range(10, 17):
				Game.layout.dig(_at(15, y))
			Game.dungeon.place(1, "stairs_down", _at(15, 10))
			for y in range(-6, 10):
				Game.dungeon.level(2).dig(_at(15, y))
			for n in f[0].size():
				Game.dungeon.place(2, f[0][n], _at(15, 5 - n * 2))
			Game.dungeon_level = 2
			Game.came_by = _at(15, 10)
			Game.phase = "crawl"
			get_tree().change_scene_to_file("res://scenes/crawl.tscn")
			await _scene("Crawl")
			seed(i)
			var hero: Hero = get_tree().current_scene.hero
			await _walk(DungeonView.tile_center(_at(15, 9)))
			await _travel(_at(15, -4), true)
			if hero.hitpoints > 0:
				wins += 1
				left += hero.hitpoints * 100 / hero.max_hitpoints
			else:
				await _scene("Town")
		print("  %s, level %d, %s: won %d of %d, %d%% of hitpoints left" % [called, f[1], " and ".join(f[2]), wins, rounds, left / maxi(wins, 1)])
		_expect(wins >= rounds * f[3] and wins <= rounds * f[4], "as hard as it should be")
	_gifted = false


func _slay_boss(then: String) -> void:
	var level = get_tree().current_scene
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if m is Boss:
			level.hero.position = m.position + Vector3(0, 0, 3)
			await _seconds(0.3)
			m.take_hit(level.hero.position + Vector3(0, 0, 0), 9999, 1.0)
			break
	await _scene(then)


func _valley() -> void:
	Game.start_from(0)
	await _scene("Town")
	_expect(Game.unlocked == ["skeleton", "mage", "chest", "door", "darts"], "early on there are only skeletons, mages, chests, doors and dart traps")
	await _tap(KEY_V)
	var town = get_tree().current_scene
	_expect(not town._valley.visible and town.hero.state == Hero.State.MOVE and "nothing in the valley" in town._hud._message.text, "V does nothing before the valley is known")
	await _hold_for(KEY_D, 0.5)
	_expect(get_tree().current_scene == town and not Game.is_changing(), "D still walks")
	await _tap(KEY_G)
	await _scene("Crawl")
	Game.today.fell = true
	Game.return_with_money(0)
	await _scene("Town")
	town = get_tree().current_scene
	await _tap(KEY_G)
	_expect(not Game.is_changing() and "beaten you once" in town._hud._message.text, "G goes straight to the dungeon, unless it has beaten him today")
	Game.town.finish_all()
	Game.level = 9
	Game.saw_fire = true
	await _arrive_in_town()
	town = get_tree().current_scene
	await _tap(KEY_V)
	_expect(town._valley.visible and town.hero.state == Hero.State.LOCKED and town.find_child("go_burning_town", true, false) != null and town.find_child("go_iron_mines", true, false) == null, "once he has seen the fire, V offers the burning town and nothing else")
	await _tap(KEY_V)
	_expect(not town._valley.visible and town.hero.state == Hero.State.MOVE, "and closes it again")
	await _tap(KEY_V)
	await _tap(KEY_ENTER)
	await _scene("BurningTown")
	Game.return_from_valley()
	await _scene("Town")
	# The iron mines, after Edric.
	Game.start_from(3)
	await _scene("Town")
	town = get_tree().current_scene
	_expect(Valley.open_quests() == ["iron_mines"] and not Game.is_unlocked("captain"), "Edric opens the iron mines")
	town.hero.position = TownLand.PATH_END + Vector3(0, 0, -2)
	await _frames(3)
	await _tap(KEY_E)
	_expect(town._valley.visible, "the path south leads to the same choice")
	await _tap(KEY_ENTER)
	await _scene("IronMines")
	var mines = get_tree().current_scene
	_expect(mines.layout.cut_off_tiles().is_empty() and mines.layout.cramped_bosses().is_empty(), "everything in the mines can be reached")
	var ore := Game.ore
	mines.hero.guard_used = 99
	mines.hero.blessed = false # The church would save him once.
	mines.hero.take_hit(Vector3.ZERO, 9999)
	await _scene("Town")
	_expect("beaten back" in get_tree().current_scene._hud._message.text and Game.quests_won == ["burning_town"] and Game.why_not_enter() == "", "dying there only brings him back")
	Game.go_to_valley("iron_mines")
	await _scene("IronMines")
	await _walk(DungeonView.exit_point() + Vector3(0, 0, -1.6))
	await _tap(KEY_E)
	await _scene("Town")
	Game.go_to_valley("iron_mines")
	await _scene("IronMines")
	await _slay_boss("Town")
	_expect(Game.is_unlocked("captain") and Game.ore == ore + 10 and Game.today.slain.is_empty(), "beating the Bone Captain brings him, and iron")
	_expect(Game.load_game() and Game.is_unlocked("captain") and Game.quests_won == ["burning_town", "iron_mines"], "and it is saved")
	_expect(Valley.open_quests().is_empty(), "then the valley is quiet")
	Game.sleep()
	await _scene("Dream")
	get_tree().current_scene.wake()
	await _scene("Gold")
	_expect(Game.load_game() and Game.gold_is_missing(), "a game left during the cutscene still has it to come")
	await _watch(9)
	await _scene("Town")
	_expect(Valley.open_quests() == ["bone_hoard"] and Game.laura_up and not Game.gold_is_missing(), "the stolen gold opens the Bone King's Hoard, once")
	Game.go_to_valley("bone_hoard")
	await _scene("BoneHoard")
	var hoard = get_tree().current_scene
	_expect(hoard.layout.cut_off_tiles().is_empty() and hoard.layout.cramped_bosses().is_empty(), "everything in the hoard can be reached")
	var king: BoneKing = get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)[0]
	var health: int = king.health
	king.state = Monster.State.CHASE
	king.take_hit(king.global_position + king._facing * 3, 100, 1.0)
	king.take_hit(king.global_position - king._facing * 3, 100, 1.0)
	_expect(king.health == health - 150, "the Bone King's shield halves blows from the front")
	var money := Game.money
	await _slay_boss("Town")
	_expect(["bone_king", "guard", "ghoul"].all(Game.is_unlocked) and Game.money == money + Money.GOLD, "beating the Bone King brings him, his guards and ghouls, and gold")
	town = get_tree().current_scene
	await _tap(KEY_V)
	_expect(town._valley.visible and not town.find_child("go_iron_mines", true, false).disabled and not town.find_child("go_bone_hoard", true, false).disabled and town.find_child("go_burning_town", true, false) == null, "he can go back only where he has missed a room")
	await _tap(KEY_ESCAPE)
	Game.unlock(Rooms.ALL.keys())
	await _tap(KEY_V)
	_expect(town._valley.visible and town._valley.find_children("go_*", "Button", true, false).is_empty(), "what is won and seen is over")
	await _tap(KEY_ESCAPE)
	_expect(not town._valley.visible and not get_tree().paused, "Esc closes the choice")
	# The Bone King in a dungeon of his own.
	for y in range(8, 17):
		for x in range(14, 17):
			Game.layout.tunnels[_at(x, y)] = true
	Game.layout.things = {_at(15, 10): "bone_king"}
	Game.enter_dungeon()
	await _scene("Crawl")
	_expect(get_tree().get_nodes_in_group("enemies").any(func(m): return m is BoneKing), "and he waits where he is placed")


func _hold_for(key: Key, seconds: float) -> void:
	_hold(key, true)
	await _seconds(seconds)
	_hold(key, false)


## How far heroes who dodge get: [quest, level, weapon, armor, shield].
func _valley_fights() -> void:
	for who: Array in [["iron_mines", 7, "axe", "chain", "round_shield"], ["iron_mines", 9, "axe", "chain", "knight_shield"], ["bone_hoard", 8, "axe", "chain", "knight_shield"], ["bone_hoard", 10, "axe", "chain", "knight_shield"], ["bone_hoard", 14, "greataxe", "plate", ""]]:
		var only := OS.get_cmdline_user_args().slice(1)
		if not only.is_empty() and not who[0] in only:
			continue
		var wins := 0
		var met := 0
		var left := 0
		var seen := 0 # Wins where the hero was still there to be counted.
		var rounds := 6
		for i in rounds:
			while Game.is_changing():
				await _frames(1)
			Game._reset()
			Game.level = who[1]
			Game.pack.add("potion", 2)
			Game.town.build("house", TownLayout.CAMPFIRE + Vector2i(2, 0))
			Game.town.finish_all()
			Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
			for id: String in who.slice(2):
				if id != "":
					Game.gain_item(id)
			Game.go_to_valley(who[0])
			await _scene({"iron_mines": "IronMines", "bone_hoard": "BoneHoard"}[who[0]])
			seed(i)
			var level = get_tree().current_scene
			var goal := QuestMap.corner(who[0]) + Vector2i(12, 3)
			var hero: Hero = level.hero
			await _travel(goal + Vector2i(0, 4), true)
			if is_instance_valid(level) and get_tree().current_scene == level and hero.hitpoints > 0:
				met += 1
				await _travel(goal, true)
			var health: int = hero.hitpoints if is_instance_valid(hero) else -1
			await _scene("Town") # The quest is won a moment after its boss falls.
			if who[0] in Game.quests_won:
				wins += 1
				if health > 0:
					seen += 1
					left += health
			elif Valley.QUESTS[who[0]].boss in Game.bosses_beaten:
				print("  %s, level %d: the boss fell but the quest was not won" % [who[0], who[1]])
		print("  %s, level %d, %s: reached the boss %d of %d, won %d, %d of %d hitpoints left (counted in %d)" % [who[0], who[1], who[2], met, rounds, wins, left / maxi(seen, 1), Game.max_hitpoints(), seen])


## How far a hero gets in the goblin levels, alone and with his two allies: the first from the start "The manor", the others
## from "The goblin levels". He uses his skills, but drinks nothing.
func _goblin_fights() -> void:
	await _quest_fights([["goblin_hall", "GoblinHall", 8, Vector2i(12, 7), Vector2i(12, 3)], ["orc_camp", "OrcCamp", 9, Vector2i(12, 9), Vector2i(12, 3)], ["orc_fort", "OrcFort", 9, Vector2i(12, 6), Vector2i(12, 3)], ["troll_cave", "TrollCave", 9, Vector2i(10, 6), Vector2i(11, 3)]])


## The same for the last two levels of the first act, from "All four spells".
func _crypt_fights() -> void:
	await _quest_fights([["crypt", "Crypt", 5, Vector2i(12, 6), Vector2i(12, 3)], ["hollow_throne", "HollowThrone", 5, Vector2i(12, 6), Vector2i(12, 3)]])


func _quest_fights(levels: Array) -> void:
	var only := OS.get_cmdline_user_args().slice(1)
	for f: Array in levels:
		for helped: bool in [false, true]:
			var who := "allies" if helped else "alone"
			if not only.is_empty() and not (f[0] in only and (who in only or only.size() == 1)):
				continue
			var wins := 0
			var ends := []
			var rounds := 6
			for i in rounds:
				while Game.is_changing():
					await _frames(1)
				Game.start_from(f[2])
				await _scene("Town")
				Game.town.tobin_came = true
				if not helped:
					Game.company.clear()
				_gifted = true
				Game.go_to_valley(f[0])
				await _scene(f[1])
				seed(i)
				var level = get_tree().current_scene
				var corner := QuestMap.corner(f[0])
				var hero: Hero = level.hero
				for stop: Vector2i in f.slice(3):
					await _travel(corner + stop, true)
					if not is_instance_valid(level) or get_tree().current_scene != level or hero.hitpoints <= 0:
						break
				var at: Vector2i = DungeonView.tile_at(hero.position) - corner if is_instance_valid(hero) else Vector2i.ZERO
				var foes := get_tree().get_nodes_in_group("enemies").filter(func(m): return m is Boss)
				ends.append("%s %s" % [at, foes[0].health if not foes.is_empty() else "-"])
				for wait in 900: # Home, or into the comic that ends the quest.
					if not is_instance_valid(level) or get_tree().current_scene != level:
						break
					await get_tree().physics_frame
				while Game.is_changing():
					await _frames(1)
				wins += 1 if f[0] in Game.quests_won else 0
			print("  %s, %s: won %d of %d. Ended at (and the boss's hitpoints): %s" % [f[0], who, wins, rounds, ends])
			_expect(wins >= (rounds / 2 if helped else 1), "it can be won")
	_gifted = false


## How far heroes who dodge get: [level, weapon, armor].
func _burning_fights() -> void:
	for who: Array in [[3, "sword", ""], [5, "sword", "leather"], [8, "greatsword", "chain"], [12, "greataxe", "chain"]]:
		var only := OS.get_cmdline_user_args().slice(1)
		if not only.is_empty() and not str(who[0]) in only:
			continue
		var wins := 0
		var reached := 0
		var left := 0
		var time := 0.0
		var rounds := 6
		for i in rounds:
			while Game.is_changing(): # The cutscene after the last win may be about to begin.
				await _frames(1)
			Game._reset()
			Game.level = who[0]
			Game.pack.add("potion", 2)
			Game.town.build("house", TownLayout.CAMPFIRE + Vector2i(2, 0))
			Game.town.finish_all()
			Game.town.roads[TownLayout.CAMPFIRE + Vector2i(1, 0)] = true
			for id: String in [who[1], who[2]]:
				if id != "":
					Game.gain_item(id)
			get_tree().change_scene_to_file("res://scenes/burning_town.tscn")
			await _scene("BurningTown")
			seed(i)
			var town = get_tree().current_scene
			var began := Engine.get_physics_frames()
			var health := 0
			for stop: Vector2i in [Vector2i(11, 20), Vector2i(4, 19), Vector2i(4, 12), Vector2i(11, 12), Vector2i(11, 7)]:
				await _travel(BurningMap.corner() + stop, true)
				if not is_instance_valid(town) or town._ending or town.hero.hitpoints == 0:
					break
				health = town.hero.hitpoints
				if stop == Vector2i(11, 12):
					reached += 1
			time += (Engine.get_physics_frames() - began) / 60.0
			if "cinderbone" in Game.bosses_beaten:
				wins += 1
				left += town.hero.hitpoints if is_instance_valid(town) else health
			else:
				await _scene("Town")
		print("  level %d, %s: reached the square %d of %d, won %d, %d of %d hitpoints left, %.0f s" % [who[0], who[1], reached, rounds, wins, left / maxi(wins, 1), Game.max_hitpoints(), time / rounds])


func _press(called: String) -> void:
	var b: Button = get_tree().current_scene.find_child(called, true, false)
	b.grab_focus()
	await _tap(KEY_ENTER)


## The prompts of any spots the hero can't walk to from the door.
func _unreachable(inside: Node) -> Array:
	const STEP := 0.3
	var space: PhysicsDirectSpaceState3D = inside.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = CapsuleShape3D.new()
	query.shape.radius = 0.45
	query.shape.height = 1.6
	query.collision_mask = 5
	query.exclude = [inside.hero.get_rid()]
	await get_tree().physics_frame
	await get_tree().physics_frame
	var start := Vector2i(0, floori(inside.room.door().z / STEP) - 1)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var found := {}
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		inside.hero.position = Vector3(tile.x, 0, tile.y) * STEP
		var spot: Dictionary = inside._nearest()
		if not spot.is_empty():
			found[spot.prompt] = true
		for side in DungeonLayout.SIDES:
			var next := tile + side
			query.transform.origin = Vector3(next.x * STEP, 0.95, next.y * STEP)
			if not seen.has(next) and seen.size() < 4000 and space.intersect_shape(query, 1).is_empty():
				seen[next] = true
				queue.append(next)
	if seen.size() >= 4000:
		return ["a way out through the walls"]
	return inside._spots.map(func(s: Dictionary): return s.prompt).filter(func(p: String): return not found.has(p))


func _duels(match_ups: Array) -> void:
	for match_up: Array in match_ups:
		for careful: bool in [true, false]:
			var wins := 0
			var left := 0
			var rounds := 8
			var time := 0.0
			for i in rounds:
				Game._reset()
				if match_up[1] != "dagger":
					Game.gain_item(match_up[1])
				_simple_dungeon(match_up[0])
				Game.phase = "crawl"
				get_tree().change_scene_to_file("res://scenes/crawl.tscn")
				await _scene("Crawl")
				seed(i)
				var hero: Hero = get_tree().current_scene.hero
				var began := Engine.get_physics_frames()
				await _travel(_at(15, 3), careful)
				time += (Engine.get_physics_frames() - began) / 60.0
				if hero.hitpoints > 0:
					wins += 1
					left += hero.hitpoints
				else:
					await _scene("Town")
			print("  %s, %s, %s: won %d of %d, %d hitpoints left, %.0f s" % [" + ".join(match_up[0]), match_up[1], "dodging" if careful else "mashing", wins, rounds, left / maxi(wins, 1), time / rounds])
			if careful and match_up[2]:
				_expect(wins >= rounds * 0.75, "a careful player usually wins that")


## Presses the key of whichever skill or spell helps now, like a player who remembers half the time.
func _use_gifts(hero: Hero, foe: Monster) -> bool:
	if hero.state != Hero.State.MOVE or randf() > 0.5:
		return false
	var near := hero._enemies_within(3.0).size()
	for try: Array in [["mend", KEY_3, hero.hitpoints < hero.max_hitpoints * 0.5], ["whirl", KEY_F, near >= 2 or foe is Boss], ["star", KEY_4, foe.health > 60], ["frost", KEY_2, near >= 2]]:
		var ready: bool = hero.whirl_wait() <= 0.0 if try[0] == "whirl" else (Game.skill(try[0]) > 0 and hero.mana() >= Skills.ALL[try[0]].mana)
		if Game.skill(try[0]) > 0 and ready and try[2]:
			await _tap(try[1])
			return true
	return false


func _compare_gifted() -> void:
	var only := OS.get_cmdline_user_args().slice(1) # Fights to run: how many monsters, or the boss. Nothing means all.
	# [monsters, weapon, hero level]
	for f: Array in [
			[["warrior", "mage"], "sword", 3],
			[["skeleton", "mage", "skeleton"], "sword", 5],
			[["warrior", "mage", "warrior", "skeleton", "mage"], "greatsword", 8]]:
		if only.is_empty() or str(f[0].size()) in only:
			await _compare(" + ".join(f[0]), f[1], f[2], 16, _simple_dungeon.bind(f[0]), _at(15, 3))
	for f: Array in [["captain", "sword", 4], ["archmage", "greatsword", 7], ["king", "greataxe", 11]]:
		if only.is_empty() or f[0] in only:
			await _compare(f[0], f[1], f[2], 12, _hall.bind(f[0]), _at(15, 6))


func _compare(called: String, weapon: String, level: int, rounds: int, build: Callable, goal: Vector2i) -> void:
	for gifted: bool in [false, true]:
		var wins := 0
		var left := 0
		var time := 0.0
		for i in rounds:
			Game._reset()
			Game.level = level
			Game.gain_item(weapon)
			Game.met_edric = true # If both fall at once, he should still wake in town.
			Game.town.goblins_came = true
			_gifted = gifted
			build.call()
			Game.phase = "crawl"
			get_tree().change_scene_to_file("res://scenes/crawl.tscn")
			await _scene("Crawl")
			seed(i)
			var hero: Hero = get_tree().current_scene.hero
			var began := Engine.get_physics_frames()
			await _travel(goal, true)
			time += (Engine.get_physics_frames() - began) / 60.0
			if hero.hitpoints > 0:
				wins += 1
				left += hero.hitpoints
			else:
				await _scene("Town")
		print("  %s, %s, level %d, %s: won %d of %d, %d hitpoints left, %.0f s" % [called, weapon, level, "using skills" if gifted else "without", wins, rounds, left / maxi(wins, 1), time / rounds])
	_gifted = false


func _hall(boss: String) -> void:
	for y in range(2, 17):
		for x in (range(12, 19) if y < 10 else [15]):
			Game.layout.dig(_at(x, y))
	Game.layout.place(boss, _at(15, 5))


## Puts a hero of this level, alone with some monsters that hold still, two metres north of him.
func _practice(kinds: Array, level: int) -> Array:
	Game._reset()
	Game.level = level
	_simple_dungeon(kinds)
	Game.enter_dungeon()
	await _scene("Crawl")
	var hero: Hero = get_tree().current_scene.hero
	hero.position = DungeonView.tile_center(_at(15, 14))
	var foes := get_tree().get_nodes_in_group("enemies")
	for m: Monster in foes:
		m.position = hero.position + Vector3(0, 0, -2)
	_hold_still(foes)
	await _frames(3)
	return foes


## Every monster does each of its moves at a hero who stands still, and some at one who steps aside.
func _moves() -> void:
	for t: Array in [["goblin", "flurry", 1.8], ["goblin", "pounce", 4.5], ["goblin", "hop", 1.8], ["kobold", "lunge", 4.0], ["kobold", "hop", 1.8], ["orc", "spin", 2.0], ["goblin_archer", "volley", 6.0], ["goblin_archer", "hop", 2.0]]:
		for stays: bool in [true, false]:
			if t[1] == "hop" and not stays:
				continue
			var foe := await _duel_with(t[0], t[2])
			var hero: Hero = get_tree().current_scene.hero
			var called := "%s's %s" % [t[0], t[1]]
			_expect(t[1] in foe.moves, "%s is one of its moves" % called)
			var start := foe.position
			foe._begin(t[1])
			if not stays:
				await _seconds(foe._windup * 0.7) # Once it no longer turns to follow him.
				if t[1] in ["flurry", "spin"]:
					hero.position.z += 4.0
				else:
					hero.position.x += 1.2
			var arrows := 0
			var highest := 0.0
			for i in 120:
				await get_tree().physics_frame
				highest = maxf(highest, foe._model.position.y)
				arrows = maxi(arrows, get_tree().current_scene.find_children("*", "", true, false).filter(func(n: Node): return n is Bolt and n.is_arrow).size())
				foe._wait = 9.0
				if foe.state == Monster.State.CHASE:
					break
			var lost := hero.max_hitpoints - hero.hitpoints
			if t[1] == "hop":
				_expect(start.distance_to(foe.position) > 2.0 and foe.position.distance_to(hero.position) > t[2] + 1.5 and highest > 0.8 and lost == 0, "%s takes it out of reach" % called)
			else:
				_expect((lost > 0) == stays, "%s %s" % [called, "hurts a hero who stands there" if stays else "misses one who moves away"])
			_expect(foe._model.position.y == 0.0 and not foe._warning.visible, "and it ends on its feet")
			if t[1] == "volley":
				_expect(arrows == 3, "with three arrows")
			if t[1] == "pounce":
				_expect(highest > 1.0, "through the air")
	for t: Array in [["goblin_archer", true], ["raider_archer", true], ["orc_shaman", false]]:
		var foe := await _duel_with(t[0], 6.0)
		foe._facing = Vector3.BACK
		foe._throw(foe._facing)
		var bolts := get_tree().current_scene.find_children("*", "", true, false).filter(func(n: Node): return n is Bolt)
		_expect(bolts.size() == 1 and bolts[0].is_arrow == t[1], "the %s shoots %s" % [t[0], "an arrow" if t[1] else "a spell"])
	var foe := await _duel_with("goblin", 4.5)
	foe._begin("pounce")
	while foe.state != Monster.State.SPECIAL:
		await get_tree().physics_frame
	await _frames(5)
	foe.take_hit(Vector3.ZERO, 10, 5.0)
	_expect(foe.state == Monster.State.SPECIAL, "a hit doesn't stop a pounce")
	foe.take_hit(Vector3.ZERO, 99999, 5.0)
	_expect(foe.state == Monster.State.DEAD and foe._model.position.y == 0.0, "but it can be killed in the air")


## An open hall with the hero and one monster, wide awake, this far north of him.
func _duel_with(kind: String, away: float) -> Monster:
	Game._reset()
	Game.level = 40
	for x in range(13, 18):
		for y in range(8, 17):
			Game.layout.dig(_at(x, y))
	Game.phase = "crawl"
	get_tree().change_scene_to_file("res://scenes/crawl.tscn")
	await _frames(3)
	await _scene("Crawl")
	var scene := get_tree().current_scene
	scene.hero.position = DungeonView.tile_center(_at(15, 12))
	var foe: Monster = load("res://scenes/monsters/%s.tscn" % kind).instantiate()
	foe.position = scene.hero.position + Vector3(0, 0, -away)
	scene.add_child(foe)
	await _frames(3)
	foe.state = Monster.State.CHASE
	foe._facing = Vector3.BACK
	return foe


func _hold_still(foes: Array) -> void:
	for m: Monster in foes:
		m.health = 1000
		m.state = Monster.State.STAGGER
		m._timer = 999.0


func _skills() -> void:
	# Before he has learned anything, the keys do nothing.
	var foes := await _practice(["skeleton"], 1)
	var hero: Hero = get_tree().current_scene.hero
	for key in [KEY_F, KEY_1, KEY_2, KEY_3, KEY_4]:
		await _tap(key)
		await _seconds(0.3)
	_hold(KEY_L, true)
	await _frames(5)
	_expect(hero.state == Hero.State.MOVE and foes[0].health == 1000 and hero.mana_used == 0, "keys do nothing before he learns their skills")
	_hold(KEY_L, false)
	# Rolling: longer once learned, and through monsters at rank 3.
	var lengths := []
	for rank in [0, 1, 3]:
		foes = await _practice(["skeleton"], {0: 1, 1: 3, 3: 9}[rank])
		hero = get_tree().current_scene.hero
		if rank < 3:
			foes[0].position.z -= 12
			foes[0].state = Monster.State.DORMANT
		var from := hero.position
		_steer(Vector3.FORWARD)
		await _tap(KEY_SPACE)
		_steer(Vector3.ZERO)
		var skeleton: Skeleton3D = hero._model.find_children("*", "Skeleton3D", true, false)[0]
		var upside_down := false
		for i in 36:
			await get_tree().physics_frame
			upside_down = upside_down or skeleton.get_bone_global_pose(skeleton.find_bone("chest")).basis.y.y < -0.8
		_expect(upside_down and skeleton.get_bone_global_pose(skeleton.find_bone("chest")).basis.y.y > 0.8, "he tumbles head over heels, and is back on his feet")
		lengths.append(from.distance_to(hero.position))
	_expect(lengths[1] > lengths[0] * 1.12, "a learned roll goes further (%.1f m, then %.1f m)" % [lengths[0], lengths[1]])
	_expect(hero.position.z < foes[0].position.z and foes[0]._timer < 1.0 and hero.collision_mask == 5 and hero.collision_layer == 2, "at rank 3 he rolls through a monster and staggers it")
	# Blocking.
	for rank in [1, 3]:
		foes = await _practice(["skeleton"], {1: 5, 3: 11}[rank])
		hero = get_tree().current_scene.hero
		_hold(KEY_L, true)
		await _seconds(0.5)
		_expect(hero.state == Hero.State.BLOCK, "he raises his guard")
		var before := hero.hitpoints
		hero.take_hit(foes[0].global_position, 40)
		_expect(before - hero.hitpoints == {1: 20, 3: 8}[rank] and hero.state == Hero.State.BLOCK, "at rank %d it stops part of a blow" % rank)
		await _seconds(0.5)
		before = hero.hitpoints
		hero.take_hit(hero.global_position + Vector3(0, 0, 2), 10)
		_expect(before - hero.hitpoints == 10, "but nothing from behind")
		_hold(KEY_L, false)
		await _seconds(1.5)
		_hold(KEY_L, true)
		await _frames(4)
		before = hero.hitpoints
		hero.take_hit(foes[0].global_position, 40)
		_expect(before - hero.hitpoints == {1: 20, 3: 0}[rank], "the last moment %s" % ("is no better yet at rank 1" if rank == 1 else "stops everything at rank 3"))
		_expect(rank == 1 or foes[0]._timer < 2.0, "and stuns the attacker")
		_hold(KEY_L, false)
		await _seconds(0.3)
	# The whirling cut hits those behind him too, then has to rest.
	foes = await _practice(["skeleton", "warrior"], 4)
	hero = get_tree().current_scene.hero
	foes[1].position = hero.position + Vector3(0, 0, 1.8)
	await _tap(KEY_F)
	await _seconds(0.8)
	var health: int = foes[0].health
	_expect(health < 1000 and foes[1].health < 1000, "the whirling cut hits in front and behind")
	await _tap(KEY_F)
	await _seconds(0.8)
	_expect(foes[0].health == health, "and can't be used again at once")
	# Spells.
	foes = await _practice(["skeleton", "guard"], 8)
	hero = get_tree().current_scene.hero
	foes[0].position.z -= 3.0
	foes[1].position.z -= 5.0
	await _tap(KEY_1)
	await _seconds(1.0)
	_expect(foes[0].health == 1000 - int(Skills.number("bolt", "damage", 1)) and foes[1].health == 1000, "the dream bolt flies to the closest enemy")
	_expect(hero.mana() == Game.max_mana() - 10, "and costs 10 mana")
	foes[0].position.z = hero.position.z - 2.0
	foes[1].position = hero.position + Vector3(1.0, 0, -2)
	_hold_still(foes)
	Game.level = 11
	await _tap(KEY_2)
	await _seconds(0.6)
	_expect(foes[0].health == 1000 - int(Skills.number("frost", "damage", 1)) and foes[0]._pace() < 1.0 and foes[1]._pace() < 1.0, "the frost ring hurts and slows them")
	await _seconds(3.2)
	_expect(foes[0]._pace() == 1.0 and Fx.meshes(foes[0]._model).all(func(m): return m.material_overlay == null), "for 3 seconds")
	hero.mana_used = 0
	hero.hitpoints = 50
	hero._invincible = 99.0
	Game.level = 14
	await _tap(KEY_3)
	await _seconds(0.6)
	_expect(hero.hitpoints == 90, "mend heals 40")
	foes[0].position = hero.position + Vector3(-0.8, 0, -3)
	foes[1].position = hero.position + Vector3(0.8, 0, -3)
	_hold_still(foes)
	hero.mana_used = 0
	Game.level = 18
	await _tap(KEY_4)
	await _seconds(1.4)
	_expect(foes[0].health == 880 and foes[1].health == 880, "the falling star hits everything around it, shield or not")
	hero.mana_used = Game.max_mana()
	await _tap(KEY_1)
	await _seconds(0.5)
	_expect(hero.mana() == 0, "no mana, no spell")
	foes[1].position.z -= 8.0
	foes[0].position = hero.position + Vector3(0, 0, -1.6)
	_hold_still(foes)
	await _tap(KEY_J)
	await _seconds(0.7)
	_expect(hero.mana() == Skills.MANA_PER_BLOW, "a blow that lands gives some back")
	await _leave()
	_expect(int(Game.today.mana_used) == Game.max_mana() - Skills.MANA_PER_BLOW, "spent mana is remembered until he sleeps")
	# The skills page.
	await _tap(KEY_P)
	_expect(Game.sheet.visible and Game.sheet._page == "Skills", "P opens the skills page")
	_expect(Game.sheet._skills.get_children().filter(func(c): return c is HBoxContainer).size() == Skills.ALL.size(), "with every skill and spell on it")
	await _tap(KEY_C)
	_expect(Game.sheet._page == "Gear" and Game.sheet.visible, "C turns to the gear")
	await _tap(KEY_C)
	_expect(not Game.sheet.visible and not get_tree().paused, "and C again closes it")


func _bosses() -> void:
	# [boss, weapon, hero level]
	for fight: Array in [["captain", "sword", 4], ["archmage", "greatsword", 7], ["king", "greataxe", 11]]:
		var wins := 0
		var left := 0
		var time := 0.0
		var rounds := 6
		for i in rounds:
			Game._reset()
			Game.level = fight[2]
			Game.gain_item(fight[1])
			Game.met_edric = true # If both fall at once, he should still wake in town.
			Game.town.goblins_came = true
			for y in range(2, 17):
				for x in (range(12, 19) if y < 10 else [15]):
					Game.layout.dig(_at(x, y))
			Game.layout.place(fight[0], _at(15, 5))
			Game.phase = "crawl"
			get_tree().change_scene_to_file("res://scenes/crawl.tscn")
			await _scene("Crawl")
			seed(i)
			var hero: Hero = get_tree().current_scene.hero
			var began := Engine.get_physics_frames()
			await _travel(_at(15, 6), true)
			time += (Engine.get_physics_frames() - began) / 60.0
			if hero.hitpoints > 0:
				wins += 1
				left += hero.hitpoints
				_expect(Game.bosses_beaten == [fight[0]], "beating the %s is remembered" % fight[0])
			else:
				await _scene("Town")
		print("  %s, %s, level %d: won %d of %d, %d of %d hitpoints left, %.0f s" % [fight[0], fight[1], fight[2], wins, rounds, left / maxi(wins, 1), Game.max_hitpoints(), time / rounds])


## Clears the dungeon, then opens every chest, best first cash-in at the end, and leaves.
func _crawl() -> void:
	var crawl = get_tree().current_scene
	var layout: DungeonLayout = Game.layout
	var full := 0
	for t: Vector2i in layout.things:
		if DungeonLayout.MONSTERS.has(layout.things[t]):
			full += DungeonLayout.MONSTERS[layout.things[t]].coins
	for kind_is_chest: bool in [false, true]:
		for t: Vector2i in layout.things:
			if layout.things[t] == "door" or (layout.things[t] == "chest") != kind_is_chest:
				continue
			await _travel(t, true)
			if crawl.hero.state == Hero.State.DEAD:
				return
			if kind_is_chest and crawl.chest_coins > 0:
				await _tap(KEY_E)
				await _seconds(1.0)
				_expect(not crawl._chest_panel.visible and not get_tree().paused and crawl.chests.all(func(c): return c.left.is_empty()), "what was in the chest is his at once")
	_expect(crawl.carried >= full, "collected all %s" % Money.text(full))
	await _travel(DungeonLayout.ENTRANCE.get_center(), true)
	await _walk(DungeonView.exit_point() + Vector3(0, 0, -1.6))
	await _tap(KEY_E)


## Walks tile to tile, fighting whatever wakes up. With fight off, just walks.
func _travel(goal: Vector2i, careful = null) -> void:
	var layout: DungeonLayout = get_tree().current_scene.layout
	var around := {} # What stands in the middle of a special room can't be walked through.
	for middle in layout.rooms():
		around[middle] = true
	var paths := layout.paths_to(goal, {}, around)
	var scene := get_tree().current_scene
	for i in 300:
		if get_tree().current_scene != scene or Game.is_changing():
			return # The level has ended.
		var hero: Hero = scene.hero
		if careful != null:
			await _fight(careful)
		if hero.state == Hero.State.DEAD:
			return
		var here := DungeonView.tile_at(hero.position)
		if here == goal:
			return
		if around.has(here): # Brushing past it.
			paths[here] = scene._beside_room(here, hero.position)
		await _walk(DungeonView.tile_center(paths[here]))
	_expect(false, "travelled to %s" % goal)


func _spots(e: Monster) -> bool:
	if e.state != Monster.State.WINDUP:
		_spotted.erase(e)
		return false
	if not _spotted.has(e):
		_spotted[e] = randf() > MISSES
	return _spotted[e]


## Which way to walk out of the raid captain's whirlwind, or off the spot he is leaping at. Zero if there is no need.
func _way_clear_of_captain(hero: Hero) -> Vector3:
	for e: Monster in get_tree().get_nodes_in_group("enemies"):
		if not e is RaidCaptain or not (e.state == Monster.State.SPECIAL or e.state == Monster.State.WINDUP and e._move == "whirl"):
			continue
		var leaping: bool = e._move == "leap"
		var away := Hero._flat(hero.position - (e._to if leaping else e.position))
		if away.length() < (RaidCaptain.LEAP_REACH + 0.3 if leaping else RaidCaptain.WHIRL_REACH + 1.2):
			return away.normalized() if away.length() > 0.1 else Vector3.BACK
	return Vector3.ZERO


func _fight(careful: bool) -> void:
	var hero: Hero = get_tree().current_scene.hero
	var frames := 0
	while hero.hitpoints > 0 and frames < 5400:
		var foe: Monster = null
		var threat: Monster = null
		for e: Monster in get_tree().get_nodes_in_group("enemies"):
			if e.state == Monster.State.DORMANT:
				continue
			if foe == null or e.position.distance_to(hero.position) < foe.position.distance_to(hero.position):
				foe = e
			var d := Hero._flat(hero.position - e.position)
			if _spots(e) and e._timer < 0.3 and (e.bolt_range > 0 or d.length() < _danger_reach(e)):
				threat = e
		if foe == null:
			break
		var gap := Hero._flat(foe.position - hero.position)
		var weapon_reach: float = Game.item("weapon").reach
		var clear := _way_clear_of_captain(hero) if careful else Vector3.ZERO
		if clear != Vector3.ZERO:
			_steer(clear)
		elif careful and threat != null:
			var away := Hero._flat(hero.position - threat.position)
			var comes_straight := threat.bolt_range > 0 or _is_rushing(threat)
			_steer(away.rotated(Vector3.UP, PI / 2) if comes_straight else away)
			if threat._timer < 0.12 or not comes_straight:
				await _tap(KEY_SPACE)
		elif gap.length() > weapon_reach * 0.85:
			if _gifted and gap.length() > 3.5 and gap.length() < Hero.SPELL_RANGE and Game.skill("bolt") > 0 and hero.mana() >= Skills.ALL.bolt.mana and hero.state == Hero.State.MOVE and hero._clear_line(foe):
				await _tap(KEY_1)
			_steer(gap)
		else:
			_steer(Vector3.ZERO)
			if _gifted and foe.state != Monster.State.RISING and await _use_gifts(hero, foe):
				pass
			elif foe.state != Monster.State.RISING and not (careful and foe is BoneGuard and foe.is_guarding()):
				await _tap(KEY_J)
		await get_tree().physics_frame
		frames += 1
	_steer(Vector3.ZERO)


## How near a careful player would let a monster be while it winds up, going by the red on the floor.
func _danger_reach(e: Monster) -> float:
	if _is_rushing(e):
		return Fighter.RUSH_LENGTH + 0.8
	return (Fighter.SPIN_REACH if e is Fighter and e._move == "spin" else e.attack_range) + 0.8


func _is_rushing(e: Monster) -> bool:
	return e is Fighter and e._move in ["pounce", "lunge"]


func _walk(to: Vector3) -> void:
	if get_tree().current_scene == null: # The level ended and the next is still loading.
		return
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
			_tell_why_stuck(hero)
	_steer(Vector3.ZERO)
	await get_tree().physics_frame


## What there is to know about a hero who can't get on, for the log.
func _tell_why_stuck(hero: Hero) -> void:
	print("    state %d, timer %.2f, held %.2f, velocity %s, speed %.1f, paused %s, time x%.2f, processing %s, keys %s" % [hero.state, hero._timer, hero._held, hero.velocity, hero.speed, get_tree().paused, Engine.time_scale, hero.can_process(), _held.keys().filter(func(k): return _held[k]).map(OS.get_keycode_string)])
	for i in hero.get_slide_collision_count():
		var hit := hero.get_slide_collision(i)
		print("    against %s at %s" % [hit.get_collider(), hit.get_position()])
	for body: Node3D in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("allies"):
		if body.global_position.distance_to(hero.global_position) < 6.0:
			print("    near %s, state %s, at %s" % [body.get("kind"), body.get("state"), body.global_position])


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


func _send(key: Key, down: bool, shift := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	e.shift_pressed = shift
	Input.parse_input_event(e)


## Closes the card that says what is new in the dream, unless it is to be read.
func _scene(scene_name: String, read_news := false) -> void:
	for i in 1800:
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s != null and s.name == scene_name and not Game.is_changing():
			await _frames(3)
			if s.name == "Dream" and not read_news:
				s._news.close()
			return
	_expect(false, "reached %s" % scene_name)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Waits for something to come true, but not for ever.
func _until(ready: Callable, most := 300) -> void:
	for i in most:
		if ready.call():
			return
		await get_tree().physics_frame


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
