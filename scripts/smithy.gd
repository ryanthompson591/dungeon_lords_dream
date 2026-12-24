class_name Smithy
extends CanvasLayer
## The blacksmith's trade: upgrade weapons, shields and armor, or sell them.

signal closed

const SLOTS: Array[String] = ["weapon", "shield", "armor"]

var _gold := Ui.label("", 26, Ui.GOLD)
var _rows := VBoxContainer.new()
var _said := Ui.label("", 22)
var _sure := "" # The item whose Sell button has been pressed once.


func _ready() -> void:
	layer = 6
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := Ui.panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var top := HBoxContainer.new()
	var title := Ui.label("The forge", 38, Ui.PARCHMENT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(title)
	top.add_child(_gold)
	column.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	column.add_child(scroll)
	column.add_child(_said)
	var done := Ui.button("Done", close)
	done.name = "Done"
	column.add_child(done)


func open() -> void:
	_sure = ""
	_said.text = "Upgrades are permanent. Sold gear can turn up in the dungeon again."
	visible = true
	refresh()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


## Draws the list again, keeping the same button selected where it can.
func refresh(keep := "") -> void:
	_gold.text = "%d gold" % Game.gold
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for slot in SLOTS:
		var owned := Game.gear.filter(func(id: String): return Items.ALL[id].slot == slot)
		if owned.is_empty():
			continue
		var title := Ui.label({"weapon": "Weapons", "shield": "Shields", "armor": "Armor"}[slot], 23, Ui.GOLD, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_rows.add_child(title)
		for id: String in owned:
			_rows.add_child(_row(id))
	var focus := find_child(keep, true, false) as Button if keep != "" else null
	if focus == null or focus.disabled:
		for b: Button in find_children("*", "Button", true, false):
			if not b.disabled:
				focus = b
				break
	focus.grab_focus()


func _row(id: String) -> Control:
	var done: int = Game.sharpened.get(id, 0)
	var most := Game.most_upgrades(id)
	var slot: String = Items.ALL[id].slot
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var about := Ui.label("%s%s%s\n%s" % [Items.ALL[id].name, "  +%d" % done if done else "", "  (wearing)" if Game.equipped[slot] == id else "", Items.describe(id, done)], 20)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(about)
	var adds: float = Items.UPGRADES[slot].adds
	var gain: String = {"weapon": "+%d damage" % adds, "shield": "+%d block" % adds, "armor": "+%d%% protection" % roundi(adds * 100)}[slot]
	var up := _button("upgrade_" + id, "Fully upgraded" if done >= most else "Upgrade: %s\n%d gold" % [gain, Game.upgrade_cost(id)], _upgrade.bind(id), 250)
	up.disabled = done >= most or Game.gold < Game.upgrade_cost(id)
	row.add_child(up)
	var sell := _button("sell_" + id, "Not for sale" if not Game.can_sell(id) else ("Press again to sell" if _sure == id else "Sell\n%d gold" % Game.sale_price(id)), _sell.bind(id), 200)
	sell.disabled = not Game.can_sell(id)
	row.add_child(sell)
	return row


func _button(called: String, text: String, action: Callable, width: int) -> Button:
	var b := Ui.button(text, action)
	b.name = called
	b.custom_minimum_size.x = width
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("disabled", Ui.box(Color("201c2ccc"), Color("3d3650")))
	b.add_theme_color_override("font_disabled_color", Color("8a829e"))
	return b


func _upgrade(id: String) -> void:
	_sure = ""
	if Game.upgrade(id):
		Sfx.play("sharpen")
		_said.text = "%s: %s." % [Items.ALL[id].name, Items.describe(id, Game.sharpened[id]).to_lower()]
	refresh("upgrade_" + id)


func _sell(id: String) -> void:
	if _sure != id:
		_sure = id
		_said.text = "Sell the %s for %d gold?" % [Items.ALL[id].name.to_lower(), Game.sale_price(id)]
	else:
		_sure = ""
		_said.text = "Sold for %d gold." % Game.sale_price(id)
		Game.sell(id)
		Sfx.play("coin")
	refresh("sell_" + id)
