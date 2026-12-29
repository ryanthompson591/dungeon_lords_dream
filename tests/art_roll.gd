extends Node3D
## The hero's roll, frame by frame from the side: godot res://tests/art_roll.tscn -- <out.png> [outfit] [weapon]
## Also prints how far his lowest point is from the floor in each frame, in metres.

const FRAMES := 12


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("3a3532")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("a0a6c0")
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	add_child(sun)
	var heroes: Array[Node3D] = []
	for i in FRAMES:
		var m: Node3D = load("res://assets/characters/dreamer.glb").instantiate()
		m.position = Vector3(i % 6 * 1.9, -(i / 6) * 2.4, 0)
		m.rotation_degrees.y = 90.0
		add_child(m)
		heroes.append(m)
		for outfit: Node3D in m.find_children("Outfit_*", "", true, false):
			outfit.visible = outfit.name == "Outfit_" + (args[1] if args.size() > 1 else "rags")
		var floor_line := MeshInstance3D.new()
		floor_line.mesh = BoxMesh.new()
		floor_line.mesh.size = Vector3(1.8, 0.02, 1.0)
		floor_line.position = m.position + Vector3.DOWN * 0.01
		add_child(floor_line)
		var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var skeleton: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		HeroRoll.add_to(anim, skeleton)
		anim.play(HeroRoll.NAME)
		anim.seek(HeroRoll.SECONDS * i / (FRAMES - 1), true)
		anim.pause()
		m.find_child("handslot_r", true, false).add_child(load("res://assets/weapons/%s.glb" % (args[2] if args.size() > 2 else "dagger_rusty")).instantiate())
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.2
	add_child(cam)
	var middle := Vector3(4.75, -0.4, 0)
	cam.look_at_from_position(middle + Vector3(0, 1.0, 9), middle)
	for i in 2:
		await get_tree().process_frame
	for i in heroes.size():
		var lowest := INF
		for part: MeshInstance3D in heroes[i].find_children("*", "MeshInstance3D", true, false):
			if part.is_visible_in_tree() and part.skin:
				lowest = minf(lowest, part.bake_mesh_from_current_skeleton_pose().get_aabb().position.y)
		print("frame %d: %.2f" % [i, lowest])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()
