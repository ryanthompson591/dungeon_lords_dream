extends Node3D
## Inside a building in town. Game.inside says which. The door leads back out.

const DRINK_COST := 50
const REACH := 1.9
const SMALL_TALK := {
	"villager": ["The children count the lights in your windows at night. They say it scares the cave.", "We came for the land and stayed for the quiet. It is mostly quiet.", "Tax day again? I'm joking. Mostly."],
	"builder": ["Give me a flat spot and a straight tree, and I'll give you a roof.", "Whoever laid that road from the fire knew what they were doing. Oh, it was you.", "I dreamt of a tunnel last night. Good joints on it. Very good joints.", "One builder, one cottage. With more or better cottages we can build faster."],
}

var hero: Hero
var room := Room.new()

var _kind := TownLayout.kind_of(Game.inside)
var _spots: Array[Dictionary] = [] # {"at", "prompt", "act"}
var _look := Node3D.new() # What the camera follows: the middle of the room, leaning toward the hero.
var _talk := TalkPanel.new()
var _smithy := Smithy.new()
var _guild := GuildPanel.new()
var _store := StorePanel.new()
var _treasury := StashPanel.new()
var _bank := BankPanel.new()
var _busy := false

@onready var _hud: Hud = $Hud
@onready var _camera: FollowCamera = $Camera


func _ready() -> void:
	add_child(room)
	room.build(_kind)
	hero = preload("res://scenes/hero.tscn").instantiate()
	hero.can_fight = false
	hero.position = room.door() + Vector3(0, 0, -0.6)
	add_child(hero)
	hero.face(hero.position + Vector3.FORWARD)
	add_child(_look)
	_follow()
	var far := maxf(room.size.x / 11.0, room.size.y / 8.3)
	_camera.offset = Vector3(0, 8.9, 9.6) * far
	_camera.target = _look
	_camera.snap()
	_camera.aim()
	add_child(_talk)
	add_child(_smithy)
	add_child(_guild)
	for panel: StashPanel in [_store, _treasury]:
		add_child(panel)
		panel.closed.connect(_let_go)
		panel.closed.connect(_show_money)
		panel.closed.connect(Game.save_game)
	add_child(_bank)
	_talk.closed.connect(_let_go)
	_smithy.closed.connect(_let_go)
	_guild.closed.connect(_let_go)
	_guild.closed.connect(_show_money)
	_bank.closed.connect(_let_go)
	_bank.closed.connect(_show_money)
	_add_spot(room.door(), "Leave", _leave)
	_fill()
	_show_money()
	_hud.say(TownLayout.at_level(_kind, Game.town.level_of(Game.inside), "name"), 1.5)
	Music.play("town")


func _process(_delta: float) -> void:
	_follow()
	var spot := {} if _busy else _nearest()
	_hud.set_prompt("" if spot.is_empty() else "E   " + spot.prompt)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _busy and not Game.is_changing():
		var spot := _nearest()
		if not spot.is_empty():
			spot.act.call()


func _follow() -> void:
	_look.position = Vector3(hero.position.x * 0.25, 0.4, hero.position.z * 0.2)


func _nearest() -> Dictionary:
	var best := {}
	var gap := REACH
	for s in _spots:
		var d := Hero._flat(hero.position - s.at).length()
		if d < gap:
			gap = d
			best = s
	return best


func _add_spot(at: Vector3, prompt: String, act: Callable) -> void:
	_spots.append({"at": at, "prompt": prompt, "act": act})


func _leave() -> void:
	_hold()
	Game.go_outside()


## Keeps the hero still while a panel is open.
func _hold() -> void:
	_busy = true
	hero.lock()


func _let_go() -> void:
	_busy = false
	hero.unlock()


func _show_money() -> void:
	_hud.show_money(Game.money, "", "Day %d" % Game.day)


# --- Who and what is here ----------------------------------------------------

