class_name Chamber
extends Node3D
## How a special room looks: what stands in the middle of its hall, and what lies in the corners. The dream shows the same.
## Built from the game's own props and simple shapes. The rules are in rooms.gd.

const CORNER := 4.8 # Metres from the middle to what stands in a corner of the hall.
const STONE := Color("6d675f")
const IRON := Color("4a4d57")
const WOOD := Color("7a5230")
const COPPER := Color("c8703a")
const STRAW := Color("b89a4e")
const SOIL := Color("3a2a20")
## Metres: half the width of what he can't walk through, and its height.
const SOLID := {Rooms.TREASURY: Vector2(1.45, 1.2), Rooms.GARDEN: Vector2(0.75, 1.6), Rooms.BREWERY: Vector2(1.6, 1.8), Rooms.PRISON: Vector2(1.45, 2.3)}

const STACK_GAP := 0.37
const HEAP := 1.3 # How far out the stacks of gold go.
const COIN_TALL := 0.066
const TALLEST := 19 # Coins in the middle stack when the treasury is full.
const SHORTEST := 5

const CAGE := 1.35 # Half its width.
const CAGE_TALL := 2.3
const BARS := 8

var kind := ""

var _bright := 1.0 # For the dream, where everything is seen from far above.
var _coins: MultiMeshInstance3D
var _crop: Array[Node3D] = []
var _kegs := {} # Brew -> what shows that it can be had.
var _fire: Array[Node3D] = []
var _door: Node3D
var _held := Node3D.new() # Whoever is in the prison.


## Call before adding it to the scene. free_corners are those of its hall where nothing else stands, as (-1, 1) and so on.
func setup(which: String, free_corners: Array = [], for_dream := false) -> void:
	kind = which
	_bright = 1.9 if for_dream else 1.0
	add_child(_held)
	call("_build_" + kind, free_corners)
	if not for_dream:
		_make_solid()


# --- What changes ------------------------------------------------------------

## How many coins lie there. The first few show at once, and the heap grows slower as it gets big.
func show_gold(copper: int) -> void:
	var full := _coins.multimesh.instance_count
	_coins.multimesh.visible_instance_count = 0 if copper <= 0 else clampi(roundi(sqrt(float(copper) / Rooms.FULL_TREASURY) * full), 5, full)


func coins_shown() -> int:
	return _coins.multimesh.visible_instance_count


func show_picked(picked: int) -> void:
	for i in _crop.size():
		_crop[i].visible = i >= picked


## Once a round is drunk, the kettle is cold until the next night.
func show_brew(drunk: String) -> void:
	for brew: String in _kegs:
		_kegs[brew].visible = drunk == ""
	for f in _fire:
		f.visible = drunk == ""


func show_captives(who: Array) -> void:
	for c in _held.get_children():
		_held.remove_child(c)
		c.queue_free()
	for i in who.size():
		var model := Townsfolk.model_of(Adventurers.ALL[who[i]].model)
		model.position = Vector3((i - (who.size() - 1) / 2.0) * 0.8, 0.1, 0.1 - 0.4 * (i % 2))
		_held.add_child(model)
		var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		if anim:
			Fx.loop(anim, ["Idle"])
			anim.play("Idle")
			anim.seek(i * 0.7)
	_door.rotation.y = 0.0


