extends Node
## Everything that outlives a scene: money, the day, the dungeon, saving, fades and pausing.

signal gear_changed
signal skills_changed

## The dungeon's own currency, spent on tunnels, monsters and chests. A day's worth, nightly plus
## what the crawl earns, should buy about 15 tunnels, 2 monsters and a chest.
const REVERIE := "Reverie"
const FIRST_NIGHT_REVERIE := 30
const NIGHTLY_REVERIE := 25
const NIGHTLY_PER_LEVEL := 3
const NIGHTLY_PER_BOSS := 6 # For each kind of boss beaten at least once.
const REVERIE_PER_CHEST := 2

const HITPOINTS := 100
const HITPOINTS_PER_LEVEL := 10
const HOUSE_HITPOINTS := 25
const MILITIA_HITPOINTS := 20
const DAMAGE_PER_LEVEL := 1
const BREWING_HEALS := 25
const INTEREST_PERCENT := 2 # What the bank adds each night to what he keeps there,
const MOST_INTEREST := 5 * Money.SILVER # up to this much.
const SHRINE_REVERIE := 10
const SAVE_VERSION := 4
const SOUTH_PATH_LEVEL := 5 # The path to the burning town opens at this level, once he has a house.
const VERSION_3_MOUTH := Vector2i(15, 18) # Where the cave mouth was on the smaller map.

var save_path := "user://save.json"

var day := 1
var money := 0 # What he carries, in copper. See money.gd.
var banked := 0 # What he keeps in the bank. Only what he carries can be spent.
var reverie := FIRST_NIGHT_REVERIE
var level := 1
var xp := 0 # Toward the next level.
var layout := DungeonLayout.new()
var town := TownLayout.new()
var gear: Array = [Items.STARTING_WEAPON] # Item ids the hero owns.
var equipped := {"weapon": Items.STARTING_WEAPON, "shield": "", "armor": "", "charm": ""}
var sharpened := {} # Item id -> times upgraded by the blacksmith.
var skills := {} # Skill -> points spent on it. See skills.gd.
var potions := {} # Kind of potion -> how many he carries. See potions.gd.
var slain := 0
var bosses_beaten: Array = [] # Kinds of boss beaten at least once.
var deaths := 0
var saw_fire := false # He has seen the cutscene that leads to the burning town.
var laura_home := false # He has carried Laura home from it. True once the cutscene after Cinderbone is over.
var friends := {} # Adventurer -> {"heard": how many of their stories, "day": when he last heard one}. See adventurers.gd.
var allies := {} # Recruited adventurer -> how far each stat and piece of gear has come. See allies.gd.
var company: Array = [] # The recruits who come along.
var found_this_run: Array = [] # Gear that is lost if the hero dies before leaving.
var potions_this_run := 0

## What has happened in the dungeon since the hero last slept. He can come and go, and it stays as he left it.
## slain: tile -> how many of what stood there are dead. opened: tiles of opened chests. doors: tiles of open doors. wounds: hitpoints lost.
## sold: potions the tavern has sold. ally_wounds: the same for each ally.
const FRESH_DAY := {"slain": {}, "opened": [], "doors": [], "chest_coins": 0, "danger": 0, "wounds": 0, "guard_used": 0, "mana_used": 0, "blessing_used": false, "sold": {}, "ally_wounds": {}, "visits": 0, "fell": false}
var today := FRESH_DAY.duplicate(true)

var phase := "dream" # The scene to resume: dream, crawl or town.
var town_message := "" # Shown once on arriving in town.
var inside := "" # The building the hero is in, or has just come out of.
var from_cave := false # True when he has just walked out of the dungeon.
var from_south := false # The same for the burning town.
var hero_died := false # True when the hero was carried back to town.

