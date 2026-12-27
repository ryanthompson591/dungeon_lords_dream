class_name AltarPanel
extends StashPanel
## The sacrifice altar at the mouth of the dungeon. What is laid on it and sacrificed is gone, and from then on the
## dungeon can put it in chests. So can what it has absorbed from its own monsters.

signal sacrificed

const WORDS := "Lay things on the altar and sacrifice them. They are gone for good, but from then on they can turn up in chests."

var _known := HFlowContainer.new()
var _give: Button


func _init() -> void:
	super("The sacrifice altar", Stash.new(9))


func _ready() -> void:
	super()
	_give = _button("Sacrifice", "Sacrifice", _sacrifice, 260)
	_give.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(_give)
	_body.move_child(_give, 1)
	var title := Ui.label("What the dungeon can put in chests", 20, Ui.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_body.add_child(title)
	_known.add_theme_constant_override("h_separation", 2)
	_known.add_theme_constant_override("v_separation", 2)
	_known.custom_minimum_size.x = 540
	_body.add_child(_known)
	_purse.visible = false


func open() -> void:
	get_tree().paused = true
	super()
	_said.text = WORDS


## Whatever was laid down but not sacrificed goes back to the pack.
func close() -> void:
	if not visible:
		return
	for i in other.stash.slots.size():
		other.stash.send(i, Game.pack, 9999)
	get_tree().paused = false
	super()


func refresh() -> void:
	super()
	_give.disabled = other.stash.is_empty()
	for c in _known.get_children():
		_known.remove_child(c)
		c.queue_free()
	var ids := Game.offered.keys()
	ids.sort_custom(func(a: String, b: String): return Items.info(a).get("tier", 1) < Items.info(b).get("tier", 1))
	if ids.is_empty():
		_known.add_child(Ui.label("Nothing yet. It absorbs what its monsters carry when you first beat them.", 18))
	for id: String in ids:
		_known.add_child(_picture(id, Game.offered[id]))


func _picture(id: String, times: int) -> Control:
	var p := TextureRect.new()
	p.texture = Items.picture(id)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.custom_minimum_size = Vector2(38, 38)
	p.mouse_entered.connect(func(): _said.text = "%s. The dungeon has taken in %d: %s." % [Items.info(id).name, times, _when(id)])
	return p


## When something can turn up.
static func _when(id: String) -> String:
	return ["it can be in any chest", "it can be in any chest", "it needs the loot bar at the first mark or more", "it needs a full loot bar"][Items.info(id).get("tier", 1)]


func _more_about(slot: ItemSlot) -> String:
	var id: String = slot.item().id
	if Game.offered.has(id):
		return "\nThe dungeon knows this already. More of it makes it likelier."
	return "\nNew to the dungeon. Once sacrificed, " + _when(id) + "."


func _sacrifice() -> void:
	var names := other.stash.slots.filter(func(it: Dictionary): return not it.is_empty()).map(func(it: Dictionary): return Items.info(it.id).name.to_lower())
	Game.sacrifice(other.stash)
	refresh()
	other.slots[0].grab_focus()
	_said.text = "The altar takes the %s. Look for %s in the chests." % [" and the ".join(names), "it" if names.size() == 1 else "them"]
	sacrificed.emit()
