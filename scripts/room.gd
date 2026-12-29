class_name Room
extends Node3D
## The inside of a building: walls, furniture and lights. The front wall is left out so the camera can
## see in. After build(), it says where people can be and what can be used.

const WALL := 3.7
const PROPS := "res://assets/%s.glb"
const WARM := Color("ffb066")

var size := Vector2(12, 9)
var seats: Array[Dictionary] = [] # {"at", "turn", "anim"}: places for whoever is in.
var staff := {} # The same, for whoever runs the place. Empty if nobody does.
var things := {} # Name -> where to stand to use it.

var _wood := paint(0, Color("7a5233"))
var _dark := paint(0, Color("4a3020"), 0.4)
var _upright := paint(0, Color("4a3020"), 0.4, true)
var _stone := paint(1, Color("77726c"), 0.42)
var _iron := metal(Color("3b3d42"))
var _steel := metal(Color("9aa0a8"))
var _brass := metal(Color("b98a3a"))


func build(kind: String) -> void:
	match kind:
		"blacksmith": _blacksmith()
		"tavern": _tavern()
		"house": _manor() if Game.town.has_manor() else _house()
		"inn": _inn()
		"church": _church()
		"guild": _guild()
		"store": _store()
		"treasury": _treasury()
		"bank": _bank()
		"farm": _farm()
		"mill": _mill()
		_: _cottage()


func door() -> Vector3:
	return Vector3(0, 0, size.y / 2 - 0.7)


# --- The buildings -----------------------------------------------------------

func _blacksmith() -> void:
	_shell(Vector2(12, 8.5), paint(1, Color("6d675f"), 0.42), paint(1, Color("4d4842"), 0.7))
	# The forge: a stone hearth full of coals under a hood.
	box(Vector3(-3.9, 0, -3.1), Vector3(2.8, 0.95, 1.9), _stone, true)
	box(Vector3(-3.9, 0.95, -3.1), Vector3(2.1, 0.08, 1.3), glowing(Color("d9380c"), 0.9))
	for i in 9:
		box(Vector3(-4.7 + (i % 5) * 0.4, 0.98, -3.5 + (i / 5) * 0.55 + (i % 2) * 0.2), Vector3(0.3, 0.16, 0.26), paint(1, Color("241e1c"), 0.5), false, i * 1.3)
	box(Vector3(-3.9, 2.35, -3.4), Vector3(2.9, 0.35, 1.5), _stone)
	box(Vector3(-3.9, 2.7, -3.6), Vector3(1.5, 1.6, 1.0), _stone)
	_fire(Vector3(-3.9, 1.1, -3.1), 1.7, 5.5, true)
	# The anvil on its stump.
	cylinder(Vector3(-1.2, 0, -0.9), 0.48, 0.55, _upright, true)
	box(Vector3(-1.2, 0.55, -0.9), Vector3(0.5, 0.16, 0.4), _iron)
	box(Vector3(-1.2, 0.71, -0.9), Vector3(0.28, 0.16, 0.28), _iron)
	box(Vector3(-1.2, 0.87, -0.9), Vector3(1.0, 0.2, 0.36), _steel)
	box(Vector3(-1.3, 1.07, -0.9), Vector3(0.75, 0.04, 0.09), glowing(Color("ff5a1a"), 0.8), false, 0.15)
	# A quench barrel, a workbench and what he has for sale on the wall.
	cylinder(Vector3(-1.9, 0, -3.3), 0.5, 0.95, _upright, true)
	cylinder(Vector3(-1.9, 0.9, -3.3), 0.43, 0.06, metal(Color("2f4a55")))
	_table(Vector3(4.3, 0, -1.2), Vector2(1.5, 3.6))
	box(Vector3(4.2, 1.0, -0.4), Vector3(0.5, 0.1, 0.3), _steel)
	model("weapons/sword_1handed", Vector3(4.2, 1.05, -1.9), Vector3(PI / 2, 0.3, 0), 1.3)
	box(Vector3(2.0, 1.75, -4.12), Vector3(4.6, 0.12, 0.14), _dark)
	box(Vector3(2.0, 2.75, -4.12), Vector3(4.6, 0.12, 0.14), _dark)
	var arms := ["sword_1handed", "axe_1handed", "sword_2handed", "axe_2handed"]
	for i in arms.size():
		model("weapons/" + arms[i], Vector3(0.2 + i * 0.75, 1.75, -4.0), Vector3(0, PI / 2, 0), 1.15)
	model("weapons/shield_badge", Vector3(3.4, 2.3, -4.0), Vector3.ZERO, 1.3)
	_barrel(Vector3(5.1, 0, 2.6))
	box(Vector3(-5.1, 0, 2.6), Vector3(1.1, 0.9, 1.1), _wood, true, 0.2)
	box(Vector3(-5.2, 0.9, 2.5), Vector3(0.7, 0.6, 0.7), _wood, false, -0.3)
	_barrel(Vector3(-4.0, 0, 3.2))
	_lantern(Vector3(2.4, 2.9, 0.2))
	staff = {"at": Vector3(-1.2, 0, -1.75), "turn": 0.0, "anim": "1H_Melee_Attack_Chop"}
	things = {"staff": Vector3(-1.2, 0, 0.2)}


