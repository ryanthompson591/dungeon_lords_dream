extends Node3D
## Photographs every item for the pack, the altar and the shops. Saves assets/items/<id>.png.
## Run treasures.py first, then: godot res://tools/art/item_icons.tscn -- <its folder> [ids...]

const PIXELS := 160
const POTIONS := ["potion", "major_potion", "mana_potion"]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = args.slice(1)
	if ids.is_empty():
		ids = Items.ALL.keys() + POTIONS
	DirAccess.make_dir_recursive_absolute("res://assets/items")
	for id: String in ids:
		var it: Dictionary = Items.ALL.get(id, {})
		var model: Node3D
		var turn := Vector3.ZERO
		if it.has("model"):
			var file := "res://assets/weapons/%s.glb" % it.model
			model = load(file if ResourceLoader.exists(file) else file.replace(".glb", ".gltf")).instantiate()
			turn = Vector3(0.0, 0.0, -PI / 4) if it.slot == "weapon" else Vector3(0.05, -0.45, 0)
			if it.model == "bow": # Its limbs bend along its other side.
				turn.y = PI / 2
		elif it.has("outfit"):
			model = load("res://assets/characters/dreamer.glb").instantiate()
			turn = Vector3(0, -0.35, 0)
		elif id == "mushroom": # As in the garden.
			model = Chamber.new()
			for one: Array in [[Vector3.ZERO, 1.0], [Vector3(0.42, 0, 0.12), 0.62], [Vector3(-0.36, 0, 0.2), 0.48]]:
				model._mushroom(one[0], one[1], Color("e8573a"))
		else:
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			doc.append_from_file("%s/%s.glb" % [args[0], id], state)
			model = doc.generate_scene(state)
		var picture := await _photograph(model, turn, it.get("outfit", ""), it.get("shade", Color.WHITE))
		picture.save_png("res://assets/items/%s.png" % id)
	get_tree().quit()


func _photograph(model: Node3D, turn: Vector3, outfit: String, shade: Color) -> Image:
	var stage := SubViewport.new()
	stage.size = Vector2i.ONE * PIXELS * 4
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	stage.add_child(model)
	model.rotation = turn
	if outfit != "":
		for m: MeshInstance3D in Fx.meshes(model):
			var part := m
			m.visible = false
			var up: Node = m
			while up != model:
				if up.name == "Outfit_" + outfit:
					part.visible = true
				up = up.get_parent()
		for o: Node3D in model.find_children("Outfit_*", "", true, false):
			o.visible = o.name == "Outfit_" + outfit
			if o.visible:
				HeroGear.shade(o, shade)
		var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		anim.play("Idle")
		anim.seek(0.5, true)
	else:
		HeroGear.shade(model, shade)
	for light: Array in [[Vector3(-0.8, -0.6, 0), 1.5, Color("fff0d8")], [Vector3(-0.2, 2.4, 0), 0.7, Color("9fb4ff")]]:
		var sun := DirectionalLight3D.new()
		sun.rotation = light[0]
		sun.light_energy = light[1]
		sun.light_color = light[2]
		stage.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d5dcf0")
	camera.environment.ambient_light_energy = 0.9
	stage.add_child(camera)
	camera.look_at_from_position(Vector3(0, 4, 20), Vector3.ZERO)
	# Once from far away to see where it is, then again filling the picture.
	for again in 2:
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var seen := stage.get_texture().get_image()
		var used := Rect2(seen.get_used_rect())
		if again == 1:
			stage.queue_free()
			return _outlined(seen)
		var scale := camera.size / seen.get_width()
		var off := (used.get_center() - Vector2(seen.get_size()) / 2) * scale
		camera.position += camera.basis.x * off.x - camera.basis.y * off.y
		camera.size = maxf(used.size.x, used.size.y) * scale * 1.12
	return null


## Shrinks it and draws a dark line round the edge, so that it stands out on any slot.
func _outlined(big: Image) -> Image:
	big.convert(Image.FORMAT_RGBA8)
	big.resize(PIXELS, PIXELS, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(PIXELS, PIXELS, false, Image.FORMAT_RGBA8)
	for y in PIXELS:
		for x in PIXELS:
			var near := 0.0
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if dx * dx + dy * dy <= 9:
						near = maxf(near, big.get_pixel(clampi(x + dx, 0, PIXELS - 1), clampi(y + dy, 0, PIXELS - 1)).a)
			out.set_pixel(x, y, Color(Ui.INK, near).blend(big.get_pixel(x, y)))
	return out
