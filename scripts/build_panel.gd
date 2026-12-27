class_name BuildPanel
extends PanelContainer
## The bar along the bottom of the screen while building: a picture card for each thing you can place.

signal chosen(tool: String)
signal done

const ICON := 62
const BUILDINGS := "Buildings"
const DECORATIONS := "Decorations"
const ALWAYS: Array[String] = ["road", "upgrade", "erase"] # On both tabs.

var buttons := {} # Tool -> Button

var tabs := {} # Name -> Button

var _tab := BUILDINGS
var _prices := {}
var _keys := {}
var _town: TownLayout
var _money := 0
var _more := Ui.label("More unlock\nas the town\ngrows", 16, Color("a99fc8"))
var _hint := Ui.label("", 22, Color("ffb3a8"))
var _tip := Ui.label("", 20)


func _ready() -> void:
	add_theme_stylebox_override("panel", Ui.box(Color("1c1826e6"), Color("6b5f8a")))
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	grow_vertical = GROW_DIRECTION_BEGIN
	var rows := VBoxContainer.new()
	rows.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(rows)
	_hint.visible = false
	var top := HBoxContainer.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	rows.add_child(top)
	for tab: String in [BUILDINGS, DECORATIONS]:
		var b := Ui.button(tab, _open_tab.bind(tab))
		b.toggle_mode = true
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size.x = 130
		b.add_theme_font_size_override("font_size", 18)
		top.add_child(b)
		tabs[tab] = b
	_tip.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_tip)
	top.add_child(_hint)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 4) # Every building must fit on the screen at once.
	rows.add_child(bar)
	_card(bar, "road", "Road", _road_icon())
	for kind: String in TownLayout.BUILDINGS:
		_card(bar, kind, TownLayout.BUILDINGS[kind].name.replace("Adventurers guild", "Guild").replace("General store", "Store"), ModelIcon.of_building(kind, ICON))
	for kind: String in TownLayout.DECORATIONS:
		_card(bar, kind, TownLayout.DECORATIONS[kind].name, ModelIcon.of_building(kind, ICON))
	_card(bar, "upgrade", "Upgrade", _upgrade_icon())
	_card(bar, "erase", "Clear", _clear_icon())
	bar.add_child(_more)
	var finish := Ui.button("Done\n(B)", done.emit)
	finish.focus_mode = FOCUS_NONE
	finish.custom_minimum_size.x = 76
	finish.add_theme_font_size_override("font_size", 20)
	bar.add_child(finish)


func _card(bar: Container, tool: String, title: String, icon: Control) -> void:
	var b := Ui.button("", chosen.emit.bind(tool))
	b.toggle_mode = true
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(82, 122)
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", -2)
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(stack)
	icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	stack.add_child(icon)
	stack.add_child(Ui.label(title, 15))
	_prices[tool] = Ui.label("", 16, Ui.GOLD)
	stack.add_child(_prices[tool])
	var key := Ui.label("", 15, Color("a99fc8"))
	_keys[tool] = key
	key.position = Vector2(8, 3)
	b.add_child(key)
	bar.add_child(b)
	buttons[tool] = b


## The tools on show, in order. The number keys follow the same order.
func tools() -> Array:
	return buttons.keys().filter(func(tool: String): return buttons[tool].visible)


## The tool a number of steps after another, going through both tabs.
func after(tool: String, steps: int) -> String:
	var all := buttons.keys().filter(_is_known)
	return all[posmod(all.find(tool) + steps, all.size())]


func _is_known(tool: String) -> bool:
	return tool in ALWAYS or TownLayout.DECORATIONS.has(tool) or _town.unlocked.has(tool)


## Opens a tab and picks up the first thing on it.
func _open_tab(tab: String) -> void:
	_tab = tab
	refresh(_town, _money)
	chosen.emit(tools()[1])


