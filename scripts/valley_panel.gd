class_name ValleyPanel
extends TradePanel
## Where in the valley to go: a row for each quest the story has opened. What they are is in valley.gd.

var _rows := VBoxContainer.new()


func _init() -> void:
	_title = "Go to the valley"


func _ready() -> void:
	super()
	_purse.visible = false
	_rows.add_theme_constant_override("separation", 10)
	_body.add_child(_rows)
	(find_child("Done", true, false) as Button).text = "Stay in town"


func open() -> void:
	visible = true
	_clear(_rows)
	var open_now := Valley.open_quests()
	for id: String in Valley.QUESTS:
		if id in open_now or id in Game.quests_won:
			_rows.add_child(_row(id, id in Game.quests_won))
	_said.text = "You go with %d of %d hitpoints." % [Game.hitpoints_now(), Game.max_hitpoints()] if not open_now.is_empty() else Valley.what_next()
	_select()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("valley"):
		close()
		get_viewport().set_input_as_handled()
		return
	super(event)


func _row(id: String, won: bool) -> Control:
	var quest: Dictionary = Valley.QUESTS[id]
	var goes_back := won and not Rooms.unseen(id).is_empty()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var face := ModelIcon.of_monster(DungeonLayout.MONSTERS[quest.boss].model, 84)
	if won:
		face.modulate = Color(0.55, 0.55, 0.6)
	row.add_child(face)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.custom_minimum_size.x = 520
	row.add_child(words)
	for l: Label in [Ui.label(quest.name, 26, Ui.PARCHMENT if won else Ui.GOLD, true), Ui.label(quest.does if not won else "%s is beaten.%s" % [DungeonLayout.MONSTERS[quest.boss].name, " There is something here you haven't found." if goes_back else ""], 20)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(l)
	var go := _button("go_" + id, "Go back" if goes_back else ("Won" if won else "Travel"), _go.bind(id), 130)
	go.disabled = won and not goes_back
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(go)
	return row


func _go(id: String) -> void:
	if not Game.is_changing():
		Game.go_to_valley(id)
