class_name SmallTalk
## What townsfolk say as the hero walks past them. To change what is said, edit the lists here.
##
## To give one person lines of their own, set "says" on their entry in Game.town.people:
##   person.says = ["First line.", "Second line."]
## They say those in order, one each time he passes, and start over after the last. It is saved with
## the game. Erase "says" and they go back to the lines below.

const ANYONE: Array[String] = [
	"Morning. Or is it evening? You'd know better than me.",
	"Mind the mud.",
	"You look like you slept badly.",
	"Good to see you above ground.",
	"The river's loud today.",
	"Fine day for it. Whatever it is you do.",
	"I'd wave, but my hands are cold.",
	"Don't let me keep you.",
]

const BY_JOB := {
	"smith": [
		"If it's blunt, bring it in.",
		"That edge won't sharpen itself.",
		"I can hear a loose rivet from here. It's yours.",
		"Out for some air. The forge can wait.",
	],
	"keeper": [
		"There's stew on, if you're brave.",
		"First cup is never free. Nor the second.",
		"Someone broke a chair last night. Wasn't you, was it?",
		"Come by later. It's warmer inside.",
	],
	"banker": [
		"A copper saved is a copper I get to count.",
		"I never dream. Too many figures.",
		"It's all there. I checked twice before breakfast.",
		"Heavy pockets make slow feet.",
	],
	"builder": [
		"That wall's straight. It's the hill that leans.",
		"Lay me a road and I'll give you a town.",
		"Measure twice, swear once.",
		"Seen my hammer? Big thing. Hits nails.",
	],
	"priest": [
		"Go gently.",
		"I lit a candle for you this morning.",
		"The door is open. It always is.",
		"You come back up every time. I do notice.",
	],
	"adventurer": [
		"Leave some of them for me.",
		"Nice blade. Mine's got more notches.",
		"Ever count the steps down? I lose track.",
	],
	"villager": [
		"The turnips are coming up crooked again.",
		"My roof only leaks when it rains.",
		"Is it true there's gold down there?",
		"We're glad of the road. My boots thank you.",
		"Taxes, taxes. At least the bridge holds.",
	],
}

## Said by builders at a building site, every other time one of them speaks. The first to speak there says it.
const BUILDING_HINT := "With more or better cottages we can build faster."

## Said while they are busy with something in the street.
const AT := {
	"fountain": ["One coin, one wish. I won't tell you which.", "Cold water. Good for thinking.", "I've wished for the same thing three days running."],
	"bench": ["Sit a while. It'll all still be there.", "Best seat in town.", "My feet have opinions about these hills."],
	"sign": ["So that's where it is.", "Someone's finally put up a sign.", "Left at the mud, right at the other mud."],
	"site": ["Mind your head. And your feet.", "It'll stand when I'm done. Probably before.", "Hand me that plank, would you? No, the straight one."],
	"tree": ["Something's nesting up there. Hear it?", "Nice bit of shade.", "It'll outlive us all, that one."],
}


## The next thing a person says. Doing is the decoration they are busy with, "site" for a builder at work, or "".
static func line(person: Dictionary, doing := "") -> String:
	var own: Array = person.get("says", [])
	if not own.is_empty():
		var told := int(person.get("told", 0))
		person.told = told + 1
		return own[told % own.size()]
	if AT.has(doing):
		return AT[doing].pick_random()
	# Mostly what fits their job, so that they don't all sound alike.
	var lines: Array = BY_JOB.get(Townsfolk.trade(person.job), ANYONE)
	var who := Adventurers.of(person)
	if not who.is_empty():
		lines = lines + [who.greeting, who.advice]
	return (ANYONE if randf() < 0.35 else lines).pick_random()
