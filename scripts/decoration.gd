class_name Decoration
extends Node3D
## A fountain, tree, sign or bench standing in the town, as listed in TownLayout.DECORATIONS.

const MODELS := {"tree": "oak"} # The others are named after themselves.
const TREE_SIZE := 4.4
const READABLE := 4.5 # How close the hero must be to read a sign.
const SAILS_TURN := 14.0 # Seconds for the mill's sails to go round.
const BENCH_FORWARD := 0.45 # Benches stand towards the road, not in the middle of their tile.
const SOLID := {"fountain": Vector3(2.0, 2, 2.0), "tree": Vector3(0.8, 3, 0.8), "sign": Vector3(0.4, 2, 0.4), "bench": Vector3(1.9, 1.4, 0.7)}

var hero: Hero

var _words: Label3D


static func model_path(kind: String) -> String:
	return TownLayout.PIECES % MODELS.get(kind, kind)


## Where a bench's or other decoration's middle is, before the ground's height.
static func middle(town: TownLayout, tile: Vector2i) -> Vector3:
	var at := TownLayout.tile_center(tile)
	if town.decorations[tile] == "bench":
		var way := town.facing(tile)
		at += Vector3(way.x, 0, way.y) * BENCH_FORWARD
	return at


static func make(town: TownLayout, tile: Vector2i, land: TownScenery, for_hero: Hero) -> Decoration:
	var d := Decoration.new()
	var kind: String = town.decorations[tile]
	d.hero = for_hero
	d.position = land.on_ground(middle(town, tile))
	var model: Node3D = load(model_path(kind)).instantiate()
	d.add_child(model)
	var way := town.facing(tile)
	match kind:
		"tree":
			model.scale = Vector3.ONE * TREE_SIZE
			model.position.y = -0.05 * TREE_SIZE
			model.rotation.y = tile.x * 2.1 + tile.y
			for m: MeshInstance3D in Fx.meshes(model):
				m.material_override = land.wild
		"bench":
			d.rotation.y = atan2(way.x, way.y)
		"fountain":
			d._add_water()
		"sign":
			d._point(model, town, tile)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = SOLID[kind]
	body.position.y = SOLID[kind].y / 2
	body.add_child(shape)
	d.add_child(body)
	return d


## The mill's sails, a little in front of it. SAIL_HEIGHT in tools/art/buildings.py says where, and their model turns
## about a point 2.5 metres up.
static func add_sails(mill: Node3D, turning: bool) -> void:
	var hub := Node3D.new()
	hub.position = Vector3(0, 4.72, 1.5)
	mill.add_child(hub)
	var sails: Node3D = load(TownLayout.PIECES % "mill_sails").instantiate()
	sails.position.y = -2.5
	hub.add_child(sails)
	if turning:
		hub.ready.connect(func(): hub.create_tween().set_loops().tween_property(hub, "rotation:z", -TAU, SAILS_TURN).from(0.0))


func _process(_delta: float) -> void:
	if _words:
		_words.visible = Hero._flat(hero.position - position).length() < READABLE


## Turns a sign's board towards the nearest open building that isn't a cottage, and writes its name.
func _point(model: Node3D, town: TownLayout, tile: Vector2i) -> void:
	var from := TownLayout.tile_center(tile)
	var to := TownLand.CAVE
	var place := "The cave"
	for key: String in town.buildings:
		var info: Dictionary = TownLayout.BUILDINGS[TownLayout.kind_of(key)]
		var at := TownLayout.building_center(town.buildings[key])
		if not info.has("many") and town.is_working(key) and (place == "The cave" or at.distance_to(from) < to.distance_to(from)):
			to = at
			place = TownLayout.at_level(TownLayout.kind_of(key), town.level_of(key), "name")
	var way := to - from
	# Never quite edge-on, so that the board can always be seen.
	model.rotation.y = atan2(-way.z * 0.6, way.x)
	_words = Label3D.new()
	_words.text = place
	_words.font = Ui.TITLE_FONT
	_words.font_size = 64
	_words.outline_size = 18
	_words.modulate = Ui.PARCHMENT
	_words.outline_modulate = Ui.INK
	_words.pixel_size = 0.007
	_words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_words.no_depth_test = true
	_words.position.y = 2.5
	add_child(_words)


func _add_water() -> void:
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/fountain_water.gdshader")
	water.set_shader_parameter("ripples", preload("res://assets/ground/ripples.png"))
	for pool: Vector2 in [Vector2(0.92, 0.46), Vector2(0.49, 1.6)]: # Radius and height
		var m := MeshInstance3D.new()
		m.mesh = CylinderMesh.new()
		m.mesh.top_radius = pool.x
		m.mesh.bottom_radius = pool.x
		m.mesh.height = 0.02
		m.mesh.rings = 0
		m.material_override = water
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position.y = pool.y
		add_child(m)
	var jet := _drops(36, 0.75)
	jet.position.y = 2.05
	jet.direction = Vector3.UP
	jet.spread = 16.0
	jet.initial_velocity_min = 1.7
	jet.initial_velocity_max = 2.3
	# Water spills over the edge of the bowl into the basin.
	var spill := _drops(48, 0.48)
	spill.position.y = 1.62
	spill.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	spill.emission_ring_axis = Vector3.UP
	spill.emission_ring_height = 0.0
	spill.emission_ring_radius = 0.63
	spill.emission_ring_inner_radius = 0.58
	spill.initial_velocity_min = 0.0
	spill.initial_velocity_max = 0.1


func _drops(amount: int, seconds: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = SphereMesh.new()
	p.mesh.radius = 0.028
	p.mesh.height = 0.085
	p.mesh.radial_segments = 5
	p.mesh.rings = 2
	p.mesh.material = Fx.flat(Color(0.75, 0.92, 0.95, 0.7))
	p.amount = amount
	p.lifetime = seconds
	p.preprocess = seconds
	p.gravity = Vector3(0, -9.8, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p
