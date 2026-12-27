class_name Ui
## Small helpers so every screen shares one look.

const PARCHMENT := Color("f2e3c2")
const GOLD := Color("ffcf4a")
const REVERIE := Color("c9a2ff")
const INK := Color("1c1826")
const TITLE_FONT := preload("res://assets/fonts/MedievalSharp.ttf")
const CONTROLS := """Move: WASD, arrows or left stick
Run: hold Shift, or press the right stick
Attack: left click, J or gamepad X
Dodge: Space, K or gamepad A
Block: hold right mouse, L or gamepad LT
Whirling cut: F or gamepad B
Spells: 1 to 4, or gamepad RB (RT switches)
Interact: E or gamepad Y     Leave a cleared dungeon: L
Potion: Q or gamepad LB     Mana potion: R
Character: C or gamepad Back     Skills: P
In town: build B, dungeon G, valley V"""


## The keyboard key for an action, to name in a prompt. The keys themselves are set in project.godot.
static func key(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode)
	return ""


static func label(text: String, size := 22, color := PARCHMENT, fancy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	if fancy:
		l.add_theme_font_override("font", TITLE_FONT)
	return l


static func box(fill: Color, border: Color, width := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(12)
	return s


static func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(230, 0)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", PARCHMENT)
	b.add_theme_stylebox_override("normal", box(Color("2c2740e6"), Color("6b5f8a")))
	b.add_theme_stylebox_override("hover", box(Color("443b63"), GOLD))
	b.add_theme_stylebox_override("pressed", box(Color("5a4e82"), GOLD))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 3))
	b.pressed.connect(Sfx.play.bind("click"))
	b.pressed.connect(action)
	return b


## A labelled volume slider for one of the audio buses.
static func volume(text: String, bus: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var name_ := label(text, 22)
	name_.custom_minimum_size.x = 90
	row.add_child(name_)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Music.volume(bus)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(Music.set_volume.bind(bus))
	row.add_child(slider)
	return row


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color("1c1826d9"), Color("6b5f8a")))
	return p


## A row of buttons where one is chosen at a time. Returns the buttons by key.
static func choices(row: Container, options: Dictionary, choose: Callable, width := 120) -> Dictionary:
	var out := {}
	for key in options:
		var b := button(options[key], choose.bind(key))
		b.custom_minimum_size.x = width
		b.add_theme_font_size_override("font_size", 19)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
		out[key] = b
	return out


static func show_choice(buttons: Dictionary, chosen) -> void:
	for key in buttons:
		buttons[key].button_pressed = key == chosen


## Pins a control to a screen edge or corner and lets it grow away from that edge.
static func pin(c: Control, preset: Control.LayoutPreset, margin := 20) -> Control:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH if c.anchor_left == 0.5 else (Control.GROW_DIRECTION_BEGIN if c.anchor_left == 1.0 else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BOTH if c.anchor_top == 0.5 else (Control.GROW_DIRECTION_BEGIN if c.anchor_top == 1.0 else Control.GROW_DIRECTION_END)
	return c
