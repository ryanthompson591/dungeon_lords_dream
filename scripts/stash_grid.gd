class_name StashGrid
extends GridContainer
## Draws a Stash as rows of slots. It only reports what the player does: whoever shows it decides what may move.

signal dropped(from: ItemSlot, to: int) # Something from any grid was dropped on a slot of this one.
signal sent(slot: int, n: int) # Up to this many should go across to the other side.
signal looked_at(slot: ItemSlot)

var stash: Stash
var tag := Callable() # Given a stack, returns a price to write on it, as [words, colour].
var one_click := false # A click sends one, as at the altar.
var slots: Array[ItemSlot] = []


func _init(of: Stash, across := 9) -> void:
	columns = across
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	show_stash(of)


func show_stash(of: Stash) -> void:
	stash = of
	while slots.size() > of.slots.size():
		var extra: ItemSlot = slots.pop_back()
		remove_child(extra)
		extra.queue_free()
	while slots.size() < of.slots.size():
		var s := ItemSlot.new()
		s.grid = self
		s.index = slots.size()
		slots.append(s)
		add_child(s)
	refresh()


func refresh() -> void:
	for s in slots:
		s.queue_redraw()
