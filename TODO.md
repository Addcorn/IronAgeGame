# TODO

Last tidied 1 January 2027. Ticked items are in the game; "partly" says what is still missing.


## Quality of life (2 January 2027)
Added: don't-pause-again box, Find (Ctrl+F), home and bookmarks, Run until, standing orders, season summary.
- Check on screen that the bottom bar fits, and that the summary window sits clear of the army list.
- Possible later: more standing orders (repair works, keep the larder stocked), a choice of what the summary shows.

## Smoothness (2 January 2027)
- [x] Done less often: town shopping (fortnightly), computer cities (every 10 weeks), town spreading
  (each season), supply checks (weekly), merchants (fewer, larger).
- [x] 8x and 16x speeds, advance a week or month, fast forward (replaces the 100-year test).
- [ ] If years still pass too slowly: heavy parts in C++ or on a second core,
  or a turn-a-month mode (as in Civilization V).
- [x] The weekly update is done a part a frame while time runs.
- [x] War spikes: filling the walled ground for route searches is about three times quicker.
- [x] Supply lines are redrawn four times a second with fewer points.
- [ ] Still single heavy steps: finishing walls (joining and redrawing them), word of shortages in the market, towns spreading.

## My list
<!-- Add your own items here. -->
- [ ] Give every town an invented festival date tied to its god, so holy days matter in the sandbox
- [ ] Vary institutions by town in the sandbox (rowers in port cities, a ruling mess in militaristic ones)
- [ ] Remove the rapid-unpausing tracker (`util/pause_watch.gd` and its calls in `sim/game_clock.gd`) once the
      needless pauses are found and fixed

## Things to double check

**Battles, mercenaries, taxes and food (0.9901A), all figures are the game's own**
- [ ] Order bonuses, ground effects, fatigue, commander traits, wounded and ransom
- [ ] Mercenary prices and bands
- [ ] Liturgy and levy costs, 2% harbour duty, foreigners' poll tax
- [ ] Fish: 18% of a town's food with a harbour, 7% without
- [ ] The Plague of Athens now takes half what it did (about an eighth of the city, history says a quarter or more)

**Units and arms (0.9900A), all figures are the game's own**
- [ ] Attack, defence, assault and nerve for each unit, who beats whom (25% edge), and hunger taking a quarter
- [ ] Light, medium and heavy retainers: 1, 2 and 4 drachmae to arm, 0.07, 0.1 and 0.17 a week
- [ ] Arms bought on the market cost ten times the price of one unit of stored arms for ten men
Anything made up, or without a clear source, is marked with a † in debug mode and listed here.

**City bills (0.9804A), all figures are the game's own**
- [ ] Army pay 0.1 drachma a man a week and ship pay 0.5, far below real wages because coin is scarce here (sim/bills.gd)
- [ ] Upkeep of walls, temples and festivals; 5% of an unpaid army goes home each week
- [ ] Rich towns spending abroad (0.4% a week of coin above 0.5 a head), and foreign ships paying less when coin is plentiful

**Troop quality and the town (0.9800A), all figures are the game's own**
- [ ] Every troop and navy tier, by town and by people (sim/tiers.gd), and what each tier is worth
- [ ] Honour lost (1) for a Spartan pursuit, and 30 days for which Spartans leave a beaten army be
- [ ] The unbeaten Spartan bonus of 20%, and that it never returns once lost
- [ ] Sparta's home-ground bonus eased from 60% to 30% so it does not stack too high with tiers and the bonus
- [ ] How often things happen in your town, their prices and effects (sim/happenings.gd)
- [ ] Regard for a building (10) and for a feast at your house (5) (sim/institutions.gd)

**Honour, favour and overreach (0.9300A), all figures are the game's own** (sim/repute.gd unless said)
- [ ] The name "Overreach" (Greek *pleonexia*) for aggressive expansion
- [ ] Which deeds exist, each one's level and honour cost; what earns honour back
- [ ] Honour is judged by how neutrals see a justification: weak saves a quarter, strong nine tenths, bare none
- [ ] Justifications last two years; oracle 80, council decree 50, forgery 60 drachmae with a 30% chance of
      being found out; 2% a week that a ruler of your city commits a crime
