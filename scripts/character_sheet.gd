class_name CharacterSheet
extends ColorRect
## The hero's stats, with a page for his gear and one for his skills. Drag an item from his pack to where he wears it,
## or double-click it. Click a skill to spend a point on it. Pauses the game while open.

const TIP := "Drag something to a slot above to wear it, or double-click it."

var _stats := Ui.label("", 19)
var _gear := VBoxContainer.new()
var _worn := StashGrid.new(Stash.new(Items.SLOTS.size()), Items.SLOTS.size()) # A copy of what he wears, in the order of Items.SLOTS.
var _pack: PackView
var _said := Ui.label("", 19)
var _refused: ItemSlot # As in StashPanel.
var _skills := VBoxContainer.new()
var _pages := {} # Page name -> what scrolls it.
var _tabs := {}
var _page := "Gear"
var _points := Ui.label("", 21, Ui.GOLD)
var _model: Node3D


func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := Ui.panel()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	panel.add_child(rows)
	rows.add_child(Ui.label("The Dreamer", 40, Ui.PARCHMENT, true))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	rows.add_child(columns)
	columns.add_child(_portrait())
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stats.custom_minimum_size = Vector2(250, 0)
	columns.add_child(_stats)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	columns.add_child(side)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	side.add_child(tabs)
	_tabs = Ui.choices(tabs, {"Gear": "Gear", "Skills": "Skills and spells"}, show_page, 180)
	tabs.add_child(_points)
	for page: Array in [["Gear", _gear], ["Skills", _skills]]:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(600, 440)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		page[1].size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.add_child(page[1])
		side.add_child(scroll)
		_pages[page[0]] = scroll
	rows.add_child(Ui.button("Close  (C)", close))
	_fill_gear_page()


func open(page := "Gear") -> void:
	refresh()
	visible = true
	get_tree().paused = true
	show_page(page)


func show_page(page: String) -> void:
	_page = page
	for p: String in _pages:
		_pages[p].visible = p == page
	Ui.show_choice(_tabs, page)
	if page == "Gear":
		_pack.grid.slots[0].grab_focus()
		_said.text = TIP
	else:
		_pages[page].find_children("*", "Button", true, false)[0].grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("skills") and _page != "Skills" or event.is_action_pressed("sheet") and not event is InputEventJoypadButton and _page != "Gear":
		show_page("Skills" if _page == "Gear" else "Gear")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tool_next") or event.is_action_pressed("tool_prev"):
		show_page("Skills" if _page == "Gear" else "Gear")
		get_viewport().set_input_as_handled()
	elif (event.is_action_pressed("skills") or event.is_action_pressed("sheet") or event.is_action_pressed("pause")):
		close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var weapon := Game.item("weapon")
	var lines := ["Level %d" % Game.level, "Experience: %d of %d" % [Game.xp, Game.xp_needed()], "Hitpoints: %d" % Game.max_hitpoints(), "Mana: %d" % Game.max_mana(), "Damage: %d" % Game.weapon_damage(), "Reach: %.1f m" % weapon.reach]
	lines.append("Shield blocks: %d a day" % Game.guard())
	lines.append("Armor stops: %d%%" % roundi(Game.protection() * 100))
	for id: String in Potions.ALL:
		if id == "potion" or Game.potion_count(id) > 0:
			lines.append("%ss: %d" % [Potions.ALL[id].name, Game.potion_count(id)])
	lines.append("")
	lines.append("Day %d" % Game.day)
	lines.append("Money: %s" % Money.short(Game.money))
	lines.append("%s: %d" % [Game.REVERIE, Game.reverie])
	lines.append("%s a night: %d" % [Game.REVERIE, Game.nightly_reverie()])
	lines.append("Monsters slain: %d" % Game.slain)
	lines.append("Bosses beaten: %d of 3" % Game.bosses_beaten.size())
	lines.append("Deaths: %d" % Game.deaths)
	_stats.text = "\n".join(lines)
	var slots := Items.SLOTS.keys()
	for i in slots.size():
		_worn.stash.slots[i] = Game.worn[slots[i]]
	_worn.refresh()
	_pack.refresh()
	HeroGear.dress(_model)
	_refresh_skills()


# --- Gear --------------------------------------------------------------------

func _fill_gear_page() -> void:
	_gear.add_theme_constant_override("separation", 10)
	_gear.add_child(Ui.label("Wearing", 23, Ui.GOLD, true))
	var slots := Items.SLOTS.keys()
	for i in slots.size():
		_worn.slots[i].hint = Items.SLOTS[slots[i]]
	_worn.add_theme_constant_override("h_separation", 18)
	_gear.add_child(_worn)
	_pack = PackView.new()
	_gear.add_child(_pack)
	_said.custom_minimum_size = Vector2(560, 52)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear.add_child(_said)
	for grid: StashGrid in [_worn, _pack.grid]:
		grid.dropped.connect(_on_dropped.bind(grid))
		grid.sent.connect(_on_sent.bind(grid))
		grid.looked_at.connect(_describe)