func _tavern() -> void:
	_shell(Vector2(14, 10), paint(2, Color("a98c62")), _wood)
	# The bar, with kegs and bottles behind it.
	box(Vector3(3.2, 0, -2.3), Vector3(5.2, 1.05, 0.7), _upright, true)
	box(Vector3(3.2, 1.05, -2.3), Vector3(5.5, 0.12, 0.95), _wood)
	for y: float in [1.35, 2.15]:
		box(Vector3(3.2, y, -4.78), Vector3(5.0, 0.09, 0.42), _dark)
	for i in 12:
		model("dungeon/bottle_A_green", Vector3(0.95 + i * 0.4, 1.44 if i % 3 else 2.24, -4.78), Vector3(0, i, 0), 0.8 + 0.1 * (i % 3))
	for x: float in [1.4, 5.2]:
		_barrel(Vector3(x, 0, -4.3))
	for x: float in [1.6, 2.4, 4.9]:
		_mug(Vector3(x, 1.17, -2.2))
	_hearth(Vector3(-4.2, 0, -4.55))
	# Round tables with stools. Guests fill them in this order, spread between the tables.
	var tables: Array[Vector3] = [Vector3(-3.7, 0, -0.6), Vector3(3.6, 0, 1.2), Vector3(-3.9, 0, 2.9)]
	for side: Array in [[0, PI * 0.5], [1, -PI * 0.5], [2, PI * 0.5], [0, -PI * 0.5], [1, PI * 0.5], [2, -PI * 0.5]]:
		_seat(tables[side[0]] - Vector3(sin(side[1]), 0, cos(side[1])) * 1.25, side[1])
	for t in tables:
		cylinder(t + Vector3(0, 0.88, 0), 0.85, 0.1, _wood)
		cylinder(t, 0.14, 0.88, _upright)
		_solid(t + Vector3.UP * 0.5, Vector3(1.4, 1, 1.4))
		_candle(t + Vector3(0, 0.98, 0))
		_mug(t + Vector3(-0.45, 0.98, 0.25))
		_mug(t + Vector3(0.5, 0.98, -0.2))
	_barrel(Vector3(6.0, 0, 3.8))
	_lantern(Vector3(0.2, 3.0, 0.5))
	staff = {"at": Vector3(3.2, 0, -3.3), "turn": 0.0, "anim": "Idle"}
	things = {"staff": Vector3(3.2, 0, -1.4)}


func _house() -> void:
	_shell(Vector2(10, 8), paint(2, Color("9c8767")), _wood)
	if Game.laura_up:
		_place(Vector3(-0.3, 0, -2.3), 0.35) # Laura, by the hearth
	if Game.laura_home and not Game.laura_up:
		_bed(Vector3(-3.4, 0, -2.4), Color.TRANSPARENT)
		var laura := Sleeper.new(Townsfolk.model_of("laura"), ["Skirt", "Shawl"])
		laura.position = Vector3(-3.4, 0, -2.4)
		add_child(laura)
	else:
		_bed(Vector3(-3.4, 0, -2.4), Color("7c2f35"))
	_hearth(Vector3(1.6, 0, -3.55))
	_rug(Vector3(0.6, 0, 0.6), Vector2(3.6, 2.2), Color("6b3038"))
	_table(Vector3(3.6, 0, 0.4), Vector2(1.3, 1.9))
	_stool(Vector3(2.5, 0, 0.4))
	_candle(Vector3(3.6, 1.0, 0.1))
	_mug(Vector3(3.5, 1.0, 0.8))
	model("props/chest", Vector3(-4.2, 0, 1.2), Vector3(0, PI / 2, 0), 1.0)
	_solid(Vector3(-4.2, 0.5, 1.2), Vector3(1.0, 1, 1.5))
	things = {"bed": Vector3(-2.0, 0, -1.9), "chest": Vector3(-3.0, 0, 1.2)}


## The house once it is a manor: a hall with a long table, and his bed at the end of it.
func _manor() -> void:
	_shell(Vector2(14, 10), paint(2, Color("b09a74")), _wood)
	if Game.laura_up:
		_place(Vector3(1.0, 0, -3.1), 0.3) # Laura, by the hearth
	var bed := Vector3(-5.2, 0, -3.2)
	if Game.laura_home and not Game.laura_up:
		_bed(bed, Color.TRANSPARENT)
		var laura := Sleeper.new(Townsfolk.model_of("laura"), ["Skirt", "Shawl"])
		laura.position = bed
		add_child(laura)
	else:
		_bed(bed, Color("7c2f35"))
	_hearth(Vector3(2.6, 0, -4.55))
	_rug(Vector3(-3.6, 0, -1.0), Vector2(3.0, 2.0), Color("34506b"))
	_rug(Vector3(2.4, 0, 0.7), Vector2(6.4, 3.8), Color("6b3038"))
	_table(Vector3(2.4, 0, 0.6), Vector2(4.6, 1.4))
	for x: float in [0.9, 2.4, 3.9]:
		_stool(Vector3(x, 0, -0.6))
		_stool(Vector3(x, 0, 1.8))
	for x: float in [1.4, 3.4]:
		_candle(Vector3(x, 1.0, 0.6))
	_mug(Vector3(0.7, 1.0, 0.9))
	_mug(Vector3(2.5, 1.0, 0.2))
	# Banners on the back wall, on either side of the hearth.
	for x: float in [-1.6, 0.0, 5.2]:
		box(Vector3(x, 1.5, -4.86), Vector3(0.85, 1.9, 0.05), cloth(Color("4c5a34")))
		box(Vector3(x, 3.4, -4.84), Vector3(1.05, 0.09, 0.1), _dark)
		box(Vector3(x, 2.2, -4.82), Vector3(0.34, 0.34, 0.04), _brass, false, 0.0, PI / 4)
	box(Vector3(6.3, 0, -1.4), Vector3(0.9, 2.2, 2.2), _dark, true) # A cupboard
	_barrel(Vector3(6.0, 0, 3.8))
	model("props/chest", Vector3(-6.2, 0, 1.2), Vector3(0, PI / 2, 0), 1.0)
	_solid(Vector3(-6.2, 0.5, 1.2), Vector3(1.0, 1, 1.5))
	_lantern(Vector3(-3.0, 3.0, 0.5))
	things = {"bed": bed + Vector3(1.4, 0, 0.5), "chest": Vector3(-5.0, 0, 1.2)}


