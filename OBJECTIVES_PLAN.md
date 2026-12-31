# Plan: an objective system for the player, the AI and the LLM guide

Status: partly built (0.9000A). Goals have checkable steps and rewards
(`sim/objectives.gd`, `data/history/steps.json`), show in the drop-down with
ticks, are saved, and the guide is told which steps are met. Not built: the LLM
`goals` list, objectives given by events, deadlines and penalties, side
swapping, and winning or losing.

## One objective, one shape

Player, computer and LLM all use the same record:

| Field | Meaning |
|---|---|
| `id` | so it can be updated or withdrawn |
| `owner` | a nation, a city or a house |
| `kind` | from a fixed list the game can check |
| `target`, `amount` | a town, house, resource or number |
| `text`, `reason` | what the player reads |
| `source` | scenario, event, house or LLM |
| `priority` | 1 to 3 |
| `expires` | week, or never |
| `state` | active, met, failed, withdrawn |
| `reward`, `penalty` | from a fixed list with capped sizes |

## Kinds the game can check

| Kind | Met when |
|---|---|
| `hold` | you still control the target at the deadline |
| `take` | the target becomes yours or your vassal |
| `ally`, `peace`, `war` | that tie exists with the target |
| `stockpile` | stores or drachmae reach the amount |
| `build` | walls, warehouses or ships reach the amount |
| `tribute` | the target pays you |
| `office` | a family member holds the office |
| `marry` | a child marries into the target house |
| `survive` | the house or city still exists at the deadline |

Words such as "Rule the sea" become one or more of these (ships at least N,
`hold` Piraeus). Any goal that fits none stays as flavour with no tick box.

## Three layers

1. **Standing** (nation): the long aims from the scenario. Rarely change.
2. **Current** (city, up to 3): what to do this year. From events, rules or the LLM.
3. **House** (player, up to 3, and each AI house later).

## How the computer uses them

`CityAI._choose` already picks an aim each turn. Each active objective adds weight
to the aims that serve it (`take` raises conquer against that target; `stockpile`
raises stores). Boldness, truces and odds still apply, so an objective can't make
a city act foolishly. Each nation also gets a short list of swap objectives for
when it changes sides.

## How the player sees them

The Objectives drop-down lists them with a tick, a progress figure and the
deadline. New, met and failed ones go in the event log. Optional ones can be
accepted or declined.

## Where new ones come from

- **Scenario**: standing goals at the start.
- **Events**: an entry in the event files may `give` or `withdraw` an objective.
- **Rules**: the built-in advisor, always available offline.
- **LLM, mid play**: the reply may add a `goals` list beside `objectives`:

```json
"goals": [{"action": "add", "for": "city", "kind": "hold", "target": "Potidaea",
           "years": 2, "priority": 2, "text": "Keep Potidaea", "reason": "..."}]
```

The game treats this like advice today: unknown kinds, names not in the report,
a fourth goal and rewards over the cap are refused and logged. The LLM can never
move units, change numbers or remove standing goals. House goals it suggests
appear as offers the player accepts or declines.

## The report sent to the LLM

Already sent: the city, neighbours, colony sites and a `setting` block (nation,
standing goals, house goals, enemies, year). To add with the system: each active
objective with its id and progress, what was met or failed since last time, and
the last few events.

## Build order

1. The record, saving, and checking `hold`, `take`, `ally`, `stockpile`, `marry`.
2. The drop-down with ticks and progress, and event log lines.
3. Weights in `CityAI`.
4. Events that give objectives.
5. LLM `goals`, with validation and the guide text.
6. Side swapping and rewards.

## For you to decide

- Objectives only reward for now; winning conditions come later.
- Should the LLM be asked by button only (as now), or also once a game year? Each
  call is billed to your API key.
- May an LLM goal for your house be forced on you by an event, or always offered?
