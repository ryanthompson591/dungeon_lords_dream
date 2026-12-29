class_name ModelIcon
extends TextureRect
## A small picture of a 3D model, taken once when it appears. Using the game's own models means the
## icons always match what stands in the town.

var _model: Node3D
var _from: Vector3
var _view: Rect2


## The camera looks from a direction at the part of the model given by view: x and y are the middle's
## offset sideways and up in metres, and size.y is how many metres tall the picture is.
static func make(model: Node3D, pixels: int, from: Vector3, view: Rect2) -> ModelIcon:
	var icon := ModelIcon.new()
	icon._model = model
	icon._from = from
	icon._view = view
	icon.custom_minimum_size = Vector2.ONE * pixels
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## A building or decoration, seen from the front and above, fitted to the picture.
static func of_building(kind: String, pixels: int) -> ModelIcon:
	var model: Node3D = load(Decoration.model_path(kind)).instantiate()
	if kind == "mill":
		Decoration.add_sails(model, false)
	if kind == "tree":
		var leaves := ShaderMaterial.new()
		leaves.shader = preload("res://scripts/scenery.gdshader")
		leaves.set_shader_parameter("grass", preload("res://assets/ground/grass.png"))
		leaves.set_shader_parameter("rock", preload("res://assets/ground/rock.png"))
		leaves.set_shader_parameter("hero", Vector3.DOWN * 1000.0) # Nobody stands behind it.
		for m: MeshInstance3D in Fx.meshes(model):
			m.material_override = leaves
	var box := AABB()
	for m: MeshInstance3D in Fx.meshes(model):
		box = box.merge(m.get_aabb())
	var middle := box.get_center().y
	return make(model, pixels, Vector3(0.45, 0.6, 1), Rect2(0, middle, 0, maxf(box.size.y + box.size.z * 0.45, box.size.x * 1.25)))


## Head and shoulders.
static func of_person(person: Dictionary, pixels: int) -> ModelIcon:
	return make(Townsfolk.make_model(person), pixels, Vector3(0.35, 0.15, 1), Rect2(0, 1.6, 0, 1.05))


## A monster's head and shoulders, seen from the front.
static func of_monster(model: String, pixels: int) -> ModelIcon:
	var monster: Node3D = load("res://assets/characters/%s.glb" % model).instantiate()
	Fx.tint(monster, Color(1.9, 1.8, 1.7)) # They are dark, for the tunnels.
	return make(monster, pixels, Vector3(0.3, 0.1, 1), Rect2(0, 1.55, 0, 0.95))


func _ready() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i.ONE * int(custom_minimum_size.y * 2)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	stage.add_child(_model)
	var anim: AnimationPlayer = _model.find_child("AnimationPlayer", true, false)
	if anim:
		anim.play("Idle")
		anim.seek(0.5, true)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.light_energy = 1.0
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _view.size.y
	var look := Vector3(_view.position.x, _view.position.y, 0)
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("c9d2ea")
	camera.environment.ambient_light_energy = 0.9
	stage.add_child(camera)
	camera.look_at_from_position(look + _from.normalized() * 20.0, look)
	texture = stage.get_texture()
	# The model takes up its pose a moment later, so wait for that before the picture is taken.
	await get_tree().process_frame
	await get_tree().process_frame
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