- [ ] Gifts of 50 or 200 drachmae for 2 or 8 favour; a temple costs 300; favour and honour fade slowly
- [ ] Overreach: 6 to 25 for a town by size, allies bear 15%, fades 0.25 a week, and limits nothing yet
- [ ] A city forced by treaty to leave or change sides loses no honour
- [ ] What each term on the list "costs" is its weight in the bargaining (sim/terms.gd); not yet dynamic

**Bodies of the town (0.9500A)** (data/institutions.json, sim/institutions.gd)
- [ ] Which bodies each city has, their sizes, wants and districts are a game reading, not researched one by one.
      "Brotherhoods" stand in for guilds, which classical Greece did not really have; the Night Boys are invented
- [ ] Favour prices and regard (patron at 30), obligations (2 a call), 4% of office chance a client up to 20%
- [ ] Quarrels (3% a week) only change how the two bodies see your house; backing "war" does not yet start or stop one
- [ ] Only your own city's bodies have patrons; computer cities' houses don't play this
- [ ] The town map's building styles, which style a foreign temple takes and where each district falls are the
      game's own, not researched city by city
- [ ] Town damage: 1.2% a fire and repaired at 1.2% a week of peace; an earthquake does up to 12%

**Walls in 433 BC**
- [ ] Taken down: Sparta, Elis, Samos, Miletus, Ephesus, Sardis (acropolis kept). Left standing but unsure:
      Chios, Rome, Larissa, Cnossus, Capua
- [ ] Smaller places that had walls but start without them (Potidaea, Plataea, Amphipolis and others)
- [ ] Which towns count as joined on the town map: long walls, walls that touch within 12 km, or streets within 6 km

**Town map, later**
- [ ] Racial building styles (fill in `TownStyle.RACES`)
- [ ] Maps for towns other than your own city (the drawing already works for any town)

**Boons, signs and holy quarrels (0.9400A), all figures are the game's own** (sim/omens.gd)
- [ ] What each god grants; only the sacrificial beasts come from the workbook
- [ ] Chances each week: earthquake 0.5% (somewhere on the map), eclipse 0.6%, sacred land ploughed 0.8%; all are
      random, not the historical dates
- [ ] Sparta's lands stay home 6 weeks after a shock within 220 km, computer cities within 60 km for 2
- [ ] An omen lasts 8 weeks and puts a call off for 6; earthquake strong, eclipse, plague and oracle weak
- [ ] The cursed-house demand can be made of any town once a year
- [ ] Festival dates that make marching a sin come from the workbook, and many are guesses; computer armies do not
      avoid them, and you are not warned before you march
- [ ] Still unused from the workbook: group strengths and the "Other eras" tab

**Harsh terms and walking away (0.9201A), all figures are the game's own**
- [ ] What each new term is worth (sim/terms.gd); a loyal vassal prices defecting at 18, a disloyal one at 3
- [ ] "Disloyal" means loyalty under 45; a disloyal computer vassal has a 2% chance a week to go over to its
  lord's enemy, as a free city if loyalty is under the revolt line
- [ ] Bans from office and treaty-imposed laws last ten years
- [ ] A razed city: a fifth of the free sold off, the rest spread among 14 towns near and far
- [ ] A serf town is 1.5% masters, 0.5% overseers and 98% serfs (as the helot towns are)
- [ ] Your own city can't be razed, so your house always has somewhere to play from
- [ ] Leaving a war or league needs no one's consent; the ordinary "Make peace" window doesn't offer the new terms

**Siege terms and your family's grain (0.9200A), all figures are the game's own**
- [ ] What each term is worth, and how badly a city needs the siege over (sim/terms.gd)
- [ ] Bans on walls and warships last ten years; tribute runs five or ten years
- [ ] A household eats 7 kg of grain a head each week and has 12 servants; 12 weeks is laid by without asking,
  a year can be bought at 20 drachmae a tonne; 5% a week that one of the family starves once all food is gone
- [ ] A siege train breaks about 3% of the walls a week, repaired at 2% a week; a ruined wall asks 30% lower
  odds to storm
- [ ] A starving city may open its gates early, the likelier the angrier it is

**Sieges, supply and arms (0.9100A), all figures are the game's own**
- [ ] A siege needs 2 to 4 to 1 and a storm 5 to 8 to 1, against every man of the city who can bear arms
- [ ] No starving a walled city in under 12 weeks, and 8 weeks more once the food is gone
- [ ] Attrition each week: besiegers 1.5%; a cut-off city 0.2%, then 2% once starving
- [ ] Towers, ditch and citadel: prices, build times, and which cities start with them (towers for great cities;
      a citadel for Athens, Corinth, Thebes and Argos)
