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
	for id: String in open_now:
		_rows.add_child(_row(id))
	for id: String in Valley.QUESTS:
		if id in Game.quests_won and not Rooms.unseen(id).is_empty():
			_rows.add_child(_row(id))
	for id: String in Valley.still_ahead():
		_rows.add_child(_locked(id))
	var won := Game.quests_won.map(func(id: String): return DungeonLayout.MONSTERS[Valley.QUESTS[id].boss].name)
	if not won.is_empty():
		var done := Ui.label("Beaten: %s" % ", ".join(won), 18, Color("9a93ab"))
		done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		done.custom_minimum_size.x = 760
		_rows.add_child(done)
	_said.text = "You go with %d of %d hitpoints." % [Game.hitpoints_now(), Game.max_hitpoints()] if not open_now.is_empty() else Valley.what_next()
	_select()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("valley"):
		close()
		get_viewport().set_input_as_handled()
		return
	super(event)


func _row(id: String) -> Control:
	var quest: Dictionary = Valley.QUESTS[id]
	var goes_back: bool = id in Game.quests_won
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var face := ModelIcon.of_monster(DungeonLayout.MONSTERS[quest.boss].model, 84)
	row.add_child(face)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.custom_minimum_size.x = 520
	row.add_child(words)
	for l: Label in [Ui.label(quest.name, 26, Ui.PARCHMENT if goes_back else Ui.GOLD, true), Ui.label("%s is beaten. There is something here you haven't found." % DungeonLayout.MONSTERS[quest.boss].name if goes_back else quest.does, 20)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(l)
	var go := _button("go_" + id, "Go back" if goes_back else "Travel", _go.bind(id), 130)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(go)
	return row


## A goblin level that isn't open yet, and what opens it.
func _locked(id: String) -> Control:
	var row := HBoxContainer.new()
	row.name = "locked_" + id
	row.add_theme_constant_override("separation", 18)
	var face := ModelIcon.of_monster(DungeonLayout.MONSTERS[Valley.QUESTS[id].boss].model, 54)
	face.modulate = Color(0.3, 0.3, 0.36)
	face.custom_minimum_size.x = 84
	row.add_child(face)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	for l: Label in [Ui.label(Valley.QUESTS[id].name, 21, Color("b9b1c9"), true), Ui.label(Valley.how_to_open(id), 18)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(l)
	return row


func _go(id: String) -> void:
	if not Game.is_changing():
		Game.go_to_valley(id)
