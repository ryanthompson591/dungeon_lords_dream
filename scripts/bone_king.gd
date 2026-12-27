class_name BoneKing
extends Boss
## A giant Bone Guard in gilded bones, on the town's stolen gold. His great shield takes half of every blow from the
## front, except while he swings and recovers.

const COVERS := 80.0 # Degrees to either side.


func _ready() -> void:
	super()
	var bones: Skeleton3D = _model.find_child("Skeleton3D", true, false)
	var hand := BoneAttachment3D.new()
	hand.bone_name = "handslot.l"
	bones.add_child(hand)
	hand.add_child(load("res://assets/weapons/shield_old.glb").instantiate())
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	bones.add_child(head)
	head.add_child(_crown())


func take_hit(from: Vector3, amount: int, push: float) -> void:
	if state == State.CHASE and _facing.angle_to(Hero._flat(from - global_position)) <= deg_to_rad(COVERS):
		Sfx.play_at("block", global_position)
		amount = ceili(amount / 2.0)
	super(from, amount, push)


static func _crown() -> Node3D:
	const POINTS := 7
	const WIDE := 0.21
	var crown := Node3D.new()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Ui.GOLD
	gold.metallic = 0.5
	gold.roughness = 0.35
	gold.emission_enabled = true
	gold.emission = Color("6b4310")
	var band := MeshInstance3D.new()
	band.mesh = TorusMesh.new()
	band.mesh.inner_radius = WIDE - 0.03
	band.mesh.outer_radius = WIDE + 0.03
	band.material_override = gold
	crown.add_child(band)
	for i in POINTS:
		var point := MeshInstance3D.new()
		point.mesh = PrismMesh.new()
		point.mesh.size = Vector3(0.12, 0.18, 0.03)
		point.material_override = gold
		point.position = Vector3(0, 0.09, WIDE).rotated(Vector3.UP, TAU * i / POINTS)
		point.rotation.y = TAU * i / POINTS
		crown.add_child(point)
	crown.position.y = 0.36
	return crown
