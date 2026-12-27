class_name TownScreen
extends ColorRect
## Managing the town: who lives here and what they do, what the town earns, and what it can learn.
## Pauses the game while open.

signal learned(tech: String)

const TAB_SIZE := Vector2(1170, 500)
const STEP := Vector2(236, 90) # From one step of the tree to the next.
const CARD := Vector2(202, 76)

var tabs := {} # Name -> Button
var tech_buttons := {} # Key of TownTech.ALL -> Button

var _title := Ui.label("", 34, Ui.PARCHMENT, true)
var _pages := {}
var _jobs := GridContainer.new()
var _facts := Ui.label("", 20)
var _people := VBoxContainer.new()
var _tree := Control.new()
var _note := Ui.label("", 20, Color("ffb3a8"))
var _job_icons := {}
var _tech_states := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := Ui.panel()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	rows.add_child(top)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(_title)
	for tab: String in ["Residents", "Tech tree"]:
		var b := Ui.button(tab, show_tab.bind(tab))
		b.toggle_mode = true
		b.custom_minimum_size.x = 150
		top.add_child(b)
		tabs[tab] = b
	var close_button := Ui.button("Close (T)", close)
	close_button.custom_minimum_size.x = 130
	top.add_child(close_button)
	_pages = {"Residents": _residents_page(), "Tech tree": _learning_page()}
	for page: Control in _pages.values():
		page.custom_minimum_size = TAB_SIZE
		rows.add_child(page)


func open() -> void:
	refresh()
	visible = true
	get_tree().paused = true
	show_tab("Residents")


func close() -> void:
	visible = false
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("town_screen") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func show_tab(which: String) -> void:
	Ui.show_choice(tabs, which)
	tabs[which].grab_focus()
	_say("Buildings unlock by themselves as the town grows and the story goes on. Lessons cost money.", Ui.PARCHMENT)
	for tab: String in _pages:
		_pages[tab].visible = tab == which


func refresh() -> void:
	var town: TownLayout = Game.town
	var room := town.places().size()
	_title.text = "The town     %d %s     %s" % [town.people.size(), "resident" if town.people.size() == 1 else "residents", Money.short(Game.money)]
	for job: String in _job_icons:
		var count := town.people.filter(func(p: Dictionary): return Townsfolk.trade(p.job) == job).size()
		_job_icons[job].text = str(count)
		_job_icons[job].add_theme_color_override("font_color", Ui.GOLD if count > 0 else Color("7d7596"))
	var lines := ["Room for %d more" % maxi(room - town.people.size(), 0), "Earns %s a day" % Money.text(town.income()), "%d work a day" % town.work_a_day()]
	for w: Dictionary in town.works:
		lines.append("%s ready in %s" % [TownLayout.BUILDINGS[TownLayout.kind_of(w.key)].name, TownLayout.days(town.days_left(w.key))])
	if town.cost_of("guild") < TownLayout.BUILDINGS.guild.cost:
		lines.append("Building costs %d%% less" % roundi(100 - 100.0 * town.cost_of("guild") / TownLayout.BUILDINGS.guild.cost))
	_facts.text = "      ".join(lines) + ("\nBuild cottages, an inn or a guild for more people to come." if room <= town.people.size() else "\nNew people arrive each night.")
	for c in _people.get_children():
		c.queue_free()
	for p: Dictionary in town.people:
		var home: String = TownLayout.BUILDINGS[TownLayout.kind_of(p.home)].name
		var line := Ui.label("%s, %s   (%s)" % [p.name, Townsfolk.JOBS[p.job].one, home.to_lower()], 19)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_people.add_child(line)
	if town.people.is_empty():
		_people.add_child(Ui.label("Nobody lives here yet.", 19))
	for id: String in tech_buttons:
		_show_tech(id, town)
	_tree.queue_redraw()


# --- Residents ---------------------------------------------------------------

func _residents_page() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 24)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	page.add_child(left)
	_jobs.columns = 2
	_jobs.add_theme_constant_override("h_separation", 12)
	_jobs.add_theme_constant_override("v_separation", 10)
	left.add_child(_jobs)
	for job: String in Townsfolk.JOBS:
		if Townsfolk.trade(job) == job:
			_jobs.add_child(_job_card(job))
	_facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_facts)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 400
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = FOCUS_ALL
	_people.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_people)
	page.add_child(scroll)
	return page