func _cottage() -> void:
	_shell(Vector2(10, 8), paint(2, Color("a3906d")), _dark)
	_hearth(Vector3(0, 0, -3.55))
	_bed(Vector3(-3.6, 0, -2.4), Color("4f6048"))
	_bed(Vector3(3.6, 0, -2.4), Color("5a4a6a"))
	_table(Vector3(-2.8, 0, 1.5), Vector2(1.9, 1.3))
	_candle(Vector3(-2.8, 1.0, 1.4))
	_seat(Vector3(-4.2, 0, 1.5), PI / 2)
	_place(Vector3(1.7, 0, -1.2), -0.5)
	_place(Vector3(3.6, 0, 1.0), -1.2)
	_place(Vector3(-1.2, 0, -1.5), 0.4)
	_place(Vector3(1.6, 0, 1.6), 0.2)


func _farm() -> void:
	_shell(Vector2(12, 8.5), paint(0, Color("6e4a30"), 0.4, true), paint(2, Color("7a6440")))
	# Hay along the back, and the harvest in front of it.
	for i in 7:
		box(Vector3(-4.8 + (i % 4) * 1.5, 0.85 * (i / 4), -3.4 + 0.1 * (i % 2)), Vector3(1.4, 0.85, 1.1), cloth(Color("b8973f")), false, 0.06 * (i % 3 - 1))
	_solid(Vector3(-2.6, 0.9, -3.4), Vector3(6.0, 1.8, 1.3))
	var crop := [Color("e8dcc4"), Color("d8701c"), Color("5c8a34"), Color("9a3a62")]
	for bin in 3:
		var at := Vector3(2.2 + bin * 1.35, 0, -3.2)
		box(at, Vector3(1.2, 0.7, 1.2), _wood, true)
		for i in 9:
			var ball := SphereMesh.new()
			ball.radius = 0.2
			ball.height = 0.34
			_show(ball, at + Vector3(-0.36 + (i % 3) * 0.36, 0.76, -0.36 + (i / 3) * 0.36), cloth(crop[bin]), Vector3(i, i * 2.0, 0))
	_table(Vector3(3.6, 0, 0.6), Vector2(2.0, 1.2))
	_candle(Vector3(3.2, 1.0, 0.5))
	cylinder(Vector3(4.0, 1.0, 0.7), 0.26, 0.3, _iron) # His pot
	_stool(Vector3(3.6, 0, 1.7))
	_bed(Vector3(-4.6, 0, 0.6), Color("6a5a34"))
	for at: Vector3 in [Vector3(5.1, 0, 2.8), Vector3(4.3, 0, 3.1)]:
		_sack(at)
	_barrel(Vector3(-5.0, 0, 3.2))
	_lantern(Vector3(0.4, 3.0, 0.2))
	staff = {"at": Vector3(1.2, 0, -1.6), "turn": 0.2, "anim": "Idle"}
	things = {"staff": Vector3(1.2, 0, -0.6)}
	_place(Vector3(-1.6, 0, -1.4), 0.4)
	_place(Vector3(-1.2, 0, 1.8), 1.0)


func _mill() -> void:
	_shell(Vector2(10, 8), paint(2, Color("a99a78")), _wood)
	# The stones on their stand, with the shaft from the sails coming down to them.
	box(Vector3(0, 0, -1.9), Vector3(2.9, 0.7, 2.5), _upright, true)
	cylinder(Vector3(0, 0.7, -1.9), 1.12, 0.28, _stone)
	cylinder(Vector3(0, 1.0, -1.9), 1.05, 0.3, _stone)
	cylinder(Vector3(0, 1.3, -1.9), 0.12, 2.3, _dark)
	cylinder(Vector3(0, 2.7, -1.9), 0.95, 0.14, _wood)
	for i in 10:
		box(Vector3(cos(TAU * i / 10), 0, sin(TAU * i / 10)) * 1.0 + Vector3(0, 2.68, -1.9), Vector3(0.16, 0.18, 0.12), _dark, false, -TAU * i / 10)
	box(Vector3(1.75, 0, -1.6), Vector3(0.6, 0.5, 1.0), _wood, true)
	box(Vector3(1.75, 0.46, -1.6), Vector3(0.5, 0.06, 0.9), cloth(Color("e6dcc0")))
	for at: Vector3 in [Vector3(-4.2, 0, -3.1), Vector3(-3.4, 0, -3.3), Vector3(-4.3, 0, -2.2), Vector3(4.2, 0, -3.0), Vector3(4.3, 0, -2.1)]:
		_sack(at)
	_table(Vector3(-3.4, 0, 1.4), Vector2(1.8, 1.2))
	for i in 4:
		box(Vector3(-4.0 + i * 0.4, 1.0, 1.4 + 0.1 * (i % 2)), Vector3(0.3, 0.18, 0.5), cloth(Color("b07a3c")), false, 0.2 * (i % 3 - 1))
	_barrel(Vector3(4.1, 0, 2.8))
	_lantern(Vector3(-2.2, 3.0, 0.3))
	_lantern(Vector3(2.6, 3.0, 0.3))
	_place(Vector3(3.0, 0, 0.4), -0.6)
	_place(Vector3(-1.8, 0, 0.9), 0.5)