func _fill() -> void:
	for a: Dictionary in Game.town.people_with("adventurer"):
		Adventurers.introduce(a, Game.town.people)
	var guests := _guests()
	if not room.staff.is_empty():
		var keeper := _who_runs_it()
		_stand(keeper, room.staff)
		_add_spot(room.things.staff, "Talk to %s" % keeper.name, _talk_to.bind(keeper))
	for i in mini(guests.size(), room.seats.size()):
		_stand(guests[i], room.seats[i])
		_add_spot(room.seats[i].at, "Talk to %s" % guests[i].name, _talk_to.bind(guests[i]))
	if room.things.has("bed"):
		_add_spot(room.things.bed, "Sleep until night", _sleep)
	if room.things.has("chest"):
		_add_spot(room.things.chest, "Look through your things", Game.sheet.open)
	if room.things.has("hoard"):
		_add_spot(room.things.hoard, "Open the treasury", _open_treasury)
	if room.things.has("shelves"):
		_add_spot(room.things.shelves, "See what is for sale", _shop)
	if room.things.has("book"):
		_add_spot(room.things.book, "Read the guest book", _read_guest_book)
	if room.things.has("board"):
		_add_spot(room.things.board, "Read the notice board", _read_board)
	if room.things.has("roster"):
		_add_spot(room.things.roster, "Choose your allies", _choose_allies)
	if room.things.has("vault"):
		_add_spot(room.things.vault, "Look at the vault", _look_at_vault)
	if room.things.has("candles"):
		_add_spot(room.things.candles, "Light a candle", _light_candle)


## Two in three adventurers are at the tavern on any day, and the rest are at home. Those who travel with the
## hero wait at the guild.
func _guests() -> Array:
	var with_him: Array = Game.town.people_with("adventurer").filter(func(p: Dictionary): return p.get("character", "") in Game.company)
	var adventurers: Array = Game.town.people_with("adventurer").filter(func(p: Dictionary): return not p in with_him)
	adventurers.sort_custom(func(a: Dictionary, b: Dictionary): return hash([a.id, Game.day]) < hash([b.id, Game.day]))
	var out := adventurers.slice(0, ceili(adventurers.size() * 2 / 3.0))
	if _kind == "tavern":
		return out
	if _kind == "house":
		return [Townsfolk.laura()] if Game.laura_up else []
	var staff_jobs := Townsfolk.STAFF
	var at_work := Game.town.builders_at_work()
	return (with_him if _kind == "guild" else []) + Game.town.people.filter(func(p: Dictionary): return p.home == Game.inside and not at_work.has(p.id) and not p in out and not p in with_him and not p.job in staff_jobs)


func _who_runs_it() -> Dictionary:
	var job: String = {"blacksmith": "smith", "tavern": "keeper", "church": "priest", "store": "shopkeeper", "bank": "banker", "farm": "farmer"}[_kind]
	var them: Array = Game.town.people_with(job)
	return them[0] if not them.is_empty() else Townsfolk.create(0, job, Game.inside, [])


func _stand(person: Dictionary, place: Dictionary) -> void:
	var model := Townsfolk.make_model(person)
	model.position = place.at
	model.rotation.y = place.turn
	if place.anim == "Sit_Chair_Idle":
		model.position += (Vector3.UP * 0.59 + Townsfolk.SITTING).rotated(Vector3.UP, place.turn) # The top of the stool
	add_child(model)
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	Fx.loop(anim, ["Idle", "Sit_Chair_Idle"])
	if place.anim == "1H_Melee_Attack_Chop":
		_hammer(model, anim)
	else:
		anim.play(place.anim)
		anim.seek(randf() * 1.5)
	if place.anim != "Sit_Chair_Idle":
		room._solid(place.at + Vector3.UP, Vector3(0.7, 2, 0.7))


## The smith works at the anvil: a few blows, then a look at the result.
func _hammer(model: Node3D, anim: AnimationPlayer) -> void:
	var hammer := "res://assets/weapons/smith_hammer.glb"
	if ResourceLoader.exists(hammer):
		model.find_child("handslot_r", true, false).add_child(load(hammer).instantiate())
	while true:
		for blow in 3:
			anim.play("1H_Melee_Attack_Chop", 0.15, 0.8)
			await get_tree().create_timer(0.75).timeout
			if not is_inside_tree():
				return
			if not _busy:
				Sfx.play_at("block", Vector3(-1.2, 1.1, -0.9))
			Fx.burst(self, Vector3(-1.2, 1.15, -0.9), Color("ffb347"), 8, 3.5, 0.05)
			await get_tree().create_timer(0.75).timeout
			if not is_inside_tree():
				return
		anim.play("Idle", 0.3)
		await get_tree().create_timer(2.6).timeout
		if not is_inside_tree():
			return


# --- Talking -----------------------------------------------------------------

