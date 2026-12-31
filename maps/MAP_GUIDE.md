# Making a map for this game

These instructions are complete on their own: give this file to an AI model (or
a person) with a description of the place wanted, and it can write a map.

## The game in brief

A strategy game set in the Iron Age Mediterranean (Greek and Roman themes),
made in Godot. The map is a square of 3162 x 3162 tiles, each 50 m across:
about 158 km each way, 25,000 km2 including the sea. North is up.

A map is **one JSON file** saved in this `maps` folder. It appears by itself as
a button on the start screen. If something is wrong, the button is greyed out
and says what. No comments or trailing commas are allowed in the file.

## Your job

1. Find out what is wanted: the place, the date (it decides which towns exist
   and how big they are) and anything to leave out or exaggerate.
2. If the user gave pictures or data, work from them. Otherwise use your own
   knowledge and say that positions are approximate.
3. Write `maps/<name>.json` as described below.
4. Run the checker if you can run commands (see "Checking").
5. Tell the user what you guessed, simplified or could not represent.

## Coordinates and scale

For a real place, give `bounds` in degrees and write every point as
`[longitude, latitude]` (longitude first; south and west are negative).

The bounds are fitted into the square map without stretching, and any spare
space is sea. A real region wider than about 158 km is therefore shrunk:
Sicily, about 320 km across, ends up at half size. Lengths you give in km are
real-world km and shrink along with everything else.

Leave about 10 km of sea around islands. Land that reaches the edge of the
bounds simply ends there with a coast; a map cannot yet run off its edge
unless the bounds are square and the outline follows them.

A map can also be a **turned rectangle**: keep `bounds` (every point must be
inside it) and add `"frame": {"centre": [lon, lat], "width": w, "height": h,
"turn": degrees anticlockwise, "like": n}`. Width and height are in degrees of
latitude, and `like` is how many degrees a square world of the chosen size
spans. See `maps/scenarios/peloponnesian_war_full.json`.

For an invented place, leave `bounds` out and use `[x, y]` percentages of the
map: `[0, 0]` is the top left, `[100, 100]` the bottom right. Lengths in km are
then map km.

## The file

```json
{
  "format": "ironage-map",
  "name": "Two Harbours",
  "about": "One line shown under the name on the start screen.",
  "bounds": {"west": 20.0, "east": 21.4, "south": 37.0, "north": 38.0},

  "warmth": 0.1,
  "wetness": 0.0,
  "base_height_m": 180,
  "coast_roughness": 5,
  "fill_villages": true,

  "land": [
    [[20.2, 37.2], [20.7, 37.1], [21.2, 37.3], [21.1, 37.8], [20.6, 37.9], [20.25, 37.7]]
  ],
  "highlands": [{"polygon": [[20.5, 37.4], [20.9, 37.4], [20.8, 37.7]], "height_m": 500}],
  "ridges": [{"points": [[20.5, 37.75], [20.95, 37.6]], "width_km": 14, "height_m": 1400}],
  "peaks": [{"at": [20.6, 37.45], "radius_km": 8, "height_m": 1900}],
  "rivers": [{"size": "medium", "points": [[20.7, 37.65], [20.8, 37.45], [20.9, 37.2]]}],
  "lakes": [[[20.4, 37.45], [20.44, 37.46], [20.43, 37.42]]],
  "regions": [{"type": "forest", "polygon": [[20.3, 37.5], [20.45, 37.65], [20.35, 37.7]]}],
  "settlements": [
    {"name": "Limen", "at": [20.9, 37.22], "population": 30000, "culture": "Hellenic"},
    {"name": "Neapolis", "at": [20.3, 37.65], "population": 6000, "culture": "Hellenic", "colony_of": "Limen"}
  ]
}
```

Required: `format`, `name`, `land`. Everything else may be left out.

