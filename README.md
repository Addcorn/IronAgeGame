# Iron Age Game

A 2D strategy game set in an ancient Greek and Roman style world, made with Godot 4.8. (The name is a placeholder.)

## Running it

1. Install [Godot 4.8](https://godotengine.org/download).
2. In Godot's Project Manager choose **Import** and pick `project.godot`.
3. Press **F5** (or the play button). Pick a world size and type, and type a seed if you want a particular world again.
4. Choose your home city, then one of its five notable families.

## Controls

| Input | Action |
|---|---|
| W A S D or arrow keys | Move the camera |
| Mouse wheel | Zoom |
| Left click on the map | Move your unit there (by boat if it has to cross the sea) |
| Click a settlement or its name | Show its information |
| M | World map |
| L | List of settlements |
| F | Your family's screen |
| 1 to 7 | Map modes (6 is zones of influence, 7 is fertility) |
| Space | Pause or resume time |
| + and - | Faster or slower |
| F5 / F9 | Save / load |
| F10 | Back to the start screen |
| P | Performance test |
| Esc | Close the screen or panel, then quit |

The bar along the top opens five screens: Family, City, Holdings, Finances and Diplomacy. Holdings and Finances are empty for now.

In the Godot editor, F5 starts the project; once the game window has focus, F5 saves the game.

## Logs and performance

Run from the editor, the game writes to the `logs/` folder (not kept in Git), holding the last ten files of each kind:

- `session_...log`: your PC's details, loading times, the frame rate every 10 seconds, stutters, weekly update times, saves, news and any errors.
- `performance_...log`: made by the performance test (**P**, or the button on the bottom bar). It takes about a minute: it moves the camera through a set of views, with V-Sync off, and records the frame rate of each. Weeks pass during the test, so load your save afterwards if that matters.

## How the world works

- **Time** passes in weeks (2 seconds each at 1x). A year is 52 weeks.
- **Food**: fields yield at harvest (mostly summer), herds all year. Settlements eat from their stores each week.
- **Trade**: places in the same zone of influence share surplus by cart and barge; zone centres on a coast ship food by sea. Some is lost on the way.
- **Population** grows where stores are full and falls where people go hungry. Places change size class, and zones are redrawn, to match.
- **Vassals**: a zone touching a more populous one may submit to it. It takes a shade of its leader's colour, starts paying tribute (food and luxury goods) after half a year, and has a loyalty score. If loyalty falls low it can break away.
- **Families**: you lead one of five households in your home city: a male head, a female head and up to five children of their own. Ages advance with the clock. What a house is known for is only a description so far.
- **World size** runs from Tiny (79 km across) to Huge (224 km). Tiles are always 50 m, so a bigger world is more land, with more settlements. Map files are always Standard.
- **Saving** keeps the seed, the world size and type and everything that has changed. There is one save slot.

The numbers behind all this are in `config.gd`. World types are in `generation/map_types.gd`.

## Layout

| Folder | Contents |
|---|---|
| `generation/` | Building the world |
| `sim/` | Clock, food and trade, saving |
| `settlements/` | Populations, religion, zones of influence |
| `maps/` | Map files, and MAP_GUIDE.md on how to make them |
| `tools/` | check_map.gd checks a map file |
| `family/` | People and households |
| `movement/` | Paths on land and sea |
| `view/` | Drawing and interface |
