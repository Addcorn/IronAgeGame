# Minotaur generator

Copy this whole `minotaur` folder into your Godot 4 project, let the editor import it, then open `demo.tscn` and press F6.

```gdscript
var code := MinotaurGenerator.random_code()
$Sprite2D.texture = MinotaurGenerator.texture(code)
$Sprite2D.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

MinotaurGenerator.code_from_seed(character_id)   # same id, same minotaur
MinotaurGenerator.with_trait(code, 4, 2)         # trait 4 is weapon, option 2 is the spear
```

Save the 11-character code with a character, not its image. The code's characters, in order, are: horns, hair, clothing, armour, weapon, jewellery, fur, hair colour, horn colour, cloth, eyes.

## Adding or changing parts

- **Repaint a part:** edit its PNG in `parts/`. Keep the 72x72 size. Pixels using the colours under `base` in `minotaur_data.json` get recoloured; any other colour stays as painted.
- **Add a part:** put a 72x72 PNG in `parts/`, then in `minotaur_data.json` add its file name to the matching layer's `files` and its name to that trait's `options` under `shapes`. Hair and clothing each have a front and a back layer, so add to both (`""` means nothing there).
- **Add at the end of a list.** Inserting in the middle changes what saved codes mean.
- **Add a colour:** add an option with its five shades, dark to light, under `colours`.

`draw_parts.py` is the script that drew the parts. Running it overwrites the PNGs and `minotaur_data.json`. The game doesn't need it.