func _inn() -> void:
	_shell(Vector2(13, 8.5), paint(2, Color("a08a5c")), _wood)
	var covers := [Color("6b3038"), Color("3e5668"), Color("5f6238")]
	for i in 3:
		_bed(Vector3(-5.0 + i * 2.7, 0, -2.7), covers[i])
	_hearth(Vector3(4.3, 0, -3.8))
	_rug(Vector3(3.8, 0, -0.6), Vector2(3.2, 2.2), Color("3e4a5e"))
	_table(Vector3(-4.6, 0, 2.0), Vector2(2.0, 1.1))
	box(Vector3(-4.6, 1.0, 2.0), Vector3(0.7, 0.07, 0.45), paint(2, Color("d8c9a0")))
	_candle(Vector3(-3.9, 1.0, 1.9))
	_lantern(Vector3(-1.2, 3.0, 0.6))
	_place(Vector3(2.6, 0, -1.6), 0.5)
	_place(Vector3(5.2, 0, -0.8), -0.9)
	_place(Vector3(-2.3, 0, -0.2), 0.2)
	things = {"bed": Vector3(0.4, 0, -0.9), "book": Vector3(-4.6, 0, 3.1)}


func _church() -> void:
	_shell(Vector2(11, 12), paint(1, Color("8b8578"), 0.55), paint(1, Color("67625a"), 0.8))
	_rug(Vector3(0, 0, 0.6), Vector2(1.7, 9.0), Color("6a2a34"))
	box(Vector3(0, 0, -4.6), Vector3(5.0, 0.22, 2.2), _stone, true)
	box(Vector3(0, 0.22, -4.9), Vector3(2.4, 0.95, 0.9), _stone, true)
	box(Vector3(0, 1.17, -4.9), Vector3(2.6, 0.06, 1.0), cloth(Color("d9d2c0")))
	box(Vector3(0, 1.23, -5.0), Vector3(0.1, 0.9, 0.1), _brass)
	box(Vector3(0, 1.75, -5.0), Vector3(0.5, 0.1, 0.1), _brass)
	for x: float in [-0.95, 0.95]:
		_candle(Vector3(x, 1.23, -4.9))
	var glass := [Color("c43c4c"), Color("3f74c4"), Color("d9a53a"), Color("3f9a68")]
	for w: float in [-3.4, 3.4]:
		for i in 8:
			box(Vector3(w - 0.24 + (i % 2) * 0.48, 1.3 + (i / 2) * 0.5, -5.93), Vector3(0.44, 0.46, 0.06), glowing(glass[(i * 3 + i / 2) % 4], 0.9))
	for row in 4:
		for x: float in [-2.9, 2.9]:
			var at := Vector3(x, 0, -1.6 + row * 1.6)
			box(at + Vector3(0, 0.45, 0), Vector3(3.2, 0.1, 0.55), _wood)
			box(at + Vector3(0, 0, 0.3), Vector3(3.2, 1.05, 0.1), _wood)
			_solid(at + Vector3(0, 0.5, 0.05), Vector3(3.2, 1, 0.7))
	# A stand of candles for the dead.
	_table(Vector3(-4.4, 0, -3.6), Vector2(1.2, 0.7))
	for i in 5:
		_candle(Vector3(-4.85 + i * 0.22, 1.0, -3.6 + 0.14 * (i % 2)), i == 2)
	for z: float in [-2.6, 2.4]:
		_lantern(Vector3(0, 3.3, z))
	staff = {"at": Vector3(1.0, 0.0, -3.0), "turn": 0.0, "anim": "Idle"}
	things = {"staff": Vector3(1.0, 0, -2.4), "candles": Vector3(-4.0, 0, -2.7)}


func _guild() -> void:
	_shell(Vector2(13, 9.5), paint(1, Color("736d62"), 0.45), _dark)
	_rug(Vector3(0, 0, 1.0), Vector2(6.0, 3.0), Color("2f4a3a"))
	_table(Vector3(0, 0, 0.6), Vector2(4.4, 1.5))
	for x: float in [-1.4, 1.2]:
		_candle(Vector3(x, 1.0, 0.5))
	_mug(Vector3(0.2, 1.0, 0.9))
	box(Vector3(-0.3, 1.0, 0.4), Vector3(1.1, 0.02, 0.8), paint(2, Color("d3bf8c")), false, 0.1)
	# The notice board.
	box(Vector3(0, 1.05, -4.62), Vector3(3.2, 1.9, 0.12), _dark)
	for i in 7:
		box(Vector3(-1.2 + (i % 4) * 0.75, 1.25 + (i / 4) * 0.85 + 0.1 * (i % 2), -4.54), Vector3(0.45, 0.6, 0.02), paint(2, Color("d8c79a")), false, 0.0, 0.06 * (i % 3 - 1))
	for x: float in [-3.3, 3.3]:
		box(Vector3(x, 1.1, -4.6), Vector3(1.0, 2.2, 0.05), cloth(Color("2f5a40")))
		model("weapons/shield_round", Vector3(x, 2.2, -4.5), Vector3.ZERO, 1.1)
	model("weapons/axe_2handed", Vector3(-5.4, 1.2, -4.5), Vector3(0, PI / 2, 0), 1.2)
	model("weapons/sword_2handed", Vector3(5.4, 1.2, -4.5), Vector3(0, PI / 2, 0), 1.2)
	# A straw man to practise on.
	cylinder(Vector3(5.0, 0, 1.6), 0.1, 1.9, _upright)
	cylinder(Vector3(5.0, 0.8, 1.6), 0.32, 0.8, cloth(Color("b89a55")), true)
	box(Vector3(5.0, 1.4, 1.6), Vector3(1.3, 0.12, 0.12), _dark)
	cylinder(Vector3(5.0, 1.7, 1.6), 0.2, 0.36, cloth(Color("b89a55")))
	for x: float in [-3.4, 3.4]:
		_lantern(Vector3(x, 3.0, -0.6))
	_seat(Vector3(-2.9, 0, 0.6), PI / 2)
	_seat(Vector3(2.9, 0, 0.6), -PI / 2)
	_place(Vector3(3.6, 0, -2.4), -0.3)
	_place(Vector3(-4.4, 0, -1.8), 0.6)
	things = {"board": Vector3(0, 0, -3.3), "roster": Vector3(0, 0, 1.9)}


