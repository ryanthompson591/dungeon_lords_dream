class_name Smithy
extends TradePanel
## The blacksmith's trade: upgrade weapons, shields and armor or sell them, sell iron ore, and have things made
## from it.

const SLOTS: Array[String] = ["weapon", "shield", "armor"]

const TRADE := "Upgrade or sell"
const MAKE := "Make something new"

var _tab := TRADE
var _tabs := {}
var _ore := Ui.label("", 21)
var _ore_one: Button
var _ore_all: Button
var _rows := VBoxContainer.new()
var _sure := "" # The row whose Sell button has been pressed once.


func _init() -> void:
	_title = "The forge"


func _ready() -> void:
	super()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	for tab: String in [TRADE, MAKE]:
		var b := _button("Tab" + tab.get_slice(" ", 0), tab, _open_tab.bind(tab), 210)
		b.toggle_mode = true
		top.add_child(b)
		_tabs[tab] = b
	_ore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ore.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_ore)
	_ore_one = _button("SellOre", "", _sell_ore.bind(1), 110)
	_ore_all = _button("SellAllOre", "", _sell_ore.bind(9999), 130)
	top.add_child(_ore_one)
	top.add_child(_ore_all)
	_body.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	_body.add_child(scroll)


func open() -> void:
	_sure = ""
	_tab = TRADE
	visible = true
	refresh()
	_said.text = _about_tab()


func _open_tab(tab: String) -> void:
	_tab = tab
	_sure = ""
	_said.text = _about_tab()
	refresh(_tabs[tab].name)


func _about_tab() -> String:
	if _tab == TRADE:
		return "Upgrades are permanent, and half of what they cost comes back when you sell."
	if Game.ore == 0 and not Game.offered.has("iron"):
		return "The smith has no iron. Beat a boss in your own dungeon, and iron ore can turn up in its chests."
	return "Making things uses up the ore. Sell the smith more for better things."


## Draws the list again, keeping the same button selected where it can.
func refresh(keep := "") -> void:
	_purse.amount = Game.money
	_clear(_rows)
	Ui.show_choice(_tabs, _tab)
	var carried := Game.pack.count("iron")
	_ore.text = "The smith has %d iron ore" % Game.ore + (".  You have %d." % carried if carried > 0 else "")
	_ore_one.text = "Sell 1\n%s" % Money.short(Items.worth("iron"))
	_ore_all.text = "Sell all %d\n%s" % [carried, Money.short(Items.worth("iron") * carried)]
	_ore_one.visible = carried > 0
	_ore_all.visible = carried > 1
	if _tab == MAKE:
		for id: String in Items.MADE:
			_rows.add_child(_made_row(id))
		_select(keep)
		return
	var gear := Game.everyones_gear()
	for slot in SLOTS:
		var owned := gear.filter(func(it: Dictionary): return Items.ALL[it.id].slot == slot)
		if owned.is_empty():
			continue
		var title := Ui.label({"weapon": "Weapons", "shield": "Shields", "armor": "Armor"}[slot], 23, Ui.GOLD, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_rows.add_child(title)
		var seen := {}
		for it: Dictionary in owned:
			seen[it.id] = int(seen.get(it.id, 0)) + 1
			_rows.add_child(_row(it, it.id if seen[it.id] == 1 else "%s_%d" % [it.id, seen[it.id]]))
	_select(keep)


## Called is the item's name for its buttons, with a number if he has another like it.
func _row(it: Dictionary, called: String) -> Control:
	var most := Game.most_upgrades(it.id)
	var slot: String = Items.ALL[it.id].slot
	var row := _pictured(it.id, "%s%s\n%s" % [Items.name_of(it), _whose(it, slot), Items.describe(it.id, it.plus)])
	var adds: float = Items.UPGRADES[slot].adds
	var gain: String = {"weapon": "+%d damage" % adds if Items.is_for_hero(it.id) else "+%d%% harder" % roundi(Items.UPGRADES.weapon.aid * 100), "shield": "+%d block" % adds, "armor": "+%d%% protection" % roundi(adds * 100)}[slot]
	var smith := Game.town.best_level("blacksmith")
	var done := "Needs a level %d\nblacksmith" % (smith + 1) if smith < TownLayout.most_levels("blacksmith") else "Fully upgraded"
	var up := _button("upgrade_" + called, done if it.plus >= most else "Upgrade: %s\n%s" % [gain, _price(Game.upgrade_cost(it), Game.upgrade_ore(it))], _upgrade.bind(it, called), 250)
	up.disabled = it.plus >= most or Game.money < Game.upgrade_cost(it) or Game.ore < Game.upgrade_ore(it)
	row.add_child(up)
	var sell := _button("sell_" + called, "Not for sale" if not Game.can_sell(it) else ("Press again to sell" if _sure == called else "Sell\n%s" % Money.text(Items.worth(it.id, it.plus))), _sell.bind(it, called), 200)
	sell.disabled = not Game.can_sell(it)
	row.add_child(sell)
	return row


func _whose(it: Dictionary, slot: String) -> String:
	if is_same(Game.worn[slot], it):
		return "  (wearing)"
	for id: String in Game.allies:
		if is_same(Allies.worn(id, slot), it):
			return "  (%s)" % Adventurers.ALL[id].name
	return ""


## Something the smith can make, with what it takes.
func _made_row(id: String) -> Control:
	var made: Dictionary = Items.MADE[id]
	var row := _pictured(id, "%s\n%s.  Weighs %d." % [Items.info(id).name, Items.describe(id), Items.info(id).weight])
	var takes := Ui.label(_price(made.cost, made.ore), 20, Ui.GOLD)
	takes.custom_minimum_size.x = 210
	row.add_child(takes)
	var why := Game.why_not_make(id)
	var b := _button("make_" + id, "Make it" if why == "" else why, _make.bind(id), 210)
	b.disabled = why != ""
	row.add_child(b)
	return row


func _pictured(id: String, words: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := TextureRect.new()
	icon.texture = Items.picture(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(56, 56)
	row.add_child(icon)
	var about := Ui.label(words, 20)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(about)
	return row


static func _price(cost: int, ore: int) -> String:
	return Money.text(cost) + (" + %d ore" % ore if ore > 0 else "")


func _make(id: String) -> void:
	if Game.make(id):
		Sfx.play("hammer")
		_said.text = "Made: %s. %s" % [Items.info(id).name, "You put it on." if Game.item(Items.ALL[id].slot) == Items.ALL[id] and Game.pack.find(id) < 0 else "It is in your pack."]
	else:
		Sfx.play("deny")
		_said.text = "You can't carry that with the rest. Sell or store something first."
	refresh("make_" + id)


func _sell_ore(n: int) -> void:
	_sure = ""
	var sold := Game.sell_ore(n)
	Sfx.play("coin")
	refresh("SellOre")
	_said.text = "Sold %d ore for %s." % [sold, Money.text(sold * Items.worth("iron"))]


func _upgrade(it: Dictionary, called: String) -> void:
	_sure = ""
	if Game.upgrade(it):
		Sfx.play("sharpen")
		_said.text = "%s: %s." % [Items.info(it.id).name, Items.describe(it.id, it.plus).to_lower()]
	refresh("upgrade_" + called)


func _sell(it: Dictionary, called: String) -> void:
	var price := Money.text(Items.worth(it.id, it.plus))
	if _sure != called:
		_sure = called
		_said.text = "Sell the %s for %s?" % [Items.info(it.id).name.to_lower(), price]
	else:
		_sure = ""
		_said.text = "Sold for %s." % price
		Game.sell(it)
		Sfx.play("coin")
	refresh("sell_" + called)