| Key | Meaning |
|---|---|
| `land` | Coastlines, one list of points per island or landmass, in order round the shape. Do not repeat the first point. Everything else is sea. |
| `base_height_m` | Height of ordinary inland ground (default 150). Coasts slope down to the sea by themselves. |
| `highlands` | Areas of raised ground: `polygon`, `height_m`. |
| `ridges` | Mountain chains: `points` along the crest, `width_km` from foot to foot, `height_m` at the crest. |
| `peaks` | Single mountains: `at`, `radius_km`, `height_m`. |
| `height_grid` | Optional, for real elevation data: rows of heights in metres, north row first, each row west to east, covering exactly the bounds. 100 x 100 is plenty. Replaces `base_height_m`. |
| `rivers` | `points` from source to mouth; end in the sea, a lake or another river. `size`: `small` (50 m, fields cross it), `medium` or `large` (carry barges and divide farmland). Include only rivers worth seeing. |
| `lakes` | Outlines, like `land`. |
| `regions` | Ground cover: `type` is `forest`, `marsh`, `desert`, `grassland`, `plains` or `scrub`, plus `polygon`. Elsewhere the climate decides, except that marsh only appears where you put it. |
| `warmth` | -0.3 cold, 0 mild (northern Italy), 0.1 Mediterranean, 0.25 hot. |
| `wetness` | -0.2 arid, 0 ordinary, 0.15 very green. |
| `coast_roughness` | How ragged straight coast edges become, in 100 m cells (default 5, 0 = as drawn). |
| `settlements` | See below. |
| `culture` | Who lives here. Applies to the places the game adds itself. |
| `cultures` | Regions that differ: `polygon` and `culture`. Checked in order, ahead of `culture`. |
| `deposits` | Historical sources of raw materials, see below. |
| `no_random` | Kinds of material that don't occur in this region, e.g. `["tin", "gold"]`. |
| `fill_villages` | `true` (default) adds villages, hamlets and mining outposts around the listed places. |

### Settlements

`name` (unique), `at`, `population`; optional `culture` and `colony_of` (the
name of another settlement on the map).

- Size sets the type: under 20 outpost or hamlet, 200+ village, 1,500+ small
  town, 20,000+ large town, 100,000+ city.
- Cultures: Hellenic, Roman, Etruscan, Thracian, Phoenician, Celtic, Illyrian,
  Egyptian, Germanic, Nuragic, Corsican. Only Greek and Roman gods and family names exist so far, so other
  cultures use the Greek ones. Without `culture` the game picks Greek or Roman.
- If you list any settlements, list **every town and city**; the game will only
  add smaller places. If you list none, it invents them all.
- A place in the sea or on a mountain is moved to the nearest buildable land.
  Put coastal towns just inland of the coastline you drew.
- Towns are joined by road automatically, each island separately.

### Inland maps and places with no towns

- For a region with no sea at its edges, make the bounds square in kilometres
  (longitude span = latitude span / cos of the latitude), draw one `land`
  outline along the edges and set `coast_roughness` to 0.
- A region smaller than 158 km is enlarged to fill the map.
- Where the period had no towns, list the known villages with small populations.

### Raw materials

The game scatters materials by terrain and chance. For a real place, list the
known ancient sources instead:

```json
"no_random": ["tin", "gold"],
"deposits": [
  {"type": "silver", "at": [20.5, 37.6], "radius_km": 3, "richness": "rich", "note": "Old mines"}
]
```

`type` is one of `timber`, `fish`, `shellfish`, `grapes`, `stone`, `marble`,
`iron`, `copper`, `tin`, `silver`, `gold`, `rock_salt`, `salt_pans` (sun-dried
sea salt, warm shores) or `brine` (salt boiled from springs or sea water). `clay` is for potting and brick clay.
`radius_km` defaults to 1 (never under 500 m on the map), `richness` to
`good`. `note` is for readers only.

- `marble`, `copper`, `tin`, `silver`, `gold`, `rock_salt` and `salt_pans` are
  **only** where you list them, if you list any. Other kinds are scattered by
  chance as well as your sites. Nothing in `no_random` is scattered.
- A site is put on land (fish and shellfish in water) near `at`, whatever the
  terrain.
- Timber and fish also appear in every forest, river and lake.
- List only sources you have reason to believe were known by the map's date,
  and tell the user which are uncertain.

## Height in the game

| Metres | Looks like |
|---|---|
| under 300 | lowland, the best farmland |
| 300 - 1,500 | hills |
| about 2,000 and up | bare rock, impassable to farming |
| about 2,700 and up | snow |

## Getting a good result

- 40 to 80 points round a large island is enough; capes and bays matter most.
- Draw mountains from several ridges of different heights, not one big shape.
- Flat fertile plains come from leaving an area without ridges or highlands.
  Land beside rivers and lakes is extra fertile.
- Keep rivers inside the coastline until their last point, which should reach
  or just pass the coast.
- Total population: about 300,000 to 1,000,000 plays well.

Editing a map after playing it can stop a saved game from loading (the towns no
longer match), so finish a map before starting a long game on it.

## Checking

From the project folder (use the path of the Godot program):

    godot --headless --path . -s tools/check_map.gd -- maps/yourmap.json

It builds the whole map and prints either `OK` with land area and population,
with warnings for places that had to be moved, or `NOT OK` and the reason.
Then open the game and look at it: M shows the whole map, 2 height, 7
fertility.