func open_door() -> void:
	create_tween().tween_property(_door, "rotation:y", deg_to_rad(110), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The brew whose keg is on his side.
static func brew_beside(chamber: Chamber, who: Node3D) -> String:
	return Rooms.ALE if who.global_position.x < chamber.global_position.x else Rooms.MEAD


# --- The treasury ------------------------------------------------------------

func _build_treasury(corners: Array) -> void:
	_box(Vector3(2.9, 0.3, 2.9), Vector3(0, 0.1, 0), _paint(STONE))
	_box(Vector3(2.6, 0.06, 2.6), Vector3(0, 0.27, 0), _paint(Color("7c2430")))
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	var places: Array = [] # [when it is added, where]
	for row in range(-4, 5):
		for column in range(-4, 5):
			var at := Vector2(column + 0.5 * posmod(row, 2), row * 0.87) * STACK_GAP
			if at.length() > HEAP:
				continue
			var out := at.length() / HEAP
			var tall := roundi(lerpf(TALLEST, SHORTEST, out) * luck.randf_range(0.75, 1.0))
			for i in tall:
				# The middle comes first, and the stacks around it follow.
				places.append([i + out * 9.0 + luck.randf() * 1.5, Vector3(at.x + luck.randf_range(-0.02, 0.02), 0.33 + i * COIN_TALL, at.y + luck.randf_range(-0.02, 0.02))])
	places.sort_custom(func(a: Array, b: Array): return a[0] < b[0])
	_coins = MultiMeshInstance3D.new()
	_coins.multimesh = MultiMesh.new()
	_coins.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_coins.multimesh.use_colors = true
	_coins.multimesh.mesh = _coin()
	_coins.multimesh.instance_count = places.size()
	for i in places.size():
		_coins.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, luck.randf() * TAU), places[i][1]))
		_coins.multimesh.set_instance_color(i, Ui.GOLD.lerp(Color("d98a2c"), luck.randf() * 0.6) * _bright)
	_coins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coins)
	show_gold(0)
	for c: Vector2i in corners:
		_prop("dungeon/" + ("chest_gold" if c.y < 0 else "trunk_medium_A"), _corner(c), 0.8, _turn_in(c), Color(0.62, 0.58, 0.5))
	_light(Vector3(0, 2.6, 0.4), Color("ffc860"), 1.5, 6.0)


static func _coin() -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.165
	mesh.bottom_radius = 0.165
	mesh.height = COIN_TALL * 0.82
	mesh.radial_segments = 12
	mesh.rings = 0
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.metallic = 0.4
	paint.roughness = 0.35
	paint.emission_enabled = true
	paint.emission = Color("5a380c")
	mesh.material = paint
	return mesh


# --- The mushroom garden -----------------------------------------------------

func _build_garden(corners: Array) -> void:
	_disc(1.95, 0.12, SOIL)
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	# One old giant, and around it those he can pick.
	_mushroom(Vector3.ZERO, 1.5, Color("8d5fd0"))
	_mushroom(Vector3(0.62, 0, -0.42), 0.85, Color("8d5fd0"))
	for i in Rooms.MUSHROOMS:
		var bed := Node3D.new()
		add_child(bed)
		bed.position = Vector3(1.38, 0, 0).rotated(Vector3.UP, TAU * (i + 0.5) / Rooms.MUSHROOMS)
		_crop.append(bed)
		for n in 3:
			_mushroom(Vector3(0.24, 0, 0).rotated(Vector3.UP, TAU * n / 3 + i), luck.randf_range(0.32, 0.5), Color("e8573a"), bed)
	for c: Vector2i in corners:
		_disc(0.75, 0.1, SOIL, _corner(c))
		for n in 3:
			_mushroom(_corner(c) + Vector3(0.36, 0, 0).rotated(Vector3.UP, TAU * n / 3 + c.x), luck.randf_range(0.4, 0.75), Color("3fbf9a"))
	_light(Vector3(0, 2.2, 0.6), Color("5fe8b8"), 1.6, 7.0)


## Tall is in metres.
func _mushroom(at: Vector3, tall: float, color: Color, parent: Node = self) -> void:
	var stem := MeshInstance3D.new()
	stem.mesh = CylinderMesh.new()
	stem.mesh.top_radius = tall * 0.1
	stem.mesh.bottom_radius = tall * 0.16
	stem.mesh.height = tall * 0.8
	stem.mesh.radial_segments = 10
	stem.material_override = _paint(Color("e6dcc2"))
	stem.position = at + Vector3(0, tall * 0.4, 0)
	parent.add_child(stem)
	var cap := MeshInstance3D.new()
	cap.mesh = SphereMesh.new()
	cap.mesh.is_hemisphere = true
	cap.mesh.radius = tall * 0.42
	cap.mesh.height = tall * 0.36
	cap.mesh.radial_segments = 18
	cap.mesh.rings = 6
	cap.material_override = _paint(color, 0.35)
	cap.position = at + Vector3(0, tall * 0.72, 0)
	cap.rotation = Vector3(0.12 * sin(at.x * 9.0), 0, 0.12 * cos(at.z * 7.0))
	parent.add_child(cap)
	for i in 5: # Spots, lying on the cap.
		var spot := MeshInstance3D.new()
		spot.mesh = SphereMesh.new()
		spot.mesh.radius = tall * (0.05 if i > 0 else 0.07)
		spot.mesh.height = tall * 0.05
		spot.mesh.radial_segments = 8
		spot.mesh.rings = 3
		spot.material_override = _paint(Color("fff2d8"), 0.3)
		var away := 0.0 if i == 0 else 0.62
		spot.position = Vector3(cos(i * 1.6) * away * 0.42, sqrt(1.0 - away * away) * 0.36, sin(i * 1.6) * away * 0.42) * tall
		cap.add_child(spot)


