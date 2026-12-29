class_name DreamPanel
extends VBoxContainer
## The building menu along the bottom of the dream: an icon for each category, and beside them the icons of
## whatever the open one holds on the level being dreamed. Pointing at an icon says its name.

signal chosen(tool: String)

const DIG := "dig"
const ERASE := "erase"
const MONSTERS := "Monsters"
const BOSSES := "Bosses"
const SPECIAL := "Special"
const DIGGING := "Digging"
const TRAPS := "Traps"
const ROOMS := "Rooms"
const BUTTON := 72.0
const ICON := 56
const GAP := 6

var categories := {MONSTERS: [], BOSSES: [], SPECIAL: [DungeonLayout.CHEST, DungeonLayout.DOOR, DungeonLayout.STAIRS_DOWN, DungeonLayout.STAIRS_UP], DIGGING: [DIG, ERASE], TRAPS: Traps.ALL.keys(), ROOMS: Rooms.ALL.keys()} # Name -> its tools
var tabs := {} # Category -> Button
var buttons := {} # Tool -> Button
var open_category := ""
var level := 1 # Of the dungeon.

var _last := {} # Category -> the tool last chosen from it
var _prices := {} # Tool -> Label
var _locks := {} # Tool -> the padlock on it
var _tip := Ui.label("", 20, Color("c9c4e8"))
var _name_tag := PanelContainer.new()
var _name := Ui.label("", 20)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tip)
	for kind: String in DungeonLayout.MONSTERS:
		categories[BOSSES if DungeonLayout.is_boss(kind) else MONSTERS].append(kind)
	var bar := HBoxContainer.new()
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	bar.add_theme_constant_override("separation", GAP)
	add_child(bar)
	for category: String in categories:
		tabs[category] = _icon_button(bar, DreamIcon.of(category, ICON), _open.bind(category))
		_last[category] = categories[category][0]
	var line := ColorRect.new()
	line.color = Color("6b5f8a")
	line.custom_minimum_size.x = 2
	line.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_child(line)
	# As wide as the fullest category on any level, so that the categories stay put when another is opened.
	var shelf := HBoxContainer.new()
	shelf.mouse_filter = MOUSE_FILTER_IGNORE
	shelf.add_theme_constant_override("separation", GAP)
	var most := 0
	for number in range(1, Dungeon.DEPTH + 1):
		for category: String in categories:
			most = maxi(most, tools_in(category, number).size())
	shelf.custom_minimum_size.x = most * (BUTTON + GAP) - GAP
	bar.add_child(shelf)
	for category: String in categories:
		for number in range(1, Dungeon.DEPTH + 1):
			for tool: String in tools_in(category, number):
				if not buttons.has(tool):
					_add_tool(shelf, tool, tools_in(category, number).find(tool) + 1)
	_name_tag.add_theme_stylebox_override("panel", Ui.box(Ui.INK, Ui.GOLD))
	_name_tag.get_theme_stylebox("panel").set_content_margin_all(6)
	_name_tag.mouse_filter = MOUSE_FILTER_IGNORE
	_name_tag.top_level = true
	_name_tag.visible = false
	_name_tag.add_child(_name)
	add_child(_name_tag)


func tools_in(category: String, number := level) -> Array:
	return categories[category].filter(func(tool: String): return DungeonLayout.fits_level(tool, number))


## Offers what belongs on another level. A category with nothing there can't be opened.
func show_level(number: int) -> void:
	level = number
	for category: String in categories:
		var here := tools_in(category)
		tabs[category].disabled = here.is_empty()
		tabs[category].get_child(0).modulate = Color(0.55, 0.55, 0.6, 0.6) if here.is_empty() else Color.WHITE
		if not here.is_empty() and not _last[category] in here:
			_last[category] = here[0]


func _icon_button(row: Container, icon: Control, press: Callable) -> Button:
	var b := Ui.button("", press)
	b.toggle_mode = true
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2.ONE * BUTTON
	icon.position = Vector2.ONE * (BUTTON - ICON) / 2
	b.add_child(icon)
	b.mouse_entered.connect(_show_name.bind(b))
	b.mouse_exited.connect(_hide_name)
	row.add_child(b)
	return b


func _add_tool(row: Container, tool: String, number: int) -> void:
	var b := _icon_button(row, _picture(tool), chosen.emit.bind(tool))
	buttons[tool] = b
	var key := Ui.label(str(number), 15, Color("a99fc8"))
	key.position = Vector2(7, 2)
	b.add_child(key)
	var price := Ui.label("" if tool == ERASE else str(_cost(tool)), 18)
	price.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 5)
	price.grow_horizontal = GROW_DIRECTION_BEGIN
	price.grow_vertical = GROW_DIRECTION_BEGIN
	b.add_child(price)
	_prices[tool] = price
	if not tool in [DIG, ERASE]:
		_locks[tool] = DreamIcon.of("lock", 26)
		_locks[tool].position = Vector2.ONE * (BUTTON - 31)
		b.add_child(_locks[tool])


