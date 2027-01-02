# Changelog

## Version numbers

`0.AAA.BBx`, for example `0.100.00A`. The first digit stays 0 until release.

- **AAA**: goes up with a major feature, with no ceiling. BB returns to 00 and the letter to A.
- **BB**: goes up with a minor feature. The letter returns to A.
- **x**: goes up with a set of bug fixes and no new features (A, B ... Z, AA, AB ...).

Versions up to `0.9901A` were written `0.AABBx`, which ran out at 99; `0.9901A` reads as `0.99.01A`.

The number is in `util/version.gd`. It changes each time finished work is handed over, not with every
edit. Each version gets an entry here, and its commit message starts with the number.

**What is kept here:** the last 10 versions, and every major version (marked **major**) for good. Older
minor entries can be deleted; the git history still has them.

**Branches:** work goes to `dev`. `main` is updated from `dev` when a version is ready. Each major version
is also kept as a backup branch (`release/0.100.00A`).

## 0.100.05A - 2 January 2027
- Windows brought by an event can be told not to pause for that kind again
- Find (Ctrl+F): any town, family or person; H goes home; Ctrl+1-9 bookmarks a view, Alt+1-9 returns
- Run until...: runs fast until an army arrives, something is finished, a festival or a season, then says why
- Standing orders (off by default): yearly festival, keep arms stocked, always ransom family
- A short summary at the end of each season, which can be turned off
- Advisor, help, log and testing tools moved under More on the bottom bar
- Fixed: the flashing "Paused" box did not show the reason

## 0.100.04A - 2 January 2027
- When an event stops the clock the event log flashes, stays lit and says why.
- Answering the event starts time again; Ctrl+click the answer to stay paused.
- Who an army fights is shown on the map, in the army list and in its window; selecting an army draws a line to its target.
- Army markers: blue yours, red against you, green friends, grey other wars.

## 0.100.03A - 2 January 2027
- 8x and 16x speeds.
- Advance a week button: runs one week and pauses. Ctrl+click advances a month.
- Fast forward (under Testing): run 2 months to 100 years as fast as the PC can go, with the usual report. It replaces the 100-year test and keeps the game as it was first.
- The testing buttons are gathered under Testing.

## 0.100.02A - 2 January 2027
- Quicker weeks: towns shop around every other week, computer cities think again every 10 weeks, new streets are laid out each season and supply lines are checked weekly.
- Merchants set out far less often (a shut road, a sudden glut, or a long quiet) and carry much more each trip.
- The supply map shows what cut a line as it stood at the last check.

## 0.100.01D - 2 January 2027
- Smoother play: the weekly update is spread over several frames instead of landing in one.
- War spikes are smaller: looking for a way round city walls is about three times quicker, with the same routes.
- Joining town walls and working out trading partners no longer all happens in one step.
- Supply lines are redrawn four times a second with fewer points.

## 0.100.01C - 2 January 2027
- Much smoother at speed during big wars: checking whether two towns are at war no longer builds a list of enemies each time

## 0.100.01B - 2 January 2027
- Faster: league checks and trade checks cost about half as much, and trade links ask about each pair of towns once

## 0.100.01A - 2 January 2027
- The clock stops for an attack on a friend only if it is your lord, your vassal or an ally within 100 km; a flag shows the rest
- A city that broke away and is retaken by the same lord stays bound for ten years
- Computer vassals check they are strong enough before going over to their lord's enemy

## 0.100.00B - 2 January 2027
- Fixed: long games stalled for up to 2.4 s when many towns were short of food at once

## 0.100.00A - 2 January 2027 (**major**)
- Version numbers now read 0.AAA.BBx
- The clock no longer stops for an eclipse, the season's weather signs or a neighbour ploughing sacred land
- Less stalling in long games: trade links are rebuilt much faster and rulers' muster counts are kept for the week

## 0.9901A - 1 January 2027
- Battles in the open run as skirmish, clashes and pursuit, with wing orders and a reserve, ground, fatigue, commanders, wounded, ransom and veterans; the report says why
- Foreign mercenaries by the season; public duties, war levy, harbour duty and a tax on resident foreigners
- Slightly more births; coastal towns fish; short towns call on subjects and allies for food; the Plague of Athens is half as deadly

