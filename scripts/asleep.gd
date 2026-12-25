extends Control
## The hero has fallen asleep in his own bed: the player chooses the dungeon's dream or the burning town.


func _ready() -> void:
	Music.play("dream")
	var night := ColorRect.new()
	night.color = Color("0d0a1c")
	night.set_anchors_preset(PRESET_FULL_RECT)
	add_child(night)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.add_child(Ui.label("You fall asleep in your own bed", 44, Ui.PARCHMENT, true))
	var dream := Ui.button("Dream the dungeon", Game.start_dream)
	var town := Ui.button("Go to the burning town", Game.go_to_burning_town)
	for b: Button in [dream, town]:
		b.size_flags_horizontal = SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 340
		box.add_child(b)
	box.add_child(Ui.label("A boss waits in the town square. Dying there costs you nothing,\nand the dungeon's dream comes afterwards either way.", 21, Color("c9c4e8")))
	add_child(Ui.pin(box, PRESET_CENTER))
	dream.grab_focus()
