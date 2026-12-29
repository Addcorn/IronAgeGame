# Making a race

A race is one `.json` file. The built-in ones live in this folder; `human.json`
is a good one to copy. Put your own in the game's user folder:

- Windows: `%APPDATA%\Godot\app_userdata\New Game Project\races\`

A file there with the same `name` as a built-in race replaces it. Files are read
again each time a world is made or loaded. A file with a mistake is left out,
and the log window (F3) says why.

Only `name` is required. Anything left out is the same as for a human.

| Setting | Meaning | Used now? |
|---|---|---|
| `name`, `plural`, `description` | What it is called and a short paragraph about it | yes |
| `colour` | Hex colour for later map use | no |
| `nature.kind` | `independent`, `parasitic` or `symbiotic` | shown |
| `nature.description` | How that works for this race | shown |
| `nature.needs_other_race_to_breed` | true keeps it from founding its own realms or houses | yes |
| `nature.rises_into` | Class a parasitic or symbiotic race works its way into | not yet |
| `sexes` | `["male","female"]`, or one of them | yes |
| `life.lifespan`, `life.adult_age` | Years | yes |
| `life.births_per_1000` | Births a year per 1,000 people. Growth is this minus 1000 / lifespan | yes |
| `movement_speed` | 1.0 is human pace (your own unit only so far) | yes |
| `diet` | Kg (litres for oil and wine) each person gets through a week, by food | amount yes, separate foods no |
| `goods` | `[{"name": "Salt", "mood_without": -8}]` | not yet |
| `skills` | farming, fishing, mining, crafting, trading, fighting, sailing; 1.0 is human | not yet |
| `spawn.homeland` | Any of `plains`, `hills`, `coast`, `forest`, `island` | yes |
| `spawn.share_of_world` | Share of all people in this race's homelands, 0 to 1. Humans get what is left | yes |
| `spawn.merchants`, `spawn.slaves` | How often it turns up as either in other races' towns; 0 never | yes |
| `spawn.enclave_chance`, `spawn.enclave_share` | Chance a large or small town has a little community of them, and its share | yes |
| `slave_share` | `[least, most]` of a town enslaved, for example `[0.25, 0.4]` | yes |
| `cavalry` | `always` (their own mounts), `never` (too big to ride) or `normal` | yes |
| `military_dimorphism` | Per cent less effective a female fighter is, 0 to 100 | yes |
| `relations` | `{"Goblin": -15}`, how it feels about others | not yet |
| `names.male`, `.female`, `.houses` | At least six of each sex and one house, or families use Greek and Roman names | yes |
| `portraits` | `sheet`, `cell` size, `variants` | yes |

## Portrait sheets

A PNG with three columns (child, adult, elder). Rows are the looks for the first
entry in `sexes`, then the looks for the second; `variants` says how many each
has. With 128 px cells, two sexes and four looks, the sheet is 384 x 1024. Give
the path from the folder the race file is in, for example `portraits/sphinx.png`.

## Map files

Historical maps are all human. A listed settlement may set `"race": "Centaur"`.