func _on_dropped(from: ItemSlot, to: int, grid: StashGrid) -> void:
	var worn_slots := Items.SLOTS.keys()
	var why := ""
	if from.grid == grid:
		if grid == _pack.grid:
			Game.pack.move(from.index, Game.pack, to, 9999)
	elif grid == _pack.grid:
		why = Game.take_off(worn_slots[from.index], to)
	elif not Items.is_gear(from.item().id) or Items.ALL[from.item().id].slot != worn_slots[to]:
		why = "That doesn't go there."
	else:
		why = Game.wear(from.index)
	_changed(why, grid.slots[to])


func _on_sent(i: int, _n: int, grid: StashGrid) -> void:
	_changed(Game.take_off(Items.SLOTS.keys()[i]) if grid == _worn else Game.wear(i), grid.slots[i])


func _changed(why: String, at: ItemSlot) -> void:
	refresh()
	if why == "":
		Sfx.play("equip")
		_describe(at)
	else:
		Sfx.play("deny")
		_said.text = why
		_refused = at


func _describe(slot: ItemSlot) -> void:
	if slot == _refused:
		_refused = null
		return
	_said.text = TIP if slot.item().is_empty() else StashPanel.about(slot.item())


# --- Skills ------------------------------------------------------------------

func _refresh_skills() -> void:
	var n := Game.skill_points()
	_points.text = "%d point%s to spend" % [n, "" if n == 1 else "s"]
	for c in _skills.get_children():
		_skills.remove_child(c)
		c.queue_free()
	for spells: bool in [false, true]:
		var title := Ui.label("Spells" if spells else "Skills", 24, Ui.GOLD, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_skills.add_child(title)
		for id: String in Skills.ALL:
			if Skills.is_spell(id) == spells:
				_skills.add_child(_skill_row(id))


func _skill_row(id: String) -> Control:
	var it: Dictionary = Skills.ALL[id]
	var now := Game.skill(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(SkillIcon.of(id, 56, now > 0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var facts: Array[String] = [Skills.key_name(id) if id != "block" else "Right mouse"]
	if it.has("mana"):
		facts.append("%d mana" % it.mana)
	if now > 0:
		facts.append("rank %d of %d" % [now, Skills.MOST_RANK])
	words.add_child(_line("%s   (%s)" % [it.name, ", ".join(facts)], 21, Ui.PARCHMENT if now > 0 else Color("9a93b5")))
	if now > 0:
		words.add_child(_line(it.does[now - 1], 17, Ui.PARCHMENT))
	elif it.has("start"):
		words.add_child(_line(it.start, 17, Color("9a93b5")))
	if now < Skills.MOST_RANK:
		words.add_child(_line("Next: " + it.does[now], 17, Color("9a93b5")))
	var why := Skills.why_not(id, Game.level, Game.skills)
	var b := Ui.button(("Improve" if now > 0 else "Learn") if why == "" else why, _learn.bind(id))
	b.set_meta("skill", id)
	b.custom_minimum_size.x = 150
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 17)
	b.disabled = why != ""
	b.add_theme_stylebox_override("disabled", Ui.box(Color("1c1826"), Color("3a3450")))
	b.add_theme_color_override("font_disabled_color", Color("9a93b5"))
	if why == "":
		b.add_theme_stylebox_override("normal", Ui.box(Color("443b63"), Ui.GOLD))
	row.add_child(b)
	return row


func _line(text: String, size_: int, tint: Color) -> Label:
	var l := Ui.label(text, size_, tint)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _learn(id: String) -> void:
	if not Game.learn(id):
		return
	Sfx.play("learn")
	refresh()
	for b: Button in _skills.find_children("*", "Button", true, false):
		if b.get_meta("skill") == id:
			b.grab_focus()


func _portrait() -> Control:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(250, 420)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	frame.add_child(view)
	_model = load("res://assets/characters/dreamer.glb").instantiate()
	view.add_child(_model)
	var anim: AnimationPlayer = _model.find_child("AnimationPlayer", true, false)
	Fx.loop(anim, ["Idle"])
	anim.play("Idle")
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.7, 0.5, 0)
	view.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b9b4e0")
	env.environment.ambient_light_energy = 0.4
	view.add_child(env)
	var camera := Camera3D.new()
	camera.fov = 32
	view.add_child(camera)
	camera.look_at_from_position(Vector3(1.4, 1.9, 5.6), Vector3(0, 1.1, 0))
	return frame
