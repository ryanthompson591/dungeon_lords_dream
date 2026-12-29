class_name QuestView
extends DungeonView
## Draws the valley's underground quests: tunnels like his own, with ore in the walls of the iron mines and heaps of
## gold in the Bone King's Hoard. The Goblin Lord's hall is of brick, with the stolen harvest heaped along its walls.

const PROPS := {
	"iron_mines": ["res://assets/dungeon/crates_stacked.glb", "res://assets/dungeon/barrel_small.glb", "res://assets/dungeon/barrel_large.glb"],
	"bone_hoard": ["res://assets/dungeon/chest_gold.glb", "res://assets/dungeon/trunk_medium_A.glb", "res://assets/dungeon/chest_gold.glb"],
	"crypt": ["res://assets/dungeon/trunk_medium_A.glb", "res://assets/dungeon/pillar.glb", "res://assets/dungeon/trunk_medium_A.glb"],
	"hollow_throne": ["res://assets/dungeon/pillar.glb", "res://assets/dungeon/chest_gold.glb", "res://assets/dungeon/pillar.glb"],
	"goblin_hall": ["res://assets/dungeon/crates_stacked.glb", "res://assets/dungeon/barrel_large.glb", "res://assets/dungeon/keg.glb"],
	"orc_camp": ["res://assets/dungeon/keg.glb", "res://assets/dungeon/crates_stacked.glb", "res://assets/dungeon/barrel_large.glb"],
	"orc_fort": ["res://assets/dungeon/crates_stacked.glb", "res://assets/dungeon/trunk_medium_A.glb", "res://assets/dungeon/barrel_small.glb"],
	"troll_cave": ["res://assets/dungeon/barrel_small.glb", "res://assets/dungeon/trunk_medium_A.glb", "res://assets/dungeon/crates_stacked.glb"],
}
const ROCK := {"iron_mines": Color(0.95, 0.88, 0.86), "bone_hoard": Color(0.82, 0.84, 1.0), "goblin_hall": Color(0.92, 1.0, 0.88),
	"crypt": Color(0.74, 0.92, 0.8), "hollow_throne": Color(0.7, 0.74, 0.98),
	"orc_camp": Color(1.05, 0.86, 0.74), "orc_fort": Color(0.78, 0.76, 0.84), "troll_cave": Color(0.72, 0.9, 0.92)}
const HEAPS := {"iron_mines": "ore", "bone_hoard": "coins", "crypt": "bones", "hollow_throne": "bones", "goblin_hall": "crop", "orc_camp": "bones", "orc_fort": "coins", "troll_cave": "bones"}
const HEAPED := {"hollow_throne": 0.3, "orc_fort": 0.12, "orc_camp": 0.25} # The share of the walls with something against them, where it isn't the usual.
const COINS_IN_HEAP := 90
const LUMPS := 7
const CROP_IN_HEAP := 13
const CROP: Array[Color] = [Color("d8701c"), Color("e8dcc4"), Color("5c8a34"), Color("9a3a62"), Color("c9a23c")] # Pumpkins, turnips, cabbages, beets and onions

@export var quest := "iron_mines"

var _rng := RandomNumberGenerator.new()
var _coins: Array[Transform3D] = []
var _coin_tints: Array[Color] = []
var _ore: Array[Transform3D] = []


func build(new_layout: DungeonLayout) -> void:
	_rng.seed = 11
	super(new_layout)
	_rock.material.set_shader_parameter("rock_tint", ROCK[quest])
	# Against the walls to the north and the sides, where they are in view and out of the way.
	for tile: Vector2i in layout.tunnels:
		if layout.rooms().any(Rooms.covers.bind(tile)): # These have things of their own.
			continue
		for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if layout.is_floor(tile + side) or layout.things.has(tile):
				continue
			var out := Vector3(side.x, 0, side.y)
			var along := out.cross(Vector3.UP) * _rng.randf_range(-0.8, 0.8)
			var has_torch := side == Vector2i.UP and posmod(tile.x + tile.y * 2, TORCH_EVERY) == 0
			if has_torch:
				continue
			var roll := _rng.randf()
			if roll < HEAPED.get(quest, 0.55):
				if HEAPS[quest] == "bones":
					piece("bones", tile_center(tile) + out * 1.2 + along, _rng.randf() * TAU).scale = Vector3.ONE * _rng.randf_range(1.0, 1.6)
				elif HEAPS[quest] == "ore":
					_add_ore(tile_center(tile) + out * 1.5 + along)
				elif HEAPS[quest] == "crop":
					_add_crop(tile_center(tile) + out * 1.35 + along)
				else:
					_add_heap(tile_center(tile) + out * 1.3 + along, _rng.randf_range(0.5, 0.9))
			elif roll < HEAPED.get(quest, 0.55) + (0.35 if quest in ["orc_camp", "orc_fort"] else 0.15):
				var thing: Node3D = load(PROPS[quest][_rng.randi() % 3]).instantiate()
				thing.position = tile_center(tile) + out * 1.2 + along
				thing.rotation.y = atan2(-out.x, -out.z) + _rng.randf_range(-0.25, 0.25)
				thing.scale = Vector3.ONE * _rng.randf_range(0.65, 0.85)
				Fx.tint(thing, Color(0.45, 0.44, 0.42))
				add_child(thing)
	if quest == "orc_camp":
		var geese := Geese.new()
		geese.position = tile_center(QuestMap.corner(quest) + Vector2i(8, 1))
		add_child(geese)
	if HEAPS[quest] == "ore":
		_draw(_ore, _lump(), [])
	elif HEAPS[quest] == "crop":
		_draw(_coins, _vegetable(), _coin_tints)
	else:
		_draw(_coins, _coin(), _coin_tints)


