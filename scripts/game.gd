extends Node
## Everything that outlives a scene: gold, the day, the dungeon, saving, fades and pausing.

const HOUSE_COST := 100
const HEARTS := 3
const HEARTS_WITH_HOUSE := 4 # A real bed: the hero wakes up tougher.

var save_path := "user://save.json"

var day := 1
var gold := 0
var house_built := false
var layout := DungeonLayout.new()
var phase := "dream" # The scene to resume: dream, crawl or town.
var town_message := "" # Shown once on arriving in town.
var hero_died := false # True when the hero was carried back to town.

var _fade: ColorRect
var _fade_label: Label
var _pause_menu: Control
var _changing := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_build_pause_menu(layer)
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


func max_hearts() -> int:
	return HEARTS_WITH_HOUSE if house_built else HEARTS


# --- The loop: dream -> crawl -> town -> dream -------------------------------

func new_game() -> void:
	day = 1
	gold = 0
	house_built = false
	layout = DungeonLayout.new()
	town_message = ""
	hero_died = false
	_enter("dream", "The first night\n\nYou fall asleep in a mountain cave,\nand dream that you are a dungeon.")


func continue_game() -> void:
	if load_game():
		_enter(phase, "")


func wake_up() -> void:
	_enter("crawl", "You wake.\n\nThe cave is deeper than it was last night.")


func return_with_gold(amount: int) -> void:
	gold += amount
	hero_died = false
	town_message = "You made it out with %d gold." % amount if amount > 0 else "You made it out, but with empty pockets."
	_enter("town", "")


func die_in_dungeon(lost: int) -> void:
	hero_died = true
	town_message = "You wake at your camp, aching. The %d gold you carried is gone." % lost if lost > 0 else "You wake at your camp, aching."
	_enter("town", "The dungeon takes you...")


func sleep() -> void:
	day += 1
	_enter("dream", "Night falls, and the dungeon dreams.")


func build_house() -> bool:
	if house_built or gold < HOUSE_COST:
		return false
	gold -= HOUSE_COST
	house_built = true
	save_game()
	return true


func _enter(next_phase: String, words: String) -> void:
	if _changing:
		return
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


func save_game() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({
		"version": 1, "day": day, "gold": gold, "house_built": house_built,
		"rooms": layout.to_data(), "phase": phase,
	}))


func load_game() -> bool:
	if not has_save():
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK:
		return false
	var data = json.data
	if not data is Dictionary or not data.get("phase") in ["dream", "crawl", "town"]:
		return false
	day = int(data.day)
	gold = int(data.gold)
	house_built = bool(data.house_built)
	layout = DungeonLayout.from_data(data.rooms)
	phase = data.phase
	town_message = ""
	hero_died = false
	return true


# --- Pausing -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or _changing:
		return
	var scene := get_tree().current_scene
	# In the dream, a gamepad's Start button wakes up instead.
	if scene == null or scene.name == "Title" or (scene.name == "Dream" and event is InputEventJoypadButton):
		return
	set_paused(not get_tree().paused)
	get_viewport().set_input_as_handled()


func set_paused(on: bool) -> void:
	get_tree().paused = on
	_pause_menu.visible = on
	if on:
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
	center.add_child(box)
	box.add_child(Ui.label("Paused", 48, Ui.PARCHMENT, true))
	box.add_child(Ui.label(Ui.CONTROLS, 20))
	var resume := Ui.button("Resume", set_paused.bind(false))
	resume.name = "Resume"
	box.add_child(resume)
	box.add_child(Ui.button("Quit to title", change_scene.bind("res://scenes/title.tscn")))
	box.add_child(Ui.button("Quit game", get_tree().quit))