func _job_card(job: String) -> Control:
	var info: Dictionary = Townsfolk.JOBS[job]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Ui.box(Color("2c2740"), Color("4d4468")))
	card.custom_minimum_size = Vector2(320, 118)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	row.add_child(ModelIcon.of_person({"id": _jobs.get_child_count() + 1, "job": job, "model": info.models[0]}, 84))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var head := HBoxContainer.new()
	words.add_child(head)
	var name_ := Ui.label(info.name, 23, Ui.PARCHMENT, true)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(name_)
	_job_icons[job] = Ui.label("0", 30, Ui.GOLD, true)
	head.add_child(_job_icons[job])
	var does := Ui.label(info.does, 17, Color("c9c4e8"))
	does.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	does.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(does)
	return card


# --- Tech tree ---------------------------------------------------------------

func _learning_page() -> Control:
	var page := VBoxContainer.new()
	_note.custom_minimum_size.y = 34
	page.add_child(_note)
	_tree.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(_tree)
	_tree.draw.connect(_draw_links)
	for id: String in TownTech.ALL:
		var b := Ui.button("", _learn.bind(id))
		b.position = Vector2(TownTech.ALL[id].at) * STEP + Vector2(6, 4)
		b.custom_minimum_size = CARD
		b.mouse_entered.connect(_explain.bind(id))
		b.focus_entered.connect(_explain.bind(id))
		_tree.add_child(b)
		tech_buttons[id] = b
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(row)
		if TownTech.is_building(id):
			row.add_child(ModelIcon.of_building(id, 60))
		var words := VBoxContainer.new()
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -2)
		words.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(words)
		words.add_child(Ui.label(TownTech.name_of(id).replace("Adventurers guild", "Guild"), 20))
		_tech_states[id] = Ui.label("", 16)
		words.add_child(_tech_states[id])
	return page


func _show_tech(id: String, town: TownLayout) -> void:
	var step: Dictionary = TownTech.ALL[id]
	var building := TownTech.is_building(id)
	var has := TownTech.has(id, town)
	var ready := has or (not building and TownTech.why_not(id, town, Game.money) == "")
	var state: String = "Locked" if step.has("waits_for") else "%d residents" % step.people
	if has:
		state = ("Built" if town.has_any(id) else "Unlocked") if building else "Learned"
	elif not building:
		state = "%s, %s" % [Money.short(step.cost), state]
	_tech_states[id].text = state
	_tech_states[id].add_theme_color_override("font_color", Color("8fd08a") if has else Ui.GOLD)
	var b: Button = tech_buttons[id]
	b.add_theme_stylebox_override("normal", Ui.box(Color("26392e") if has else Color("2c2740"), Color("6fb56a") if has else (Ui.GOLD if ready else Color("4d4468"))))
	b.get_child(0).modulate = Color.WHITE if ready else Color(1, 1, 1, 0.55)


## Says what a step gives and what it still needs, above the tree.
func _explain(id: String) -> void:
	var town: TownLayout = Game.town
	var text := "%s: %s" % [TownTech.name_of(id), TownTech.what_it_does(id)]
	if not TownTech.has(id, town):
		text += "   " + (TownTech.missing(id, town) if TownTech.is_building(id) else TownTech.why_not(id, town, Game.money))
	_say(text, Ui.PARCHMENT)


func _say(text: String, color: Color) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", color)


func _learn(id: String) -> void:
	if TownTech.is_building(id):
		_say("%s is ready to build. Close this and press B." % TownTech.name_of(id) if TownTech.has(id, Game.town) else TownTech.missing(id, Game.town), Ui.PARCHMENT)
		return
	var why := TownTech.why_not(id, Game.town, Game.money)
	if why != "":
		_say(why, Color("ffb3a8"))
		Sfx.play("deny")
		return
	Game.money -= TownTech.ALL[id].cost
	Game.town.learned[id] = true
	Game.save_game()
	Music.sting("built")
	learned.emit(id)
	refresh()
	_explain(id)


func _draw_links() -> void:
	for id: String in tech_buttons:
		var first: String = TownTech.ALL[id].after
		if first == "":
			continue
		var from: Vector2 = tech_buttons[first].position + Vector2(CARD.x, CARD.y / 2)
		var to: Vector2 = tech_buttons[id].position + Vector2(0, CARD.y / 2)
		var bend := from.x + (STEP.x - CARD.x) / 2
		_tree.draw_polyline(PackedVector2Array([from, Vector2(bend, from.y), Vector2(bend, to.y), to]), Color("6fb56a") if TownTech.is_done(first, Game.town) else Color("4d4468"), 4.0)
