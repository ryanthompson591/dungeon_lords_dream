class_name StashPanel
extends TradePanel
## Two sets of slots, one above the other, with the hero's pack below. Things are dragged between them. Used as it is
## for the treasury. See chest_panel.gd, altar_panel.gd and store_panel.gd for the others.

const TIP := "Drag things where you want them. Shift-click sends a whole stack across, and right-click sends one."

var other: StashGrid
var pack: PackView
var _across := 9
var _refused: ItemSlot # Where something was just refused. The mouse is still there, and mustn't wipe out the reason.


func _init(title := "The treasury", stash: Stash = Game.treasury) -> void:
	_title = title
	other = StashGrid.new(stash, _across)
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	super()
	pack = PackView.new()
	_body.add_child(other)
	_body.add_child(pack)
	_said.custom_minimum_size = Vector2(560, 56)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.add_theme_font_size_override("font_size", 20)
	other.dropped.connect(_on_dropped.bind(other))
	pack.grid.dropped.connect(_on_dropped.bind(pack.grid))
	other.sent.connect(_on_sent.bind(other))
	pack.grid.sent.connect(_on_sent.bind(pack.grid))
	other.looked_at.connect(_describe)
	pack.grid.looked_at.connect(_describe)


func open() -> void:
	visible = true
	refresh()
	_said.text = TIP
	_first_focus()


func _first_focus() -> void:
	other.slots[0].grab_focus()
	_said.text = TIP


func refresh() -> void:
	_purse.amount = Game.money
	other.refresh()
	pack.refresh()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact") and not get_viewport().gui_is_dragging():
		close()
		get_viewport().set_input_as_handled()
		return
	super(event)


# --- Moving things. Each of these returns why not, or "". --------------------

func _move(from: StashGrid, i: int, to: StashGrid, j: int) -> String:
	return "That is too heavy to carry with the rest." if from.stash.move(i, to.stash, j, 9999) < 0 else ""


func _send(from: StashGrid, i: int, n: int) -> String:
	var to := pack.grid if from == other else other
	if from.stash.send(i, to.stash, n) > 0:
		return ""
	return "That is too heavy to carry with the rest." if to == pack.grid and Game.pack.can_bear(from.stash.slots[i].id) == 0 else "There is no room for that."


func _on_dropped(from: ItemSlot, j: int, to: StashGrid) -> void:
	_done(_move(from.grid, from.index, to, j), to.slots[j])


func _on_sent(i: int, n: int, from: StashGrid) -> void:
	_done(_send(from, i, n), from.slots[i])


func _done(why: String, at: ItemSlot) -> void:
	refresh()
	if why == "":
		Sfx.play("put")
		_describe(at)
	else:
		Sfx.play("deny")
		_said.text = why
		_refused = at


func _describe(slot: ItemSlot) -> void:
	if slot == _refused:
		_refused = null
		return
	var it := slot.item()
	_said.text = TIP if it.is_empty() else about(it) + _more_about(slot)


## What to say about a stack in this trade besides what it is.
func _more_about(_slot: ItemSlot) -> String:
	return ""


static func about(it: Dictionary) -> String:
	var weight := int(Items.info(it.id).weight)
	return "%s: %s.   Weighs %d%s." % [Items.name_of(it), Items.describe(it.id, it.plus), weight, " each" if it.n > 1 else ""]