func _talk_to(person: Dictionary) -> void:
	_hold()
	match person.job:
		"smith": _talk_to_smith(person)
		"keeper": _talk_to_keeper(person)
		"shopkeeper": _say(person, "Everything here came out of somebody's bad day. Buy it, and make it somebody else's." if Game.offered.keys().all(func(id: String): return Items.is_gear(id) or id == "iron") else "They say things you buy here turn up again under the hill. I don't ask. I count.", [["Buy or sell", _shop]])
		"banker": _talk_to_banker(person)
		"priest": _say(person, "Your dead walk below, and still you go down to them. If the dark takes you once, I will ask it to give you back." if Game.deaths == 0 else "The dark has had you %s now. While these doors are open, it must let go of you once each day." % _times(Game.deaths), [])
		"adventurer": _talk_to_adventurer(person)
		_:
			var lines: Array = person.get("talk", SMALL_TALK.get(Townsfolk.trade(person.job), SMALL_TALK.villager))
			_say(person, lines[(person.id + Game.day) % lines.size()], [])


## Shows a line and its answers, with a goodbye after them.
func _say(person: Dictionary, words: String, answers: Array) -> void:
	var calling: String = person.get("calling", Adventurers.of(person).get("calling", Townsfolk.JOBS[person.job].one)).capitalize()
	_talk.say(person, calling, words, answers + [["Goodbye", _talk.close]])


func _talk_to_smith(person: Dictionary) -> void:
	var words := "Put it on the bench and let me see it. I'll make it better, or I'll buy it off you."
	if Game.pack.count("iron") > 0:
		words = "Is that iron? Real iron? Hand it over, and I'll forge you something better than copper."
	elif Game.ore > 0:
		words = "I have %d iron ore put by. Tell me what you want forged from it." % Game.ore
	_say(person, words, [["Trade at the forge", _trade]])


func _trade() -> void:
	_talk.visible = false
	_smithy.open()
	if not _smithy.closed.is_connected(_show_money):
		_smithy.closed.connect(_show_money)


func _shop() -> void:
	_hold()
	_talk.visible = false
	if not Game.store_opened:
		Game.store_opened = true
		GeneralStore.first_stock(Game.shelves)
	_store.open()


func _open_treasury() -> void:
	_hold()
	Sfx.play("chest")
	_treasury.open()


func _talk_to_banker(person: Dictionary) -> void:
	var words := "Coin in a pocket is only waiting to fall out. Leave some with me, and there will be a little more of it each morning."
	if Game.banked > 0:
		words = "Your savings stand at %s. I counted them myself, twice." % Money.text(Game.banked)
	_say(person, words, [["Put in or take out money", _use_bank]])


func _use_bank() -> void:
	_talk.visible = false
	_bank.open()


func _talk_to_keeper(person: Dictionary, words := "") -> void:
	if words == "":
		words = "Sit anywhere that isn't on fire. What will it be?" if _guests().is_empty() else "Busy tonight. Buy one of them a drink and they'll tell you things. What will it be?"
	var answers := []
	for id: String in Potions.ALL:
		var left := Game.potions_for_sale(id)
		if left > 0:
			answers.append(["%s, %d left (%s)" % [Potions.ALL[id].name, left, Money.text(Potions.ALL[id].cost)], _buy_potion.bind(person, id)])
	var mushrooms := Game.pack.count("mushroom")
	if mushrooms > 0:
		answers.append(["Sell %d mushroom%s (%s)" % [mushrooms, "" if mushrooms == 1 else "s", Money.text(mushrooms * Items.worth("mushroom"))], _sell_mushrooms.bind(person)])
	answers.append(["Who is here?", func(): _talk_to_keeper(person, _who_is_here())])
	_say(person, words, answers)


func _who_is_here() -> String:
	var guests := _guests()
	if guests.is_empty():
		return "Nobody yet. Adventurers need a bed. Give them somewhere to stay and they'll come."
	var names := guests.map(func(p: Dictionary): return "%s, %s" % [p.name, Adventurers.of(p).get("calling", "an adventurer").to_lower()])
	return "Tonight? " + "; ".join(names) + "."


func _buy_potion(person: Dictionary, id: String) -> void:
	var cost: int = Potions.ALL[id].cost
	if Game.buy_potion(id):
		Sfx.play("coin")
		_show_money()
		var words := "There. %s, and tastes of boots. You're carrying %d." % [Potions.describe(id), Game.potion_count(id)]
		_talk_to_keeper(person, words + ("" if Game.potions_for_sale(id) > 0 else " That was the last until tomorrow."))
		return
	Sfx.play("deny")
	_talk_to_keeper(person, "That's %s, and you have %s. I don't do credit. Look around you." % [Money.text(cost), Money.text(Game.money)] if Game.money < cost else "You can hardly stand under all that. Put something down first.")


