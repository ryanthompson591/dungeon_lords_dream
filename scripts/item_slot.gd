class_name ItemSlot
extends Control
## One square of a StashGrid. Drag what is in it to another slot. Shift-click, double-click or Enter sends it across
## to the other side, and right-click sends one. Where the grid says one_click, any click sends one, and nothing is dragged.

const SIZE := 54.0
const PLACED := Color("2a2438")

var grid: StashGrid
var index := 0
var hint := "" # Said in the slot while it is empty.
var _hovered := false


func _init() -> void:
	custom_minimum_size = Vector2.ONE * SIZE
	focus_mode = FOCUS_ALL
	mouse_entered.connect(_look.bind(true))
	mouse_exited.connect(_look.bind(false))
	focus_entered.connect(_on_focus)
	focus_exited.connect(queue_redraw)


func item() -> Dictionary:
	return grid.stash.slots[index]


func _look(here: bool) -> void:
	_hovered = here
	if here:
		grid.looked_at.emit(self)
	queue_redraw()


func _on_focus() -> void:
	grid.looked_at.emit(self)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_send(1)
		elif event.button_index == MOUSE_BUTTON_LEFT and grid.one_click:
			_send(9999 if event.shift_pressed else 1)
		elif event.button_index == MOUSE_BUTTON_LEFT and (event.shift_pressed or event.double_click):
			_send(9999)
	elif event.is_action_pressed("ui_accept"):
		_send(1 if grid.one_click else 9999)


func _send(n: int) -> void:
	accept_event()
	if not item().is_empty():
		grid.sent.emit(index, n)


func _get_drag_data(_at: Vector2) -> Variant:
	var it := item()
	if it.is_empty() or grid.one_click or Input.is_key_pressed(KEY_SHIFT):
		return null
	var held := TextureRect.new()
	held.texture = Items.picture(it.id)
	held.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	held.size = Vector2.ONE * SIZE
	held.position = -held.size / 2
	var middle := Control.new()
	middle.add_child(held)
	set_drag_preview(middle)
	return {"slot": self}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("slot") is ItemSlot


func _drop_data(_at: Vector2, data: Variant) -> void:
	if data.slot != self:
		grid.dropped.emit(data.slot, index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN or what == NOTIFICATION_DRAG_END:
		queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var it := item()
	draw_rect(box, Ui.INK)
	draw_rect(box.grow(-2), Color("443b63") if _hovered else PLACED)
	draw_line(Vector2(2, 2), Vector2(size.x - 2, 2), Color("14111d"), 2.0)
	draw_line(Vector2(2, 2), Vector2(2, size.y - 2), Color("14111d"), 2.0)
	if has_focus():
		draw_rect(box.grow(-1), Ui.GOLD, false, 2.0)
	var font := get_theme_default_font()
	if it.is_empty():
		if hint != "":
			draw_string(font, Vector2(0, size.y / 2 + 5), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color("6b628a"))
		return
	var held: Variant = get_viewport().gui_get_drag_data() if get_viewport().gui_is_dragging() else null
	var lifted: bool = held is Dictionary and held.get("slot") == self
	draw_texture_rect(Items.picture(it.id), box.grow(-5), false, Color(1, 1, 1, 0.3 if lifted else 1.0))
	if grid.tag.is_valid():
		var tag: Array = grid.tag.call(it)
		draw_string_outline(font, Vector2(5, size.y - 6), tag[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, Ui.INK)
		draw_string(font, Vector2(5, size.y - 6), tag[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tag[1])
	if it.n > 1:
		if grid.tag.is_valid(): # The price is at the bottom.
			_write(font, Vector2(5, 19), "x%d" % it.n, Ui.PARCHMENT, 18, HORIZONTAL_ALIGNMENT_LEFT)
		else:
			_write(font, Vector2(0, size.y - 6), str(it.n), Ui.PARCHMENT, 18)
	if it.plus > 0:
		_write(font, Vector2(0, 17), "+%d" % it.plus, Color("9fd0ff"), 16)


func _write(font: Font, at: Vector2, words: String, color: Color, tall: int, side := HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	draw_string_outline(font, at, words, side, size.x - 5, tall, 6, Ui.INK)
	draw_string(font, at, words, side, size.x - 5, tall, color)
