class_name Smithy
extends TradePanel
## The blacksmith's trade: upgrade weapons, shields and armor, or sell them.

const SLOTS: Array[String] = ["weapon", "shield", "armor"]

var _rows := VBoxContainer.new()
var _sure := "" # The row whose Sell button has been pressed once.


func _init() -> void:
	_title = "The forge"


func _ready() -> void:
	super()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	_body.add_child(scroll)


func open() -> void:
	_sure = ""
	_said.text = "Upgrades are permanent, and half of what they cost comes back when you sell."
	visible = true
	refresh()


## Draws the list again, keeping the same button selected where it can.
func refresh(keep := "") -> void:
	_purse.amount = Game.money
	_clear(_rows)
	var gear := Game.gear()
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := TextureRect.new()
	icon.texture = Items.picture(it.id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(56, 56)
	row.add_child(icon)
	var about := Ui.label("%s%s\n%s" % [Items.name_of(it), "  (wearing)" if is_same(Game.worn[slot], it) else "", Items.describe(it.id, it.plus)], 20)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(about)
	var adds: float = Items.UPGRADES[slot].adds
	var gain: String = {"weapon": "+%d damage" % adds, "shield": "+%d block" % adds, "armor": "+%d%% protection" % roundi(adds * 100)}[slot]
	var smith := Game.town.best_level("blacksmith")
	var done := "Needs a level %d\nblacksmith" % (smith + 1) if smith < TownLayout.most_levels("blacksmith") else "Fully upgraded"
	var up := _button("upgrade_" + called, done if it.plus >= most else "Upgrade: %s\n%s" % [gain, Money.text(Game.upgrade_cost(it))], _upgrade.bind(it, called), 250)
	up.disabled = it.plus >= most or Game.money < Game.upgrade_cost(it)
	row.add_child(up)
	var sell := _button("sell_" + called, "Not for sale" if not Game.can_sell(it) else ("Press again to sell" if _sure == called else "Sell\n%s" % Money.text(Items.worth(it.id, it.plus))), _sell.bind(it, called), 200)
	sell.disabled = not Game.can_sell(it)
	row.add_child(sell)
	return row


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
