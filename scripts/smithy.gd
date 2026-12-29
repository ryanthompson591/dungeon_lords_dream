class_name Smithy
extends TradePanel
## The blacksmith's trade: upgrade or sell any weapon, shield or armor the hero has, buy weapons, and bring iron ore to have
## stronger ones forged from it.

const WEAPONS := "Your weapons"
const ARMOR := "Shields and armor"
const BUY := "Buy weapons"
const FORGE := "Forge iron"
const TABS := {WEAPONS: "TabWeapons", ARMOR: "TabArmor", BUY: "TabBuy", FORGE: "TabForge"}
const TITLES := {"weapon": "Weapons", "shield": "Shields", "armor": "Armor", "helmet": "Helmets", "gloves": "Gloves", "boots": "Boots"}

var _tab := WEAPONS
var _tabs := {}
var _ore_row := HBoxContainer.new()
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
	for tab: String in TABS:
		var b := _button(TABS[tab], tab, _open_tab.bind(tab), 210)
		b.toggle_mode = true
		top.add_child(b)
		_tabs[tab] = b
	_body.add_child(top)
	_ore_row.add_theme_constant_override("separation", 10)
	_ore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ore.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ore_row.add_child(_ore)
	_ore_one = _button("SellOre", "", _sell_ore.bind(1), 220)
	_ore_all = _button("SellAllOre", "", _sell_ore.bind(9999), 260)
	_ore_row.add_child(_ore_one)
	_ore_row.add_child(_ore_all)
	_body.add_child(_ore_row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1060, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	_body.add_child(scroll)


func open() -> void:
	_sure = ""
	_tab = WEAPONS
	visible = true
	refresh()
	_said.text = _about_tab()


func _open_tab(tab: String) -> void:
	_tab = tab
	_sure = ""
	_said.text = _about_tab()
	refresh(_tabs[tab].name)


func _about_tab() -> String:
	match _tab:
		BUY:
			return "He always has these. What he can sell gets better with his level."
		FORGE:
			if Game.ore + Game.pack.count("iron") == 0 and not Game.offered.has("iron"):
				return "There is no iron yet. Beat a boss in your own dungeon, and iron ore can turn up in its chests."
			return "Bring him iron ore. He pays you for it, and it goes into what he makes."
	return "Upgrades are permanent, and half of what they cost comes back when you sell."


## Draws the list again, keeping the same button selected where it can.
func refresh(keep := "") -> void:
	_purse.amount = Game.money
	_clear(_rows)
	Ui.show_choice(_tabs, _tab)
	var carried := Game.pack.count("iron")
	_ore_row.visible = _tab == FORGE
	_ore.text = "The smith has %d iron ore.  You carry %d." % [Game.ore, carried]
	_ore_one.text = "Sell him 1: %s" % Money.short(Items.worth("iron"))
	_ore_all.text = "Sell him all %d: %s" % [carried, Money.short(Items.worth("iron") * carried)]
	_ore_one.visible = carried > 0
	_ore_all.visible = carried > 1
	match _tab:
		WEAPONS:
			_show_owned(["weapon"])
		ARMOR:
			_show_owned(["shield", "armor", "helmet", "gloves", "boots"])
		BUY:
			_show_for_sale()
		FORGE:
			for id: String in Items.MADE:
				_rows.add_child(_new_row(id, _price(Items.MADE[id].cost, Items.MADE[id].ore), "make_", "Forge it", Game.why_not_make(id), _make))
	_select(keep)


func _show_owned(kinds: Array) -> void:
	var gear := Game.all_gear()
	var seen := {}
	for slot: String in kinds:
		var owned := gear.filter(func(it: Dictionary): return Items.ALL[it.id].slot == slot)
		if owned.is_empty() and slot in ["helmet", "gloves", "boots"]:
			continue
		if owned.is_empty():
			_heading("No %s yet" % TITLES[slot].to_lower())
		elif kinds.size() > 1:
			_heading(TITLES[slot])
		for it: Dictionary in owned:
			seen[it.id] = int(seen.get(it.id, 0)) + 1
			_rows.add_child(_row(it, it.id if seen[it.id] == 1 else "%s_%d" % [it.id, seen[it.id]]))


func _show_for_sale() -> void:
	var groups := {"Swords and axes": [], "Bows, for a ranger": [], "Staffs, for you, a healer or a mage": []}
	for id: String in Game.smith_sells():
		groups.values()[{"bow": 1, "staff": 2}.get(Items.ALL[id].model, 0)].append(id)
	for group: String in groups:
		_heading(group)
		for id: String in groups[group]:
			_rows.add_child(_new_row(id, Money.text(Items.cost(id)), "buy_", "Buy it", Game.why_not_buy(id), _buy))


func _heading(words: String) -> void:
	var title := Ui.label(words, 23, Ui.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rows.add_child(title)


## Called is the item's name for its buttons, with a number if he has another like it.
func _row(it: Dictionary, called: String) -> Control:
	var most := Game.most_upgrades(it.id)
	var slot: String = Items.ALL[it.id].slot
	var row := _pictured(it.id, "%s%s\n%s" % [Items.name_of(it), _whose(it, slot), Items.describe(it.id, it.plus)])
	var adds: float = Items.UPGRADES[slot].adds
	var gain: String = {"weapon": "+%d damage" % adds if Items.is_for_hero(it.id) else "+%d%% harder" % roundi(Items.UPGRADES.weapon.aid * 100), "shield": "+%d block" % adds, }.get(slot, "+%d%% protection" % roundi(adds * 100))
	var smith := Game.town.best_level("blacksmith")
	var done := "Needs a level %d\nblacksmith" % (smith + 1) if smith < TownLayout.most_levels("blacksmith") else "Fully upgraded"
	var up := _button("upgrade_" + called, done if it.plus >= most else "Upgrade: %s\n%s" % [gain, _price(Game.upgrade_cost(it), Game.upgrade_ore(it))], _upgrade.bind(it, called), 250)
	up.disabled = not Game.can_upgrade(it)
	row.add_child(up)
	var sell := _button("sell_" + called, "Not for sale" if not Game.can_sell(it) else ("Press again to sell" if _sure == called else "Sell\n%s" % Money.text(Items.worth(it.id, it.plus))), _sell.bind(it, called), 200)
	sell.disabled = not Game.can_sell(it)
	row.add_child(sell)
	return row


func _whose(it: Dictionary, slot: String) -> String:
	if Game.worn.values().any(is_same.bind(it)):
		return "  (wearing)"
	for id: String in Game.allies:
		if is_same(Allies.worn(id, slot), it):
			return "  (%s)" % Adventurers.ALL[id].name
	return "  (in the treasury)" if Game.treasury.slots.any(is_same.bind(it)) else ""


## Something he doesn't have yet, with what it takes to get it. Named is what the button's name begins with.
func _new_row(id: String, takes: String, named: String, does: String, why: String, action: Callable) -> Control:
	var row := _pictured(id, "%s\n%s.  Weighs %d." % [Items.info(id).name, Items.describe(id), Items.info(id).weight])
	var price := Ui.label(takes, 20, Ui.GOLD)
	price.custom_minimum_size.x = 210
	row.add_child(price)
	var b := _button(named + id, does if why == "" else why, action.bind(id), 210)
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
	var carried := Game.pack.count("iron")
	if Game.make(id):
		Sfx.play("hammer")
		var used := carried - Game.pack.count("iron")
		_said.text = "Forged: %s. %s%s" % [Items.info(id).name, _where_it_went(id), " He paid you %s for your ore." % Money.text(used * Items.worth("iron")) if used > 0 else ""]
	else:
		_too_heavy()
	refresh("make_" + id)


func _buy(id: String) -> void:
	if Game.buy_weapon(id):
		Sfx.play("coin")
		_said.text = "Bought: %s. %s" % [Items.info(id).name, _where_it_went(id)]
	else:
		_too_heavy()
	refresh("buy_" + id)


func _where_it_went(id: String) -> String:
	if Game.pack.find(id) < 0:
		return "You put it on."
	return "It is in your pack." if Items.is_for_hero(id) else "Give it to a ranger at the guild or on the character sheet."


func _too_heavy() -> void:
	Sfx.play("deny")
	_said.text = "You can't carry that with the rest. Sell or store something first."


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