## 0.9900A - 1 January 2027 (**major**)
- Quick build (Build or B): pick a building, then click ringed towns; the Town screen lights the district that takes it
- Finances remade as an account book, and Diplomacy as summaries with long lists folded away
- Eight unit kinds and light, medium or heavy retainers with their own figures; click your army to see each unit
- Arms come from your stores, with any shortfall bought on the market
- Defecting is one menu entry; cooldowns show the weeks left; menus keep the mouse wheel

## 0.9804A - 1 January 2027
- Cities now pay their armies and ships, and keep up walls, temples and festivals; unpaid men drift home
- Rich towns spend abroad and foreign trade prices follow how much coin there is
- Yearly log shows where coin came from and went

## 0.9803A - 1 January 2027
- Faster weeks with the same results: army routes only ask about the walls they meet, raids check a way exists without working it all out, computer cities look at near neighbours first, the chronicle only writes on changes, food needs are remembered
- City walls are redrawn only where they changed

## 0.9802A - 1 January 2027
- Fuller logging: set-up at the top of each log, a line for every battle, changes of honour, and a yearly line on the great cities and how heavy the game has grown
- Debug and test mode also log every button press and why computer cities march or hold back
- F2 marks a moment: picture, log line and a copy of the game
- Test mode on the start screen: saves kept apart and no autosave
- Observe: a 100-year run at 20x, with a report, and the world a century on kept to play from

## 0.9801A - 1 January 2027
- Spartans do not pursue a beaten enemy; you can order a Spartan army to, at a cost in honour for each one it runs down

## 0.9800A - 1 January 2027 (**major**)
- Each part of every army and navy has a quality tier from 1 to 5, used in every battle and shown in the city, army and fleet windows
- Spartans fight 20% better until they lose a battle; their home-ground bonus is eased to 30%
- Act from the town map: favours, a feast at your house or in the agora, temples and building work
- Happenings in your town: fires, brawls and rival houses courting, flagged on the map with choices
- Buildings your house pays for are ringed in gold and win you regard
- Piraeus no longer sprawls inland: each end of the Long Walls builds on its own side (new games)

## 0.9701A - 1 January 2027
- Sparta, Elis, Samos, Miletus, Ephesus and Sardis start the scenario without walls, and their governments leave them open
- The town map includes towns joined to your city by walls or streets (Athens with Piraeus), in every mode

## 0.9700A - 1 January 2027 (**major**)
- The Town screen is now a map of your city, drawn from its real footprint, coast, rivers and walls, in place of the block plan
- Districts (acropolis, agora, temple district, craft quarter, great houses, slums, lower town, docks) light up when pointed at and can be clicked
- Warehouses, granaries, workshops, market, walls, towers, ditch and citadel appear as built; work under way stands in scaffolding
- Sieges, blockades, breaches, fires and damage show; damage is now repaired over time
- Each culture has its own building style, and temples of other peoples stand out

## 0.9600A - 1 January 2027 (**major**)
- A guided tour of the game (F1 or Help): the basics, then the next level, with Show me buttons.
- The game no longer stops when allies join or refuse your war.
- A red skull and the honour price on anything that would lower honour, repeated in the question before it is done.
- Breaking an alliance and breaking up or leaving a league now cost honour, as the rules said they did.
- Standing screen redone: tabs, and sortable tables comparing houses and cities.
- Hover text on nearly every button; the date says what is coming and your house name sums up your standing.
- Debug marks on: the log records PAUSE lines when the clock keeps being stopped, and by what.
- Bottom bar buttons shortened to make room.

## 0.9500A - 1 January 2027 (**major**)
- Bodies within the town: rowers, clubs, craftsmen, priests and factions, with a district plan.
- Patronage: do favours, become patron, win votes and call in what is owed. Rival houses court them too.
- Quarrels between bodies that want opposite things.

## 0.9400A - 1 January 2027 (**major**)
- Boons: spend a god's favour and a sacrifice for help in war, harvests, health and more.
- Omens from earthquakes, eclipses, plague and the oracle let you refuse or delay a call to war.
- Spartans will not campaign after an earthquake.
- Marching at a holy time and dragging out suppliants cost honour; sacred land and cursed houses give grounds.

## 0.9300A - 1 January 2027 (**major**)
- Siege terms are now added to a list, each with its cost. Several industries can be named; nothing twice.
- Honour, favour of the gods and overreach for families, people, cities and leagues, on a new Standing screen.
- Justifications (bare, weak, strong) from oracles, decrees, forgery, wrongs done to you and others' crimes.
- Give to temples, build them, or plunder a conquered city's.