var sheet: CharacterSheet
var _fade: ColorRect
var _fade_label: Label
var _pause_menu: Control
var _save_button: Button
var saves: SavesPanel
var _changing := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_build_pause_menu(layer)
	sheet = CharacterSheet.new()
	layer.add_child(sheet)
	saves = SavesPanel.new()
	layer.add_child(saves)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.05)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)
	_fade_label = Ui.label("", 34, Ui.PARCHMENT, true)
	_fade_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade.add_child(_fade_label)


# --- The hero ----------------------------------------------------------------

func item(slot: String) -> Dictionary:
	return Items.ALL.get(equipped[slot], {})


func max_hitpoints() -> int:
	var total := HITPOINTS + HITPOINTS_PER_LEVEL * (level - 1) + int(item("charm").get("hitpoints", 0))
	return total + (HOUSE_HITPOINTS if town.is_working("house") else 0) + (MILITIA_HITPOINTS if town.knows("militia") else 0)


## Wounds last until he sleeps.
func hitpoints_now() -> int:
	return maxi(max_hitpoints() - int(today.wounds), 1)


func skill(id: String) -> int:
	return Skills.rank(id, level, skills)


func skill_points() -> int:
	return Skills.points(level, skills)


func learn(id: String) -> bool:
	if Skills.why_not(id, level, skills) != "":
		return false
	skills[id] = int(skills.get(id, 0)) + 1
	if phase == "town":
		save_game()
	skills_changed.emit()
	return true


func max_mana() -> int:
	return Skills.MANA + Skills.MANA_PER_LEVEL * (level - 1)


func xp_needed() -> int:
	return 40 + 20 * (level - 1)


## Returns how many levels were gained. Experience is kept even if the hero dies.
func gain_xp(amount: int) -> int:
	var before := level
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
	return level - before


## What a night's sleep brings. It grows with the hero, to pay for deeper tunnels and bosses.
func nightly_reverie() -> int:
	return NIGHTLY_REVERIE + NIGHTLY_PER_LEVEL * (level - 1) + NIGHTLY_PER_BOSS * bosses_beaten.size() \
		+ town.people_with("adventurer").size() + (SHRINE_REVERIE if town.knows("shrine") else 0)


func potion_count(id := "potion") -> int:
	return int(potions.get(id, 0))


## False if he can't carry another.
func add_potion(id := "potion") -> bool:
	if potion_count(id) >= Potions.ALL[id].most:
		return false
	potions[id] = potion_count(id) + 1
	return true


## False if he has none.
func take_potion(id := "potion") -> bool:
	if potion_count(id) == 0:
		return false
	potions[id] -= 1
	return true


## How many of a potion the tavern still has today.
func potions_for_sale(id: String) -> int:
	var tavern := town.best_level("tavern")
	var stock: Dictionary = TownLayout.at_level("tavern", tavern, "sells") if tavern > 0 else {}
	return maxi(int(stock.get(id, 0)) - int(today.sold.get(id, 0)), 0)


## Buys one from the tavern. False if it has none left, or he lacks the money or the room.
func buy_potion(id: String) -> bool:
	if potions_for_sale(id) == 0 or money < Potions.ALL[id].cost or not add_potion(id):
		return false
	money -= Potions.ALL[id].cost
	today.sold[id] = int(today.sold.get(id, 0)) + 1
	save_game()
	return true


func weapon_damage() -> int:
	return item("weapon").damage + int(_upgrade_bonus("weapon")) + DAMAGE_PER_LEVEL * (level - 1)


## Hits the shield soaks up per day. Two-handed weapons leave no hand for it.
func guard() -> int:
	return 0 if item("weapon").get("two_handed", false) or item("shield").is_empty() else item("shield").guard + int(_upgrade_bonus("shield"))


## The share of damage the hero's armor stops.
func protection() -> float:
	return 0.0 if item("armor").is_empty() else item("armor").protection + _upgrade_bonus("armor")


func _upgrade_bonus(slot: String) -> float:
	return Items.UPGRADES[slot].adds * sharpened.get(equipped[slot], 0)


