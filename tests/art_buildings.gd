extends Node3D
## Pictures of the town's buildings side by side in the town's own light, to look at while making them.
## Run: godot res://tests/art_buildings.tscn -- picture.png turn-in-degrees names...

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var town: Node = load("res://scenes/town.tscn").instantiate()
	for part: String in ["World", "Sun"]:
		var n := town.get_node(part)
		town.remove_child(n)
		n.owner = null
		add_child(n)
	town.free()
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(80, 80)
	ground.material_override = StandardMaterial3D.new()
	ground.material_override.albedo_color = Color("3c4524")
	add_child(ground)
	var names := args.slice(2)
	var across := mini(names.size(), 4)
	for i in names.size():
		var n: Node3D = load("res://assets/town/%s.glb" % names[i]).instantiate()
		n.position = Vector3((i % across - (across - 1) / 2.0) * 7.6, 0, -9.0 * floorf(float(i) / across))
		n.rotation.y = deg_to_rad(float(args[1]))
		add_child(n)
	var man: Node3D = load("res://assets/characters/smith.glb").instantiate()
	man.position = Vector3(0.6 if names.size() == 1 else 3.8, 0, 3.4)
	add_child(man)
	man.find_child("AnimationPlayer", true, false).play("Idle")
	var camera := Camera3D.new()
	camera.fov = 34
	add_child(camera)
	var wide := across * 7.6 + 1.0
	var size := get_viewport().get_visible_rect().size
	var far := maxf(wide / 2 / tan(deg_to_rad(17)) * size.y / size.x, 15.5)
	camera.look_at_from_position(Vector3(0, 2.8 + far * 0.5, far * 0.9), Vector3(0, 2.8, 0))
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()
