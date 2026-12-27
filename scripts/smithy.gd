class_name Smithy
extends TradePanel
## The blacksmith's trade: upgrade weapons, shields and armor, or sell them.

const SLOTS: Array[String] = ["weapon", "shield", "armor"]

var _rows := VBoxContainer.new()
var _sure := "" # The item whose Sell button has been pressed once.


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
	_said.text = "Upgrades are permanent. Sold gear can turn up in the dungeon again."
	visible = true
	refresh()


## Draws the list again, keeping the same button selected where it can.
func refresh(keep := "") -> void:
	_purse.amount = Game.money
	_clear(_rows)
	for slot in SLOTS:
		var owned := Game.gear.filter(func(id: String): return Items.ALL[id].slot == slot)
		if owned.is_empty():
			continue
		var title := Ui.label({"weapon": "Weapons", "shield": "Shields", "armor": "Armor"}[slot], 23, Ui.GOLD, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_rows.add_child(title)
		for id: String in owned:
			_rows.add_child(_row(id))
	_select(keep)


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
	var up := _button("upgrade_" + id, ("Needs a level %d\nblacksmith" % (Game.town.best_level("blacksmith") + 1) if Game.town.best_level("blacksmith") < TownLayout.most_levels("blacksmith") else "Fully upgraded") if done >= most else "Upgrade: %s\n%s" % [gain, Money.text(Game.upgrade_cost(id))], _upgrade.bind(id), 250)
	up.disabled = done >= most or Game.money < Game.upgrade_cost(id)
	row.add_child(up)
	var sell := _button("sell_" + id, "Not for sale" if not Game.can_sell(id) else ("Press again to sell" if _sure == id else "Sell\n%s" % Money.text(Game.sale_price(id))), _sell.bind(id), 200)
	sell.disabled = not Game.can_sell(id)
	row.add_child(sell)
	return row


func _upgrade(id: String) -> void:
	_sure = ""
	if Game.upgrade(id):
		Sfx.play("sharpen")
		_said.text = "%s: %s." % [Items.ALL[id].name, Items.describe(id, Game.sharpened[id]).to_lower()]
	refresh("upgrade_" + id)


func _sell(id: String) -> void:
	if _sure != id:
		_sure = id
		_said.text = "Sell the %s for %s?" % [Items.ALL[id].name.to_lower(), Money.text(Game.sale_price(id))]
	else:
		_sure = ""
		_said.text = "Sold for %s." % Money.text(Game.sale_price(id))
		Game.sell(id)
		Sfx.play("coin")
	refresh("sell_" + id)
