class_name Door
extends Node3D
## A pair of plank doors across a tunnel. Shut, they stop sight, bolts and noise. The hero opens and closes
## them; a monster that is hunting him has to force them.

const HALF := 1.5 # Half the width of the tunnel.
const HEIGHT := 2.3
const OPEN_TURN := deg_to_rad(100)
const FORCED_AFTER := 1.4 # Seconds a monster needs.
const FORCE_RANGE := 2.6

var is_open := false

var _leaves: Array[Node3D] = []
var _block: CollisionShape3D
var _forced := 0.0
var _next_thump := 0.0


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
		set_physics_process(false)
		return
	var body := StaticBody3D.new()
	_block = CollisionShape3D.new()
	_block.shape = BoxShape3D.new()
	_block.shape.size = Vector3(DungeonView.TILE, 4, 0.4)
	_block.position.y = 2
	body.add_child(_block)
	add_child(body)


## Swings away from `from`, whoever is opening it.
func open(from: Vector3, suddenly := false) -> void:
	if is_open:
		return
	is_open = true
	_forced = 0.0
	_block.set_deferred("disabled", true)
	var away := -signf(to_local(from).z) if absf(to_local(from).z) > 0.01 else 1.0
	for i in 2:
		_swing(_leaves[i], away * OPEN_TURN * (-1.0 if i == 0 else 1.0) * -1.0, suddenly)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_block.set_deferred("disabled", false)
	for leaf in _leaves:
		_swing(leaf, 0.0, false)
	Sfx.play_at("place", global_position)


## True if someone stands in the way, so it can't be closed.
func is_blocked() -> bool:
	for body: Node3D in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("hero"):
		var at := to_local(body.global_position)
		if absf(at.z) < 0.8 and absf(at.x) < HALF + 0.5:
			return true
	return false


func _physics_process(delta: float) -> void:
	if is_open:
		return
	var pusher: Monster = null
	for m: Monster in get_tree().get_nodes_in_group("enemies"):
		if not m.state in [Monster.State.DORMANT, Monster.State.RISING] and m.global_position.distance_to(global_position) < FORCE_RANGE:
			pusher = m
	if pusher == null:
		_forced = 0.0
		_next_thump = 0.0
		return
	_forced += delta
	if _forced >= FORCED_AFTER:
		Sfx.play_at("slam", global_position)
		Fx.burst(get_parent(), global_position + Vector3.UP * 1.2, Color("7a5a3a"), 18, 6.0)
		open(pusher.global_position)
	elif _forced >= _next_thump:
		_next_thump = _forced + 0.45
		Sfx.play_at("block", global_position)
		for leaf in _leaves: # Shudders.
			var tween := leaf.create_tween()
			tween.tween_property(leaf, "rotation:y", 0.06, 0.05)
			tween.tween_property(leaf, "rotation:y", 0.0, 0.12)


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