func _store() -> void:
	_shell(Vector2(12, 8.5), paint(2, Color("a98f66")), _wood)
	# The counter, with scales on it.
	box(Vector3(2.4, 0, -1.5), Vector3(4.6, 1.0, 0.8), _upright, true)
	box(Vector3(2.4, 1.0, -1.5), Vector3(4.9, 0.1, 1.05), _wood)
	cylinder(Vector3(1.2, 1.1, -1.5), 0.16, 0.05, _brass)
	cylinder(Vector3(1.2, 1.1, -1.5), 0.025, 0.55, _brass)
	box(Vector3(1.2, 1.62, -1.5), Vector3(0.8, 0.04, 0.04), _brass)
	for s: float in [-0.38, 0.38]:
		cylinder(Vector3(1.2 + s, 1.3, -1.5), 0.15, 0.03, _brass)
		cylinder(Vector3(1.2 + s, 1.3, -1.5), 0.01, 0.34, _brass)
	box(Vector3(3.6, 1.1, -1.45), Vector3(0.7, 0.07, 0.5), paint(2, Color("d8c9a0")), false, 0.2)
	_candle(Vector3(4.4, 1.1, -1.6))
	# Shelves of whatever people parted with.
	for y: float in [0.7, 1.5, 2.3]:
		box(Vector3(2.4, y, -3.95), Vector3(5.6, 0.09, 0.5), _dark)
		box(Vector3(-3.4, y, -3.95), Vector3(3.6, 0.09, 0.5), _dark)
	for x: float in [-5.2, -1.6, -0.4, 5.2]:
		box(Vector3(x, 0, -3.95), Vector3(0.12, 2.9, 0.5), _upright)
	var cloths := [Color("6b3038"), Color("3e5668"), Color("5f6238"), Color("8a6a3a"), Color("5a4a6a")]
	for i in 9:
		box(Vector3(0.1 + (i % 5) * 0.55, 0.79 + (i / 5) * 0.16, -3.95), Vector3(0.48, 0.15, 0.4), cloth(cloths[(i * 3) % 5]), false, 0.05 * (i % 3 - 1))
	for i in 7:
		model("dungeon/bottle_A_green", Vector3(3.2 + i * 0.27, 0.79, -3.95), Vector3(0, i, 0), 0.8 + 0.1 * (i % 3))
	for i in 5:
		cylinder(Vector3(0.1 + i * 0.42, 1.59, -3.95), 0.15, 0.28 + 0.07 * (i % 3), _brass if i % 2 else _steel)
	for i in 6:
		box(Vector3(2.7 + i * 0.16, 1.59, -3.95), Vector3(0.12, 0.42 + 0.05 * (i % 3), 0.32), cloth(cloths[(i * 2) % 5]))
	for i in 4:
		_mug(Vector3(4.1 + i * 0.25, 1.59, -3.9))
	model("weapons/shield_round", Vector3(0.6, 2.85, -3.8), Vector3(-0.15, 0, 0), 0.8)
	model("weapons/shield_badge", Vector3(4.4, 2.85, -3.8), Vector3(-0.15, 0, 0), 0.8)
	model("weapons/axe_1handed", Vector3(2.0, 2.45, -3.85), Vector3(0, 0, PI / 2), 1.0)
	model("weapons/sword_1handed", Vector3(3.6, 2.5, -3.75), Vector3(PI / 2, 0, PI / 2), 1.0)
	for i in 5:
		cylinder(Vector3(-4.7 + i * 0.6, 0.79, -3.95), 0.2, 0.4, _upright)
	for i in 4:
		box(Vector3(-4.6 + i * 0.75, 1.59, -3.95), Vector3(0.55, 0.4, 0.4), _wood, false, 0.1 * (i % 3 - 1))
	for i in 6:
		cylinder(Vector3(-4.8 + i * 0.5, 2.39, -3.95), 0.13, 0.32, cloth(cloths[i % 5]))
	_solid(Vector3(0, 1, -3.95), Vector3(12, 2, 0.6))
	# Sacks, barrels and crates on the floor.
	_barrel(Vector3(-5.1, 0, 0.6))
	_barrel(Vector3(-5.0, 0, 1.7))
	box(Vector3(-4.9, 0, 3.0), Vector3(1.2, 0.9, 1.0), _wood, true, 0.15)
	box(Vector3(-5.0, 0.9, 3.0), Vector3(0.7, 0.6, 0.7), _wood, false, -0.3)
	for at: Vector3 in [Vector3(5.1, 0, 1.4), Vector3(4.7, 0, 2.2), Vector3(5.3, 0, 2.4)]:
		_sack(at)
	_rug(Vector3(0.4, 0, 1.2), Vector2(3.4, 2.0), Color("3f5a4c"))
	_lantern(Vector3(-2.4, 2.9, 0.2))
	_lantern(Vector3(2.6, 3.0, 0.4))
	staff = {"at": Vector3(2.6, 0, -2.6), "turn": 0.0, "anim": "Idle"}
	things = {"staff": Vector3(2.6, 0, -0.5), "shelves": Vector3(-3.0, 0, -3.0)}