- [ ] Armies carry 21 days' bread; hostile towns, forts and armies within 3 km cut a line; 1.2% a day desert when starving
- [ ] Bought arms cost 2 drachmae a man and wear out 0.25% a week
- [ ] Sparta is still given walls when the world is made, though it had none. Decide whether to take them away

**Allies, long walls and navies (0.9001A), all figures are the game's own**
- [ ] At most 12 allied cities answer a muster, each with a quarter of its men; the farther, the less likely
- [ ] Athens opens with 60 ships (scaled from 300 triremes, Thucydides 2.13), rebuilds 10 a year and sends 10 to Sybota
- [ ] Fleets fight at 1.5 strength in home waters and refit 40 days between battles
- [ ] A city with no harbour builds ships at its own largest port (Sparta at Thyrea; history says Gytheion)
- [ ] A fleet four times stronger than its enemy loses no ships
- [ ] In the historical game Spartans defend their own town at 1.6 strength, and no computer army goes for Sparta before 425 BC

**Found playing Athens and Corinth on the PC (0.9002C)**
- [ ] Events such as riots stop the clock with only a brief message; give them a window or a lasting note
- [ ] The first week of the war takes about a third of a second (diplomacy)
- [ ] "Stand for an office" and "Hold an office" pay out at once for families that already hold one
- [ ] The editor lists about 200 script warnings, mostly integer division
- [ ] After a Pull that adds new script files, Godot needs Project > Reload Current Project

**Found playing Sparta, not yet fixed**
- [ ] "See 425 BC with 2,000 drachmae" is hard to meet: ships and war drain the house

**Helots and culture (0.4002A)**
- [ ] Messenians as "pre-Doric": they spoke a Doric dialect by 431 BC and later writers call them Dorians
- [ ] Achaean helots: the ancient view, doubted by some modern historians (e.g. Luraghi)
- [ ] Messenians shown under "Laconic", as asked, though Messenia is not Laconia
- [ ] Dorian helots: our own category; stripped Spartiates are recorded as "inferiors" (hypomeiones), not helots
- [ ] Free Messenians (Naupactus) moved from the Dorians to the Messenians with the helots
- [ ] Which helots are which is decided by the nearest listed town in Laconia or Messenia
- [ ] "Rulers' culture" is taken from the highest class (or the sending city, for an appointed deme head)
- [ ] Unsure histories: Island Dorian, Locrian, Mysian, Illyrian, Celtic, Germanic, Nuragic, Corsican, Hellenic
- [ ] Germanic and Nuragic peoples may not belong by name or date in 431 BC

**Earlier choices**
- [ ] Shares of each class in Spartan, perioikic and helot towns are estimates
- [ ] Which towns are demes, and which send their head from the city
- [ ] The added villages, extra houses and people marked † in the scenario

**The wider war (0.5000A)**
- [ ] The shares of each people among slaves and free foreigners, by part of the world (`SLAVE_MIX`, `SETTLER_MIX`)
- [ ] Populations of the western towns, and of Pylos, Decelea, Oeniadae, Pale, Same and Pronni
- [ ] Which side each western town is on: only Rhegium and Leontini start as allies of Athens
- [ ] Western cultures taken from mother cities; Tarentine, Sicel and Italic histories
- [ ] The Italian mountains on the full map are drawn from general knowledge
- [ ] Sphacteria and Delos are drawn larger than life
- [ ] Forts: cost, what drives them out (800 men at the site), slaves deserting from Attica (0.4% a week)
- [ ] Helot risings: chances, reach and losses. Sphacteria: 300 taken, eight weeks after Pylos
- [ ] Neodamodeis (700 at a time) and mothakes (30 a year): sizes, and how they fight

**Follow-ups**
- [ ] Sicilian expedition of 415 BC: nothing yet draws Athens west
- [ ] Watch how the full map performs on the PC

## Combat: ideas to choose from
- [x] Battles in phases: skirmish, clash, then break and pursuit, with each unit type mattering in its own.
- [x] Left, centre and right wings, with a reserve, and a plan for each (hold, press, feign, outflank).
- [x] Ground: hills help defence, plains help horse, passes limit how many can fight, river crossings hurt.
- [x] Fatigue from forced marches, and weather by season.
- [x] Commanders' traits acting in the phase they suit.
- [x] Aftermath: wounded who return, prisoners to ransom, trophies and honour, survivors gaining quality.
- [x] A battle report that says why it was won.

