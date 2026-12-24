class_name HeroGear
## Dresses a hero model in the armor's outfit, and puts the equipped weapon and shield in his hands.


static func dress(model: Node3D, show_weapon := true) -> void:
	for n in ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"]:
		var extra := model.find_child(n, true, false)
		if extra:
			extra.visible = false
	var wanted := "Outfit_" + String(Game.item("armor").get("outfit", "rags"))
	if not model.find_child(wanted, true, false):
		wanted = "Outfit_rags"
	for outfit: Node3D in model.find_children("Outfit_*", "", true, false):
		outfit.visible = outfit.name == wanted
	var weapon := Game.item("weapon")
	_hold(model.find_child("handslot_r", true, false), weapon.model if show_weapon else "")
	_hold(model.find_child("handslot_l", true, false), Game.item("shield").get("model", "") if show_weapon and Game.guard() > 0 else "")


static func _hold(hand: Node3D, piece: String) -> void:
	for c in hand.get_children():
		if c.has_meta("gear"):
			hand.remove_child(c)
			c.queue_free()
	if piece == "":
		return
	var path := "res://assets/weapons/%s.glb" % piece
	var n: Node3D = load(path if ResourceLoader.exists(path) else path.replace(".glb", ".gltf")).instantiate()
	n.set_meta("gear", true)
	hand.add_child(n)