## Monsters stand in front of the color of their mark on the map.
func _picture(tool: String) -> Control:
	match tool:
		DIG, ERASE: return DreamIcon.of(tool, ICON)
		DungeonLayout.CHEST: return ModelIcon.make(load("res://assets/props/chest.glb").instantiate(), ICON, Vector3(0.5, 0.6, 1), Rect2(0, 0.45, 0, 1.5))
		DungeonLayout.DOOR:
			var door := Door.new()
			door.setup(true) # Not as bright as on the map.
			return ModelIcon.make(door, ICON, Vector3(0.35, 0.25, 1), Rect2(0, 1.4, 0, 3.6))
		DungeonLayout.STAIRS_DOWN: return ModelIcon.make(load("res://assets/props/stairs_down.glb").instantiate(), ICON, Vector3(0.1, 1.9, 1), Rect2(0, -0.2, 0, 2.6))
		DungeonLayout.STAIRS_UP: return ModelIcon.make(load("res://assets/props/stairs_up.glb").instantiate(), ICON, Vector3(0.4, 0.5, 1), Rect2(0, 0.95, 0, 3.1))
	if Traps.is_trap(tool):
		var trap := Trap.new()
		trap.setup(tool, 1, true)
		return ModelIcon.make(trap, ICON, Vector3(0.35, 0.95, 1), Rect2(0, 0.25, 0, 3.1))
	if Rooms.is_room(tool):
		var room := Chamber.new()
		room.setup(tool, [], true)
		if tool == Rooms.TREASURY:
			room.show_gold(Rooms.FULL_TREASURY)
		return ModelIcon.make(room, ICON, Vector3(0.3, 0.6, 1), Rect2(0, 0.95, 0, 4.0))
	var it: Dictionary = DungeonLayout.MONSTERS[tool]
	var back := Control.new()
	back.custom_minimum_size = Vector2.ONE * ICON
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.draw.connect(func(): back.draw_circle(Vector2.ONE * ICON / 2, ICON / 2.0, Color(it.color, 0.4)))
	var face := ModelIcon.of_monster(it.model, ICON)
	face.size = back.custom_minimum_size
	back.add_child(face)
	return back


func _cost(tool: String) -> int:
	return DungeonLayout.TUNNEL_COST if tool == DIG else DungeonLayout.cost_of(tool)


func name_of(tool: String) -> String:
	match tool:
		DIG: return "Tunnel"
		ERASE: return "Erase"
		DungeonLayout.CHEST: return "Chest"
		DungeonLayout.DOOR: return "Door"
		DungeonLayout.STAIRS_DOWN: return "Stairs down"
		DungeonLayout.STAIRS_UP: return "Stairs up"
	if Rooms.is_room(tool):
		return Rooms.ALL[tool].name
	return Traps.ALL[tool].name if Traps.is_trap(tool) else DungeonLayout.MONSTERS[tool].name


## Marks what can't be paid for, and greys out what he can't dream of yet.
func refresh(reverie: int) -> void:
	for tool: String in buttons:
		var locked := _locks.has(tool) and not Game.is_unlocked(tool)
		if _locks.has(tool):
			_locks[tool].visible = locked
			buttons[tool].get_child(0).modulate = Color(0.55, 0.55, 0.6, 0.6) if locked else Color.WHITE
		_prices[tool].visible = not locked
		if tool != ERASE:
			_prices[tool].add_theme_color_override("font_color", Ui.GOLD if reverie >= _cost(tool) else Color("ff8f80"))


## Opens a category and takes up what was last used from it.
func _open(category: String) -> void:
	if tools_in(category).is_empty():
		return
	chosen.emit(_last[category])


## Shows a tool as chosen, in its own category.
func choose(tool: String) -> void:
	_hide_name() # So that the tip can be read, with the pointer still on the icon.
	for category: String in categories:
		if tool in categories[category]:
			open_category = category
	_last[open_category] = tool
	Ui.show_choice(tabs, open_category)
	Ui.show_choice(buttons, tool)
	for other: String in buttons:
		buttons[other].visible = other in tools_in(open_category)


func say(tip: String) -> void:
	_tip.text = tip


## The tool a number of steps after another, going through every category.
func after(tool: String, steps: int) -> String:
	var all := []
	for category: String in categories:
		all.append_array(tools_in(category))
	return all[posmod(all.find(tool) + steps, all.size())]


## Number keys choose from the open category, and with Shift they open one.
func press_number(number: int, shift: bool) -> void:
	if shift and number <= categories.size():
		_open(categories.keys()[number - 1])
	elif not shift and number <= tools_in(open_category).size():
		chosen.emit(tools_in(open_category)[number - 1])


func _show_name(b: Button) -> void:
	if tabs.values().has(b):
		_name.text = "%s  (Shift+%d)" % [tabs.find_key(b), tabs.values().find(b) + 1]
	else:
		var tool: String = buttons.find_key(b)
		_name.text = name_of(tool)
		if _locks.has(tool) and _locks[tool].visible:
			_name.text += "  (locked)"
		elif tool != ERASE:
			_name.text += "  (%d %s)" % [_cost(tool), Game.REVERIE]
	_name_tag.visible = true
	_tip.modulate.a = 0.0 # The name goes where the tip is.
	_name_tag.size = Vector2.ZERO # Shrinks it to the new name.
	_name_tag.size = _name_tag.get_combined_minimum_size()
	var at := b.get_global_rect()
	_name_tag.global_position = Vector2(at.get_center().x - _name_tag.size.x / 2, at.position.y - _name_tag.size.y - 4)


func _hide_name() -> void:
	_name_tag.visible = false
	_tip.modulate.a = 1.0
