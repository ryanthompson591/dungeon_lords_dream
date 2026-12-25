class_name GuildPanel
extends TradePanel
## Where allies are recruited, chosen, trained and equipped. The rules and prices are in allies.gd.

const PICTURE := 104
const GREY := Color("b9b0d0")

var _chosen := ""
var _cards := HBoxContainer.new()
var _detail := HBoxContainer.new()


func _init() -> void:
	_title = "Allies"


func _ready() -> void:
	super()
	_cards.add_theme_constant_override("separation", 10)
	_body.add_child(_cards)
	_detail.custom_minimum_size = Vector2(1010, 282)
	_detail.add_theme_constant_override("separation", 24)
	_body.add_child(_detail)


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
	_gold.text = "%d gold" % Game.gold
	for card: Button in _cards.get_children():
		var id := card.name.trim_prefix("card_")
		card.button_pressed = id == _chosen
		(card.find_child("Status", true, false) as Label).text = _status(id)
	_clear(_detail)
	_detail.add_child(_about())
	_detail.add_child(_improvements())
	_select(keep)


func _status(id: String) -> String:
	if not Allies.is_in_town(id):
		return "Not in town yet"
	if not Allies.is_recruited(id):
		return "%d gold" % Allies.HIRE_COST
	if Allies.is_down(id):
		return "Hurt until you sleep"
	return "Comes with you" if id in Game.company else "Stays here"


func _card(id: String) -> Button:
	var who: Dictionary = Adventurers.ALL[id]
	var card := _button("card_" + id, "", _choose.bind(id), 245)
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
	for l: Label in [_left(who.name, 19, Ui.PARCHMENT), _left(Allies.calling(id).name, 18, Ui.GOLD), status]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(l)
	return card


func _left(text: String, size: int, color := Ui.PARCHMENT, fancy := false) -> Label:
	var l := Ui.label(text, size, color, fancy)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _about() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380
	column.add_theme_constant_override("separation", 8)
	column.add_child(_left(Adventurers.ALL[_chosen].name, 30, Ui.GOLD, true))
	var does := _left(Allies.calling(_chosen).does, 20, GREY)
	var able := _left(Allies.describe(_chosen), 21)
	for l: Label in [does, able]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(l)
	var why := Allies.why_not_join(_chosen)
	var button: Button
	if _chosen in Game.company:
		why = ""
		button = _button("join", "Stay here", _leave_behind, 380)
	elif Allies.is_recruited(_chosen):
		button = _button("join", "Come with me", _take_along, 380)
	else:
		button = _button("join", "Recruit  (%d gold)" % Allies.HIRE_COST, _recruit, 380)
	button.disabled = why != ""
	column.add_child(button)
	var reason := _left(why, 18, GREY)
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(reason)
	return column


## A row for each stat and each piece of gear.
func _improvements() -> Control:
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	for stat: String in Allies.STATS:
		var now := Allies._done(_chosen, stat)
		rows.add_child(_row(stat, "%s  %d/%d" % [Allies.STATS[stat].name, now, Allies.MOST_TRAINING], "Train: " + Allies.STATS[stat].does))
	for slot: String in ["weapon", "armor"]:
		var worn: String = Allies.weapon(_chosen).name if slot == "weapon" else Allies.ARMORS[Allies._done(_chosen, slot)].name
		var next := Allies.next_piece(_chosen, slot)
		var gain := ""
		if not next.is_empty():
			gain = "%s: stops %d%%" % [next.name, roundi(next.adds * 100)] if slot == "armor" else "%s: +%d %s" % [next.name, next.adds - Allies.weapon(_chosen).adds, "healed" if Adventurers.ALL[_chosen].ally == "healer" else "damage"]
		rows.add_child(_row(slot, worn, gain))
	return rows


func _row(what: String, now: String, gain: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name_ := _left(now, 20)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_)
	var needs := Allies.level_for(_chosen, what)
	var text := "As good as it gets"
	if needs > 0:
		text = "%s   (%s)" % [gain, "level %d" % needs if Game.level < needs else "%d gold" % Allies.cost(_chosen, what)]
	var b := _button("improve_" + what, text, _improve.bind(what), 390)
	b.disabled = not Allies.can_improve(_chosen, what)
	row.add_child(b)
	return row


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


func _improve(what: String) -> void:
	if Allies.improve(_chosen, what):
		Sfx.play("learn" if Allies.STATS.has(what) else "equip")
	refresh("improve_" + what)