# --- The blacksmith's trade --------------------------------------------------

## Depends on the blacksmith's level. Shields take fewer.
func most_upgrades(id: String) -> int:
	return smith_upgrades(id, town.best_level("blacksmith")) + (1 if town.knows("forge") else 0)


func smith_upgrades(id: String, smith_level: int) -> int:
	var most: int = TownLayout.at_level("blacksmith", smith_level, "upgrades")
	return mini(most, maxi(smith_level, 1)) if Items.ALL[id].slot == "shield" else most


func upgrade_cost(id: String) -> int:
	return Items.UPGRADES[Items.ALL[id].slot].cost * (sharpened.get(id, 0) + 1)


func upgrade(id: String) -> bool:
	if sharpened.get(id, 0) >= most_upgrades(id) or money < upgrade_cost(id):
		return false
	money -= upgrade_cost(id)
	sharpened[id] = sharpened.get(id, 0) + 1
	save_game()
	gear_changed.emit()
	return true


## Half of what was spent on upgrades comes back with the price.
func sale_price(id: String) -> int:
	var price := Items.PRICES[Items.ALL[id].tier]
	for n in sharpened.get(id, 0):
		price += Items.UPGRADES[Items.ALL[id].slot].cost * (n + 1) / 2
	return price


func can_sell(id: String) -> bool:
	return id in gear and id != Items.STARTING_WEAPON


## A sold item can turn up in chests again.
func sell(id: String) -> void:
	if not can_sell(id):
		return
	money += sale_price(id)
	sharpened.erase(id)
	_part_with(id)
	save_game()
	gear_changed.emit()


func _part_with(id: String) -> void:
	gear.erase(id)
	var slot: String = Items.ALL[id].slot
	if equipped[slot] == id:
		equipped[slot] = Items.STARTING_WEAPON if slot == "weapon" else ""


func equip(id: String) -> void:
	var slot: String = Items.ALL[id].slot
	# Clicking worn gear takes it off, except the weapon.
	equipped[slot] = "" if equipped[slot] == id and slot != "weapon" else id
	if phase == "town":
		save_game()
	gear_changed.emit()


func gain_item(id: String) -> void:
	gear.append(id)
	found_this_run.append(id)
	# Put it straight on if that slot is empty, or if it is a better weapon than the first dagger.
	var slot: String = Items.ALL[id].slot
	if equipped[slot] in ["", Items.STARTING_WEAPON]:
		equipped[slot] = id
	gear_changed.emit()


func gain_potion() -> bool:
	if not add_potion():
		return false
	potions_this_run += 1
	return true


func _lose_finds() -> void:
	for id: String in found_this_run:
		_part_with(id)
	for i in potions_this_run:
		take_potion()


func _start_run() -> void:
	found_this_run = []
	potions_this_run = 0


# --- The bank ----------------------------------------------------------------

func deposit(amount: int) -> void:
	var moved := clampi(amount, 0, money)
	money -= moved
	banked += moved
	save_game()


func withdraw(amount: int) -> void:
	var moved := clampi(amount, 0, banked)
	banked -= moved
	money += moved
	save_game()


## What the bank will add tonight.
func interest() -> int:
	return mini(banked * INTEREST_PERCENT / 100, MOST_INTEREST) if town.is_working("bank") else 0


# --- The loop: dream -> town, in and out of the dungeon -> dream -------------------------------

func _reset() -> void:
	day = 1
	money = 0
	banked = 0
	reverie = FIRST_NIGHT_REVERIE
	level = 1
	xp = 0
	layout = DungeonLayout.new()
	town = TownLayout.new()
	gear = [Items.STARTING_WEAPON]
	equipped = {"weapon": Items.STARTING_WEAPON, "shield": "", "armor": "", "charm": ""}
	sharpened = {}
	skills = {}
	potions = {}
	slain = 0
	bosses_beaten = []
	deaths = 0
	saw_fire = false
	laura_home = false
	friends = {}
	allies = {}
	company = []
	town_message = ""
	hero_died = false
	inside = ""
	from_cave = false
	from_south = false
	today = FRESH_DAY.duplicate(true)
	_start_run()


