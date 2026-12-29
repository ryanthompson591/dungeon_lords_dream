class_name Traps
## Every kind of trap the dungeon can hold, and when each comes to the hero. trap.gd plays them.
##   tier: 1 weak, 2 medium, 3 strong. Being hurt by one teaches him this much, and disarming one takes this rank.
##   damage: from the first blow, by the cave mouth. Deeper ones hurt more, as monsters do.
##   delay: seconds between stepping on it and the blow.   reach: how far from its middle it hurts, in metres.
##   lasts: seconds it goes on for after the first blow, hurting whoever stands in it by burns every EVERY seconds.
##   holds: seconds the hero can't walk or roll.   jumps: how far it leaps on to the next body, for how much of the damage.
##   coins, in copper, xp and danger: for disarming it. They count as they do for a monster.

const EVERY := 0.5
const STEPS_ON := 0.95 # This close to the middle sets it off. A tunnel leaves just enough room to edge past.
const TIERS := ["", "Weak", "Medium", "Strong"]
const PAY: Array[Dictionary] = [{}, {"coins": 30, "xp": 3, "danger": 0}, {"coins": 80, "xp": 7, "danger": 0}, {"coins": 180, "xp": 15, "danger": 1}]

const ALL := {
	"darts": {"name": "Dart trap", "tier": 1, "cost": 3, "damage": 14, "delay": 0.16, "reach": 1.5, "color": Color("c9b27a"), "sound": "swing",
		"does": "Darts fly out of the walls."},
	"jaws": {"name": "Jaw trap", "tier": 1, "cost": 4, "damage": 18, "delay": 0.1, "reach": 1.3, "holds": 1.5, "color": Color("b9c4d8"), "sound": "parry",
		"does": "Iron teeth that hold him where he stands."},
	"spikes": {"name": "Spike trap", "tier": 2, "cost": 5, "damage": 34, "delay": 0.18, "reach": 1.6, "color": Color("d8dce8"), "sound": "swing_heavy",
		"does": "Spikes burst from the floor."},
	"rockfall": {"name": "Rockfall", "tier": 2, "cost": 6, "damage": 40, "delay": 0.34, "reach": 2.1, "color": Color("b08a68"), "sound": "slam",
		"does": "The roof comes down over a wide space."},
	"gas": {"name": "Gas trap", "tier": 2, "cost": 6, "damage": 12, "delay": 0.2, "reach": 2.3, "lasts": 4.0, "burns": 9, "color": Color("a6d858"), "sound": "erase",
		"does": "A cloud of poison that hangs in the air."},
	"flames": {"name": "Flame trap", "tier": 3, "cost": 9, "damage": 48, "delay": 0.2, "reach": 1.8, "lasts": 2.5, "burns": 22, "color": Color("ff8a2a"), "sound": "charge",
		"does": "Fire roars out of the floor, and goes on burning."},
	"acid": {"name": "Acid trap", "tier": 3, "cost": 9, "damage": 40, "delay": 0.2, "reach": 2.0, "lasts": 5.0, "burns": 18, "color": Color("7dff4a"), "sound": "shatter",
		"does": "Acid floods the floor, and is slow to drain away."},
	"lightning": {"name": "Lightning trap", "tier": 3, "cost": 10, "damage": 75, "delay": 0.22, "reach": 1.7, "jumps": 6.0, "color": Color("9fd0ff"), "sound": "spell_bolt",
		"does": "One great shock, which leaps on to monsters and allies close by."},
}

## The dart trap comes with the second night and the jaw trap with the second level: see valley.gd. Each goblin level he
## beats after that brings the next of these.
const GOBLIN_STEPS := [["spikes", "rockfall"], ["gas"], ["flames"], ["acid", "lightning"]]
const GOBLIN_LEVEL_HOLDS := 4 # Clearing his own second level counts as beating one, once a day, if this many things lived there.


static func is_trap(kind: String) -> bool:
	return ALL.has(kind)


## What this many goblin levels bring altogether.
static func brought_by(wins: int) -> Array:
	var out := []
	for step: Array in GOBLIN_STEPS.slice(0, wins):
		out += step
	return out


static func how_to_unlock(kind: String) -> String:
	for i in GOBLIN_STEPS.size():
		if kind in GOBLIN_STEPS[i]:
			var more: int = i + 1 - Game.goblin_wins
			return "Beat %s first. Clearing your own second level counts once a day, with %d or more monsters in it." % ["a goblin level" if more == 1 else "%d more goblin levels" % more, GOBLIN_LEVEL_HOLDS]
	return ""
