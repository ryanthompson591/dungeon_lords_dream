# Dungeon Game

By night you dream the dungeon. By day you have to survive it.

A small 3D action game made with [Godot 4.8](https://godotengine.org/download).

1. **Dream:** dig tunnels outward from the cave mouth, tile by tile, and place monsters, chests and doors in them. Everything
   costs Reverie, and erasing gives it back.
2. **Wake** in town. It starts as a campfire. Lay roads and put up buildings, each of which helps the hero. They take
   days to build.
3. **Crawl:** walk into the cave and fight through that exact dungeon. Each kill adds coins to every chest and fills the
   loot bar. Opening a chest takes the coins and empties the bar until you kill something else. The fuller the bar, the
   likelier a chest is to hold an item too, and the better it can be.
4. **Come and go:** leave with what you found and go back in as often as you like. The dead stay dead and wounds stay with
   you until you sleep. Die, and you lose what you found on that trip and must sleep before trying again.
5. **Sleep** and dream again, with enough new Reverie for about 15 tunnels, 2 monsters and a chest. Every
   night brings the same. Sacrificing things on the altar inside the cave mouth earns more.

Skills and spells come, and get better, by themselves as he gains levels: rolling further at level 3, a whirling cut at 4,
blocking at 5, and spells at 8, 11, 14 and 18. Spells cost mana, which comes back with sleep and with every blow that lands.

Monsters get stronger, and worth more, the further they are from the cave mouth. Bosses cost far more Reverie and need a
3 by 3 hall to fight in.

The dungeon can have a second level. Beating the Hollow King brings stairs, which cost 10 Reverie for both ends.
Stairs down come out on the same tile below, and stairs up on the same tile above, even inside solid rock, so they can open a part of the
first level that nothing else leads to. In the dream, Tab turns to the other level. Kobolds, goblins, goblin archers, orcs and orc
shamans live on the second level only, and those before them on the first only. They are several times stronger than skeletons, and each drops gear better than any found above.

Traps can lie on any tunnel tile, on both levels. They are hidden until the hero steps on one or finds it. Only he sets them off, but they hurt
monsters and allies too. A roll carries him over one unhurt, and a careful walk along the wall leads past it. Each works once a day.

| | Trap | Comes with |
|---|---|---|
| Weak | dart trap | the second night |
| | jaw trap, which holds him | the second level |
| Medium | spike trap, rockfall | the first goblin level he beats |
| | gas trap | the second |
| Strong | flame trap | the third |
| | acid trap, lightning trap | the fourth |

A goblin level is a quest marked `"goblins": true` in `scripts/valley.gd`. Clearing his own second level counts as well, once a day, with 4 or more
monsters in it.

Every trap that hurts him teaches him: 1 for a weak one, 2 for a medium one and 3 for a strong one. At 4, 12 and 26 he gains a rank of **Disarm
traps**, which finds traps from further away and lets him disarm weak, medium and strong ones with E. That adds coins to the chests, and gives a
little experience.

Special rooms are found on quests, by walking into them, and can be dreamed from then on. Each fills a hall of 3 by 3 tiles, and there can be one of
each. A quest that is won can be visited again for as long as it holds a room he hasn't found.

| | Found in | Reverie | |
|---|---|---|---|
| Mushroom garden | the iron mines | 15 | grows 4 mushrooms a night. The tavern buys them, and has one more potion for each, which keep until he buys them |
| Treasury | the Bone King's Hoard | 25 | a quarter of what each kill adds to the chests goes there too, and stays until he takes it, however many nights that is |
| Prison | the Bone King's Hoard | 20 | allies who fall in his dungeon are locked up in it. They are out until he opens the cage, that day (with half their hitpoints) or another |
| Brewery | the Goblin Lord's hall | 20 | one round a day for him and his allies: ale for 25% more hitpoints, or mead for 25% more mana and allies who act 15% faster, until he sleeps |

Once the hero has a house and is level 5, a path opens from the campfire to the south edge of the town. It leads to the
burning town: a level of its own with a boss, Cinderbone, in its square. If he dies or
leaves, he comes back up the path as fit as he went, and can try again as often as he likes, but every monster is back.
Beating it brings Laura home, and the hero won't go back. Until then only the cottage and the house can be built. Then the tavern,
the store, the inn, the treasury and the bank unlock as the town grows. The church has to wait until the Gravecaller is beaten.

At first the dungeon can only hold skeletons, mages and chests, and doors and dart traps from the second night. The rest comes with the story:

| | Opens | Brings |
|---|---|---|
| The burning town | with the path south | Cinderbone, bonelings, warrior |
| The iron mines | when Edric arrives | Bone Captain, and iron ore |
| The Bone King's Hoard | when the town's gold is stolen, a morning after the mines are won, with a tavern open | Bone King, Bone Guard, ghoul, and 1 gold |
| The raid across the bridge | with the lord's visit, after the hoard is won | Ser Osric as an ally, Archmage, and 1 gold |
| The Gravecaller's crypt | the morning after the raid | burster, gravecaller, Sister Anwen as an ally, the church, and 1 gold 20 silver |
| The Hollow King's throne | the morning after the crypt | Hollow King, Maelis as an ally, stairs, the second act, and 1 gold 50 silver |
| The Hollow King | when first beaten, in the valley or in his own dungeon | stairs, everything on the second level, and the jaw trap |
| The Goblin Lord's hall | when Tobin arrives, a morning after Act 2 has begun, with a tavern open | Goblin Lord, the mill, and 1 gold 50 silver |
| The orc camp | the morning after the Goblin Lord falls, with the tavern open | Orc Chief, and 2 gold |
| The Orc General's fort | the morning after the Orc Chief falls | Orc General, and 2 gold 50 silver |
| The troll's cave | the morning after the Orc General falls. Laura falls asleep that morning | Giant Cavern Troll and trolls, and 3 gold |

V in town chooses between the quests that are open. They work like the burning town. The raid can also be reached on foot, over the bridge.

The first time the hero comes back from beating a boss in his own dungeon, Edric the smith arrives in a cutscene, and
the blacksmith can be built.

Laura sleeps in the hero's bed at first. Once `Game.laura_up` is set, she stands in the house, walks in the town and can be talked to.

With the hoard won, an open inn and a boss in the dungeon, a lord comes the next time the hero wakes. After his visit the
adventurers guild can be built, and his raiders camp across the river. Until they are beaten, crossing the town's bridge
starts the raid. Ser Osric fights beside the hero there whatever his level, and joins the guild when their captain falls.
The captain whirls after the hero with his sword out and is dizzy afterwards, leaps at him (get off the mark), cuts three times
running, and calls men out of the tents. Below half health he whirls for longer and leaps twice. See `scripts/raid_captain.gd`.

Act 2 opens when he comes home from first beating the Hollow King: a title page, then "The Drums Below". From
then on his house can be raised to a manor (75 hitpoints instead of 25), and with that the cottage, tavern and blacksmith to level 6.

The next morning, if a tavern is open, Tobin arrives in "Turnip". The farm can be built from then on, and Tobin runs it: 25 hitpoints for
the hero. Once the Goblin Lord is beaten and the harvest is home, a mill can be built. It earns 3 silver a day.

Each quest from the crypt on has a comic that opens it: its "tale" in `scripts/valley.gd` names the scene and the folder in
`assets`. Some have another for when it is won ("ends_with"). After the troll's cave Bram's wife wakes, but Laura sleeps on until the third act.
In town, V lists the goblin levels that aren't open yet, and what each is waiting for.

Each boss of these levels has attacks of its own, on top of `scripts/brute.gd`:

| | Attacks | When to hit back |
|---|---|---|
| Great Gravecaller | opens rows of graves, sends souls that drift after the hero, and sinks into the ground to come up under him | just after he comes up |
| Hollow King | a word that sends a wave across the floor, cuts that fly from his blade, and bursting floor | after the wave has been rolled through |
| Goblin Lord | bowls pumpkins that bounce off walls, belches a cloud that lingers, bounces around the hall belly first, and eats to heal | when he is out of breath, or eating: hit him hard and he chokes |
| Orc Chief | throws an axe that comes back, and drags the hero in with a hook | when his hook misses, and he is tangled |
| Orc General | calls down rows of arrows, splits the floor in a cross, and waits on guard to answer any blow to his front | from behind while he is on guard |
| Giant Cavern Troll | shakes the floor in rings, throws rocks, and swings its club all around | right beside it, where the club goes overhead. Its wounds close after 4 seconds without a blow |

Each night the dream first says what is new for the dungeon: monsters, bosses, and items that can now turn up in its chests.
In the morning the town tells who has moved in, what the builders have finished, and what the store and the bank did.

## Saved games

The game in play saves itself, and **Continue** goes on with it. Save to one of 8 slots from the pause menu, in town or in
the dream. The last 5 mornings are kept too, and so is the game in play whenever another is started or loaded. **Load game**
also lists starting points partway through the story, which are made in `scripts/story_starts.gd`.

## Playing from source

Open Godot, choose **Import**, pick `project.godot`, then press F5.

| | Keyboard and mouse | Gamepad (Xbox names) |
|---|---|---|
| Move | WASD or arrows | Left stick |
| Run (hold) | Shift | Press the right stick |
| Attack the closest enemy | Left click or J | X |
| Dodge | Space or K | A |
| Block (hold) | Right click or L | LT |
| Whirling cut | F | B |
| Spells | 1 to 4 | RB casts, RT chooses |
| Skills and spells | P | Back, then RB |
| Interact | E | Y |
| Leave once the dungeon is cleared | L | Walk out |
| Pause | Esc | Start |
| Drink a healing potion | Q | LB (a mana potion when not hurt) |
| Drink a mana potion | R | LB when not hurt |
| Character sheet | C or Tab | Back |
| Town: build | B | RB |
| Town: go to the dungeon | G | Walk there |
| Town: go to the valley | V | Take the path south |
| Town: residents and learning | T | Press the left stick |
| Building: choose a tool | Number keys or click | LB / RB |
| Dream: open a category | Shift with 1 to 6, or click | LB / RB go through them all |
| Building: place / erase | Click / right-click, or Space / X | A / B |
| Dream and building: zoom / move the map | Wheel / middle-drag | Follows the cursor |
| Dream: turn to the other level | Tab | X |
| Dream: wake up | Enter | Start |

## Buildings

A new building is a building site until the builders finish it. They work each night, on whatever was begun first: an apprentice
does 1 work, a journeyman 2 and a master 3. By day they are at the sites, two at each at most. Until the town has a builder, the hero does 1 himself. The Upgrade tool raises a
building a level, and it stays open meanwhile:

| Level | Cottage | Tavern sells each day | Blacksmith upgrades |
|---|---|---|---|
| 1 | an apprentice | 3 minor healing potions | once |
| 2 | and a journeyman | 3 minor, 1 major | 3 times, shields twice |
| 3 | an apprentice and a master | 8 minor, 4 major, 3 mana | 5 times, shields 3 times |
| 4 | and 2 more villagers | 8 minor, 6 major, 5 mana | 6 times, shields 4 times |
| 5 | a journeyman and a master | 8 minor, 9 major, 7 mana | 7 times, shields 5 times |
| 6 | two masters, and 2 more villagers | 10 minor, 12 major, 10 mana | 8 times, shields 6 times |

Levels 4 to 6 need a manor, which is what the house becomes at its second level.

Every open building can be entered (E at its door). The blacksmith upgrades and buys any weapon, shield or armor the hero wears,
carries or keeps in the treasury, and what his allies have on. He always has ordinary weapons for sale, bows and staffs too, better ones
at each level, and forges stronger iron ones from ore.
The tavern has adventurers to meet, each with a story told a part a day, or sooner over a drink. You can sleep in your
own house or at the inn. At the adventurers guild he recruits allies.

## Items

He carries things in a pack, as much as his strength allows. What he wears weighs nothing: a weapon, a shield, a helmet,
armor, gloves, boots and a charm. He can wear a second charm from level 4, a third from 10 and a fourth from 20
("PLACES" in `scripts/items.gd`). Opening a chest
gives him everything in it. If something is too heavy it stays there, and he can open the chest again to make room for it.
The store and the treasury work like that chest: drag things between their slots and the pack. Shift-click sends a
stack across, and right-click one.

Beaten monsters sometimes drop a piece of their gear, and bosses always do: see "drops" in `scripts/dungeon_layout.gd` and
`Game.drop_chance`. He picks it up by walking over it. Only what the dungeon knows can turn up in its chests, and it learns
that from what he sacrifices on the altar inside the cave mouth. One click there gives a thing up for Reverie
("SACRIFICES" in `scripts/items.gd`). The first boss beaten there brings iron ore too. Ore is for
the blacksmith, who buys it and uses it up on upgrades after the first and on forging iron weapons and armor. If he is short of it, he
buys what the hero carries as part of the work. What each takes is in `scripts/items.gd` ("MADE").
The general store buys anything, and keeps all of the same thing in one slot with a count. Each day a trader and the adventurers
who live in town bring it new things, which he can buy to sacrifice, and other people buy some of what it has. The more it has of
one thing, the faster that sells.
What he puts in the treasury is safe there, and weighs nothing on him.

## Allies

From level 10 one ally can follow him into the dungeon and the burning town, two from level 30 and three from level 50. A healer
slowly heals him, a ranger shoots and a mage casts, all from behind him. Ser Osric, who joins after the raid, goes in front with sword and shield. Monsters hunt only the hero, though a stray blow hurts
anyone. An ally who goes down is out until he sleeps. The guild's roster is where they are recruited and
chosen. They join at half the hero's level, and learn as much as he does from each monster that falls while they stand.

He can hand them a weapon, a helmet, armor, gloves, boots and a charm out of his pack, at the roster or on the character sheet, also in the dungeon. Healers
and mages use staffs, rangers bows, and Ser Osric one-handed swords. Those turn up like any other gear.

## Where to change things

- `scripts/money.gd`: copper, silver and gold. Every price is one number, counted in copper.
- `scripts/bank_panel.gd`: putting money in the bank and taking it out.
- `scripts/items.gd`: every item, its weight and price, and what the loot bar does. A new gear or treasure line here can be sold by
  adventurers, and needs a picture in `assets/items`: see `tools/art/treasures.py` and `tools/art/item_icons.gd`.
- `scripts/stash.gd`: how stacks of items move. `scripts/stash_panel.gd` is the screen for it, and `chest_panel.gd`, `altar_panel.gd` and
  `store_panel.gd` are its variations. `scripts/general_store.gd`: what comes in each day, and how fast things sell.
- `scripts/news_card.gd`: the card that tells what is new. `Game.is_unlocked` decides what can be placed, and the dream announces
  whatever that newly allows. Call `Game._tell` during the night to add a line to the morning news.
- `scripts/skills.gd`: every skill and spell, the level each comes at, and its numbers. `scripts/hero.gd` plays them out.
- `scripts/adventurers.gd`: the named adventurers, their stories, advice and gifts.
- `scripts/allies.gd`: how many allies he may take, what each kind does, and what levels and gear add. `scripts/gear_view.gd` is where gear is handed over. `scripts/ally.gd`
  plays them out. Give an adventurer an `"ally"` in `adventurers.gd` to let the guild recruit them.
- `scripts/room.gd` builds the inside of each building, and `scripts/interior.gd` decides who is there and what they do.
- `scripts/fighter.gd`: the special attacks of goblins, kobolds, goblin archers and orcs. `moves` in a monster's scene says which it has.
- `scripts/hero.gd` and `scripts/monster.gd`: speed, health and attack timing. Each monster's numbers are in the
  Inspector on its scene in `scenes/monsters`. `scripts/boss.gd` has the bosses' special attacks.
- `scripts/dungeon_layout.gd`: map size, and what tunnels, monsters and chests cost and give.
- `scripts/dungeon.gd`: the levels of the dungeon, how many there can be, and the stairs that join them. A monster lives on the first level unless
  it has a `"level"` in `dungeon_layout.gd`, and one on level 0 is only met on quests. `scripts/dungeon_view.gd` has the second level's colors and mushrooms. Its brick walls are a look in `scripts/tunnel_mesh.gd`: set `brick = true` on any `DungeonView` to build with them.
- `scripts/traps.gd`: every trap's price, damage and strength, and when it unlocks. `scripts/trap.gd` is how they look and go off.
- `scripts/rooms.gd`: the special rooms, their prices and what they give. `scripts/chamber.gd` is how they look. Which quest holds which is "holds" in
  `scripts/valley.gd`, with a letter in the quest's map.
- `scripts/burning_map.gd`: the burning town's streets, buildings and monsters, drawn as text. `scripts/burning_view.gd` sets it
  on fire, and `scripts/burning_town.gd` has its rules.
- `scripts/raid_map.gd`: the far bank with the raiders' camp, drawn as text. `scripts/raid_view.gd` draws it and `scripts/raid.gd` has its
  rules and what Ser Osric says. `outdoor_map.gd`, `outdoor_view.gd` and `outdoor_level.gd` hold what it shares with the burning town.
- `scripts/valley.gd`: the quests, when each opens, and what it unlocks and pays. `scripts/quest_map.gd` has the maps of the mines, the
  hoard and the goblin levels, drawn as text (a quest with `"goblins": true` reads its letters as goblins, orcs and kobolds), `scripts/quest_view.gd` their looks and `scripts/quest_level.gd` the rules all quests share.
- `assets/intro`, `assets/burning_town`, `assets/rescue`, `assets/lord`, `assets/edric`, `assets/gold`, `assets/act_2`, `assets/drums` and `assets/turnip` hold the comics that open the game, lead to the
  burning town, follow Cinderbone's fall, bring the lord, bring Edric, tell of the stolen gold, open the second act and bring Tobin. Each has a `cutscene.json` with its `panels`, and `text` pictures for any balloons.
- `scripts/town_layout.gd`: the town's size, buildings, decorations, their prices and the road price. Each building's `work` is how
  long it takes to build, and `levels` is what it can be raised to. `scripts/townsfolk.gd` has how much each builder does a day.
- `scripts/potions.gd`: what each potion costs and does.
- `scripts/small_talk.gd`: what townsfolk say when the hero walks past. Give a person in `Game.town.people` a
  `"says"` list and they say those lines instead. `scripts/villager.gd` has how long they stay in and what they stop for.
- `scripts/townsfolk.gd`: the residents' jobs and names. `scripts/town_tech.gd`: the tech tree, which
  unlocks buildings and holds what the town can learn.
- `scripts/town_land.gd`: the town's hills, river and bridge. `scripts/town_scenery.gd` draws them and scatters the
  trees, rocks and grass.
- `scripts/game.gd`: hitpoints, levels, Reverie income (and its name), saving and the order of the loop.
- `scripts/dream_panel.gd`: the dream's building menu and what is in each category. New monsters and bosses join it by themselves.
  `scripts/dream_icon.gd` draws its icons.
- `scripts/dungeon_view.gd`: how tunnels are built in 3D. The dream and the crawl share it.

- `assets/intro/cutscene.json`: the opening comic's pages, panel positions and timing. `scripts/intro.gd` plays it.
- `scripts/music.gd`, `scripts/sfx.gd` and `scripts/cave_sounds.gd`: what plays when, and the dungeon's scares. An
  awake boss switches the crawl to the boss music.

## Tests

```
godot --headless res://tests/rules.tscn
godot --headless --fixed-fps 60 res://tests/playthrough.tscn -- loop     # also: intro, death, mouse, chase, trips, doors, traps, rooms, rooms_used, chests, things, bosses, duels, newfoes, land, people, indoors, skills, news, valley, valley_fights, gifted, allies, ally_fights, stairs, moves, lower_fights, raid, raid_fights, corners, act2, turnip, goblin_levels, goblin_fights, crypt, crypt_fights
```

On rare occasions a playthrough dies with "crashed with signal 11" in a thread that isn't the main one. That is the engine's sound
mixer, which can't always keep up with frames as short as `--fixed-fps` makes them. It hasn't been seen at normal speed. Run it again.

## Art

The Dreamer, townsfolk, monsters, tunnels, props, town buildings, trees and rocks are sculpted by the scripts in `tools/art`
(`hero.py`, `villagers.py`, `monsters.py`, `warrens.py` for the goblins, orcs, kobolds and trolls, `tunnels.py`, `bricks.py` for the brick halls, `props.py`, `buildings.py`, `wilds.py`). To change one, edit the script and run it with Python after
`pip install numpy scipy scikit-image pillow bpy`. `tests/art_scene.tscn`, `tests/art_poses.tscn`, `tests/art_people.tscn` and `tests/art_buildings.tscn` take pictures of
the results, and `tests/art_roll.tscn` of the roll, which is posed in `scripts/hero_roll.gd`. After importing a new model, run `tools/art/shrink_imports.sh` and import again to keep the game small.
`tools/art/trim_moves.py` leaves out animations of townsfolk and monsters that nothing plays: run it after sculpting one, and after giving one a new animation, sculpt it again first.

## Credits

The other 3D models, and the Dreamer's skeleton and animations, are by [Kay Lousberg](https://kaylousberg.com) (KayKit Dungeon Remastered, Adventurers and
Skeletons), all public domain (CC0). Fonts: MedievalSharp and Alegreya (SIL Open Font License). License texts are in
`assets/licenses` and `assets/fonts`. Ground textures are generated by `tools/make_ground.py`. Music is composed and
rendered by `tools/make_music.py`, and sound effects are layered from CC0 recordings by `tools/make_sfx.py`: see
`assets/licenses/Audio.txt`.