func _treasury() -> void:
	_shell(Vector2(10, 8), paint(1, Color("5f5d5c"), 0.6), paint(1, Color("4b4947"), 0.8))
	_rug(Vector3(0, 0, 0.8), Vector2(2.0, 5.2), Color("5a2630"))
	# A step at the back, with the great chest on it and gold round its feet.
	box(Vector3(0, 0, -2.9), Vector3(5.6, 0.2, 1.9), _stone, true)
	model("props/chest", Vector3(0, 0.2, -3.0), Vector3.ZERO, 1.7)
	_solid(Vector3(0, 0.9, -3.0), Vector3(2.5, 1.6, 1.7))
	for i in 26:
		var turn := i * 2.4
		cylinder(Vector3(cos(turn) * (1.45 + 0.02 * i), 0.2 + 0.03 * (i % 3), -2.75 + sin(turn) * 0.7), 0.09, 0.03, _brass)
	# Racks along the walls, and iron bars across the windows.
	for s: float in [-1.0, 1.0]:
		for y: float in [0.55, 1.3, 2.05]:
			box(Vector3(s * 4.6, y, -0.9), Vector3(0.6, 0.08, 3.6), _dark)
		for z: float in [-2.7, -0.9, 0.9]:
			box(Vector3(s * 4.6, 0, z), Vector3(0.6, 2.5, 0.1), _upright)
		_solid(Vector3(s * 4.6, 1, -0.9), Vector3(0.7, 2, 3.7))
		for i in 4:
			box(Vector3(s * 4.55, 0.63, -2.3 + i * 0.9), Vector3(0.45, 0.4, 0.55), _wood, false, 0.08 * (i % 3 - 1))
			cylinder(Vector3(s * 4.55, 1.38, -2.4 + i * 0.85), 0.14, 0.3 + 0.08 * (i % 2), _brass if i % 2 else _steel)
		model("weapons/shield_badge" if s > 0 else "weapons/shield_spikes", Vector3(s * 2.9, 2.3, -3.85), Vector3.ZERO, 1.2)
		box(Vector3(s * 3.6, 0, -3.5), Vector3(0.7, 0.55, 0.6), _wood, true, 0.2 * s)
		for bar in 5:
			cylinder(Vector3(s * 1.2 + (bar - 2) * 0.14, 2.5, -3.9), 0.025, 0.8, _iron)
		cylinder(Vector3(s * 1.9, 0, 0.2), 0.06, 1.3, _iron)
		cylinder(Vector3(s * 1.9, 1.3, 0.2), 0.26, 0.12, _iron)
		_fire(Vector3(s * 1.9, 1.45, 0.2), 0.9, 2.6)
	things = {"hoard": Vector3(0, 0, -1.4)}


func _bank() -> void:
	_shell(Vector2(11.5, 8.5), paint(1, Color("858076"), 0.5), paint(1, Color("5a5650"), 0.8))
	_rug(Vector3(0, 0, 1.5), Vector2(2.2, 4.0), Color("27443a"))
	# The counter, with an iron grille and a gap to pass money through.
	box(Vector3(0, 0, -0.9), Vector3(6.4, 1.05, 0.7), _upright, true)
	box(Vector3(0, 1.05, -0.9), Vector3(6.7, 0.1, 0.95), _wood)
	for s: float in [-1.0, 1.0]:
		for i in 8:
			box(Vector3(s * (0.95 + i * 0.32), 1.15, -0.9), Vector3(0.04, 0.95, 0.04), _iron)
		box(Vector3(s * 2.07, 2.1, -0.9), Vector3(2.34, 0.07, 0.07), _brass)
	_scales(Vector3(-0.55, 1.15, -0.75))
	for pile: Array in [[Vector3(0.35, 1.15, -0.7), 5, 0], [Vector3(0.52, 1.15, -0.8), 3, 0], [Vector3(0.45, 1.15, -0.55), 7, 1], [Vector3(0.65, 1.15, -0.6), 4, 2]]:
		_coins(pile[0], pile[1], pile[2])
	# The vault, set into the back wall.
	var vault := Vector3(-2.9, 0, -4.1)
	box(vault, Vector3(2.7, 2.9, 0.5), _stone, true)
	box(vault + Vector3(0, 0.3, 0.2), Vector3(1.9, 2.2, 0.2), _iron)
	for y: float in [0.6, 1.35, 2.1]:
		box(vault + Vector3(0, y, 0.32), Vector3(1.9, 0.12, 0.06), _steel)
	for spoke in 3:
		box(vault + Vector3(0.35, 1.02, 0.4), Vector3(0.08, 0.76, 0.06), _brass, false, 0.0, PI / 3 * spoke)
	# Strongboxes and an open chest behind the counter, and a desk for the ledgers.
	for at: Vector3 in [Vector3(4.6, 0, -3.5), Vector3(3.4, 0, -3.6), Vector3(4.2, 0.72, -3.55)]:
		box(at, Vector3(1.0, 0.7, 0.75), _upright, at.y == 0.0)
		for x: float in [-0.3, 0.3]:
			box(at + Vector3(x, 0, 0), Vector3(0.09, 0.72, 0.79), _iron)
	_table(Vector3(-4.3, 0, 1.9), Vector2(1.7, 1.1))
	box(Vector3(-4.4, 1.0, 1.9), Vector3(0.75, 0.08, 0.5), paint(2, Color("d8c9a0")))
	_candle(Vector3(-3.8, 1.0, 1.7))
	_stool(Vector3(-4.3, 0, 2.9))
	_barrel(Vector3(4.9, 0, 3.2))
	for x: float in [-2.6, 2.6]:
		_lantern(Vector3(x, 3.0, 0.6))
	_lantern(Vector3(0.6, 3.0, -2.6))
	staff = {"at": Vector3(0, 0, -2.0), "turn": 0.0, "anim": "Idle"}
	things = {"staff": Vector3(0, 0, 0.1), "vault": Vector3(-2.9, 0, -3.1)}