# --- The brewery -------------------------------------------------------------

func _build_brewery(corners: Array) -> void:
	_box(Vector3(3.5, 0.16, 3.0), Vector3(0, 0.06, 0), _paint(WOOD.darkened(0.25)))
	# A copper kettle over a fire, at the back.
	_cylinder(0.85, 0.95, 0.5, Vector3(0, 0.35, -0.55), _paint(STONE))
	_cylinder(0.72, 0.8, 0.95, Vector3(0, 1.05, -0.55), _paint(COPPER, 0.08, 0.5))
	_cylinder(0.2, 0.7, 0.4, Vector3(0, 1.72, -0.55), _paint(COPPER.lightened(0.12), 0.08, 0.5))
	_cylinder(0.13, 0.16, 0.6, Vector3(0, 2.15, -0.55), _paint(COPPER.darkened(0.2), 0.05, 0.5))
	for s: float in [-0.35, 0.0, 0.35]:
		var flame := Fx.flame(1.1)
		flame.position = Vector3(s, 0.35, 0.36)
		add_child(flame)
		_fire.append(flame)
	var glow := _light(Vector3(0, 1.5, 1.3), Color("ffab5c"), 1.7, 6.5)
	_fire.append(glow)
	# A keg on each side of it, with a mug and a band in the color of what is in it.
	for brew: String in [Rooms.ALE, Rooms.MEAD]:
		var side := -1.0 if brew == Rooms.ALE else 1.0
		_prop("dungeon/keg", Vector3(side * 1.15, 0.14, 0.25), 0.62, 0.0, Color(0.7, 0.66, 0.6))
		var sign := Node3D.new()
		add_child(sign)
		_kegs[brew] = sign
		var paint := _paint(Rooms.BREWS[brew].color, 0.8)
		_cylinder(0.11, 0.09, 0.2, Vector3(side * 1.15, 1.52, 0.25), paint, sign) # A full mug on top.
		_cylinder(0.12, 0.12, 0.05, Vector3(side * 1.15, 1.64, 0.25), _paint(Color("fff6e0"), 0.5), sign)
		_box(Vector3(0.34, 0.34, 0.05), Vector3(side * 1.15, 0.8, 0.93), paint, sign, PI / 4)
	for c: Vector2i in corners:
		_prop("dungeon/" + ("barrel_large" if c.y < 0 else "barrel_small"), _corner(c), 0.75, 0.0, Color(0.6, 0.56, 0.5))


# --- The prison --------------------------------------------------------------