func _sell_mushrooms(person: Dictionary) -> void:
	var sold := Game.sell_mushrooms()
	Sfx.play("coin")
	_show_money()
	_talk_to_keeper(person, "Cave mushrooms! Nothing makes a better potion. There. %d more on the shelf, and they'll keep until you want them." % sold)


func _pay(cost: int) -> bool:
	if Game.money < cost:
		Sfx.play("deny")
		return false
	Game.money -= cost
	Sfx.play("coin")
	_show_money()
	return true


## Adventurers tell their story a part a day, or sooner over a drink.
func _talk_to_adventurer(person: Dictionary, words := "") -> void:
	var who := Adventurers.of(person)
	if who.is_empty():
		_say(person, Adventurers.SMALL_TALK[(person.id + Game.day) % Adventurers.SMALL_TALK.size()], [])
		return
	var id: String = person.character
	var is_new := not Game.friends.has(id)
	if is_new:
		Game.friends[id] = {"heard": 0, "day": 0}
		Game.save_game()
	var known: Dictionary = Game.friends[id]
	if words == "":
		words = who.greeting if is_new or known.heard == 0 else ("Good to see you in one piece." if known.heard >= who.talks.size() else "You again. Good. Sit.")
	var answers := []
	if known.heard < who.talks.size():
		if known.day < Game.day:
			answers.append(["Tell me your story" if known.heard == 0 else "Go on with your story", _hear.bind(person)])
		else:
			answers.append(["Buy a drink, hear more (%s)" % Money.text(DRINK_COST), _buy_drink.bind(person)])
	answers.append(["Any advice?", func(): _talk_to_adventurer(person, who.advice)])
	answers.append(["What do you carry?", func(): _talk_to_adventurer(person, "%s. %s." % [Items.ALL[who.gear].name, Items.describe(who.gear)])])
	if _kind == "guild" and who.has("ally"):
		answers.append(["Travel with me", _choose_allies.bind(id)])
	_say(person, words, answers)


func _buy_drink(person: Dictionary) -> void:
	if _pay(DRINK_COST):
		_hear(person)
	else:
		_talk_to_adventurer(person, "Save your coin. You need it more than I need the ale. Ask me again tomorrow.")


func _hear(person: Dictionary) -> void:
	var who := Adventurers.of(person)
	var known: Dictionary = Game.friends[person.character]
	var words: String = who.talks[known.heard]
	known.heard += 1
	known.day = Game.day
	if known.heard == who.talks.size():
		words += "\n\n" + _take_gift(person.name, who.gift)
	Game.save_game()
	_talk_to_adventurer(person, words)


func _take_gift(from: String, gift) -> String:
	Sfx.play("coin")
	if gift is String and gift == "potion" and Game.add_potion():
		return "(%s gives you a potion.)" % from
	var amount: int = gift if gift is int else Potions.ALL.potion.cost
	Game.money += amount
	_show_money()
	return "(%s gives you %s.)" % [from, Money.text(amount)]


# --- Things to use -----------------------------------------------------------

func _sleep() -> void:
	_hold()
	Game.sleep()


func _read_guest_book() -> void:
	var staying: Array = Game.town.people.filter(func(p: Dictionary): return p.home == Game.inside)
	var names := staying.map(func(p: Dictionary): return p.name)
	_hud.say("Staying here: %s." % ", ".join(names) if not names.is_empty() else "The pages are empty. Someone may come tonight.", 5.0)


func _read_board() -> void:
	var met := Game.friends.size()
	var lines := ["Adventurers you have met: %d of %d" % [met, Adventurers.ALL.size()]]
	lines.append("Monsters slain: %d.  Bosses beaten: %d of %d" % [Game.slain, Game.bosses_beaten.size(), DungeonLayout.MONSTERS.keys().filter(DungeonLayout.is_boss).size()])
	lines.append("The guild pays its members in dreams: +1 %s for each kill." % Game.REVERIE)
	_hud.say("\n".join(lines), 6.0)


func _look_at_vault() -> void:
	_hud.say("Three locks, and only the banker has the keys. %s in there is yours." % Money.text(Game.banked) if Game.banked > 0 else "Three locks, and only the banker has the keys. Nothing in there is yours yet.", 5.0)


func _choose_allies(id := "") -> void:
	_hold()
	_talk.visible = false
	_guild.open(id)


func _light_candle() -> void:
	Sfx.play("put")
	_hud.say("You light one for whoever you were before the cave." if Game.deaths == 0 else "One for each time you didn't come back. That makes %d." % Game.deaths, 5.0)


func _times(n: int) -> String:
	return "once" if n == 1 else ("twice" if n == 2 else "%d times" % n)
