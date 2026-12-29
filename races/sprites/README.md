# Race sprites

Open `demo.tscn` and press F6 to see all five races.

```gdscript
var code := RaceSprites.random_code("Goblin")
$Sprite2D.texture = RaceSprites.texture("Goblin", code)
$Sprite2D.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

RaceSprites.code_for(race.name, id, is_female)          # same id, same look
RaceSprites.with_trait("Human", code, "weapon", 1)      # hand over a sword
RaceSprites.has(race.name)                              # false for a custom race without sprites
```

## Sex and injuries

These are the last four traits, so they can change while the rest of the look stays the same. They combine freely.

```gdscript
code = RaceSprites.with_trait("Human", code, "leg_injury", RaceSprites.Leg.LOST_LEFT)
code = RaceSprites.with_trait("Human", code, "wounds", RaceSprites.Wound.SCARS)
```

| Trait | Options |
|---|---|
| `body` | male, female |
| `arm_injury` | whole, lost arm, lost hand, lost weapon arm |
| `leg_injury` | whole, lost right leg, lost left leg, lost both (centaurs: foreleg, hind leg, both) |
| `wounds` | none, lost eye, scars, bandages |

- `random_code` picks a healthy man or woman. Set injuries yourself when they happen.
- Losing the weapon arm hides the weapon. Losing the other arm or its hand hides a shield or net.
- Beards don't show on women. The trait stays in the code, so nothing is lost.
- "Right" and "left" are the character's own.

Race names match the ones in `races/*.json`; capitals don't matter. Save the race and the code with a character, not the image. `RaceSprites.traits(race)` lists the traits in code order and their options.

All races share a 72x72 canvas with their feet on the same line, so drawn at one scale they have the right relative heights.

## Adding or changing parts

Each race has one picture, `<race>_parts.png`, made of 72x72 cells, 12 to a row. `cell_names` in `<race>_data.json` says what each cell is, counting from 0 at the top left.

- **Repaint a part:** paint over its cell. Pixels using the colours under `base` in the data file get recoloured; any other colour stays as painted. A part that changes with sex or injury has several cells.
- **Add a colour:** add an option with its five shades, dark to light, under `colours`. Add at the end of a list, or saved codes change meaning.
- **Add a part or a race:** easiest in `draw_races.py`, which works out the cells. Running it overwrites the pictures and data files, including anything you repainted.

`draw_races.py` and `minotaur/draw_parts.py` drew the parts. The game doesn't need them.

## In the game

`family/looks.gd` decides what each person looks like: their code, what they inherit, and what they wear for their age and role. `view/placeholder_art.gd` draws them. Pass `true` as the last argument of `RaceSprites.texture` to leave the weapon out.