## 0.9201A - 1 January 2027
- Leave a war or a league, if your city neither leads it nor is anyone's vassal.
- A disloyal vassal can go over to its lord's enemy, as a vassal or a free city, with new rulers.
- New terms: post bans, forced law changes, broken alliances, ceding a region, enslaving a city into a serf
  town, and razing it with its people scattered. Conquerors can also enslave or raze a taken city.

## 0.9200A - 1 January 2027 (**major**)
- The game no longer stops each time an army is raised, arrives or joins the main force.
- A warning banner while your city is under siege. Click it for the enemy's numbers and yours, city and family
  food and how many weeks are left, each class's opinion, wall damage, the port, and a timer for any relief.
- Sally forth, call on allies, or share your family's grain from the siege window.
- Your family now has its own larder; you can lay in a year's grain before trouble comes.
- Besiegers batter the walls, and a starving, unhappy city may open its gates early.
- Terms: demand and counter-offer with many clauses at once, from money and hostages to vassalage, occupation,
  ceded towns, walls, fleet, industry, new rulers and the end of the war.

## 0.9100A - 1 January 2027 (**major**)
- Arms for your city: give them from your house or have the city buy them, to raise readiness. Trading partners' supplies now count in battle, as the screens already showed.
- Walled cities can't be rushed. A siege needs 2 to 4 men to each defender and a storm 5 to 8, rising with towers, ditch and citadel, which can now be built.
- Sieges last months and can't starve a city with an open port. The camp loses men each week, and so does a cut-off city, far more once its food is gone.
- Supply lines: armies carry 21 days of bread, are fed from home or a friendly town by land or through a port, and can be cut off. Forage, raid or retreat.
- New map mode: Supply lines.

## 0.9002C - 31 December 2026
- Fixed: the clock stopped every time an ally answered a call to arms

## 0.9002B - 31 December 2026
- Fixed: every sea fight in the world opened a window and stopped the clock
- Fixed: Athens' fleet goals were ticked before the game began

## 0.9002A - 31 December 2026
- No computer army marches on Sparta before 425 BC, and Spartans fight harder on their own ground (historical game)
- A much stronger fleet no longer loses a ship every time it swats a few pirates

## 0.9001A - 31 December 2026
- Fixed: two cities could end up ruling each other
- At most 12 allied cities answer a call to arms, with fewer men each
- Athens' long walls: no starving her out while her port is open
- Athens starts with a large navy and rebuilds it; fleets are stronger in home waters and no longer fight every few days
- A city without a harbour can build ships at its own port
- Fixed: 'Still hold ... in 425 BC' was marked met at the start of the game

## 0.9000A - 31 December 2026 (**major**)
- Objectives: each goal is broken into steps the game checks, with drachmae, contentment and standing as rewards.
- Corinth and Corcyra start at war with real fleets; the battle of Sybota is fought in three decisions if your city is in it.
- Computer cities build ships and lean towards towns their goals name; before 431 BC only places already at war go to war.
- Fleets of places at war now fight when they meet; a city may keep 60 ships.
- Fixed: a stall of up to a third of a second when borders moved and trade routes were redrawn.

## 0.8000A - 31 December 2026 (**major**)
- Historical accounts on the city selection screen, and for the real families.
- Each nation has its own opening words and goals; an Objectives drop-down shows your city's and house's.
- The advisor guide and report now carry the setting and goals.
- Plan for an objective system (OBJECTIVES_PLAN.md).
- Fixed: Pausanias is no longer listed as Kleomenes' son (he was his nephew).

## 0.7000A - 31 December 2026 (**major**)
- Regions and areas of the scenario now carry their old names.
- The scenario starts in 434 BC by default, with 14 events leading up to the war; 431 BC is still an option on the start screen.
- War now breaks out in spring 431; Athens' pact with Corcyra is made during the lead-up.

## 0.6000A - 31 December 2026 (**major**)
- Each recorded town has its own god, sanctuaries, foreign shrines and real festivals in season.
- Dated religious events of the war, from data/religion/war_events.json, and the Karneia truce for Sparta.
- About 150 more towns from the research workbook; culture pages give dialect, gods and side.
- The workbook is kept in reference/.