## The game in play is kept among the saves.
func new_game() -> void:
	Saves.keep("left")
	_reset()
	_enter("dream", "The first night\n\nYou fall asleep in a mountain cave,\nand dream that you are a dungeon.")


func continue_game() -> void:
	if load_game():
		_enter(phase, "")


## Carries on from one of the other saves. The game in play is kept among them.
func load_from(path: String) -> bool:
	if _changing:
		return true
	if not load_game(path):
		return false
	Saves.keep("left")
	_enter(phase, "")
	return true


## Carries on from a ready-made start. See story_starts.gd.
func start_from(number: int) -> void:
	if _changing:
		return
	Saves.keep("left")
	StoryStarts.begin(number)
	_enter("town", "")


func wake_up() -> void:
	hero_died = false
	from_cave = false
	from_south = false
	town_message = "Morning. The cave to the north is deeper than it was last night." + town_message
	if lord_is_coming():
		save_game() # Still as the end of the dream, so that loading it brings the lord.
		change_scene("res://scenes/lord.tscn", "You wake.")
	else:
		_enter("town", "You wake.")
	Saves.keep("morning")


## He comes once, on the morning after there is an open inn and a boss in the dungeon. Laura is with the hero in that
## cutscene, so it also waits until she is home.
func lord_is_coming() -> bool:
	return not town.lord_visited and laura_home and town.has_open("inn") and layout.things.values().any(DungeonLayout.is_boss)


func see_off_lord() -> void:
	town.lord_visited = true
	_enter("town", "")


## Why the hero can't go into the dungeon now, or "".
func why_not_enter() -> String:
	return "The dungeon has beaten you once today. Sleep before you try again." if today.fell else ""


func enter_dungeon() -> void:
	_start_run()
	today.visits += 1
	_enter("crawl", "")


func return_with_money(amount: int) -> void:
	from_cave = true
	from_south = false
	money += amount
	hero_died = false
	town_message = "You made it out with %s." % Money.text(amount) if amount > 0 else "You made it out, but with empty pockets."
	if not found_this_run.is_empty():
		var names := found_this_run.map(func(id: String): return Items.ALL[id].name)
		town_message += "\nFound: %s" % ", ".join(names)
	_start_run()
	_enter("town", "")


func die_in_dungeon(lost: int) -> void:
	from_cave = false
	from_south = false
	today.fell = true
	hero_died = true
	deaths += 1
	town_message = "You wake by the fire, aching."
	if lost > 0 or not found_this_run.is_empty():
		town_message += " Everything you found is gone."
	_lose_finds()
	_start_run()
	_enter("town", "The dungeon takes you...")


func sleep() -> void:
	day += 1
	today = FRESH_DAY.duplicate(true)
	var earned := interest()
	banked += earned
	if earned > 0:
		town_message += "\nThe bank added %s to your savings." % Money.text(earned)
	money += town.new_day()
	reverie += nightly_reverie()
	_enter("dream", "Night falls, and the dungeon dreams.\n\n+%d %s" % [nightly_reverie(), REVERIE])


# --- The burning town, down the path to the south ----------------------------

func south_path_is_open() -> bool:
	return burning_town_is_beaten() or (town.level_of("house") > 0 and level >= SOUTH_PATH_LEVEL)


func burning_town_is_beaten() -> bool:
	return "cinderbone" in bosses_beaten


## The first time, a cutscene leads there. If the boss is already beaten, only the end of the story is left to see.
func go_to_burning_town() -> void:
	_start_run()
	save_game()
	if burning_town_is_beaten():
		rescue_laura()
	elif saw_fire:
		enter_burning_town()
	else:
		change_scene("res://scenes/burning_intro.tscn")


