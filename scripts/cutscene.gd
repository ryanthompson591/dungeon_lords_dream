extends Control
## A comic told panel by panel. scenes/intro.tscn opens a new game, scenes/burning_intro.tscn leads to the
## burning town, scenes/rescue.tscn follows its boss, in scenes/lord.tscn a lord visits, in
## scenes/edric.tscn a smith does, and scenes/act_2.tscn and scenes/drums.tscn open the second act.
## cutscene.json in the comic's folder holds the pages: which pictures, where they go on
## a 1920x1080 canvas, how long each panel stays up, and any music that begins with it.

@export_dir var folder := "res://assets/intro"
@export var music := "title"
@export var next := "new_game" ## What Game does once it is over.
@export var words_below := false ## The comic has words at the foot of its page, so the hint goes in a corner instead.

const FADE := 0.6
const TEXT_DELAY := 0.35 # Between a panel and its first balloon, and between balloons.
const TEXT_FADE := 0.3
const HINT_SECONDS := 6.0

var _pages: Array
var _page := 0
var _panel := -1 # The newest panel showing on this page.
var _hold := 0.0 # Seconds until the next panel comes by itself.
var _done := false

var _background := ColorRect.new()
var _canvas := Control.new() # Scaled to fit the window.
var _panels := Control.new()
var _texts := Control.new() # Balloons go over every panel.
var _hint: Label
var _reveal: Tween
var _turn: Tween


func _ready() -> void:
	Music.play(music)
	var script: Dictionary = (load(folder.path_join("cutscene.json")) as JSON).data
	_pages = script.pages
	_canvas.size = Vector2(script.canvas.width, script.canvas.height)
	_background.set_anchors_preset(PRESET_FULL_RECT)
	for c: Control in [self, _background, _canvas, _panels, _texts]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_background)
	add_child(_canvas)
	_canvas.add_child(_panels)
	_canvas.add_child(_texts)
	_canvas.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hint = Ui.label("Next: Space, click or gamepad A      Skip: Esc or Start", 18)
	add_child(Ui.pin(_hint, PRESET_TOP_RIGHT if words_below else PRESET_CENTER_BOTTOM, 24))
	var fade := _hint.create_tween()
	fade.tween_interval(HINT_SECONDS)
	fade.tween_property(_hint, "modulate:a", 0.0, 1.0)
	resized.connect(_fit)
	_fit()
	_background.color = Color(_pages[0].background)
	_show_panel()


func _process(delta: float) -> void:
	# Reading time starts once the panel and its balloons are all there.
	if _done or Game.is_changing() or _is_running(_reveal) or _is_running(_turn):
		return
	_hold -= delta
	if _hold <= 0.0:
		_next()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_finish()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		if _done or Game.is_changing() or _is_running(_turn):
			return
		if _is_running(_reveal):
			_reveal.custom_step(60.0) # Show the rest of this panel at once.
		else:
			_next()


func _next() -> void:
	if _panel + 1 < _pages[_page].panels.size():
		_show_panel()
	elif _page + 1 < _pages.size():
		_turn_page()
	else:
		_finish()


func _show_panel() -> void:
	_panel += 1
	var panel: Dictionary = _pages[_page].panels[_panel]
	_hold = panel.suggested_hold_ms / 1000.0
	if panel.has("music"):
		Music.play(panel.music)
	_reveal = create_tween()
	_reveal.tween_property(_picture(panel, _panels), "modulate:a", 1.0, FADE)
	for text: Dictionary in panel.texts:
		_reveal.tween_interval(TEXT_DELAY)
		_reveal.tween_property(_picture(text, _texts), "modulate:a", 1.0, TEXT_FADE)


func _turn_page() -> void:
	_turn = create_tween()
	_turn.tween_property(_canvas, "modulate:a", 0.0, FADE)
	_turn.parallel().tween_property(_background, "color", Color(_pages[_page + 1].background), FADE)
	_turn.tween_callback(func() -> void:
		for picture in _panels.get_children() + _texts.get_children():
			picture.queue_free()
		_canvas.modulate.a = 1.0
		_page += 1
		_panel = -1
		_show_panel())


## A new game only replaces the old save here, so quitting during the intro keeps it.
func _finish() -> void:
	if _done or Game.is_changing():
		return
	_done = true
	Game.call(next)


## Adds one of the comic's pictures, invisible until it is faded in.
func _picture(entry: Dictionary, layer: Control) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load(folder.path_join(entry.image))
	picture.position = Vector2(entry.x, entry.y)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.modulate.a = 0.0
	layer.add_child(picture)
	return picture


func _fit() -> void:
	var fit := minf(size.x / _canvas.size.x, size.y / _canvas.size.y)
	_canvas.scale = Vector2(fit, fit)
	_canvas.position = (size - _canvas.size * fit) / 2.0


func _is_running(tween: Tween) -> bool:
	return tween != null and tween.is_running()
