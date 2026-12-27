# TODO

## My list
<!-- Add your own items here. -->
- [ ] Settlement information (population, stocks, religion) changes during gameplay
- [ ] Edit map type settings from inside the game (for now: generation/map_types.gd)

### People and culture
- [ ] Population (pop) system
- [ ] Different races
- [ ] Cultures
- [ ] Gods and goddesses
- [ ] Holy sites

### Diplomacy and politics
- [ ] Diplomacy
- [ ] Allies and allied settlements
- [ ] Allies drifting between factions
- [ ] Punish allies who don't help
- [x] Vassal states
- [ ] Hostages

### Economy
- [ ] Trade
- [ ] Off-map trade
- [ ] Tax: reach limited by cart speed, rivers and ships
- [ ] Tax: demand more from outlying settlements, so more arrives but it annoys them
- [ ] Technology
- [ ] Buildings

### War
- [ ] War
- [ ] Armies
- [ ] Navies

### World
- [ ] Weather system
- [ ] Wandering rivers

## Claude's suggestions

### Next: make the world tick
- [x] A game clock: pause, speed controls, weeks and seasons
- [x] Settlements eat their weekly needs from their stores
- [x] Farmland and animals produce food, with harvests depending on season and terrain
- [x] Shortages and surpluses change population over time

### Then: connect the settlements
- [x] Trade within a zone of influence: surplus moves by ox cart, barge and road
- [x] Recalculate zones when settlements grow, shrink or roads change
- [x] Boats and sea routes, so units and goods can reach other islands

### Quality of life
- [x] Save and load a game (seed, map type and everything that has changed)
- [x] Return to the start screen without restarting
- [x] Loading bar, with world generation on a separate thread
- [x] Shorten loading (about 25-35 seconds in testing)

### Polish
- [x] Rivers on flat ground sometimes run in straight parallel lines
- [x] In world map view, the zoomed view shows at the sides of the map: add a solid backdrop
- [ ] Give the project a real name (it is still "New Game Project")
- [x] Replace the short README with how to run the game and its controls
- [x] Delete the unused new_script.gd template

### Decide early
- [ ] What the player does: ruler, trader, general or something else?
- [ ] Real time with pause, or turns?
