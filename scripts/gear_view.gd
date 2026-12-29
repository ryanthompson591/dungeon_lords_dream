class_name GearView
extends VBoxContainer
## What the hero or one of his allies wears, above the hero's pack. Things are dragged between them, or sent across with a
## double-click. The character sheet and the guild's roster both show it.

signal changed

const TIP := "Drag something to a slot above to wear it, or double-click it."

var who := "" # An ally, or "" for the hero.
var worn := StashGrid.new(Stash.new(1), Items.PLACES.size()) # A copy of what they wear, in the order of slots_of().
var pack := PackView.new()
var said: Label # Where to say what a thing is, or why it can't go there.
var _refused: ItemSlot # As in StashPanel.


func _init(words: Label) -> void:
	said = words
	add_theme_constant_override("separation", 10)
	add_child(worn)
	add_child(pack)
	for grid: StashGrid in [worn, pack.grid]:
		grid.dropped.connect(_on_dropped.bind(grid))
		grid.sent.connect(_on_sent.bind(grid))
		grid.looked_at.connect(_describe)


func show_gear_of(someone := "") -> void:
	who = someone
	worn.show_stash(Stash.new(slots_of().size()))
	worn.add_theme_constant_override("h_separation", 4 if who == "" else 14)
	for i in slots_of().size():
		var place: String = slots_of()[i]
		worn.slots[i].hint = Items.SLOTS[Items.kind_of(place)] if who != "" or Game.is_open(place) else "Lv %d" % Items.PLACES[place]
	refresh()


func slots_of() -> Array:
	return Items.PLACES.keys() if who == "" else Allies.SLOTS


func refresh() -> void:
	var slots := slots_of()
	for i in slots.size():
		worn.stash.slots[i] = Game.worn_by(who)[slots[i]]
	worn.refresh()
	pack.refresh()


func _on_dropped(from: ItemSlot, to: int, grid: StashGrid) -> void:
	var why := ""
	if from.grid == grid:
		if grid == pack.grid:
			Game.pack.move(from.index, Game.pack, to, 9999)
	elif grid == pack.grid:
		why = Game.take_off(slots_of()[from.index], to, who)
	elif Items.is_gear(from.item().id) and Items.ALL[from.item().id].slot in slots_of():
		why = Game.wear(from.index, who, slots_of()[to])
	else:
		why = Game.wear(from.index, who)
	_done(why, grid.slots[to])


func _on_sent(i: int, _n: int, grid: StashGrid) -> void:
	_done(Game.take_off(slots_of()[i], -1, who) if grid == worn else Game.wear(i, who), grid.slots[i])


func _done(why: String, at: ItemSlot) -> void:
	refresh()
	changed.emit()
	if why == "":
		Sfx.play("equip")
		_describe(at)
	else:
		Sfx.play("deny")
		said.text = why
		_refused = at


func _describe(slot: ItemSlot) -> void:
	if slot == _refused:
		_refused = null
		return
	if not slot.item().is_empty():
		said.text = StashPanel.about(slot.item())
	elif who == "" and slot.grid == worn and not Game.is_open(slots_of()[slot.index]):
		said.text = "Another charm can go here from level %d." % Items.PLACES[slots_of()[slot.index]]
	else:
		said.text = TIP
