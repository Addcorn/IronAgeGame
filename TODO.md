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

- [ ] Give computer-run cities an AI that carries out advisor objectives, starting with founding a colony.
- [ ] Consult the advisor for computer-run cities every season or so, with a limit on what it may spend.

### Advisor and computer-run cities (proposed, not started)
- [ ] City AI that turns an objective into steps, starting with founding a colony (gather settlers, food and ships, sail, build).
- [ ] Personalities for rival cities and their ruling houses (cautious, greedy, warlike, pious, trading).
- [ ] Limited knowledge: an advisor only sees what its city has scouted or heard.
- [ ] Objectives with stages, progress, a budget, and a way to give up.
- [ ] Memory of past advice and what came of it, sent with the next report.
- [ ] Grudges, debts and friendships between cities that feed into advice.
- [ ] Consult computer cities seasonally or after big events, with a spending cap.
- [ ] Advisor for the player's house, offering suggestions in character.
- [ ] A log showing what each city was advised and did, for tuning.
- [ ] A difficulty setting for how often and how well rivals are advised.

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

## Itemised list

### Decide first
- [ ] 1. Choose your role: ruler (my pick), trader or general.
- [ ] 2. Define winning and losing, or keep it an open sandbox.
- [ ] 3. Name the game.

### Player and core loop
- [x] 4. Pick your starting city on the world map.
- [ ] 5. Add a treasury with coin, income and spending.
- [ ] 6. Add orders for your city: build, recruit, trade and set tax.
- [ ] 7. Replace the single red dot with envoys, traders and armies.
- [ ] 8. Add fog of war and scouting.
- [ ] 9. Add an event log, so news doesn't vanish after a few seconds.
- [ ] 10. Auto-pause on important events, with your choice of which.

### Economy
- [ ] 11. Make wine, oil and luxuries matter to satisfaction.
- [ ] 12. Produce timber, stone, ore and salt from the right terrain. (Deposits, salt included, are placed and mapped; still to do: working them.)
- [ ] 13. Add iron smelting, textiles and other workshops.
- [ ] 14. Give construction materials a use.
- [ ] 15. Set prices by supply and demand.
- [ ] 16. Show trade routes on the map, with what moves along them.
- [ ] 17. Add off-map trade through ports and map edges.
- [ ] 18. Add buildings: granaries, harbours, markets, walls and temples.

### Politics and diplomacy
- [ ] 19. Set tribute rates, with higher demands costing loyalty.
- [ ] 20. Let vassals send soldiers, and punish those that don't.
- [ ] 21. Win loyalty with gifts, festivals, marriages or hostages.
- [ ] 22. Add alliances, and let allies drift between factions.
- [ ] 23. Offer, demand or refuse vassalage yourself.
- [ ] 24. Make revolts organised, with vassals rising together against a weak leader.
- [ ] 25. Add named rulers with traits and succession.

### War
- [ ] 26. Raise armies from population classes, so war costs workers.
- [ ] 27. Feed armies from supply lines.
- [ ] 28. Add marching, battles and sieges.
- [ ] 29. Add navies, blockades and piracy.
- [ ] 30. Handle conquest, occupation, enslavement and refugees.

### People and world
- [ ] 31. Let culture and faith spread slowly through trade and rule.
- [ ] 32. Let people migrate away from hunger and war.
- [ ] 33. Add weather, droughts, floods and disease.
- [ ] 34. Add gods' favour, holy sites and festivals.
- [ ] 35. Grow and shrink towns visibly on the map.
- [ ] 36. Build new roads and found new colonies during play.
- [ ] 37. Add races, if you still want a fantasy element.
- [ ] 38. Add technology.

### Interface
- [ ] 39. Stop names overlapping on the world map.
- [ ] 40. Add a map legend and a relationship view showing who serves whom.
- [ ] 41. Split the settlement panel into tabs, as it's getting crowded.
- [ ] 42. Make the settlement list sortable and searchable.
- [ ] 43. Add graphs of population, food and loyalty over time.
- [ ] 44. Add tooltips explaining why a number is rising or falling.
- [ ] 45. Add a settings screen for interface size, key bindings and sound.
- [ ] 46. Add a short tutorial.
- [ ] 47. Add sound and music.

### Fixes and foundations
- [ ] 48. Balance poor maps, where population fell by up to about a fifth in my tests.
- [ ] 49. Add several save slots and autosave.
- [ ] 50. Keep old saves working when world generation changes. At present they can fail to load.
- [ ] 51. Shorten loading further from about 20 seconds.
- [ ] 52. Add automated tests to the project, so new features don't quietly break old ones.
- [ ] 53. Make zone recalculation work from a copy of the data, to avoid rare glitches from its background thread.
- [ ] 54. Test properly on your Windows PC, including frame rate.
