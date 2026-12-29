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
		if outfit.visible:
			shade(outfit, Game.item("armor").get("shade", Color.WHITE))
	var weapon := Game.item("weapon")
	hold(model.find_child("handslot_r", true, false), weapon.model if show_weapon else "", weapon.get("shade", Color.WHITE))
	hold(model.find_child("handslot_l", true, false), Game.item("shield").get("model", "") if show_weapon and Game.guard() > 0 else "")
	var helmet := Game.item("helmet")
	hold(_head_of(model), helmet.get("model", ""), helmet.get("shade", Color.WHITE))


## Where a helmet hangs. The model has no place for one, so this makes it the first time.
static func _head_of(model: Node3D) -> Node3D:
	var skeleton: Skeleton3D = model.find_child("Skeleton3D", true, false)
	var head: BoneAttachment3D = skeleton.get_node_or_null("Helmet")
	if head == null:
		head = BoneAttachment3D.new()
		head.name = "Helmet"
		skeleton.add_child(head)
		head.bone_name = "head"
	return head


## Colours a model's own materials, or puts them back with white.
static func shade(model: Node3D, color: Color) -> void:
	var parts := Fx.meshes(model)
	if model is MeshInstance3D: # As an outfit is.
		parts.append(model)
	for m: MeshInstance3D in parts:
		for i in m.mesh.get_surface_count():
			var mat: BaseMaterial3D = null
			if color != Color.WHITE:
				mat = m.mesh.surface_get_material(i).duplicate()
				mat.albedo_color *= color
			m.set_surface_override_material(i, mat)


static func hold(hand: Node3D, piece: String, color := Color.WHITE) -> void:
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
	shade(n, color)