## 0.5000A - 31 December 2026 (**major**)
- Scenario map choice: Greece, or Full, a wide rectangle with Sicily and southern Italy at the same scale. Worlds can now be rectangles.
- Athens can fortify Pylos and Sparta Decelea; Spartans are cut off on Sphacteria; new places Pylos, Decelea, Oeniadae, Pale, Same and Pronni.
- Helots can rise, far more with an enemy fort near. Sparta frees neodamodeis and raises mothakes.
- Slaves and foreigners are a realistic mix of peoples: no more towns of Persian slaves.

## 0.4002A - 31 December 2026
- Helots are no longer counted as Dorians: Achaean helots in Laconia and Messenian helots in Messenia, both under Laconic. Dorian helots exist as a category, unused.
- City pages and quick views show the rulers' culture and the people's culture.
- Culture pages have a note where needed and a History section: written for the scenario, left blank for made-up worlds.
- In debug mode, unsure or made-up culture notes carry a †. TODO.md has a new list of things to double check.

## 0.4001B - 31 December 2026
- Faster: the minimap's town dots are redrawn twice a second instead of every frame.
- Faster: checking who is in a league with whom is quicker, and the list of friendly towns used for what you can see is worked out at most twice a second (or when leagues or wars change).

## 0.4001A - 31 December 2026
- Merchants are much cheaper to run: cargo is worked out about 12 times faster and positions about 6 times faster, with the same results.
- Merchants' routes are searched for on a spare processor core, so a long search no longer holds up a frame. A merchant whose route is new sets out a moment later.
- Routes are saved with the game. Older saves load as before.
- The Observe report now breaks time down by function: which take the longest and which are called most.

## 0.4000A - 30 December 2026 (**major**)
- Demes: towns such as Piraeus, Acharnae, Amyclae and Helos are now part of their city. Shared assembly, no tribute, no revolt; the head is local or sent by the city. Any city can make one of a town that shares its culture.
- Cultures split into peoples, groups and branches, with culture pages, a list of all peoples and a Cultures map mode.
- Spartan society: kings and nobles, Spartiates, perioikoi, hypomeiones and helots. Perioikic demes, helot towns and helot levies; helot light infantry can be voted in.
- Walls of touching walled towns join, and Athens has its long walls to Piraeus.
- Observe: watch the computer play at 4x through every map mode, with graphs and a report of where the time goes.
- Faster: the warning flags no longer cost about 100 ms at a time, and the Leagues, War and Cultures maps no longer take seconds to draw.
- Needs a new game: older saves have no demes or Spartan classes.

