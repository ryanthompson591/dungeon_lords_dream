class_name Townsfolk
## The people of the town: what they do, where they live and when they arrive. The list itself is
## TownLayout.people, saved with the town. Each person is a Dictionary with
##   id: a number that is never reused     name     job: a key of JOBS
##   home: a key of TownLayout.buildings   model: a file in assets/characters
## and whatever else other scripts add.

## Each job's gift to the town is per person.
const JOBS := {
	"smith": {"name": "Smiths", "one": "smith", "models": ["smith"], "does": "Run the blacksmith."},
	"adventurer": {"name": "Adventurers", "one": "adventurer", "models": ["ranger", "knight", "wizard", "rogue", "barbarian"], "does": "Trade tales of the deep: +1 Reverie a night each."},
	"keeper": {"name": "Tavern keepers", "one": "tavern keeper", "models": ["tavern_keeper"], "does": "Run the tavern."},
	"builder": {"name": "Builders", "one": "builder", "models": ["builder"], "does": "Buildings cost 4% less each, up to 20%."},
	"priest": {"name": "Priests", "one": "priest", "models": ["priest"], "does": "Tend the church."},
	"villager": {"name": "Villagers", "one": "villager", "models": ["farmer", "townswoman", "elder"], "does": "Farm, trade and pay taxes."},
}
## Whoever runs a building moves in the moment it opens. Everyone else comes a few at a time, overnight.
const STAFF: Array[String] = ["smith", "keeper", "priest"]
const NAMES: Array[String] = [
	"Alder", "Anselm", "Bertha", "Cedany", "Corwin", "Dagny", "Edda", "Edric", "Elsbeth", "Fenn", "Gisla", "Godwin",
	"Hale", "Ingram", "Jory", "Kester", "Leofric", "Linnet", "Mabel", "Marrow", "Merek", "Nessa", "Odo",
	"Petra", "Rowan", "Sable", "Sunniva", "Tamsin", "Thorn", "Ulla", "Wat", "Wilmot", "Ysolt",
]
const STAND_INS: Array[String] = ["res://assets/characters/Rogue.glb"]
const SCALE := 1.18
## Where to put a model that plays Sit_Chair_Idle, measured from the middle of the seat's top.
const SITTING := Vector3(0, -0.88, 0.80)


static func create(id: int, job: String, home: String, people: Array) -> Dictionary:
	var taken := people.map(func(p: Dictionary): return p.name)
	var free := NAMES.filter(func(n: String): return not n in taken)
	var models: Array = JOBS[job].models
	var person := {"id": id, "job": job, "home": home, "model": models[id % models.size()],
		"name": free.pick_random() if not free.is_empty() else NAMES.pick_random()}
	if job == "adventurer" and ResourceLoader.exists("res://scripts/adventurers.gd"):
		load("res://scripts/adventurers.gd").introduce(person, people)
	return person


## A person's model, ready to add to a scene. It looks the same everywhere.
static func make_model(person: Dictionary) -> Node3D:
	# By character, not as saved, so those who already live in a town get their own model too.
	var path := "res://assets/characters/%s.glb" % Adventurers.of(person).get("model", person.model)
	var standing_in := not ResourceLoader.exists(path)
	var model: Node3D = load(STAND_INS[0] if standing_in else path).instantiate()
	model.scale = Vector3.ONE * SCALE
	for n in ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"]:
		var extra := model.find_child(n, true, false)
		if extra:
			extra.visible = false
	if standing_in:
		_dye(model, Color.from_hsv(fmod(person.id * 0.38, 1.0), 0.28, 0.95))
	return model


## A named character's model, at the size everyone has in town.
static func model_of(title: String) -> Node3D:
	var model: Node3D = load("res://assets/characters/%s.glb" % title).instantiate()
	model.scale = Vector3.ONE * SCALE
	return model


## Tints a stand-in, so that people can at least be told apart.
static func _dye(model: Node3D, color: Color) -> void:
	for m: MeshInstance3D in Fx.meshes(model):
		for i in m.mesh.get_surface_count():
			var mat: BaseMaterial3D = m.mesh.surface_get_material(i).duplicate()
			mat.albedo_color = color
			m.set_surface_override_material(i, mat)