func enter_burning_town() -> void:
	saw_fire = true
	change_scene("res://scenes/burning_town.tscn")


## The cutscene after Cinderbone falls.
func rescue_laura() -> void:
	save_game()
	change_scene("res://scenes/rescue.tscn")


func bring_laura_home() -> void:
	laura_home = true
	town.laura_saved = true
	town_message = "Boss monsters can be placed in your dungeon now."
	return_from_burning_town()


## He comes back up the path as fit as he went down it, and can try again as often as he likes.
func return_from_burning_town(beaten_back := false) -> void:
	from_cave = false
	from_south = true
	hero_died = false
	if beaten_back:
		town_message = "You were beaten back. Take the path again when you are ready."
	_enter("town", "")


func go_inside(building: String) -> void:
	inside = building
	from_cave = false
	from_south = false
	hero_died = false # He is up and about, so he shouldn't wake sore by the fire again.
	save_game()
	change_scene("res://scenes/interior.tscn")


func go_outside() -> void:
	save_game()
	change_scene("res://scenes/town.tscn")


func _enter(next_phase: String, words: String) -> void:
	if _changing:
		return
	inside = ""
	phase = next_phase
	save_game()
	change_scene("res://scenes/%s.tscn" % next_phase, words)


func change_scene(path: String, words := "") -> void:
	if _changing:
		return
	_changing = true
	_fade_label.text = words
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween().set_ignore_time_scale()
	tween.tween_property(_fade, "modulate:a", 1.0, 0.5)
	if words != "":
		tween.tween_interval(1.0 + words.length() * 0.02)
	await tween.finished
	Engine.time_scale = 1.0
	set_paused(false)
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	_changing = false
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.6)


func is_changing() -> bool:
	return _changing


# --- Saving ------------------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return false
	return file.store_string(JSON.stringify({
		"version": SAVE_VERSION, "saved_at": Time.get_datetime_dict_from_system(), "phase": phase, "day": day, "money": money, "banked": banked, "reverie": reverie,
		"level": level, "xp": xp, "dungeon": layout.to_data(), "town": town.to_data(),
		"gear": gear, "equipped": equipped, "sharpened": sharpened, "skills": skills, "potions": potions,
		"slain": slain, "bosses_beaten": bosses_beaten, "deaths": deaths, "today": today,
		"friends": friends, "saw_fire": saw_fire, "laura_home": laura_home,
		"allies": allies, "company": company,
	}))


func load_game(path := save_path) -> bool:
	var data := Saves.read(path)
	if not data.get("phase") in ["dream", "crawl", "town"]:
		return false
	_reset()
	day = int(data.day)
	if not data.has("money"):
		_count_in_copper(data)
	money = int(data.money)
	banked = int(data.get("banked", 0))
	if int(data.version) < 2:
		# The first version had a square-grid dungeon and a fixed house plot. Neither fits the
		# new maps, so pay the house back and start both afresh.
		money += TownLayout.BUILDINGS.house.cost if data.house_built else 0
		phase = "dream"
		return true
	phase = data.phase
	town = TownLayout.from_data(data.town)
	money += town.refund
	if town.refund > 0:
		town_message = "The campfire is closer to the dungeon now. What no longer fit was cleared, and you got %s back." % Money.text(town.refund)
	gear = data.gear
	equipped.merge(data.equipped, true) # Older saves have no armor slot.
	for id: String in data.sharpened:
		sharpened[id] = int(data.sharpened[id])
	for id: String in data.get("skills", {}): # Older saves have none, so their levels become points to spend.
		skills[id] = int(data.skills[id])
	if data.potions is Dictionary:
		for id: String in data.potions:
			potions[id] = int(data.potions[id])
	else:
		potions["potion"] = int(data.potions) # There was once only one kind.
	for id: String in data.get("friends", {}):
		friends[id] = {"heard": int(data.friends[id].heard), "day": int(data.friends[id].day)}
	slain = int(data.slain)
	deaths = int(data.deaths)
	if int(data.version) < 3:
		# The second version had rooms, which tunnels can't be made from. Pay back any rooms bought.
		reverie = FIRST_NIGHT_REVERIE + int(data.reverie) + 15 * (int(data.room_limit) - 3)
		phase = "dream"
		return true
	reverie = int(data.reverie)
	level = int(data.level)
	xp = int(data.xp)
	skills = Skills.allowed(level, skills)
	if int(data.version) < 4:
		layout = DungeonLayout.from_data(data.dungeon, VERSION_3_MOUTH)
		return true
	bosses_beaten = data.bosses_beaten
	saw_fire = data.get("saw_fire", false)
	laura_home = data.get("laura_home", false)
	allies = Allies.from_data(data.get("allies", {}))
	company = data.get("company", []).filter(func(id: String): return allies.has(id)).slice(0, Allies.most(level))
	town.laura_saved = laura_home
	today.merge(data.get("today", {}), true)
	layout = DungeonLayout.from_data(data.dungeon)
	return true


