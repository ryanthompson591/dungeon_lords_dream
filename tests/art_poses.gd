extends Node3D
## Contact sheet of one character: godot res://tests/art_poses.tscn -- <model.glb> <out.png> [zoom] [outfit]

const SHOTS := [["Idle", 0.2, 25.0], ["Idle", 0.2, -150.0], ["Running_A", 0.2, 50.0], ["1H_Melee_Attack_Slice_Diagonal", 0.45, 20.0],
	["Walking_A", 0.3, -60.0], ["1H_Melee_Attack_Chop", 0.45, 70.0], ["Hit_A", 0.2, 0.0], ["Death_A_Pose", 0.0, 60.0]]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var zoom := float(args[2]) if args.size() > 2 else 1.0
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("3a3532")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("8a90b0")
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	for i in SHOTS.size():
		var m: Node3D = load(args[0]).instantiate()
		m.position = Vector3(i % 4 * 1.9, -(i / 4) * 2.3, 0) if zoom == 1.0 else Vector3(i * 0.9, 0, 0)
		m.rotation_degrees.y = SHOTS[i][2]
		add_child(m)
		for outfit: Node3D in m.find_children("Outfit_*", "", true, false):
			outfit.visible = outfit.name == "Outfit_" + (args[3] if args.size() > 3 else "rags")
		var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		anim.play(SHOTS[i][0])
		anim.seek(SHOTS[i][1], true)
		anim.pause()
		var hand := m.find_child("handslot_r", true, false)
		hand.add_child(load("res://assets/weapons/dagger_rusty.glb").instantiate())
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.7 if zoom == 1.0 else 1.0
	add_child(cam)
	var middle := Vector3(2.85, -0.25, 0) if zoom == 1.0 else Vector3(0.45, 1.5, 0)
	cam.look_at_from_position(middle + Vector3(0, 2.2, 9), middle)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[1])
	get_tree().quit()