## Nobody has put an altar here.
func _furnish_cave_mouth() -> void:
	piece("bones", tile_center(DungeonLayout.ENTRANCE.position + Vector2i(0, 2)) + Vector3(-0.6, 0.02, 0.4), 0.5).scale = Vector3.ONE * 1.3


## A vein of lumps up the wall, and some on the floor below it.
func _add_ore(at: Vector3) -> void:
	for i in LUMPS:
		var spot := at + Vector3(_rng.randf_range(-0.6, 0.6), absf(_rng.randfn(0.0, 0.7)), _rng.randf_range(-0.6, 0.6))
		var turned := Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		_ore.append(Transform3D(turned.scaled(Vector3.ONE * _rng.randf_range(0.22, 0.5)), spot))


## Vegetables in a pile, the big ones at the bottom.
func _add_crop(at: Vector3) -> void:
	for i in CROP_IN_HEAP:
		var high := float(i) / CROP_IN_HEAP
		var spot := Vector3((1.0 - high) * _rng.randf_range(0.1, 0.75), 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
		spot.y = 0.12 + high * 0.62
		var wide := lerpf(0.36, 0.17, high) * _rng.randf_range(0.8, 1.2)
		var turned := Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4)))
		_coins.append(Transform3D(turned * Basis.from_scale(Vector3(wide, wide * 0.8, wide)), at + spot))
		_coin_tints.append(CROP[_rng.randi() % CROP.size()] * _rng.randf_range(0.65, 1.0))


## A ball with ribs, and a stalk on top.
static func _vegetable() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 20
	const UP := 8
	for ring in UP:
		for i in AROUND:
			var corners: Array[Vector3] = []
			for c: Vector2i in [Vector2i(i, ring), Vector2i(i + 1, ring), Vector2i(i + 1, ring + 1), Vector2i(i, ring + 1)]:
				var a := TAU * c.x / AROUND
				var b := PI * c.y / UP
				var r := sin(b) * (1.0 - 0.09 * float(c.x % 4 == 0))
				corners.append(Vector3(cos(a) * r, cos(b) * (1.0 - 0.2 * (1.0 - sin(b))), sin(a) * r))
			for k: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(corners[k].normalized())
				tool.set_color(Color.WHITE)
				tool.add_vertex(corners[k])
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.75
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := tool.commit()
	mesh.surface_set_material(0, paint)
	return mesh


## Coins lying in a cone, each a little askew.
func _add_heap(at: Vector3, size: float) -> void:
	for i in COINS_IN_HEAP:
		var away := sqrt(_rng.randf())
		var spot := Vector3(away * size, 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
		spot.y = 0.05 + (1.0 - away) * size * 0.75
		var tilt := Basis.from_euler(Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5)))
		_coins.append(Transform3D(tilt, at + spot))
		_coin_tints.append(Ui.GOLD.lerp(Color("d98a2c"), _rng.randf() * 0.7))


func _lump() -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 5
	mesh.rings = 2
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("c0673c")
	paint.metallic = 0.4
	paint.roughness = 0.4
	paint.emission_enabled = true
	paint.emission = Color("3a1408")
	mesh.material = paint
	return mesh


func _coin() -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.13
	mesh.bottom_radius = 0.13
	mesh.height = 0.035
	mesh.radial_segments = 10
	mesh.rings = 0
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.metallic = 0.4
	paint.roughness = 0.35
	paint.emission_enabled = true
	paint.emission = Color("6b4310")
	mesh.material = paint
	return mesh


func _draw(places: Array[Transform3D], mesh: Mesh, tints: Array[Color]) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = not tints.is_empty()
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = places.size()
	for i in places.size():
		node.multimesh.set_instance_transform(i, places[i])
		if not tints.is_empty():
			node.multimesh.set_instance_color(i, tints[i])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
