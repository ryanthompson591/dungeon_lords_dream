extends Node3D
## The village's people side by side: godot res://tests/art_people.tscn -- <out.png> <animation> <time> <turn> <close|full|above> [names...]

const ALL := ["smith", "tavern_keeper", "builder", "farmer", "townswoman", "elder", "priest", "ranger", "knight", "wizard", "rogue", "barbarian"]
const HOLDS := {"smith": "smith_hammer", "tavern_keeper": "mug", "wizard": "staff", "ranger": "bow", "barbarian": "axe_war", "hilda": "axe_war",
	"monster_skeleton": "sword_old", "monster_guard": "sword_old", "monster_king": "sword_old", "monster_warrior": "axe_war", "monster_captain": "axe_war",
	"monster_mage": "staff", "monster_archmage": "staff", "monster_gravecaller": "staff",
	"monster_goblin": "cleaver", "monster_orc": "axe_war", "monster_kobold": "spear", "monster_goblin_archer": "bow", "monster_orc_shaman": "staff",
	"monster_goblin_lord": "cleaver", "monster_orc_general": "axe_war", "monster_troll": "club", "monster_cavern_troll": "club"}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var close := args[4] == "close"
	var names := Array(args.slice(5)) if args.size() > 5 else ALL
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
	sun.shadow_enabled = not close
	add_child(sun)
	var columns := ceili(names.size() / 2.0) if names.size() > 6 else names.size()
	var step := Vector2(0.62, 0.72) if close else Vector2(1.25, 2.3)
	for i in names.size():
		var m: Node3D = load("res://assets/characters/%s.glb" % names[i]).instantiate()
		m.position = Vector3(i % columns * step.x, 0, 0)
		var row := i / columns
		m.position.y = -row * step.y
		m.rotation_degrees.y = float(args[3])
		add_child(m)
		for outfit: Node3D in m.find_children("Outfit_*", "", true, false):  # The hero has several; show his rags.
			outfit.visible = outfit.name == "Outfit_rags"
		var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		anim.play(args[1])
		anim.seek(float(args[2]), true)
		anim.pause()
		var held := "res://assets/weapons/%s.glb" % HOLDS.get(names[i], "")
		if ResourceLoader.exists(held):
			m.find_child("handslot_r", true, false).add_child(load(held).instantiate())
		if close:  # The row behind would show its chest over the front row's heads.
			m.position += Vector3(0, 0, -row * 3.0)
	var rows := ceili(names.size() / float(columns))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = columns * step.x
	add_child(cam)
	var middle := Vector3((columns - 1) * step.x / 2, (1.58 if close else 0.98) - (rows - 1) * step.y / 2, 0)
	cam.look_at_from_position(middle + Vector3(0, 0.0 if close else 1.0 if args[4] == "full" else 9.0, 9), middle)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()