## Next up
1. Play a few years on the PC and note what is confusing, too harsh or too rare.
2. Smooth out Huge maps (route planning and the weekly update).
3. Migration, and faith and culture spreading during play.
4. Balance the new economy after playing it: workshop closures, food prices, tolls.
5. Politics, when ready (section 4).

## Scenario and leagues: what is still to come
- [ ] Use the league treasury: spending from it, seizing it, moving it (a major point later)
- [ ] A warlike computer: in a three-year test of the scenario no city changed hands
- [ ] Peace between whole leagues, not only city by city
- [ ] More scenarios

## Decide first
- [ ] Your role: head of a ruling family (what is built), or also trader or general
- [x] Winning and losing, or an open sandbox: a sandbox for now; objectives come later
- [x] Objectives to aim for (steps and rewards, 0.9000A)
- [ ] Winning and losing: conditions to decide later
- [ ] Real time with pause (what there is now), or turns
- [ ] A name for the game (still "New Game Project")

---

## Found in long test games (30 December)
- [x] Huge maps at 4x stutter badly: zones now rework only when a border could move, autosaves are spaced out
- [ ] Huge maps at 4x still hitch now and then when armies, fleets or merchants plan routes (70 to 200 ms)
- [x] Right-clicking a besieging army should offer "Assault the walls" and "Offer terms" (now only under Details)
- [ ] The weekly update takes 45 to 110 ms on Huge (economy, diplomacy, panels): spread it over several frames
- [x] Show each town's size and likely strength in the "Against" list when raising an army
- [x] "The rider takes 1 days" should read "1 day"
- [x] Choose which reports pause the game, instead of all or none
- [x] Old saves, autosaves and test slots can't be deleted from the game

## 1. Player actions
**How it works:** you lead one house. It earns drachmae each month from estates and office, and spends
them on orders. An order takes weeks, costs coin and goods from the city's stores, and reports back in an
event log. Important events pause the game.
**Needs:** a house treasury; an Orders tab on your city (build, recruit, buy, gift); a queue of orders
with progress; a saved event log; a list of which events pause.
- [x] Pick a starting city and see your family and the other houses
- [x] House treasury, income and spending
- [x] Orders: build a workshop, buy goods, send a gift, arrange a marriage (partly: no recruiting)
- [x] Orders travel at the speed of a rider or a ship, and report back
- [ ] Messengers that can be intercepted, and news from far away arriving late
- [ ] Messengers following roads instead of a straight line
- [x] Stand for office: priesthood, civic posts, strategos, council or senate seat, head of the city
- [ ] Rival houses stand against you by name, and hold council seats
- [ ] Claiming a crown or seizing power provokes revolt or war
- [ ] Offices unlock orders of their own
- [ ] Property your house owns (Holdings shows offices only)
- [x] Event log, so news doesn't vanish
- [x] Auto-pause on events you choose (Orders screen)
- [x] Standing in the city: offices, favour and rivalry between houses
- [x] Family over time: ageing, births, deaths, marriages and an heir