## 0.3901A - 30 December 2026
- City sprawl option on the sandbox and scenario screens: compact (historical scenarios' default) or sprawled (sandbox default).
- Sprawled towns are about 15% narrower than before. Older saves keep their original town sizes.

## 0.3900A - 30 December 2026 (**major**)
- Leagues and pacts: league, defensive pact and full alliance, with a rules window for leagues and the Delian treasury on Delos
- Declarations of war and calls to allies travel by messenger, with a warning event and a call to arms
- New Leagues and War map modes, and a Map modes menu that rebinds keys 1 to 0
- Scenario towns belong to their historical cities

## 0.3800A - 30 December 2026 (**major**)
- Start screen: Sandbox or Scenario, with a debug mode that marks made-up details with a †
- Scenario: the Peloponnesian War (431 BC), with the Aegean map, 165 listed places, historical houses and rulers, and an opening event
- Historical (humans only) or Fantasy (other races) peoples

## 0.3700A - 30 December 2026 (**major**)
- Vassals are bound for three years, then break away only if unhappy, unafraid of hostile neighbours and strong enough
- Liberty factions: unhappy vassals of one lord pool their strength and rise together
- Peace treaties built from clauses, with the chance of a yes shown; losing enemies offer more
- Armies can be disbanded from the right-click menu
- Click a merchant to see its cargo
- The old test unit is removed

## 0.3600A - 30 December 2026 (**major**)
- Food between zones is bought and sold for coin
- Workshops open, close and improve during play, and building uses timber and stone
- Granaries and market halls; city market tolls
- Armies seize enemy cart trains
- Foreign ships trade at ports, and the trade routes map shows what moves

## 0.3500C - 30 December 2026
- Fixed a short freeze every few months while region borders were redrawn: the borders are now worked out in the background

## 0.3500B - 30 December 2026
- Clicking town, army and region names on the world map now lands where they are drawn.
- Region colours are easier to tell apart.

## 0.3500A - 30 December 2026 (**major**)
- Regions and areas map (press R), with a page for each.
- Borders follow terrain and peoples, and move when the peoples change.
- Much fuller details on each town when choosing your home.
- To-do list tidied.

## 0.3400A - 30 December 2026 (**major**)
- Weather by region: droughts, dry and wet years change the harvest.
- Floods, and rivers that sometimes move after one.
- Sickness that travels along trade; shut your city's gates against it.
- Build roads and plant colonies; other cities do too.
- Towns that lose people abandon their outer streets.

## 0.3303A - 30 December 2026
- Fog of war: foreign armies and fleets are seen only near your people, and a distant town's strength is unknown.
- Send scouts from a town's right-click menu to learn how it is defended. Fog can be switched off under Orders.

## 0.3302A - 30 December 2026
- Your armies can go by warship (60 men to a ship) and storm a port from the sea, with no siege.
- Great ports put guard ships out to meet them, and pirates fall on transports they cross.

## 0.3301A - 30 December 2026
- Marching armies draw arms and armour from their town's stores, fight better for it, and hand back what survives.
- Laws of service on the Military tab: men of property only, all free men, or arm the slaves too. Threatened cities call out all free men.

## 0.3300A - 30 December 2026 (**major**)
- When your army takes a town you choose what becomes of its people: mercy, slavery or expulsion. Other leaders choose by their nature.
- Plundered places lose refugees to nearby friendly towns.

## 0.3200A - 30 December 2026 (**major**)
- Opinions start from kinship, neighbourhood, culture, faith and alliance, instead of everyone being neutral.
- Gifts, marriages and alliances raise them; wrongs and favours fade with time.
- They affect alliances, who answers a call to arms, marriage offers and whom a city marches on.
- Places at feud stop trading; allies who come to dislike each other part.

## 0.3102B - 30 December 2026
- Large maps stutter much less at speed: the zones of influence are only reworked when a border could move.
- Autosaves are at least two minutes apart, however fast the clock runs.

## 0.3102A - 30 December 2026
- Right-clicking a besieging army offers to assault the walls or offer terms.
- The list of places to march on shows each one's people and likely defenders.
- You can choose which kinds of report pause the game.
- Old saves and autosaves can be deleted from the save and load windows.
- "1 days" now reads "1 day".

## 0.3101A - 30 December 2026
- Noble houses now hold and receive opinions, and resent raids on their town.
- City, house and character pages and Ctrl+click quick views show their approval of your house, its head and your city.
- A star marks your house, its members and your home city.

## 0.3100A - 30 December 2026 (**major**)
- Opinions from -100 to 100: what each character and city thinks of each other one, shown on their pages. Raids, pillage and assaults are resented.
- Reinforcements and friendly armies can now enter walled cities instead of stopping at the wall.
- Hold Shift to pan the camera four times faster.

## 0.3003A - 30 December 2026
- Console: capture TOWN takes the head of your house prisoner, for testing ransom.
- Orders screen: the pause-on-report switch is above the event log, so it stays on screen.

## 0.3002D - 30 December 2026
- A repelled attacker loses at most about a third of its men.

## 0.3002C - 30 December 2026
- Zones of influence are reworked less often at high speed, to stop a regular hitch; stutter log lines say whether that was going on.

## 0.3002B - 30 December 2026
- Armies merely passing through your lands no longer stop the game; only those aimed at you or at war with you do.
- The town you march against is no longer offered as one to call for help.

## 0.3002A - 30 December 2026
- A large army no longer loses hundreds of men to a handful of defenders.
- Army loot is shared, larger, and estimated before you set out; a house that leads the city's men keeps a third of the coin.
- Fewer freezes: trade routes, merchants, pirates and saving no longer stall the game. Merchants travel together with up to three goods.
- Warships take 14 days to build, their upkeep shows in your weekly expenses, and they are easier to see.
- Loading or leaving a game asks first. Coastal cities are marked when choosing your home.
- Fixed drawing errors from ships, windows running off the screen and hard-to-read hints.

## 0.3001A - 29 December 2026
- Fuller diagnostics for testing: every part of a frame is timed, stutters say what was slow, the log counts armies, fleets and merchants, and world loading is timed.

## 0.3000A - 29 December 2026 (**major**)
- Navies: build warships, give fleets orders, fight at sea with a battle report.
- Blockades cut a port off from sea trade and help a siege; great ports fight back.
- Pirates rob merchant ships until sunk.

## 0.2900A - 29 December 2026 (**major**)
- Rival houses bring charges against you and bind themselves together by marriage.
- You can spread stories about a rival house or buy votes against it, at the risk of being found out.
- Victory and defeat change your house's standing, leaders can be wounded, and the succession can be disputed.

## 0.2800A - 29 December 2026 (**major**)
- A Records window graphs your money, city, food, contentment and vassal loyalty over time, and says why.
- Point at the drachmae or people figures to see what is behind them.
- New warning flags: enemies coming, hunger, unrest, prisoners and unmarried children.

## 0.2700A - 29 December 2026 (**major**)
- Wars can end: offer peace with or without tribute, hold a truce, or hear a beaten enemy's offer.
- Leaders on the losing side can be captured and ransomed, or sent home for goodwill.
- Towns that have been raided are keener to take revenge.

## 0.2600A - 29 December 2026 (**major**)
- Battles in the open are fought in phases: scouting, forcing the fight or slipping away, rounds of fighting, and pursuit of a broken army.
- Sieges offer choices: wait, storm the walls (engines take three weeks) or offer terms for tribute.

## 0.2500B - 29 December 2026
- In famine most of the hungry now flee to fed towns instead of dying, and towns grow with less in store, so the world's population no longer drains away.
- Battles kill fewer men.
- AI towns now actually march out: they call up more men and fight harder on their own ground.

## 0.2500A - 29 December 2026 (**major**)
- Armies can no longer march through city walls: they go round, and stop outside a town that is shut to them.
- Computer-run towns raise armies and march out to drive off attackers when they have a fair chance.
- Looted towns and fields burn with more fires, spread out, and more for heavier damage.

## 0.2401A - 29 December 2026
- A report pops up after battles, sieges and raids, with a picture, the dead by unit type, named deaths and what was taken.
- An army's window shows its units, the plunder it carries and what has happened to it.
- Fire symbols mark looted fields and towns, and crossed swords mark armies that are fighting.

## 0.2400A - 29 December 2026 (**major**)
- Assaults take three days and battles in the open two; armies can be seen fighting.
- Raiders now move about the country for days, visiting fields, villages and hamlets, and leave fires behind them.
- Plunder (coin, food and goods) is carried by the army until it gets home, and can be taken from it on the way.
- Named leaders and rulers can be killed in battle.

## 0.2301A - 29 December 2026
- Large towns and cities drain marshes and fill in shallows, and grow compact instead of in long strips.
- No town crowds a small island or a narrow neck of land. Walls run straight across narrow bays.
- Applies to newly made worlds; saved games keep their world.

## 0.2300B - 29 December 2026
- Tidied code warnings; README and TODO brought up to date.

## 0.2300A - 29 December 2026 (**major**)
- Prices: each town's goods cost more when short and less when plentiful (Stores tab). Your purchases pay the seller's price.
- Merchants carry goods from cheap towns to dear ones by cart or ship, and bring a load home. Zoom in to see them.
- Saved games keep merchants on the road.

## 0.2200A - 29 December 2026 (**major**)
- Alliances: offer one from a town's right-click menu (an envoy rides there and back), break it the same way. AI cities ally too, and allies don't attack each other.
- When a town is attacked, its allies, vassals and lord send soldiers, who go home once the danger passes.
- Allied cities answer your muster calls far more readily. Diplomacy and city pages list allies.
- Console command: ally <town>.

## 0.2100B - 29 December 2026
- Fixed an error in trade when a village on a trade chain was swallowed by a city.

## 0.2100A - 29 December 2026 (**major**)
- City walls: drawn as solid stone around a town, built with some room to grow. A town fills the inside first, then spreads beyond the wall.
- Cities start with walls, coastal cities with a harbour. Governments can vote to build either.
- Walls help defenders and force a siege; a harbour lets a walled port hold out longer and lose less trade at sea.
- Console commands: walls <town>, harbour <town>.

## 0.2000A - 29 December 2026 (**major**)
- Your armies stay under arms at home for 12 weeks after returning, or until you stand them down.
- A warning flag under the top bar when an army has been raised for more than 4 weeks: point, click to go, right-click to hide.
- Forts: build them from the Orders screen and muster armies and allies at them.

## 0.1900A - 29 December 2026 (**major**)
- Six save slots and three rotating autosaves, with how often to autosave on the Save screen.
- Each world is kept beside its saves, so later changes to the map generator can't break them.
- Saved games open about four times faster.

## 0.1800B - 29 December 2026
- Clean-up: unused code removed and confusing names changed.
- Every class, variable, constant, signal and function has a description, shown in Godot on hover and in Search Help.

## 0.1800A - 29 December 2026 (**major**)
- Villages, towns and cities spread as their people multiply.
- A large town or city whose streets reach a smaller place absorbs it, with its people and stores.

## 0.1700A - 29 December 2026 (**major**)
- Testing console on the ~ key: money, yesman, add_population, help and more.
- A warning, and time paused, when an enemy force enters your city's zone.
- New ¼x speed, so armies can be followed as they march.
- Large towns and cities absorb the villages and hamlets their streets reach (new worlds).
- Town names sit over the middle of the town.
- Population setting on the start screen.

## 0.1600A - 29 December 2026 (**major**)

- Event log in the bottom right. It opens when pointed at, with filters: war and sackings, changes of
  ownership and alliance, family, politics, building and city news.
- A list of your armies, those at sea and those coming for your city, on the right. Click to go to
  one; Ctrl+click for a quick view.
- World details moved to an Info tab at the top left, shown when pointed at.
- Retainers can be raised or dismissed in chosen numbers with + and -.
- Only one window of each kind can be open.

## 0.1500A - 29 December 2026 (**major**)

- A small movable window, with a placeholder picture, that confirms feasts, festivals, banquets,
  marriage offers, retainers, heirs, offices, motions and other orders. The same window is built to
  carry events later.
- Raise an army from the city's muster and your retinue, under one of three commands: automatic (give
  it an aim), guided (give it legs) or led in person by one of your house.
