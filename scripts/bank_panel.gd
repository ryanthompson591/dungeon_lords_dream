class_name BankPanel
extends TradePanel
## Where the hero puts money in the bank and takes it out. What it earns is worked out in game.gd.

const AMOUNTS: Array[int] = [10, Money.SILVER, 10 * Money.SILVER, Money.GOLD]

var _saved := Purse.new(34)
var _rows := VBoxContainer.new()


func _init() -> void:
	_title = "The bank"


func _ready() -> void:
	super()
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 18)
	top.add_child(Ui.label("In the bank", 28, Ui.PARCHMENT, true))
	top.add_child(_saved)
	_body.add_child(top)
	_rows.add_theme_constant_override("separation", 10)
	_body.add_child(_rows)


func open() -> void:
	visible = true
	refresh()


## Draws the buttons again, keeping the same one selected where it can.
func refresh(keep := "") -> void:
	_purse.amount = Game.money
	_saved.amount = Game.banked
	_clear(_rows)
	_rows.add_child(_row("Put in", "put", Game.money, Game.deposit))
	_rows.add_child(_row("Take out", "take", Game.banked, Game.withdraw))
	var tonight := Game.interest()
	_said.text = "Sleep, and the bank adds %s." % Money.text(tonight) if tonight > 0 else "The bank adds 1 copper a night for every %d you keep here." % (100 / Game.INTEREST_PERCENT)
	_select(keep)


## A button for each amount, and one for all there is.
func _row(title: String, called: String, most: int, move: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name_ := Ui.label(title, 23, Ui.GOLD, true)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_.custom_minimum_size.x = 120
	row.add_child(name_)
	for amount in AMOUNTS:
		row.add_child(_choice("%s_%d" % [called, amount], Money.text(amount), amount, most, move))
	row.add_child(_choice(called + "_all", "All", maxi(most, 1), most, move))
	return row


func _choice(called: String, text: String, amount: int, most: int, move: Callable) -> Button:
	var b := _button(called, text, func() -> void:
		move.call(amount)
		Sfx.play("coin")
		refresh(called), 130)
	b.disabled = amount > most
	return b
