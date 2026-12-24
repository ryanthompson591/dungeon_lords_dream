# Dungeon Game

By night you dream the dungeon. By day you have to survive it.

A small 3D action game made with [Godot 4.8](https://godotengine.org/download).

1. **Dream:** dig tunnels outward from the cave mouth, tile by tile, and place monsters and chests in them. Everything
   costs Reverie, and erasing gives it back.
2. **Crawl:** wake up and fight through that exact dungeon. Each kill adds gold to every chest. Opening one takes it all
   and empties the rest until you kill something else. Chests sometimes hold gear or a potion too.
3. **Return:** walk out with what you found, or die and lose it. Experience and Reverie are kept either way.
4. **Town:** it starts as a campfire. Lay roads and put up buildings, each of which helps the hero.
5. **Sleep** and dream again, with enough new Reverie for about 15 tunnels, 2 monsters and a chest.

## Playing from source

Open Godot, choose **Import**, pick `project.godot`, then press F5.

| | Keyboard and mouse | Gamepad (Xbox names) |
|---|---|---|
| Move | WASD or arrows | Left stick |
| Attack the closest enemy | Left click or J | X |
| Dodge | Space or K | A |
| Interact | E | Y |
| Pause | Esc | Start |
| Drink a potion | Q | LB |
| Character sheet | C or Tab | Back |
| Town: build | B | RB |
| Building: choose a tool | Number keys or click | LB / RB |
| Building: place / erase | Click / right-click, or Space / X | A / B |
| Dream: zoom / move the map | Wheel / middle-drag | Follows the cursor |
| Dream: wake up | Enter | Start |

## Where to change things

- `scripts/items.gd`: every weapon, shield and charm. A new line here can turn up in chests.
- `scripts/hero.gd` and `scripts/monster.gd`: speed, health and attack timing. Each monster's numbers are in the
  Inspector on its scene in `scenes/monsters`.
- `scripts/dungeon_layout.gd`: map size, and what tunnels, monsters and chests cost and give.
- `scripts/town_layout.gd`: buildings, their prices and the road price.
- `scripts/game.gd`: hitpoints, levels, Reverie income (and its name), saving and the order of the loop.
- `scripts/dungeon_view.gd`: how tunnels are built in 3D. The dream and the crawl share it.

- `scripts/music.gd`, `scripts/sfx.gd` and `scripts/cave_sounds.gd`: what plays when, and the dungeon's scares. Anything
  in the `boss` group switches the crawl to the boss music while it is awake.

## Tests

```
godot --headless res://tests/rules.tscn
godot --headless --fixed-fps 60 res://tests/playthrough.tscn -- loop     # also: death, mouse, chase, chests, duels
```

## Credits

3D models by [Kay Lousberg](https://kaylousberg.com) (KayKit Dungeon Remastered, Adventurers, Skeletons and Medieval
Hexagon), all public domain (CC0). Fonts: MedievalSharp and Alegreya (SIL Open Font License). License texts are in
`assets/licenses` and `assets/fonts`. Music is composed and rendered by
`tools/make_music.py`, and sound effects are layered from CC0 recordings by `tools/make_sfx.py`: see `assets/licenses/Audio.txt`.