# --- Furniture ---------------------------------------------------------------

func _shell(area: Vector2, walls: Material, ground: Material) -> void:
	size = area
	var w := area.x
	var d := area.y
	box(Vector3(0, -0.3, 0), Vector3(w, 0.3, d), ground)
	_solid(Vector3(0, -0.5, 0), Vector3(w + 2, 1, d + 2))
	box(Vector3(0, 0, -d / 2 - 0.15), Vector3(w + 0.6, WALL, 0.3), walls, true)
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * (w / 2 + 0.15), 0, 0), Vector3(0.3, WALL, d), walls, true)
		# The front wall is cut down to a sill, with a gap for the door.
		box(Vector3(s * (w / 4 + 0.45), 0, d / 2 + 0.15), Vector3(w / 2 - 0.9, 0.3, 0.3), walls)
		box(Vector3(s * 0.95, 0, d / 2 + 0.15), Vector3(0.2, 0.5, 0.36), _upright)
		for z: float in [-d / 2 + 0.12, 0.0]:
			box(Vector3(s * (w / 2 - 0.1), 0, z), Vector3(0.28, WALL, 0.28), _upright)
	_solid(Vector3(0, 1, d / 2 + 0.3), Vector3(w + 1, 3, 0.6))
	box(Vector3(0, WALL - 0.3, -d / 2 + 0.12), Vector3(w, 0.3, 0.3), _dark)
	box(Vector3(0, 0, -d / 2 + 0.03), Vector3(w, 0.22, 0.06), _dark)
	_rug(door() + Vector3(0, 0, 0.1), Vector2(1.5, 0.9), Color("5b4a35"))


