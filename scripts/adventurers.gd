class_name Adventurers
## The named adventurers who may come to town: who they are, why they came and what they have to say.
## Townsfolk are kept in Game.town.people. An adventurer there has a "character", which is their key here.

## "gear" is what they carry. If one ever falls in the dungeon, it is what they would leave behind.
## "talks" are told in order, one each time he asks for their story, on different days.
## "ally" marks those who can be recruited at the guild, and what they are there: a key of Allies.CALLINGS.
## "gift" is given with the last talk: an item id, "potion", or money.
const ALL := {
	"wren": {"name": "Wren Alder", "calling": "Ranger", "ally": "ranger", "model": "ranger", "gear": "swift_boots",
		"greeting": "Your chimney smoke shows for miles. I followed it down.",
		"talks": [
			"I kept the king's forest until he sold it for timber. Nineteen years I knew every tree in it. Now it's a mast, somewhere at sea.",
			"My brother went into a cave like yours, two valleys north. I found his bow at the mouth, strung and dry. He never would have left it.",
			"I sat at your cave last night and listened. It breathes in when you fall asleep. Did you know that? Take these. I'd rather you heard it coming than not.",
		], "gift": "potion",
		"advice": "Skeletons call to each other. Fight the first one back the way you came, not where it stands."},
	"osric": {"name": "Ser Osric Vane", "calling": "Knight without a lord", "ally": "knight", "model": "knight", "gear": "knight_shield",
		"greeting": "Good day. Forgive the armor. I have nowhere to put it down.",
		"talks": [
			"I held a bridge for Lord Harrow for two days. On the second night he rode away and forgot to send word. I had eleven men.",
			"I carry their names on the inside of this shield. When the straps wear through, I replace the straps. Never the shield.",
			"You came back for your dead, I hear, even when the dead was only you. That is more than Harrow did. If you ever need a bridge held, ask me.",
		], "gift": 600,
		"advice": "A shield only soaks up so many blows. Dodge the ones you can see, and keep it for the ones you can't."},
	"maelis": {"name": "Maelis Quill", "calling": "Wizard, struck off", "ally": "mage", "model": "wizard", "gear": "dream_shard",
		"greeting": "Don't mind the ink. It only bites paper.",
		"talks": [
			"The College says dreams are the mind emptying its pockets. I wrote that some dreams are doors. They burned the paper, and then my rooms.",
			"I've measured your cave three mornings running. It is never the same length twice. Caves don't do that. Stomachs do.",
			"Here is what I believe: it isn't that you dream of the dungeon. It dreams too, and one of you is going to wake first. Be kind to it while you can.",
		], "gift": "potion",
		"advice": "Mages need a clear line to hit you. Put a corner between you and make them walk."},
	"sister_anwen": {"name": "Sister Anwen", "calling": "Gravekeeper", "ally": "healer", "model": "sister_anwen", "gear": "vigor_ring",
		"greeting": "Peace on you. And on whoever is standing behind you.",
		"talks": [
			"I buried a whole company at Fallow Ford. The next spring the graves were open, and dug from the inside. I have been walking after them since.",
			"Those are my dead in your cave. I know their teeth. I'm not angry with you. They were always going to follow somebody's dreaming.",
			"When you put one down, say something. Anything. It needn't be holy. I think it is why they fall more quietly for you now.",
		], "gift": "potion",
		"advice": "The deeper they lie, the harder they hit. Every eight paces or so from the mouth, expect worse."},
	"pim": {"name": "Pim Nettle", "calling": "Thief, retired", "model": "rogue", "gear": "lucky_coin",
		"greeting": "Before you check your purse, it's all there. I counted.",
		"talks": [
			"I stole a wedding ring once and the bride thanked me. True story. Best day's work I ever did, and I got nothing for it.",
			"Fact is, I'm not retired. I owe four hundred gold to a man named Sallow, and he doesn't take apologies. A town nobody's heard of suits me.",
			"You never asked why I sit facing the door. Most people ask. Here, your purse. Now it really is all there, and a bit over.",
		], "gift": 450,
		"advice": "Every kill puts more coin in every chest, but opening one empties the rest. Be greedy and open last."},
	"hilda": {"name": "Hilda Stonearm", "calling": "Barbarian", "model": "hilda", "gear": "greataxe",
		"greeting": "Ha! Sit! You look like a wet goat.",
		"talks": [
			"In my village the smallest child guards the geese. I was the smallest. A wolf came. After that they gave me the axe.",
			"My mother wanted a weaver. I weave! Badly. This scarf is a scarf. Say it's a scarf.",
			"The village is gone. Fever, not wolves. You cannot hit a fever. So I look for things I can hit, and I send the geese money. My sister has the geese.",
		], "gift": 500,
		"advice": "Big axe, slow swing. Start it before they reach you and let them walk into it."},
	"tobin": {"name": "Tobin Reed", "calling": "Farm boy with a sword", "model": "tobin", "gear": "sword",
		"greeting": "Are you him? The one who goes in and comes back out?",
		"talks": [
			"I'm nineteen. Eighteen. I left a note on the bread board. Mother can't read, so I drew a sword on it.",
			"The boys at home called me Turnip. I expect you don't know what that's like, being laughed at in your own street.",
			"You do know, don't you? I could tell. I sent a letter home, with a drawing of this town on it. I drew you too. You came out all right.",
		], "gift": "potion",
		"advice": "I practise the third swing most. Two quick ones, and then the hard one that knocks them back."},
	"corvin": {"name": "Corvin Ash", "calling": "Bounty hunter", "ally": "ranger", "model": "corvin", "gear": "chain",
		"greeting": "I'm looking for somebody. Not you. Sit down.",
		"talks": [
			"There's a paper in my coat with a face on it. A thief. Four hundred gold owed to a man named Sallow. Seen anyone like that?",
			"I used to like this work. You learn a person by what they leave behind. This one leaves money in poor boxes, and that's been bothering me.",
			"I burned the paper this morning. Tell nobody. Or tell the one who sits facing the door, if you happen to know who that is.",
		], "gift": 400,
		"advice": "Watch a warrior's shoulder, not the blade. It drops before the swing comes."},
	"bram": {"name": "Bram Oxley", "calling": "Pit fighter", "model": "barbarian", "gear": "axe",
		"greeting": "Easy. I only fight for money, and you haven't got enough.",
		"talks": [
			"Forty-one bouts and I lost one. They paid me to. It's the only one anybody remembers.",
			"There was a woman who came to every fight and never cheered. I married her. She said she'd been waiting for me to stop.",
			"She's ill, and the cure is dear, so I haven't stopped. If you see me heading for that cave, you talk me out of it. Then let me go anyway.",
		], "gift": 350,
		"advice": "Never trade blows with two at once. Roll through, turn round, and have them both in front of you."},
	"isolde": {"name": "Isolde Marr", "calling": "Duellist", "model": "rogue", "gear": "greatsword",
		"greeting": "You stand like a man expecting to be hit. We can mend that.",
		"talks": [
			"I taught fencing to the sons of nice families. One of them insulted my work, so I showed him some of it. He was a duke's nephew.",
			"I hear your wife left you. Mine did too. She said I was always about to leave for somewhere. She was quite right, I had my boots on.",
			"I wrote to her about this place. The fire, the bridge, the dreadful ale. She wrote back. She asked if the ale is really that bad.",
		], "gift": 550,
		"advice": "The end of a swing can be turned into a dodge. Strike, roll, strike. Never stand and admire it."},
}

## For adventurers who came after everyone above.
const SMALL_TALK: Array[String] = [
	"I heard there was gold here. Everyone I met on the road had heard it too.",
	"Is it true the cave is different every morning?",
	"The road over the bridge is the best part of the journey. Whoever built that knew their trade.",
	"I'll go in tomorrow. I said that yesterday as well.",
]


## Turns a newcomer into the next named adventurer who hasn't been to this town. "people" is everyone
## living there. Once all have come, newcomers stay as they are. Those who can be recruited come back if they left.
static func introduce(person: Dictionary, people: Array) -> void:
	if person.has("character"):
		return
	var known := people.map(func(p: Dictionary): return p.get("character", ""))
	for id: String in ALL:
		if not id in known and (not id in Game.friends or ALL[id].has("ally")):
			person.character = id
			person.name = ALL[id].name
			person.model = ALL[id].model
			return


static func of(person: Dictionary) -> Dictionary:
	return ALL.get(person.get("character", ""), {})