func _build_prison(corners: Array) -> void:
	_box(Vector3(CAGE * 2 + 0.2, 0.12, CAGE * 2 + 0.2), Vector3(0, 0.03, 0), _paint(STONE.darkened(0.2)))
	_box(Vector3(CAGE * 1.7, 0.05, CAGE * 1.6), Vector3(0, 0.1, 0), _paint(STRAW.darkened(0.3)))
	var iron := _paint(IRON, 0.0, 0.6)
	for i in BARS + 1:
		var along := lerpf(-CAGE, CAGE, float(i) / BARS)
		var spots := [Vector3(along, 0, -CAGE), Vector3(-CAGE, 0, along), Vector3(CAGE, 0, along)]
		if absf(along) > 0.55:
			spots.append(Vector3(along, 0, CAGE))
		for at: Vector3 in spots:
			_cylinder(0.045, 0.045, CAGE_TALL, at + Vector3(0, CAGE_TALL / 2, 0), iron)
	for high: float in [0.14, CAGE_TALL * 0.55, CAGE_TALL]:
		for s: float in [-1.0, 1.0]:
			_box(Vector3(0.1, 0.1, CAGE * 2 + 0.1), Vector3(s * CAGE, high, 0), iron)
			if s < 0 or high == CAGE_TALL:
				_box(Vector3(CAGE * 2 + 0.1, 0.1, 0.1), Vector3(0, high, s * CAGE), iron)
	for s: float in [-0.5, 0.5]: # Two bars across the top. More would hide whoever is inside.
		_box(Vector3(0.07, 0.07, CAGE * 2), Vector3(s, CAGE_TALL, 0), iron)
	_door = Node3D.new()
	_door.position = Vector3(-0.55, 0, CAGE)
	add_child(_door)
	for i in 4:
		_cylinder(0.045, 0.045, CAGE_TALL - 0.1, Vector3(i * 0.36, CAGE_TALL / 2, 0), iron, _door)
	for high: float in [0.3, CAGE_TALL * 0.55, CAGE_TALL - 0.15]:
		_box(Vector3(1.12, 0.1, 0.08), Vector3(0.54, high, 0), iron, _door)
	_box(Vector3(0.24, 0.28, 0.14), Vector3(1.0, CAGE_TALL * 0.5, 0.06), _paint(Ui.GOLD.darkened(0.25), 0.1, 0.5), _door)
	for c: Vector2i in corners:
		if c.y < 0:
			_prop("props/bedding", _corner(c) + Vector3(0, -0.34, 0.2), 0.75, 0.0, Color(0.75, 0.72, 0.66))
		else:
			_prop("props/bones", _corner(c), 1.5, c.x * 0.8)
	_light(Vector3(0, 3.0, 1.0), Color("a8c0ff"), 1.5, 6.5)


# --- Pieces ------------------------------------------------------------------

static func _corner(c: Vector2i) -> Vector3:
	return Vector3(c.x, 0, c.y) * CORNER


static func _turn_in(c: Vector2i) -> float:
	return atan2(-c.x, -c.y) if c.y < 0 else -c.x * PI / 2


func _paint(color: Color, glows := 0.0, metal := 0.0) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(color * _bright, 1.0)
	paint.roughness = 0.45 if metal > 0.0 else 0.9
	paint.metallic = metal * 0.6
	if glows > 0.0:
		paint.emission_enabled = true
		paint.emission = color * glows
	return paint


func _shape(mesh: Mesh, at: Vector3, paint: Material, parent: Node) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = paint
	m.position = at
	parent.add_child(m)
	return m


func _box(size: Vector3, at: Vector3, paint: Material, parent: Node = self, tip := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_shape(mesh, at, paint, parent).rotation.z = tip


func _cylinder(top: float, bottom: float, tall: float, at: Vector3, paint: Material, parent: Node = self) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = tall
	mesh.radial_segments = 8 if bottom < 0.1 else 20
	mesh.rings = 0
	_shape(mesh, at, paint, parent)


func _disc(wide: float, tall: float, color: Color, at := Vector3.ZERO) -> void:
	_cylinder(wide * 0.88, wide, tall, at + Vector3(0, tall / 2, 0), _paint(color))


func _prop(model: String, at: Vector3, size: float, turn := 0.0, shade := Color.WHITE) -> void:
	var n: Node3D = load("res://assets/%s.glb" % model).instantiate()
	Fx.tint(n, Color(shade * _bright, 1.0))
	n.scale = Vector3.ONE * size
	n.position = at
	n.rotation.y = turn
	add_child(n)


func _light(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.position = at
	glow.light_color = color
	glow.light_energy = energy
	glow.omni_range = reach
	add_child(glow)
	return glow


func _make_solid() -> void:
	var size: Vector2 = SOLID[kind]
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(size.x * 2, size.y, size.x * 2)
	body.add_child(shape)
	body.position.y = size.y / 2
	add_child(body)
