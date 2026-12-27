class_name StorePanel
extends StashPanel
## The general store. Its shelves are above and the pack below: dragging down buys, and dragging up sells.

const WORDS := "Drag something down to buy it, or up to sell it. Adventurers bring new things most days."


func _init() -> void:
	super("The general store", Game.shelves)


func _ready() -> void:
	super()
	other.tag = func(it: Dictionary) -> Array:
		var price := Items.cost(it.id, it.plus)
		return [Money.short(price), Ui.GOLD if Game.money >= price else Color("ff8f80")]


func open() -> void:
	super()
	_said.text = WORDS


func _move(from: StashGrid, i: int, to: StashGrid, j: int) -> String:
	if from == to:
		return super(from, i, to, j)
	return _trade(from, i, 1 if from == other else 9999, j)


func _send(from: StashGrid, i: int, n: int) -> String:
	return _trade(from, i, 1 if from == other else n)


func _trade(from: StashGrid, i: int, n: int, j := -1) -> String:
	var before := Game.money
	var why := GeneralStore.buy(i, j) if from == other else GeneralStore.sell(i, n)
	if Game.money != before:
		Sfx.play("coin")
		Game.save_game()
	return why


func _more_about(slot: ItemSlot) -> String:
	var it := slot.item()
	if slot.grid == other:
		return "\nCosts %s." % Money.text(Items.cost(it.id, it.plus))
	return "\nSells for %s%s." % [Money.text(Items.worth(it.id, it.plus)), " each" if it.n > 1 else ""]
