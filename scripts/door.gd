class_name Door
extends Node3D
## A pair of plank doors across a tunnel. Shut, they stop sight and bolts. Only the hero can open them, and
## then they stay open, for monsters too, until he sleeps.

const HALF := 1.5 # Half the width of the tunnel.
const HEIGHT := 2.3
const OPEN_TURN := deg_to_rad(100)

var is_open := false

var _leaves: Array[Node3D] = []
var _block: CollisionShape3D


## In the dream it is only for show.
func setup(with_collision: bool) -> void:
	add_child(load("res://assets/props/timber_frame.glb").instantiate())
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load("res://assets/props/timber_frame_color.jpg")
	wood.albedo_color = Color(1.25, 1.05, 0.85) if with_collision else Color(5.0, 3.6, 2.0) # Brighter from up in the dream.
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3.ONE * 0.5
	wood.roughness = 0.9
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("3a3634")
	iron.metallic = 0.5
	iron.roughness = 0.6
	for s: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position.x = s * HALF
		add_child(leaf)
		_leaves.append(leaf)
		var plank := HALF / 3
		for i in 3:
			var tall := HEIGHT - 0.05 * ((i * 2) % 3)
			_box(leaf, Vector3(plank - 0.03, tall, 0.12), Vector3(-s * plank * (i + 0.5), tall / 2, 0), wood)
		for y: float in [0.5, 1.75]:
			_box(leaf, Vector3(HALF - 0.08, 0.13, 0.17), Vector3(-s * HALF / 2, y, 0), iron)
		_box(leaf, Vector3(0.09, 0.26, 0.26), Vector3(-s * (HALF - 0.16), 1.1, 0), iron)
	if not with_collision:
		return
	var body := StaticBody3D.new()
	_block = CollisionShape3D.new()
	_block.shape = BoxShape3D.new()
	_block.shape.size = Vector3(DungeonView.TILE, 4, 0.4)
	_block.position.y = 2
	body.add_child(_block)
	add_child(body)


## Swings away from `from`, where the hero stands.
func open(from: Vector3, suddenly := false) -> void:
	if is_open:
		return
	is_open = true
	_block.set_deferred("disabled", true)
	var away := -signf(to_local(from).z) if absf(to_local(from).z) > 0.01 else 1.0
	for i in 2:
		_swing(_leaves[i], away * OPEN_TURN * (-1.0 if i == 0 else 1.0) * -1.0, suddenly)


func _swing(leaf: Node3D, to: float, suddenly: bool) -> void:
	if suddenly:
		leaf.rotation.y = to
		return
	leaf.create_tween().tween_property(leaf, "rotation:y", to, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _box(parent: Node3D, size: Vector3, at: Vector3, paint: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	m.position = at
	m.material_override = paint
	parent.add_child(m)