func _hearth(at: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		box(at + Vector3(s * 0.95, 0, 0.1), Vector3(0.5, 1.5, 0.95), _stone)
	box(at + Vector3(0, 1.5, 0.1), Vector3(2.5, 0.28, 1.1), _stone)
	box(at + Vector3(0, 1.78, 0), Vector3(1.6, WALL - 1.78, 0.7), _stone)
	box(at + Vector3(0, 0, -0.2), Vector3(1.5, 1.5, 0.2), paint(1, Color("1d1917"), 0.3))
	box(at + Vector3(0, 0, 0.3), Vector3(1.5, 0.08, 1.0), _stone)
	for i in 3:
		box(at + Vector3(0, 0.1 + 0.1 * (i / 2), 0.15 + 0.16 * (i % 2)), Vector3(0.95, 0.15, 0.15), _dark, false, 0.35 * (i - 1))
	_solid(at + Vector3(0, 1, 0.15), Vector3(2.5, 2, 1.1))
	_fire(at + Vector3(0, 0.3, 0.2), 1.9, 4.0, true)
	var crackle := Sfx.loop_at("campfire", at + Vector3.UP * 0.5)
	add_child(crackle)


func _fire(at: Vector3, big: float, strength: float, shadows := false) -> void:
	var fire := Fx.flame(big)
	fire.position = at
	add_child(fire)
	_light(at + Vector3(0, 0.7, 0.9), strength, 9.0).shadow_enabled = shadows


func _light(at: Vector3, strength: float, reach: float) -> TorchLight:
	var light := TorchLight.new()
	light.position = at
	light.strength = strength
	light.omni_range = reach
	light.light_color = WARM
	add_child(light)
	return light


## Hangs from the beams, which are out of sight above.
func _lantern(at: Vector3) -> void:
	box(at + Vector3(0, 0.32, 0), Vector3(0.03, 2.0, 0.03), _iron)
	box(at, Vector3(0.24, 0.3, 0.24), glowing(Color("e08a35"), 0.8))
	box(at + Vector3(0, 0.3, 0), Vector3(0.32, 0.06, 0.32), _iron)
	box(at + Vector3(0, -0.04, 0), Vector3(0.32, 0.05, 0.32), _iron)
	_light(at + Vector3(0, -0.35, 0), 2.6, 9.5)


func _candle(at: Vector3, lit := true) -> void:
	cylinder(at, 0.05, 0.2, cloth(Color("e9dfc2")))
	var fire := Fx.flame(0.4)
	fire.position = at + Vector3(0, 0.23, 0)
	add_child(fire)
	if lit:
		_light(at + Vector3(0, 0.6, 0.1), 0.8, 3.5)


func _table(at: Vector3, top: Vector2) -> void:
	box(at + Vector3(0, 0.9, 0), Vector3(top.x, 0.1, top.y), _wood)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			box(at + Vector3(x * (top.x / 2 - 0.14), 0, z * (top.y / 2 - 0.14)), Vector3(0.14, 0.9, 0.14), _upright)
	_solid(at + Vector3.UP * 0.5, Vector3(top.x, 1, top.y))


## With no colour, whoever lies in it brings their own blanket and pillow.
func _bed(at: Vector3, cover: Color) -> void:
	box(at + Vector3(0, 0.15, 0), Vector3(1.6, 0.3, 2.7), _wood)
	box(at + Vector3(0, 0, -1.35), Vector3(1.75, 1.25, 0.14), _upright)
	box(at + Vector3(0, 0, 1.35), Vector3(1.75, 0.7, 0.14), _upright)
	box(at + Vector3(0, 0.45, 0), Vector3(1.45, 0.2, 2.5), cloth(Color("b3a78b")))
	if cover.a > 0:
		box(at + Vector3(0, 0.5, 0.35), Vector3(1.56, 0.2, 1.8), cloth(cover))
		box(at + Vector3(0, 0.64, -0.95), Vector3(1.0, 0.16, 0.5), cloth(Color("e6dec8")))
	_solid(at + Vector3.UP * 0.5, Vector3(1.7, 1, 2.8))


func _rug(at: Vector3, area: Vector2, color: Color) -> void:
	box(at, Vector3(area.x, 0.02, area.y), cloth(color.darkened(0.35)))
	box(at, Vector3(area.x - 0.25, 0.03, area.y - 0.25), cloth(color))


func _mug(at: Vector3) -> void:
	cylinder(at, 0.09, 0.2, _upright)
	cylinder(at + Vector3(0, 0.19, 0), 0.075, 0.02, cloth(Color("e8d9a8")))


## A pile of one kind of coin: 0 is gold, 1 silver and 2 copper.
func _coins(at: Vector3, count: int, kind: int) -> void:
	var shine := metal(Money.COINS[kind].color)
	for i in count:
		cylinder(at + Vector3(0.012 * sin(i * 2.4), i * 0.028, 0.012 * cos(i * 3.1)), 0.075, 0.025, shine)


func _scales(at: Vector3) -> void:
	cylinder(at, 0.14, 0.04, _brass)
	cylinder(at, 0.025, 0.5, _brass)
	box(at + Vector3(0, 0.48, 0), Vector3(0.62, 0.03, 0.03), _brass)
	for x: float in [-0.29, 0.29]:
		box(at + Vector3(x, 0.2, 0), Vector3(0.012, 0.29, 0.012), _iron)
		cylinder(at + Vector3(x, 0.17, 0), 0.11, 0.03, _brass)


func _barrel(at: Vector3) -> void:
	for part: Array in [[0.0, 0.40], [0.22, 0.45], [0.8, 0.40]]:
		cylinder(at + Vector3(0, part[0], 0), part[1], 0.26 if part[0] != 0.22 else 0.6, _upright)
	for y: float in [0.16, 0.8]:
		cylinder(at + Vector3(0, y, 0), 0.462, 0.07, _iron)
	_solid(at + Vector3.UP * 0.5, Vector3(0.9, 1, 0.9))


func _sack(at: Vector3) -> void:
	var full := SphereMesh.new()
	full.radius = 0.4
	full.height = 0.86
	_show(full, at + Vector3(0, 0.34, 0), cloth(Color("a08c62")), Vector3.ZERO)
	var tuft := CylinderMesh.new()
	tuft.top_radius = 0.17
	tuft.bottom_radius = 0.07
	tuft.height = 0.2
	_show(tuft, at + Vector3(0, 0.84, 0), cloth(Color("a08c62")), Vector3(0.1, 0, 0.1))
	cylinder(at + Vector3(0, 0.72, 0), 0.09, 0.05, cloth(Color("5a4228")))
	_solid(at + Vector3.UP * 0.4, Vector3(0.7, 0.8, 0.7))


func _stool(at: Vector3) -> void:
	cylinder(at + Vector3(0, 0.5, 0), 0.3, 0.09, _wood)
	cylinder(at, 0.1, 0.5, _upright)


func _seat(at: Vector3, turn: float) -> void:
	_stool(at)
	_solid(at + Vector3.UP * 0.5, Vector3(0.6, 1, 0.6))
	seats.append({"at": at, "turn": turn, "anim": "Sit_Chair_Idle"})


func _place(at: Vector3, turn: float) -> void:
	seats.append({"at": at, "turn": turn, "anim": "Idle"})


# --- Shapes and paint --------------------------------------------------------

## A box standing on "at".
func box(at: Vector3, dims: Vector3, material: Material, blocks := false, turn := 0.0, tilt := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dims
	if blocks:
		_solid(at + Vector3.UP * dims.y / 2, dims)
	return _show(mesh, at + Vector3.UP * dims.y / 2, material, Vector3(0, turn, tilt))


## A cylinder standing on "at".
func cylinder(at: Vector3, radius: float, tall: float, material: Material, blocks := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = 20
	mesh.rings = 1
	if blocks:
		_solid(at + Vector3.UP * tall / 2, Vector3(radius * 1.8, tall, radius * 1.8))
	return _show(mesh, at + Vector3.UP * tall / 2, material, Vector3.ZERO)


func model(path: String, at: Vector3, turn: Vector3, scale_ := 1.0, blocks := false) -> Node3D:
	var file := PROPS % path
	var n: Node3D = load(file if ResourceLoader.exists(file) else file.replace(".glb", ".gltf")).instantiate()
	n.position = at
	n.rotation = turn
	n.scale = Vector3.ONE * scale_
	add_child(n)
	if blocks:
		_solid(at + Vector3.UP * 0.7, Vector3(1.6, 1.4, 1.6) * scale_ * 1.3)
	return n


func _show(mesh: Mesh, at: Vector3, material: Material, turn: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation = turn
	add_child(m)
	return m


func _solid(at: Vector3, dims: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = dims
	body.add_child(shape)
	body.position = at
	add_child(body)


## 0 boards, 1 stone, 2 plaster. See room.gdshader.
static func paint(kind: int, color: Color, board := 0.32, turned := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/room.gdshader")
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("board", board)
	m.set_shader_parameter("turned", turned)
	return m


static func cloth(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


static func metal(color: Color) -> StandardMaterial3D:
	var m := cloth(color)
	m.metallic = 0.5
	m.roughness = 0.45
	return m


static func glowing(color: Color, strength: float) -> StandardMaterial3D:
	var m := cloth(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	return m