## Older saves count in whole gold. Everything costs as many times more as they get now, so they buy what they did.
func _count_in_copper(data: Dictionary) -> void:
	data.money = int(data.gold) * Money.OLD_GOLD
	var paid: Dictionary = data.get("town", {}).get("paid", {})
	for key: String in paid:
		paid[key] = int(paid[key]) * Money.OLD_GOLD
	var was: Dictionary = data.get("today", {})
	was.chest_coins = int(was.get("chest_gold", 0)) * Money.OLD_GOLD
	was.erase("chest_gold")


# --- Pausing -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _changing:
		return
	var scene := get_tree().current_scene
	var page := "Skills" if event.is_action_pressed("skills") else ("Gear" if event.is_action_pressed("sheet") else "")
	if page != "" and scene != null and scene.name in ["Crawl", "BurningTown", "Town", "Interior"] and not get_tree().paused:
		sheet.open(page)
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("pause"):
		return
	# In the dream, a gamepad's Start button wakes up instead.
	if scene == null or scene.name == "Title" or (scene.name == "Dream" and event is InputEventJoypadButton):
		return
	set_paused(not get_tree().paused)
	get_viewport().set_input_as_handled()


func set_paused(on: bool) -> void:
	get_tree().paused = on
	sheet.visible = false
	saves.visible = false
	_pause_menu.visible = on
	if on:
		# In the dungeon and the cutscenes there is nothing to come back to but the way in.
		_save_button.disabled = not get_tree().current_scene.name in ["Town", "Interior", "Dream"]
		_save_button.text = "Save in town or dream" if _save_button.disabled else "Save game"
		_pause_menu.find_child("Resume", true, false).grab_focus()


func _build_pause_menu(layer: CanvasLayer) -> void:
	_pause_menu = ColorRect.new()
	_pause_menu.color = Color(0, 0, 0, 0.6)
	_pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.visible = false
	layer.add_child(_pause_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size.x = 340
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 60)
	halves.add_child(box)
	halves.add_child(Ui.label(Ui.CONTROLS, 20))
	center.add_child(halves)
	box.add_child(Ui.label("Paused", 48, Ui.PARCHMENT, true))
	var resume := Ui.button("Resume", set_paused.bind(false))
	resume.name = "Resume"
	box.add_child(resume)
	_save_button = Ui.button("Save game", func(): saves.open_to_save())
	_save_button.add_theme_color_override("font_disabled_color", Color("8a84a0"))
	box.add_child(_save_button)
	box.add_child(Ui.button("Load game", func(): saves.open_to_load()))
	box.add_child(Ui.volume("Music", "Music"))
	box.add_child(Ui.volume("Sounds", "Sfx"))
	box.add_child(Ui.button("Quit to title", change_scene.bind("res://scenes/title.tscn")))
	box.add_child(Ui.button("Quit game", get_tree().quit))