## 2. Economy
**How it works now:** each week towns gather raw materials, workshops turn them into goods, shortages are
passed down the chain of trading places, and goods are swapped or bought for drachmae.
**How it should work:** prices rise where something is scarce, merchants carry it for profit, and going
without has a cost.
**Needs:** a price per resource per town; a wants list per city; merchant characters with a purse, cargo
and route; travel time and losses; a mood and growth effect for each unmet need.
- [x] Raw materials gathered, resource database, stores per town
- [x] Workshops and second-level goods, with workers by class
- [x] Trade by swap or coin, demand passed along a chain, monthly tribute demands
- [x] Unmet needs affect mood, growth and workshop output; riots and blights (severity setting)
- [x] Warehouses limit what can be stored, and more can be built
- [x] Prices by supply and demand (partly: weekly barter between neighbours still swaps at usual value)
- [x] Merchants and caravans carrying goods for profit (cities toll them; armies seize cart trains, pirates take ships)
- [x] Transport time and losses for merchants
- [x] Food sold for coin between zones (partly: merchant caravans don't carry grain)
- [x] Building uses timber, stone and loose building supplies; the well-off use up luxury goods
- [x] Workshops built, closed and upgraded during play
- [x] Scarce salt and iron: foreign ships sell them to ports
- [x] Off-map trade through ports (partly: nothing comes overland from the map edges)
- [x] Harbours and walls
- [x] Granaries and market halls
- [x] Trade routes map shows what moves along each (hover over a route)
- [ ] Technology

## 3. War
**How it works:** a city calls up citizens from the muster on its Military tab. They leave their jobs, so
workshops and farms slow. The army is a unit on the map, eats from a supply line, and fights by troop
type, equipment and numbers. Winners besiege, then occupy, tax or enslave.
**Needs:** an army object with units and supplies; equipment taken from stores of arms and armour; a
battle calculation; siege and occupation states; casualties removed from the population.
- [x] Muster by class, with readiness, women's service and dimorphism
- [x] Equipment drawn from stores and used up
- [x] Laws and customs for who serves
- [x] Raising armies on the map (replace the red dot with armies, envoys and traders)
- [x] Marching, supply, battles and sieges (partly: no resupply or ransom)
- [x] Armies stay outside city walls, and computer-run towns march out against attackers
- [x] Raids, sieges and battles take time; plunder is carried home and can be seized; reports and army histories
- [x] Battles in phases: locate the enemy, force an engagement, fight (repeat if neither side gives way),
      run down those who flee
- [x] Siege choices: wait, storm (cheaper once engines are ready) or offer terms
- [x] Graphs of purse, people, food, mood and loyalty with reasons; flags for threats, hunger, unrest, prisoners
- [x] Rival houses accuse and ally; you can slander and bribe; glory, wounds and disputed inheritance
- [x] Ending wars: peace with or without tribute, truces, ransom of captured leaders, revenge raids
- [x] Navies, blockades and piracy
- [x] Carry armies by ship, and storm a port from the sea (your city only; computer-run cities still cross by any boat)
- [x] Conquest, occupation, enslavement and refugees
- [x] Fog of war and scouting (switch it off under Orders, Game settings)
- [ ] Order an army to patrol an area or region
- [ ] Computer-run cities cross the sea in warships, so you can be invaded

## 4. Politics and diplomacy
**How it works:** every pair of powers has an opinion built from race, culture, faith, debts and past
deeds. Offers (alliance, vassalage, marriage, hostages) are accepted or refused on that score and on
relative strength. Broken promises are remembered.
**Needs:** a stored opinion per pair with its reasons; treaties with terms and end dates; a Diplomacy
screen where you make and answer offers.
- [x] Vassal states with loyalty and revolt
- [x] An oath period, revolt only when unhappy, unafraid and strong enough, liberty factions
- [x] Peace treaties made of several clauses
- [ ] Let your city declare independence, or join or refuse a liberty faction, by choice
- [x] Tribute paid and demanded (partly: you can't set rates yet)
- [ ] Tax: reach limited by cart speed, rivers and ships
- [ ] Tax: demand more from outlying settlements, so more arrives but it annoys them
- [x] Alliances, offered by envoy; allies answer attacks (partly: no punishing you for not helping)
- [ ] AI cities offering you alliances
- [ ] Forts that hold ground and shelter armies
- [x] World population slowly falling over several years: fixed
- [x] Vassals, allies and lords sending soldiers
- [x] Opinions from -100 to 100 between characters and cities, soured by raids
- [x] Opinions: starting values from kinship, culture and faith; gifts and alliances raise them; fade with time
- [x] Opinions: let them drive alliances, trade, marriages and who goes to war
- [ ] Plausible deniability and rogue armies
- [ ] Loyalty through gifts, festivals, marriages and hostages
- [ ] Offer, demand or refuse vassalage yourself
- [ ] Organised revolts
- [x] Named rulers with traits and succession, councils and senates
- [x] Rulers, councils and senates make decisions and vote; your house can lobby and propose
- [ ] Interactions between senate and ruler
- [ ] Revolutions that change the form of government
- [ ] Notable houses able to take a seat on the council or the crown

## 5. Computer-run cities and the advisor
**How it works:** each season a city picks a goal (found a colony, secure iron, punish a neighbour),
breaks it into the same orders you can give, and spends within a budget. It only knows what it has seen.
**Needs:** section 1's orders first; goals with stages, budget and a way to give up; a personality per
city and house; memory of what was tried; a log for tuning.
- [x] Advisor groundwork (advice and report files)
- [x] City AI that picks and carries out goals
- [x] City AI founding a colony
- [ ] Consult the advisor each season or after big events, with a spending cap
- [ ] Personalities, grudges, debts and friendships
- [ ] Limited knowledge, and memory of past advice
- [ ] An advisor for your house, speaking in character
- [ ] Advice log and difficulty setting

## 6. People, faith and races
**How it works:** people move away from hunger and war, and culture and faith spread slowly along trade
routes and through rule. Temples cost stone and marble, collect offerings and lift mood; festivals cost
goods and lift it further. Changelings quietly replace a town's elite until found out.
**Needs:** a weekly migration and conversion step; temple building costs and effects; a festival
calendar; hidden population groups for parasitic races.
- [x] Populations with class, culture, race, faith, origin and satisfaction
- [x] Five races, homelands, mixed cities, races map mode
- [x] Religions, religion tab and temples (partly: temples have no cost or effect)
- [ ] Faith and culture change and spread during play
- [ ] Migration
- [ ] A history of your house: births, wars, offices and disasters
- [x] Feasts, banquets and festivals, held by you, rival houses and cities
- [ ] Gods' favour and holy sites
- [ ] Races' diets matter by food, unique goods affect mood, skills affect output and war
- [ ] Parasitic races (changelings, goblin growth through hosts) and symbiotic races
- [ ] In-game race creator
- [x] Character descriptions and traits from a common list
- [ ] More mechanics for traits (so far: gifts, elections and envy)
- [ ] Proper portrait art

## 7. World
**How it works:** each season rolls weather by region; droughts and floods change harvests, storms close
sea lanes, and disease travels with traders and armies.
**Needs:** a weather state per region; effects on harvest, travel and health; roads and colonies that can
be added after the world is made.
- [x] Weather, droughts, floods and disease (storms closing sea lanes are not done)
- [x] Wandering rivers (a short stretch moves after some floods, only over open ground)
- [x] New roads and colonies during play (a colony takes over an empty hamlet or outpost)
- [x] Towns visibly growing and shrinking on the map
- [x] Areas grouped into regions, with borders that follow terrain and peoples (R on the map)
- [ ] Events that strike a whole area or region
- [ ] Storms that close sea lanes
- [ ] Refugees drift home once their town is safe

## 8. Interface
**How it works:** every name opens a full page on a click and a quick view on Ctrl+click. Numbers that
change can say why on hover.
**Needs:** a record of what changed each number; weekly history for graphs; a settings file.
- [x] City pages with tabs, click and Ctrl+click on names
- [x] Legends for the resources and races maps
- [x] Full town details when choosing your home
- [ ] A weather and sickness map mode
- [x] An in-game help screen for the right-click actions and map keys (the F1 tour, 0.9600A)
- [ ] Keep the tour (`view/tutorial.gd`) in step as mechanics change; a tour of politics once it is built
- [x] "Why is this rising or falling?" tooltips
- [x] Graphs of population, food, coin and loyalty (Records)
- [ ] Sortable, searchable settlement list
- [ ] Stop names overlapping on the world map
- [ ] Map showing who serves whom
- [ ] Settings (interface size, keys, sound), sound and music
- [x] Tutorial (0.9600A)
- [ ] Edit map type settings in game (for now: generation/map_types.gd)

## 9. Fixes and foundations
- [x] Clock, weekly eating and harvests, zones, sea routes
- [x] Save and load, main menu, loading bar, tested on Windows PC
- [x] Keep old saves working when world generation changes (saves made from 0.1900A on)
- [x] Autosave and several save slots
- [x] Headless tests in the project (tests/ folder)
- [ ] Time the weekly market on your PC (partly: a TIME line is now logged each season)
- [ ] Goblin towns can fall just under 25% slaves once newcomers arrive (new)
- [x] Back up to GitHub (main, with work on dev)
- [x] Version numbers and a changelog (see CHANGELOG.md)
- [ ] Balance poor maps and atolls (poorer soil, more fishing)
- [ ] Faster loading, and faster zone updates on Huge worlds
- [ ] Zone recalculation works from a copy of the data
- [ ] Scale population with usable land in the realism style

**Objectives and the war with Corcyra (0.9000A)**
- [ ] The steps for each goal, their thresholds and the rewards are the game's own.
- [ ] Sybota's ship numbers (scaled down), choices and results are the game's own.
- [ ] A computer's city builds ships for a goal and leans to taking a town a goal names; other steps it does not yet work at.
- [ ] City coin runs down to nothing over a few years in testing, for most cities. Worth looking at in the economy.
- [ ] Allied revolts (Mytilene, Chios); a small-towns switch on the start screen.

**Histories and goals (0.8000A)**
- The histories are written from general knowledge and the gods sheet, not checked against sources one by one. Entries marked † are unsure.
- House names Nikeratidai, Adeimantidai, Peithiadai and Daochidai are the game's own, as are several links between a person and a clan.
- Sthenelaidas in the Aigeidai, Sperthias' age and the Temenidai members are guesses.
- Goals are words only: nothing checks them off yet (see OBJECTIVES_PLAN.md).

**Real regions and the road to war (0.7000A)**
- Region borders are not surveyed: where each area falls is my placing of its spot, and the game draws the border by terrain and people.
- Some groupings are for play: Geraneia under Megaris, Oita and Pharsalus, Byzantion under Thrace, the joined regions of the west.
- Area names marked † are my own descriptions, not old names.
- Prelude events: the season of each is approximate, and the date of the Megarian decree is disputed.
- Corinth and Corcyra's own war before 433 is told in events only; no armies fight it.
- To do: war aims per faction and switching sides (waiting on your decisions).

**The record of gods and festivals (0.6000A)**
- [ ] The workbook is mostly from Claude's general knowledge and only partly checked; check its book references before quoting them.
- [ ] Positions and sizes of the 147 towns added from it (`tools/sheet/places.txt`) are estimates. Actium and Sane sit on narrow land: check them on the map.
- [ ] Which game cult stands for each recorded god (`CULT_WORDS` in `tools/make_sheet_data.py`), and who may be priest of the new cults.
- [ ] Festival weeks: a season or month in the workbook is turned into one week; where none is named the game picks one.
- [ ] Sizes of every effect in `data/religion/war_events.json`, and the four-week Karneia ban, applied only to Sparta and its subjects.
- [ ] Events left out because they depend on battles going as they did: Delion, the Hera temple from Plataea, Mytilene's appeal and Athens' raid on it, Brasidas as hero and at Lekythos, the eclipse and seers after Syracuse, Alcibiades' return, Aigospotamoi, Lysander's worship.
- [ ] Not used yet: the "Other eras" tab, the gods' offerings, the game ideas for single customs (oracles, taboos, beliefs are shown but do nothing).


## Found by the 100-year run (January 2027)
Waiting on a decision:
- [ ] Wars between computer cities almost never end (14 running at year 10, 46 at year 100). Give them a way to make peace.
- [x] Coin in the world grew about sixfold in a century: cities now have bills, and foreign trade adds or removes coin.
- [ ] Stored goods pile up over a century (capped per town).
- [x] Should your family be taxed (a wealth levy in war, and costly public duties like paying for a warship)?
- [x] Hired foreign soldiers, as another place for coin to go.
- [ ] Population groups split ever finer (6,500 to 9,400), which slows each week a little. Merge very small ones?
- [ ] People fall from 1.91M to 1.55M over the century. Is that wanted?
- [ ] Honour and favour records are kept for the dead (2,300 by year 100).

Playing comfort:
- [ ] A gift takes about nine clicks through Orders. Offer it from the person or town with the value picked once.
- [x] Building several things means filling the Orders form again each time: quick build (0.9900A).
- [ ] Fog of war and shortage settings are at the bottom of Orders: move them to a settings window.
- [ ] Hide Test FPS, Test units and Observe unless in debug or test mode.
- [ ] The right-click list for your own city is long and scrolls: group it.

Speed still to be had: army routes round walls, mustering (worked out many times a week), feeding and growing every town.

## Found by the second 100-year runs (2 January 2027)
- [x] The clock stops every time anyone marches on an ally, however far off (the most common pause by far)
- [x] Some towns swap sides over and over (Phoenice 20 times, Uscudama 19 in a century): retaken, then gone again when the oath runs out
- [x] A disloyal computer vassal goes over to its lord's enemy without asking whether it is afraid or strong enough, unlike a plain revolt
- [ ] War is the heaviest part of a late-game week (about 100 ms), much of it looting raids and storming walls
- [ ] Army strength, alliances and "will they trade" are asked millions of times a century
