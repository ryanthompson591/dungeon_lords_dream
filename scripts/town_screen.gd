class_name TownScreen
extends ColorRect
## Managing the town: who lives here and what they do, what the town earns, and what it can learn.
## Pauses the game while open.

signal learned(tech: String)

const TAB_SIZE := Vector2(1040, 500)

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
	for tab: String in ["Residents", "Learning"]:
		var b := Ui.button(tab, show_tab.bind(tab))
		b.toggle_mode = true
		b.custom_minimum_size.x = 150
		top.add_child(b)
		tabs[tab] = b
	var close_button := Ui.button("Close (T)", close)
	close_button.custom_minimum_size.x = 130
	top.add_child(close_button)
	_pages = {"Residents": _residents_page(), "Learning": _learning_page()}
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
	_note.text = ""
	for tab: String in _pages:
		_pages[tab].visible = tab == which


func refresh() -> void:
	var town: TownLayout = Game.town
	var room := town.places().size()
	_title.text = "The town     %d %s     %d gold" % [town.people.size(), "resident" if town.people.size() == 1 else "residents", Game.gold]
	for job: String in _job_icons:
		var count := town.people_with(job).size()
		_job_icons[job].text = str(count)
		_job_icons[job].add_theme_color_override("font_color", Ui.GOLD if count > 0 else Color("7d7596"))
	var lines := ["Room for %d more" % maxi(room - town.people.size(), 0), "Earns %d gold a day" % town.income()]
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
		_jobs.add_child(_job_card(job))
	_facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.add_child(_facts)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 330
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


# --- Learning ----------------------------------------------------------------

func _learning_page() -> Control:
	var page := VBoxContainer.new()
	page.add_child(_note)
	_tree.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(_tree)
	_tree.draw.connect(_draw_links)
	var column := 0
	for branch: String in TownTech.BRANCHES:
		var head := Ui.label(branch, 26, Ui.PARCHMENT, true)
		head.position = Vector2(column * 350, 0)
		head.size.x = 320
		_tree.add_child(head)
		var row := 0
		for id: String in TownTech.BRANCHES[branch]:
			var b := Ui.button("", _learn.bind(id))
			b.position = Vector2(column * 350, 44 + row * 142)
			b.custom_minimum_size = Vector2(320, 112)
			b.add_theme_font_size_override("font_size", 18)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_tree.add_child(b)
			tech_buttons[id] = b
			row += 1
		column += 1
	return page


func _show_tech(id: String, town: TownLayout) -> void:
	var tech: Dictionary = TownTech.ALL[id]
	var why := TownTech.why_not(id, town, Game.gold)
	var known := town.knows(id)
	var b: Button = tech_buttons[id]
	b.text = "%s\n%s\n%s" % [tech.name, tech.does, "Learned" if known else "%d gold, %d residents" % [tech.cost, tech.people]]
	var edge := Color("6fb56a") if known else (Ui.GOLD if why == "" else Color("4d4468"))
	b.add_theme_stylebox_override("normal", Ui.box(Color("26392e") if known else Color("2c2740"), edge))
	b.add_theme_color_override("font_color", Ui.PARCHMENT if known or why == "" else Color("8f88a8"))


func _learn(id: String) -> void:
	var why := TownTech.why_not(id, Game.town, Game.gold)
	_note.text = why
	if why != "":
		Sfx.play("deny")
		return
	Game.gold -= TownTech.ALL[id].cost
	Game.town.learned[id] = true
	Game.save_game()
	Music.sting("built")
	learned.emit(id)
	refresh()


func _draw_links() -> void:
	for id: String in tech_buttons:
		var first := TownTech.before(id)
		if first != "":
			var from: Button = tech_buttons[first]
			var x := from.position.x + from.size.x / 2
			_tree.draw_line(Vector2(x, from.position.y + from.size.y), Vector2(x, tech_buttons[id].position.y), Color("6fb56a") if Game.town.knows(first) else Color("4d4468"), 5.0)