## Shows what is unlocked, updates prices, and dims whatever can't be bought now.
func refresh(town: TownLayout, money: int) -> void:
	_town = town
	_money = money
	Ui.show_choice(tabs, _tab)
	_more.visible = _tab == BUILDINGS and town.unlocked.size() < TownLayout.BUILDINGS.size()
	for tool: String in buttons:
		buttons[tool].visible = _is_known(tool) and (tool in ALWAYS or TownLayout.DECORATIONS.has(tool) == (_tab == DECORATIONS))
	for tool: String in tools():
		_keys[tool].text = str(tools().find(tool) + 1)
		var price := 0
		var built := false
		if tool == "road":
			price = TownLayout.ROAD_COST
		elif TownLayout.DECORATIONS.has(tool):
			price = TownLayout.DECORATIONS[tool].cost
		elif TownLayout.BUILDINGS.has(tool):
			price = town.cost_of(tool)
			built = town.buildings.has(tool) and not TownLayout.BUILDINGS[tool].has("many")
		var done := "Built" if not built or town.level_of(tool) > 0 else TownLayout.days(town.days_left(tool))
		_prices[tool].text = done if built else ("Level up" if tool == "upgrade" else ("Refund" if tool == "erase" else Money.short(price)))
		_prices[tool].add_theme_color_override("font_color", Color("8fd08a") if built else (Ui.GOLD if money >= price else Color("ff8f80")))
		buttons[tool].get_child(0).modulate = Color(1, 1, 1, 0.5) if built or money < price else Color.WHITE


## Changes the tip without choosing something else.
func say(tip: String) -> void:
	_tip.text = tip


func choose(tool: String, tip: String) -> void:
	if not tool in ALWAYS:
		_tab = DECORATIONS if TownLayout.DECORATIONS.has(tool) else BUILDINGS
	Ui.show_choice(buttons, tool)
	_tip.text = tip
	complain("")


## Replaces the tip with a complaint until something else is chosen or built.
func complain(why: String) -> void:
	_hint.text = why
	_hint.visible = why != ""
	_tip.visible = why == ""


func _road_icon() -> Control:
	return _drawn(func(c: Control) -> void:
		var grass: Texture2D = preload("res://assets/ground/grass.png")
		var dirt: Texture2D = preload("res://assets/ground/dirt.png")
		var ring := PackedVector2Array()
		for i in 24:
			ring.append(Vector2.ONE * ICON / 2 + Vector2.from_angle(TAU * i / 24) * ICON * 0.46)
		_textured(c, ring, grass)
		var road := PackedVector2Array([Vector2(0.36, 0.05), Vector2(0.58, 0.05), Vector2(0.5, 0.35), Vector2(0.72, 0.6), Vector2(0.78, 0.86), Vector2(0.3, 0.9), Vector2(0.36, 0.65), Vector2(0.22, 0.38)])
		_textured(c, Transform2D().scaled(Vector2.ONE * ICON) * road, dirt))


func _upgrade_icon() -> Control:
	return _drawn(func(c: Control) -> void:
		var arrow := PackedVector2Array([Vector2(0.5, 0.1), Vector2(0.86, 0.48), Vector2(0.64, 0.48), Vector2(0.64, 0.88), Vector2(0.36, 0.88), Vector2(0.36, 0.48), Vector2(0.14, 0.48)])
		arrow = Transform2D().scaled(Vector2.ONE * ICON) * arrow
		c.draw_colored_polygon(arrow, Color("7fbf6a"))
		c.draw_polyline(arrow + PackedVector2Array([arrow[0], arrow[1]]), Ui.INK, 4.0, true))


func _clear_icon() -> Control:
	return _drawn(func(c: Control) -> void:
		var ink := Color("b8402f")
		for turn: float in [PI / 4, -PI / 4]:
			var arm := Vector2.from_angle(turn) * ICON * 0.36
			c.draw_line(Vector2.ONE * ICON / 2 - arm, Vector2.ONE * ICON / 2 + arm, Ui.INK, 17)
		for turn: float in [PI / 4, -PI / 4]:
			var arm := Vector2.from_angle(turn) * ICON * 0.33
			c.draw_line(Vector2.ONE * ICON / 2 - arm, Vector2.ONE * ICON / 2 + arm, ink, 10))


func _drawn(paint: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2.ONE * ICON
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(paint.bind(c))
	return c


func _textured(c: Control, points: PackedVector2Array, picture: Texture2D) -> void:
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append(p / ICON * 0.6)
	c.draw_colored_polygon(points, Color(1.35, 1.35, 1.35), uvs, picture)
	c.draw_polyline(points + PackedVector2Array([points[0]]), Ui.INK, 2.0, true)