- Call allied houses and towns, vassals and other cities to a muster point. Their contingents march
  there and join, and go home separately when the army breaks up.
- Armies find their way round lakes and mountains. Left-click yours to select it and send it, and
  right-click for orders.

## 0.1400A - 29 December 2026 (**major**)
- Right-click a town, city, person, house or cult for what you can do with them; the same list is on their pages.
- Marriage search: pick a real person from houses near and far, with filters and sorting.

## 0.1300A - 29 December 2026 (**major**)
- Characters are drawn from the race sprite generator: on their pages, in family lists and for rulers.
- Children are smaller and take after their parents; hair greys with age; dress follows their role.

## 0.1200A - 29 December 2026 (**major**)
- Larger independent towns pick aims (stores, crafts, raids, conquest, revenge) and act on them.
- They can attack your city after the second year; your retinue helps defend it.

## 0.1100A - 29 December 2026 (**major**)
- Armies on the map: raise a house retinue, or lead the city's army as strategos or head of the city.
- Raid or subdue towns; battles and sieges resolve themselves. Casualties and plunder come home.

## 0.1000A - 29 December 2026 (**major**)
- Rulers, councils and senates put motions and vote on them: warehouses, workshops, relief, festivals, taxes and calls on the great houses.
- Your house can lobby for or against a motion, or propose one (Orders screen).

