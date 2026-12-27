# Iron Age Game

A 2D strategy game set in an ancient Greek and Roman style world, made with Godot 4.8. (The name is a placeholder.)

## Running it

1. Install [Godot 4.8](https://godotengine.org/download).
2. In Godot's Project Manager choose **Import** and pick `project.godot`.
3. Press **F5** (or the play button). Pick a world type, and type a seed if you want a particular world again.

## Controls

| Input | Action |
|---|---|
| W A S D or arrow keys | Move the camera |
| Mouse wheel | Zoom |
| Left click on the map | Move your unit there (by boat if it has to cross the sea) |
| Click a settlement or its name | Show its information |
| M | World map |
| L | List of settlements |
| 1 to 6 | Map modes (6 is zones of influence) |
| Space | Pause or resume time |
| + and - | Faster or slower |
| F5 / F9 | Save / load |
| F10 | Back to the start screen |
| Esc | Close the panel, then quit |

In the Godot editor, F5 starts the project; once the game window has focus, F5 saves the game.

## How the world works

- **Time** passes in weeks (2 seconds each at 1x). A year is 52 weeks.
- **Food**: fields yield at harvest (mostly summer), herds all year. Settlements eat from their stores each week.
- **Trade**: places in the same zone of influence share surplus by cart and barge; zone centres on a coast ship food by sea. Some is lost on the way.
- **Population** grows where stores are full and falls where people go hungry. Places change size class, and zones are redrawn, to match.
- **Vassals**: a zone touching a more populous one may submit to it. It takes a shade of its leader's colour, starts paying tribute (food and luxury goods) after half a year, and has a loyalty score. If loyalty falls low it can break away.
- **Saving** keeps the seed, the world type and everything that has changed. There is one save slot.

The numbers behind all this are in `config.gd`. World types are in `generation/map_types.gd`.

## Layout

| Folder | Contents |
|---|---|
| `generation/` | Building the world |
| `sim/` | Clock, food and trade, saving |
| `settlements/` | Populations, religion, zones of influence |
| `movement/` | Paths on land and sea |
| `view/` | Drawing and interface |
