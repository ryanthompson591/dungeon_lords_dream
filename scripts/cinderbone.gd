class_name Cinderbone
extends Boss
## The burnt skeleton in the square of the burning town. The ground it charges over bursts into flame.

const FIRE_EVERY := 2.2 # Metres of charge between bursts.
const FIRE_DELAY := 0.7
const FIRE_DAMAGE := 0.7 # Of its ordinary blow.

var _since_fire := 0.0
var _fires := BoneAttachment3D.new()


func _ready() -> void:
	super()
	_fires.bone_name = "chest"
	_model.find_child("Skeleton3D", true, false).add_child(_fires)
	for side: float in [-1.0, 0.0, 1.0]: # Its back and shoulders burn.
		var fire := MeshInstance3D.new()
		fire.mesh = QuadMesh.new()
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/fire.gdshader")
		paint.set_shader_parameter("own_seed", 5.0 + side * 3.0)
		paint.set_shader_parameter("strength", 0.8)
		fire.material_override = paint
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.extra_cull_margin = 3.0
		fire.position = Vector3(side * 0.24, 0.12, -0.1)
		fire.scale = Vector3(0.5, 0.75 - absf(side) * 0.2, 0.5)
		_fires.add_child(fire)
	var light := TorchLight.new()
	light.position = Vector3(0, 2.4, 0.8)
	light.strength = 3.0
	light.omni_range = 7.0
	add_child(light)


func _die() -> void:
	super()
	_fires.visible = false


func _begin(special: String) -> void:
	_since_fire = 0.0
	super(special)


func _special(hero: Hero, delta: float) -> Vector3:
	_since_fire += CHARGE_SPEED * delta
	if _since_fire >= FIRE_EVERY:
		_since_fire -= FIRE_EVERY
		var e := Eruption.new()
		e.damage = roundi(damage * FIRE_DAMAGE)
		e.delay = FIRE_DELAY
		e.position = Hero._flat(global_position)
		get_parent().add_child(e)
	return super(hero, delta)