## 0.0900A - 29 December 2026 (**major**)
- Hold public feasts, private banquets and festivals from the Orders screen.
- Every town keeps its cult's yearly festival, which cheers or disappoints by the state of its stores.
- Rival houses hold events too, gaining fame and inviting or snubbing you.

## 0.0800A - 29 December 2026 (**major**)
- Warehouses limit what each town can store; build more from the Orders screen.
- Going without goods lowers mood, growth and workshop output, and can bring riots.
- Regional blights can destroy a harvest and spoil stored food.
- New setting for how hard shortages hit: Gentle, Meaningful or Harsh (main menu and Orders screen).

## 0.0700A - 29 December 2026 (**major**)

The first numbered version.

- You lead a family: treasury, weekly income and expenses, and a Finances page.
- Orders (build, buy, gift, marriage) travel by rider or ship and report back.
- Stand for office; who decides depends on the city's government.
- Every settlement has a government, and many large ones a senate or council.
- Characters have descriptions and traits, and families age, have children and die.
- Races, stored goods, workshops, tribute, religion and military tabs.
- Version number on screen; tests in `tests/`.
- Fixed: choosing a home city on the map left the old one highlighted in the list.

## Before version numbers

- **v0.6**, 27 December 2026: populations, political status, clickable names, more towns.
- 27 to 28 December 2026: clock and food economy, boats, save and load, vassals, families, map files,
  raw materials, routing, sea zones and trade routes. The git history has each step.
