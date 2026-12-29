class_name GuildPanel
extends TradePanel
## Where allies are recruited, chosen, and handed gear from the hero's pack. The rules are in allies.gd.

const PICTURE := 96
const CARD := 230 # Wide enough for a name, and narrow enough for all of them side by side.
const GREY := Color("b9b0d0")

var _chosen := ""
var _cards := HBoxContainer.new()
var _detail := HBoxContainer.new()
var _column := VBoxContainer.new() # Who the chosen one is.
var _gear: GearView
var _untried := Ui.label("", 21, GREY) # Said in place of the gear of someone who hasn't joined.


func _init() -> void:
	_title = "Allies"


func _ready() -> void:
	super()
	_cards.add_theme_constant_override("separation", 10)
	_body.add_child(_cards)
	_detail.custom_minimum_size = Vector2(1010, 250)
	_detail.add_theme_constant_override("separation", 24)
	_body.add_child(_detail)
	_column.custom_minimum_size.x = 400
	_column.add_theme_constant_override("separation", 8)
	_gear = GearView.new(_said)
	_gear.changed.connect(_on_gear_changed)
	_untried.custom_minimum_size.x = 540
	_untried.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part: Control in [_column, _gear, _untried]:
		_detail.add_child(part)
	_said.custom_minimum_size = Vector2(980, 0)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.add_theme_font_size_override("font_size", 19)


func open(id := "") -> void:
	_clear(_cards)
	for who: String in Allies.candidates():
		_cards.add_child(_card(who))
	if id != "":
		_chosen = id
	elif _chosen == "":
		var here := Allies.candidates().filter(Allies.is_in_town)
		_chosen = Game.company[0] if not Game.company.is_empty() else (here[0] if not here.is_empty() else Allies.candidates()[0])
	visible = true
	_said.text = _room_left()
	refresh("card_" + _chosen)


func _room_left() -> String:
	var most := Allies.most(Game.level)
	var next := Allies.next_level(Game.level)
	var words := "%d of %d allies with you." % [Game.company.size(), most]
	return words if next == 0 else words + "  Room for %d at level %d." % [Allies.most(next), next]


func refresh(keep := "") -> void:
	_purse.amount = Game.money
	for card: Button in _cards.get_children():
		var id := card.name.trim_prefix("card_")
		card.button_pressed = id == _chosen
		(card.find_child("Calling", true, false) as Label).text = Allies.calling(id).name + (", level %d" % Allies.level(id) if Allies.is_recruited(id) else "")
		(card.find_child("Status", true, false) as Label).text = _status(id)
	var joined := Allies.is_recruited(_chosen)
	_gear.visible = joined
	_untried.visible = not joined
	if joined:
		_gear.show_gear_of(_chosen)
	else:
		_untried.text = "Would join at level %d. Allies gain levels as they crawl the dungeon with you, and use the gear you hand them." % Allies.level(_chosen)
	_tell_about()
	if keep != "":
		_select(keep)


## The slots keep the mouse and the keys while things move.
func _on_gear_changed() -> void:
	_tell_about()


func _status(id: String) -> String:
	if not Allies.is_in_town(id):
		return "Not in town yet"
	if not Allies.is_recruited(id):
		if Allies.quest_first(id) != "":
			return "Not yet"
		return Money.text(Allies.HIRE_COST)
	if Allies.is_captive(id):
		return "In your prison"
	if Allies.is_down(id):
		return "Hurt until you sleep"
	return "Comes with you" if id in Game.company else "Stays here"


func _card(id: String) -> Button:
	var who: Dictionary = Adventurers.ALL[id]
	var card := _button("card_" + id, "", _choose.bind(id), CARD)
	card.toggle_mode = true
	card.custom_minimum_size.y = PICTURE + 16
	card.tooltip_text = who.name
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	var face := ModelIcon.of_person({"id": 0, "job": "adventurer", "character": id, "model": who.model}, PICTURE)
	if not Allies.is_in_town(id):
		face.modulate = Color(0.25, 0.25, 0.32)
	row.add_child(face)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var status := _left("", 16, GREY)
	status.name = "Status"
	for l: Label in [_left(who.name, 19, Ui.PARCHMENT), _named("Calling", Allies.calling(id).name), status]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(l)
	return card


func _left(text: String, size: int, color := Ui.PARCHMENT, fancy := false) -> Label:
	var l := Ui.label(text, size, color, fancy)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _named(called: String, text: String) -> Label:
	var l := _left(text, 18, Ui.GOLD)
	l.name = called
	return l


func _tell_about() -> void:
	var column := _column
	_clear(column)
	column.add_child(_left(Adventurers.ALL[_chosen].name, 30, Ui.GOLD, true))
	var does := _left(Allies.calling(_chosen).does, 20, GREY)
	var level := _left(Allies.describe_level(_chosen) if Allies.is_recruited(_chosen) else "Level %d" % Allies.level(_chosen), 20, Ui.GOLD)
	var able := _left(Allies.describe(_chosen), 20)
	for l: Label in [does, level, able]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(l)
	var why := Allies.why_not_join(_chosen)
	var button: Button
	if _chosen in Game.company:
		why = ""
		button = _button("join", "Stay here", _leave_behind, 400)
	elif Allies.is_recruited(_chosen):
		button = _button("join", "Come with me", _take_along, 400)
	elif Allies.quest_first(_chosen) != "":
		button = _button("join", "Fight beside him first", _recruit, 400)
	else:
		button = _button("join", "Recruit  (%s)" % Money.text(Allies.HIRE_COST), _recruit, 400)
	button.disabled = why != ""
	column.add_child(button)
	var reason := _left(why, 18, GREY)
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(reason)


func _choose(id: String) -> void:
	_chosen = id
	_said.text = _room_left()
	refresh("card_" + id)


func _recruit() -> void:
	if Allies.recruit(_chosen):
		Sfx.play("coin")
	_said.text = _room_left()
	refresh("join")


func _take_along() -> void:
	Allies.take_along(_chosen)
	_said.text = _room_left()
	refresh("join")


func _leave_behind() -> void:
	Allies.leave_behind(_chosen)
	_said.text = _room_left()
	refresh("join")
