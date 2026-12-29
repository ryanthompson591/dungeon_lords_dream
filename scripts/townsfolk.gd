class_name Townsfolk
## The people of the town: what they do, where they live and when they arrive. The list itself is
## TownLayout.people, saved with the town. Each person is a Dictionary with
##   id: a number that is never reused     name     job: a key of JOBS
##   home: a key of TownLayout.buildings   model: a file in assets/characters
## and whatever else other scripts add.

## Each job's gift to the town is per person. The town screen counts those who "count as" another job under that one.
const JOBS := {
	"smith": {"name": "Smiths", "one": "smith", "models": ["smith"], "does": "Run the blacksmith."},
	"adventurer": {"name": "Adventurers", "one": "adventurer", "models": ["ranger", "knight", "wizard", "rogue", "barbarian"], "does": "Sell what they find to the general store."},
	"keeper": {"name": "Tavern keepers", "one": "tavern keeper", "models": ["tavern_keeper"], "does": "Run the tavern."},
	"banker": {"name": "Bankers", "one": "banker", "models": ["banker"], "does": "Run the bank."},
	"builder": {"name": "Builders", "one": "apprentice builder", "models": ["builder"], "does": "Apprentices do 1 work a day, journeymen 2, masters 3. Each makes building 4% cheaper, up to 20%."},
	"journeyman": {"name": "Journeymen", "one": "journeyman builder", "models": ["builder"], "does": "", "counts_as": "builder"},
	"master": {"name": "Masters", "one": "master builder", "models": ["builder"], "does": "", "counts_as": "builder"},
	"shopkeeper": {"name": "Shopkeepers", "one": "shopkeeper", "models": ["townswoman"], "does": "Run the general store."},
	"priest": {"name": "Priests", "one": "priest", "models": ["priest"], "does": "Tend the church."},
	"farmer": {"name": "Farmers", "one": "farmer", "models": ["tobin"], "does": "Run the farm."},
	"villager": {"name": "Villagers", "one": "villager", "models": ["farmer", "townswoman", "elder"], "does": "Farm, trade and pay taxes."},
}
const WORK := {"builder": 1, "journeyman": 2, "master": 3} # How much each kind of builder gets done in a day.
const BECOMES := {"builder": "journeyman", "journeyman": "master"} # What someone rises to when their home has room for that instead.
## Whoever runs a building moves in the moment it opens. Everyone else comes a few at a time, overnight.
const STAFF: Array[String] = ["smith", "keeper", "shopkeeper", "banker", "priest", "farmer"]
## Who the farmer always is, once there is a farm.
const TOBIN := {"name": "Tobin Reed", "character": "tobin", "calling": "Farmer",
	"says": ["Mind the turnips!", "They're coming up! Look!", "Nobody laughs at a turnip once it's in the soup."],
	"talk": ["I still have the sword. I use it for the weeds.",
		"Mother's coming to see it in the spring. I drew her a map. I drew the turnips bigger than they are.",
		"You can have the pot, if you want a helmet. It's a good pot.",
		"I was going to be a hero. Then I thought, somebody has to feed them."]}
const NAMES: Array[String] = [
	"Alder", "Anselm", "Bertha", "Cedany", "Corwin", "Dagny", "Edda", "Edric", "Elsbeth", "Fenn", "Gisla", "Godwin",
	"Hale", "Ingram", "Jory", "Kester", "Leofric", "Linnet", "Luke", "Mabel", "Marrow", "Merek", "Nessa", "Odo",
	"Petra", "Rowan", "Sable", "Sunniva", "Tamsin", "Thorn", "Ulla", "Wat", "Wilmot", "Ysolt",
]
const SCALE := 1.18
## Where to put a model that plays Sit_Chair_Idle, measured from the middle of the seat's top.
const SITTING := Vector3(0, -0.88, 0.80)


## The job whose words and place on the town screen someone shares.
static func trade(job: String) -> String:
	return JOBS[job].get("counts_as", job)


## Such as "Luke, apprentice builder".
static func introduction(person: Dictionary) -> String:
	return "%s, %s" % [person.name, JOBS[person.job].one]


static func create(id: int, job: String, home: String, people: Array) -> Dictionary:
	var taken := people.map(func(p: Dictionary): return p.name)
	var free := NAMES.filter(func(n: String): return not n in taken)
	var models: Array = JOBS[job].models
	var person := {"id": id, "job": job, "home": home, "model": models[id % models.size()],
		"name": free.pick_random() if not free.is_empty() else NAMES.pick_random()}
	if job == "farmer":
		person.merge(TOBIN, true)
	if job == "adventurer" and ResourceLoader.exists("res://scripts/adventurers.gd"):
		load("res://scripts/adventurers.gd").introduce(person, people)
	return person


## A person's model, ready to add to a scene. It looks the same everywhere.
static func make_model(person: Dictionary) -> Node3D:
	# By character, not as saved, so those who already live in a town get their own model too.
	var path := "res://assets/characters/%s.glb" % Adventurers.of(person).get("model", person.model)
	if not ResourceLoader.exists(path):
		path = "res://assets/characters/farmer.glb"
	var model: Node3D = load(path).instantiate()
	model.scale = Vector3.ONE * SCALE
	for n in ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"]:
		var extra := model.find_child(n, true, false)
		if extra:
			extra.visible = false
	return model


## A named character's model, at the size everyone has in town.
static func model_of(title: String) -> Node3D:
	var model: Node3D = load("res://assets/characters/%s.glb" % title).instantiate()
	model.scale = Vector3.ONE * SCALE
	return model


## Laura, once she is up. She isn't one of TownLayout.people: she needs no bed in a cottage and pays no taxes.
static func laura() -> Dictionary:
	return {"id": -1, "name": "Laura", "job": "villager", "home": "house", "model": "laura", "calling": "your wife",
		"says": ["There you are.", "It's good to be out in the air again.", "Come home before dark."],
		"talk": ["I remember the roof coming down, and then your face. You came back for me.",
			"It's warm here. And the roof doesn't leak.",
			"Be careful down there. I've only just got you back.",
			"You talk in your sleep, you know. It doesn't always sound like you."]}
