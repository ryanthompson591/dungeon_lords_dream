class_name CharacterSheet
extends ColorRect
## The hero's stats and gear. Click an item to wear it. Pauses the game while open.

var _stats := Ui.label("", 23)
var _gear := VBoxContainer.new()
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
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_gear.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_gear)
	columns.add_child(scroll)
	rows.add_child(Ui.button("Close  (C)", close))


func open() -> void:
	refresh()
	visible = true
	get_tree().paused = true
	_gear.find_children("*", "Button", true, false)[0].grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("sheet") or event.is_action_pressed("pause")):
		close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var weapon := Game.item("weapon")
	var lines := ["Level %d" % Game.level, "Experience: %d of %d" % [Game.xp, Game.xp_needed()], "Hitpoints: %d" % Game.max_hitpoints(), "Damage: %d" % Game.weapon_damage(), "Reach: %.1f m" % weapon.reach]
	lines.append("Shield blocks: %d per crawl" % Game.guard())
	lines.append("Armor stops: %d%%" % roundi(Game.item("armor").get("protection", 0.0) * 100))
	lines.append("Potions: %d of %d" % [Game.potions, Game.MOST_POTIONS])
	lines.append("")
	lines.append("Day %d" % Game.day)
	lines.append("Gold: %d" % Game.gold)
	lines.append("%s: %d" % [Game.REVERIE, Game.reverie])
	lines.append("%s a night: %d" % [Game.REVERIE, Game.nightly_reverie()])
	lines.append("Monsters slain: %d" % Game.slain)
	lines.append("Bosses beaten: %d of 3" % Game.bosses_beaten.size())
	lines.append("Deaths: %d" % Game.deaths)
	_stats.text = "\n".join(lines)
	for c in _gear.get_children():
		_gear.remove_child(c)
		c.queue_free()
	for slot: String in Items.SLOTS:
		var title := Ui.label(Items.SLOTS[slot], 24, Ui.GOLD, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_gear.add_child(title)
		var owned := Game.gear.filter(func(id: String): return Items.ALL[id].slot == slot)
		if owned.is_empty():
			var none := Ui.label("Nothing yet", 19, Color("9a93b5"))
			none.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_gear.add_child(none)
		for id: String in owned:
			var worn: bool = Game.equipped[slot] == id
			var extra: int = Game.sharpened.get(id, 0)
			var text := "%s%s%s\n%s" % ["Wearing:  " if worn else "", Items.ALL[id].name, "  +%d" % (extra * Game.SHARPEN_DAMAGE) if extra else "", Items.describe(id)]
			var b := Ui.button(text, _wear.bind(id))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 19)
			if worn:
				b.add_theme_stylebox_override("normal", Ui.box(Color("443b63"), Ui.GOLD))
			_gear.add_child(b)
	HeroGear.dress(_model)


func _wear(id: String) -> void:
	Game.equip(id)
	Sfx.play("place", -4)
	refresh()
	for b: Button in _gear.find_children("*", "Button", true, false):
		if Items.ALL[id].name in b.text:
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
