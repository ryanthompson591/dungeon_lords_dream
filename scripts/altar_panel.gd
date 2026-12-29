class_name AltarPanel
extends TradePanel
## The sacrifice altar at the mouth of the dungeon. One click on something in the pack sacrifices it. It is gone for
## good, but it gives Reverie, and from then on the dungeon can put it in chests.

signal sacrificed

const WORDS := "Click something to sacrifice it. It is gone for good, but it gives Reverie, and more like it can turn up in chests. Shift-click gives a whole stack."

var pack: PackView
var gained := 0 # Reverie since he stepped up to the altar.
var _known := HFlowContainer.new()
var _reverie := Ui.label("", 23, Ui.REVERIE)


func _init() -> void:
	_title = "The sacrifice altar"
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	super()
	_purse.add_sibling(_reverie)
	_purse.visible = false
	pack = PackView.new()
	pack.grid.one_click = true
	pack.grid.tag = func(it: Dictionary): return ["+%d" % Game.sacrifice_reverie(it.id), Ui.REVERIE]
	pack.grid.sent.connect(_sacrifice)
	pack.grid.looked_at.connect(_describe)
	_body.add_child(pack)
	var title := Ui.label("What the dungeon can put in chests", 20, Ui.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_body.add_child(title)
	_known.add_theme_constant_override("h_separation", 2)
	_known.add_theme_constant_override("v_separation", 2)
	_known.custom_minimum_size.x = 540
	_body.add_child(_known)
	_said.custom_minimum_size = Vector2(560, 84)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.add_theme_font_size_override("font_size", 20)


func open() -> void:
	get_tree().paused = true
	visible = true
	gained = 0
	refresh()
	pack.grid.slots[0].grab_focus()
	_said.text = WORDS


func close() -> void:
	if visible:
		get_tree().paused = false
	super()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact"):
		close()
		get_viewport().set_input_as_handled()
		return
	super(event)


func refresh() -> void:
	pack.refresh()
	_reverie.text = "%d %s" % [Game.reverie, Game.REVERIE]
	_clear(_known)
	var ids := Game.offered.keys()
	ids.sort_custom(func(a: String, b: String): return Items.info(a).get("tier", 1) < Items.info(b).get("tier", 1))
	if ids.is_empty():
		_known.add_child(Ui.label("Nothing yet. Monsters drop gear now and then. Sacrifice some of it here.", 18))
	for id: String in ids:
		_known.add_child(_picture(id, Game.offered[id]))


func _picture(id: String, times: int) -> Control:
	var p := TextureRect.new()
	p.texture = Items.picture(id)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.custom_minimum_size = Vector2(38, 38)
	p.mouse_entered.connect(func(): _said.text = "%s. The dungeon has been given %d: %s." % [Items.info(id).name, times, _when(id)])
	return p


## When something can turn up.
static func _when(id: String) -> String:
	return ["it can be in any chest", "it can be in any chest", "it needs the loot bar at the first mark or more", "it needs a full loot bar"][Items.info(id).get("tier", 1)]


func _describe(slot: ItemSlot) -> void:
	var it := slot.item()
	if it.is_empty():
		_said.text = WORDS
		return
	_said.text = StashPanel.about(it) + "\nGives %d %s. " % [Game.sacrifice_reverie(it.id), Game.REVERIE]
	_said.text += "The dungeon knows it already. More of it makes it likelier." if Game.offered.has(it.id) else "New to the dungeon. Once sacrificed, %s." % _when(it.id)


func _sacrifice(i: int, n: int) -> void:
	var id: String = pack.grid.stash.slots[i].id
	n = mini(n, pack.grid.stash.slots[i].n)
	Game.pack.take(i, n)
	var gives := Game.sacrifice(id, n)
	gained += gives
	refresh()
	_said.text = "The altar takes the %s%s and gives %d %s. Look for more in the chests." % [Items.info(id).name.to_lower(), " x%d" % n if n > 1 else "", gives, Game.REVERIE]
	sacrificed.emit()
