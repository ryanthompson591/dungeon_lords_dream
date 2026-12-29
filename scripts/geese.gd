class_name Geese
extends Node3D
## The stolen geese in their cage, in the orc camp. They run off when the Orc Chief falls.

const FLOCK := 5
const HALF := 1.3
const TALL := 1.7
const WOOD := Color("6a4a2c")

var _flock: Array[Node3D] = []
var _age := 0.0
var _free := false
var _cage := Node3D.new()


func _ready() -> void:
	add_to_group("geese")
	add_child(_cage)
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var along := side.cross(Vector3.UP)
		for i in 5:
			_box(_cage, Vector3(0.09, TALL, 0.09), side * HALF + along * (i - 2) * HALF / 2 + Vector3.UP * TALL / 2, WOOD)
		_box(_cage, Vector3(0.1, 0.1, 0.1) + along.abs() * HALF * 2, side * HALF + Vector3.UP * TALL, WOOD)
	for i in FLOCK:
		var goose := _goose()
		goose.position = Vector3(0.7 if i else 0.0, 0, 0).rotated(Vector3.UP, TAU * i / (FLOCK - 1))
		goose.rotation.y = randf() * TAU
		add_child(goose)
		_flock.append(goose)


func _process(delta: float) -> void:
	_age += delta
	for i in _flock.size():
		var goose := _flock[i]
		if _free:
			goose.position += goose.basis.z.normalized() * 5.0 * delta
			goose.position.y = absf(sin(_age * 14.0 + i)) * 0.25
		else:
			goose.position.y = maxf(sin(_age * 3.0 + i * 1.7), 0.0) * 0.08


## Off they go, and gone before they reach the walls.
func set_free() -> void:
	if _free:
		return
	_free = true
	_cage.queue_free()
	Fx.burst(get_parent(), global_position + Vector3.UP, Color.WHITE, 30, 6.0)
	Fx.float_text(get_parent(), global_position + Vector3.UP * 2.2, "Honk!", Color.WHITE, 1.4)
	for i in _flock.size():
		_flock[i].rotation.y = lerpf(-0.5, 1.6, float(i) / FLOCK)
	var gone := create_tween()
	gone.tween_interval(1.6)
	gone.tween_callback(queue_free)


func _goose() -> Node3D:
	var goose := Node3D.new()
	_ball(goose, Vector3(0.27, 0.23, 0.4), Vector3(0, 0.4, 0), Color("f4f2ea"))
	_ball(goose, Vector3(0.09, 0.3, 0.09), Vector3(0, 0.72, 0.28), Color("f4f2ea"))
	_ball(goose, Vector3(0.12, 0.11, 0.15), Vector3(0, 0.99, 0.32), Color("f4f2ea"))
	_ball(goose, Vector3(0.05, 0.04, 0.12), Vector3(0, 0.97, 0.47), Color("f08a24"))
	for side: float in [-0.1, 0.1]:
		_box(goose, Vector3(0.04, 0.22, 0.04), Vector3(side, 0.11, 0), Color("f08a24"))
	return goose


func _ball(to: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 14
	mesh.rings = 7
	_add(to, mesh, at, color).scale = size


func _box(to: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(to, mesh, at, color)


func _add(to: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = StandardMaterial3D.new()
	part.material_override.albedo_color = color
	part.material_override.roughness = 0.8
	part.position = at
	to.add_child(part)
	return part
