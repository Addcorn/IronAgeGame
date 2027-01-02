# Iron Age Game

A 2D strategy game set in an ancient Greek and Roman style world, made with Godot 4.8. (The name is a placeholder.)

## Learning the game
Press **F1**, or **Help** on the bottom bar, for a guided tour: eight steps on the basics, then the next level
(the city, patronage, honour, diplomacy, armies, sieges, terms and omens). Some steps ask you to try something
and tick themselves off. Nearly every button explains itself when you point at it. The date says what is coming
(your next festival, omens, candidacies), and your house's name at the top left sums up honour and favour.

## Since 0.0800A
- Warehouses limit storage, and shortages bite (Gentle, Meaningful or Harsh, set on the Orders screen or main menu).
- Hold feasts, banquets and festivals. Back, oppose or propose motions before your city's rulers.
- Raise a retinue or lead the city's army to raid or subdue towns.
- Independent towns pursue their own aims, including war, from the second year.

## Scenarios, leagues and war
- **Demes** are districts of a greater city: they sit in its assembly, send no tribute, never revolt and share its culture. The city either sends their head or lets them choose one. Right-click a same-culture town in your land to make it one.
- **Cultures** run family > group > branch > culture (Hellenes > Ionians > Attic > Athenian). Click a culture on a city page, or use map mode "Cultures".
- **Spartan society:** Sparta has Spartiates, perioikoi, Hypomeiones and helots; perioikic towns field hoplites and skirmishers. Helots can be called to war. Change any town's ordering with `classes <town> <usual|spartan|perioikic|serf|helot_land>` in the console.
- **Time** runs at ¼x to 16x. **Advance a week** runs one week and pauses; with Ctrl held it advances a month.
- **Testing** on the bottom bar holds **Fast forward...** (2 months to 100 years, as fast as the PC can go) and
  **Observe...** (watches at 4x through every map mode). Both graph where the time goes.
- **City sprawl** is a choice on both start screens. Sprawled towns spread across the map (15% narrower than before); compact towns show only the built-up core, at the size real cities were for their surroundings. Populations are the same either way. Sandbox starts sprawled; a Historical scenario starts compact and a Fantasy one sprawled, and you can change either.
- **Sandbox or Scenario** is the first screen. The one scenario so far is the Peloponnesian War (431 BC): choose the world size (Large is recommended), Historical (humans only) or Fantasy peoples, then your city and house. A debug tick box marks made-up details with a †.
- **Leagues and pacts** are on the Diplomacy screen. A league has a head, a treasury and rules (wars of attack, who may change the rules, ties among allies, dues, where the treasury is kept).
- **Declarations of war** ride from city to capital faster than armies march. Allied towns on the road hear of them. Calls to allies ride the same way. Raids need no declaration.
- **Maps:** the Leagues and War modes are under the Map modes button, which also sets the number keys. Click a city on either to see it from that city's side.
- **Map** is a choice for the scenario. **Greece** is Greece, the Aegean and western Asia Minor. **Full** is a wide rectangle that adds Sicily and southern Italy at the same scale.
- **The war's own events**: Athens can fortify Pylos (425 BC) and Sparta Decelea (413 BC). A fort at Pylos stirs the helots and leads to the Spartans being cut off on Sphacteria; one at Decelea drains Athens of slaves and herds. Computer sides build them in the historical year; you are asked, or can do it from the place's actions while at war.
- **Helots** may rise, far more so with an enemy fort near. Sparta can free them to serve as hoplites (neodamodeis), and a few young men join the Spartiates each year as mothakes.
- The full map is made from the Greek one by `tools/make_full_war.py`.
- The scenario's data is in `maps/scenarios/`, made by `tools/make_peloponnesian_war.py`; its houses and rulers are in `sim/scenario_houses.gd`.

### The record of gods and festivals
In the scenario each town holds the god it held above the others, keeps its real festivals in season,
and lists its sanctuaries, customs and foreign shrines on its **Religion** page. Dated religious events
of the war arrive as they fall due (historical mode), and in the month of the Karneia (late summer) no
Spartan marches to attack. Culture pages give each Greek group's dialect, gods and side.

The research is in `reference/` (the original workbook). The game reads `data/religion/`:

| File | What is in it |
| --- | --- |
| `places.json`, `festivals.json`, `gods.json`, `groups.json`, `foreign_temples.json`, `added_places.json` | Written from the workbook by `tools/make_sheet_data.py`. Don't edit by hand. |
| `war_events.json` | The war's events and their effects. Edit freely. |

`tools/sheet/places.txt` says where each place in the workbook sits in the game.

## Running it

1. Install [Godot 4.8](https://godotengine.org/download).
2. In Godot's Project Manager choose **Import** and pick `project.godot`.
3. Press **F5** (or the play button). Pick a world size, style and type, and type a seed if you want a particular world again.
4. Choose your home city (the middle column describes it), then one of its five notable families.

**World style.** *Gameplay* (the default) gives varied country with plenty of good land. *Realism* gives one regional climate, much more hill country and fewer metal deposits, as around the ancient Mediterranean. Map files are not changed by this setting. A save remembers its style.

## Controls

| Input | Action |
|---|---|
| W A S D or arrow keys | Move the camera (hold Shift to move faster) |
| Mouse wheel | Zoom |
| Left click on a merchant | See what it carries, from where and to where |
| Click a settlement or its name | Show its information |
| M | World map |
| L | List of settlements |
| F | Your family's screen |
| 1 to 9, 0 | Map modes (change which under the Map modes button) |
| R | Regions and areas map |
| Click a settlement | Full page with its picture, people, houses, ties and trade |
| Ctrl + click | Small panel over the map (its buildings count too) |
| Space | Pause or resume time |
| Ctrl + F | Find a town, family or person |
| H or Home | Centre on your own city |
| Ctrl + 1 to 9, Alt + 1 to 9 | Bookmark the view, go back to it |
| ~ | Testing console |
| + and - | Faster or slower |
| F5 / F9 | Quick save / quick load |
| F10 | Back to the start screen |
| F1 | The guided tour of the game |
| F3 | Show or hide the log console |
| P | Performance test (frame rate) |
| U | Unit test (many units moving at once) |
| Esc | Close the screen or panel, then quit |

The bar along the top opens eight screens: Family, City, Holdings, Finances, Diplomacy, Orders, Standing and Town.
Finances is an account book: balance, income against spending, what you can change, your city's books and
a graph. Diplomacy sums up wars, vassals, allies and leagues, with long lists folded away.

**Saving time.** **Run until...** runs at 8x until an army arrives, something is finished, the next festival or
season, or any of these, and says why it stopped (given up after two years). **Steward** sets standing orders, all
off at first: a festival in your city every year, arms kept in your house, and your own family always ransomed;
none spends below the reserve you set. A short summary comes at the end of each season (not during fast forward;
it can be turned off). A window brought by an event has a box to stop that kind pausing the game again.

**Quick build.** Build (B) opens a list of buildings; pick one, then click ringed towns on the map (right
click stops). The Town screen's Build button lights the district that takes the building.

In the Godot editor, F5 starts the project; once the game window has focus, F5 saves the game.

## Units and arms

Eight kinds of foot and horse and three of retainers each have attack, defence, assault and nerve, with
counters between them (`sim/units.gd`). Hungry armies fight worse. Click your army to see its units.
Arms given to your city come from your house's store first; any shortfall is bought on the market.

## Battles, mercenaries and taxes

Field battles run as a skirmish, up to three clashes and a pursuit. Each wing is told to hold, press,
feign or outflank, with an optional reserve (`sim/tactics.gd`). Ground, weariness, season and the
commander count, some wounded return, runaways are ransomed and winners gain seasoning. Foreign bands
can be hired for a season (`sim/mercenaries.gd`). Your house may be set a public duty or a war levy,
ports take 2% from foreign ships and resident foreigners pay a small poll tax (`sim/taxes.gd`).

## Economy

- Coastal towns fish all year, more with a harbour; short towns call on subjects and allies for food.
- Food sent beyond a town's own zone is paid for in coin; a buyer with none gets less.
- Towns close workshops that stand idle for two years, set up ones for what is dear, and
  improve busy ones with tools. Buildings use timber and stone.
- Granaries keep food longer and guard it from blight. Market halls draw and send more merchants.
- Cities toll visiting merchants (low, usual or high). If your house heads the city, half is yours.
- Armies out to raid or conquer seize their enemy's cart trains.
- Foreign ships put into ports, selling salt and metals and buying surplus.

## Armies

Raise one from your city's page, your house's Actions box, the Orders screen or by right-clicking a
town. Command is automatic (an aim), guided (legs: where, when, what) or led in person by one of your
house. Call allies, vassals and other cities to a muster point. Left-click your army to select it, then
left-click to send it; right-click for orders, including disbanding it (away from home it marches back first). Orders to an army you are not with travel by rider.

Armies of yours that come home stay under arms for twelve weeks before standing down. Once one
has been raised for more than four weeks a flag appears under the top bar: click it to go there,
right-click to hide it. Forts (Diplomacy screen, War box) are for now only places to muster at.

An assault on an unwalled town takes three days. In the open, scouts meet first, a much weaker army may slip away, and the
rest is fought in rounds of a day until a side breaks and is run down, or night ends it. Raiders spend about two weeks moving between
fields, villages and hamlets, leaving fires behind. What they take travels with the army until it is
home, and can be seized on the road. Armies go round city walls and stop outside a town that is shut
to them. A town run by the computer marches out against an enemy that comes near, if it has a fair
chance; otherwise it stays behind its walls. The clock stops for a
plea from your lord or vassal, or from an ally within 100 km; farther attacks only raise a flag.
A report pops up for your own battles and those of the army you
have selected. Click an army (your own: click it again once selected) for its units, what it is carrying
and what has happened to it.

Right-click a town you are fighting to make peace. A treaty is built from clauses: tribute, yearly reparations,
grain, freeing occupied places or vassals, vassalage either way, freeing prisoners, a five-year truce or an alliance.
A truce lasts two years. A city that broke away and is forced back under the same lord
stays bound for ten years instead of three. Computer vassals go over to their lord's enemy only if
they are strong enough and fear no one nearby. A losing enemy may ask you first. Beaten leaders can be captured and ransomed.

**Quality.** Each part of a town's army and navy has a tier from 1 (levy) to 5 (elite), shown on the city's
Military page and in the army and fleet windows (`sim/tiers.gd`). A man or ship counts for 80%, 90%, 100%, 112%
or 125%. Spartan heavy infantry are 5 and Athenian crews 5; in the sandbox each town draws its own from 2 to 4.
Spartans also fight 20% better until they lose a battle (or surrender, as on Sphacteria); once lost it does not
come back.

**No pursuit.** Spartan armies keep their ranks after a victory in the field and let the beaten go. If you lead one,
its window offers an order to pursue, marked with a red skull: each enemy it then runs down costs the city honour.

**Sieges.** Walls can't be rushed. To ring a walled city you need 2 to 4 men for each of hers, and to storm it
5 to 8, rising with her towers, ditch and citadel (cities can raise these). Every man who can bear arms mans
the walls. A siege lasts months. A port that isn't blockaded feeds its city, so it can't be starved. The camp
loses men to fever each week; a cut-off city loses a few while food lasts and many more after.

**Your city under siege.** A red banner shows while the enemy is outside. Click it for their numbers and yours,
the city's food and your family's, what each class thinks, damage to the walls, the port, and any relief on the
way with an estimate of when it arrives. From there you can sally forth, call on allies, share your grain or
seek terms.

**Terms.** The besieger names a price; the city's leader accepts, refuses or offers something else. Any number
of terms can be agreed at once: money, grain, stores, hostages, tribute, vassalage, occupation for good or for
the war, a town ceded or freed, walls pulled down, fleet or industry broken up, new rulers, an alliance, or (if
both cities lead their side) the end of the whole war. When you are the besieger, use "Name your terms".
Each term is added to a list with its cost; several industries can be named, and nothing twice.

**Harsher terms.** A treaty can also take a city out of its war or league, turn a vassal to the besieger's side
(as vassal or free city, with new rulers), break alliances, bar a house or person from office, force a change of
law, cede every town held in a region, enslave the city as a serf town, or raze it and scatter its people. A
conqueror can also enslave or raze a city he has taken.

**Walking away.** From your city's actions: leave a war or league (if you neither lead it nor serve anyone), or,
as a disloyal vassal, go over to your lord's enemy.

**Supply.** An army carries up to 21 days' bread. A line from home, or the nearest friendly town, keeps it
topped up, by land or overland to a friendly port and on by sea. Enemy towns, forts and armies cut it. Cut off,
an army eats what it has, plus what it forages, raids or has looted, and then men begin to leave. The
**Supply lines** map mode shows each line and what stands in its way.

**Arms for the city.** Right-click your city to buy arms, as a gift from your house or from the city's purse.
They raise readiness, which decides how well its men fight, and slowly wear out.

**Records** (bottom bar) graphs your purse, city, food, mood and vassals' loyalty and says why. Pointing
at the drachmae or people figures explains them too. Flags under the top bar warn of threats, hunger,
unrest, prisoners and unmarried grown children; click to go there, right-click to hide.

Rival houses that dislike you may bring charges, and may marry into one another. Right-click a house to
spread stories or buy votes against it. Victories and defeats by your own leaders raise or lower your
standing, leaders can be wounded, and a new head of the house may be challenged by a sibling.

**Honour, the gods and overreach.** The **Standing** button on the top bar has tabs: your city's houses side by
side, your city beside its allies, leagues, vassals and enemies (click a column to sort), your justifications,
your gods and boons, and how it all works. The same scores appear on city, house and person pages.

A **red skull** on a button or menu entry means it would lower your city's honour. The price is on the button, and
the question asked before it is done says what you will lose. No skull means it costs nothing as things stand.

- **Honour** starts at 5 of 10. Each dishonourable deed has a level: it costs honour only while yours is at that
  level or above, and never takes you more than one below it.
- **Justifications** excuse one kind of deed against one target, once. *Bare* is accepted by allies but saves no
  honour; *weak* also softens neutrals and enemies a little; *strong* persuades nearly everyone. Seek one from an
  oracle, the council or a forger, earn one by being wronged, or get one when someone commits a crime.
- **Favour of the gods** rises with temple gifts, new temples and festivals, and falls when you plunder a temple
  or raze a city. It is kept god by god.
- **Overreach** grows as you take towns and fades with time. Allies bear a little of yours; vassals none. It
  limits nothing yet.

**Boons.** Spend 15 favour with a god and 30 drachmae of beasts, from a temple's page or the Standing screen.
The beasts are the ones the research workbook names; what each god grants is the game's own.

**Signs.** An earthquake, eclipse, plague or dark oracle is an omen. While you hold one you can refuse a call to
war because of it, or put the call off for six weeks. After a shock, Spartan armies turn back and stay home for
six weeks, and computer cities near it for two. An eclipse also saps your men's heart unless the head of your
house is a sceptic.

**Holy quarrels.** Marching on a town during its festival, and dragging suppliants out of a conquered city's
sanctuaries, cost honour. A neighbour ploughing sacred land gives you grounds to raid; you can also demand a town
expel a cursed house, and gain grounds if it refuses.

**Your town.** The **Town** button shows your city as it stands, worked out from its footprint, coast, rivers and
walls on the world map (with any town joined to it by walls or streets, such as Piraeus, drawn as part of it):
the acropolis, agora, temple district, craft quarter, great houses, slums, lower town and
docks (villages have only some of these, and inland towns no docks). Point at a district or building to see what it
is; click a district to see who is there. Warehouses, granaries, workshops, the market, walls, towers, ditch and
citadel appear as they are built, and work under way stands in scaffolding. Sieges show the enemy's camps and any
blockading ships; breaches, fires and burnt houses show too, and damage is repaired slowly once the enemy has gone
(`sim/battles.gd`). Each culture builds in its own manner, and a temple raised by another people keeps theirs and
stands on marked ground (`view/town/town_style.gd`).

**Open cities.** In the scenario Sparta, Elis, Samos, Miletus, Ephesus and Sardis start without walls, and their
computer governments don't put any up (`sim/walls.gd`, `UNWALLED`).

**Bodies of the town and patronage.** The districts hold the bodies
that live in each: rowers, horsemen, clubs, potters, priests and so on (`data/institutions.json`). Athens, Sparta,
Corinth and Corcyra have their own in the scenario; other towns share a common set. Do a body favours from its
page; with enough regard, more than any rival house, you are its patron. Clients help you to office and repay what
they owe when you call. Rival houses court them too, neglect lets them drift, and now and then two of them quarrel
and you must choose.

**Acting in the town.** Click a district to do favours for the bodies there, feast them all at your house, hold a
public feast in the agora, raise a temple in the temple district or order building work. Now and then something
happens and is flagged on the map: a fire in the slums, a brawl between two bodies, or a rival house courting one.
Each waits four weeks for your answer (`sim/happenings.gd`). Temples, stores and workshops your house pays for are
ringed in gold with your pennant; the bodies that meet there think better of you and forget you more slowly.

## Conquest and service
When a town gives in, the winner chooses mercy, enslavement or expulsion; refugees flee to nearby
towns. Armies draw arms and armour from their city's stores and hand back what survives. The Military
tab sets who serves, from men of property only to arming the slaves.

## Fog of war
Armies and fleets far from you and your friends are hidden, and distant towns' strength is unknown
until you send scouts (right-click the town). Turn it off on the Orders screen.

## Weather, sickness and works
Each region has its own year: drought, dry, fair or wet. Wet years can flood river towns and sometimes
move a stretch of river. Sickness travels along trade; right-click your city to shut its gates, which
stops trade and slows it. Right-click a town to build a road to it, or an empty hamlet or outpost more
than 15 km away to plant a colony. Towns that lose many people abandon their outer streets.

## Regions and areas
Press **R**. The land is split into areas, each grown from a chief town, and areas are gathered into
regions. Borders settle along mountains, rivers, marsh and where one people gives way to another,
and are redrawn if the peoples change (checked each season). Click a name for its page, or Ctrl+click
for a quick view; zoom in to see area names. Town pages link to their area and region.

## Ships and the sea

Your army can go by sea (a box on the raise window: one warship to 60 men) and storm a port from the
water. Right-click your own coastal city (with a harbour) to build warships, five at a time; each costs 30
drachmae and a little every week. Click a fleet on the map or in the list on the right to order it to
hunt pirates, blockade a coastal town or come home. A blockaded port gets nothing by sea and gives in
to a siege sooner, and great ports send out ships of their own to break it. Pirates rob merchant ships;
sinking them wins back their takings.

## Walls and harbours
Cities start with walls, and coastal cities with a harbour. A new wall leaves some room to grow; the
town fills it, then spreads outside, until a new wall is built. Governments vote to build walls and
harbours. Walls help defenders and force a siege. A harbour lets a walled port hold out longer and
lose less at sea.

## Alliances and opinions
Everyone starts with a view of everyone else from kinship, culture, faith, race and nearness. Gifts,
marriages and alliances raise it, raids lower it, and both fade with time. It decides who trades,
allies, marries and goes to war.

If you lead your city or its army, offer an alliance by right-clicking a town. When a town is
attacked, its allies, vassals and lord send men, who go home when the danger has passed. If your ally,
vassal or lord is attacked you are told, and raising help is your choice.

## Prices and merchants
Goods cost more where they are short (Stores tab). Merchants carry them from cheap towns to dear ones
by cart or ship and bring a load home; zoom in to see them. Routes are searched for on a spare
processor core and saved with the game. Your own purchases pay the seller's price.
A town sends a merchant when the road it last used shuts or it suddenly has far more to sell, and
otherwise about every five months, with a large convoy. Towns shop around every other week, computer
cities think again about their aims every ten weeks, new streets are laid out each season, and army
supply lines are checked weekly.

## Saving
Old saves can be deleted from the load window. Six named slots, a quick save (F5), and three rotating autosaves, every season unless changed. Saves
made from 0.1900A on keep their own copy of the world, so later changes to world making don't break
them. Each world copy takes about 23 MB.

## The map screen
When an event stops the clock, the event log (bottom right) lights up and says why. Answering the
window that came with it starts time again at the same speed; Ctrl+click the answer to stay paused.

Army markers are blue for yours, red for those against you, green for friends and grey for other
people's wars. "vs" under an army names whom it is fighting, and selecting it draws a red line there.


- **Pausing news**: the Orders screen picks which kinds of report stop the clock. Allies joining or refusing
  your war are reported without stopping it. With debug marks on, the log notes a `PAUSE` line whenever the clock
  is stopped within a second of being started, or started three times in a second, and what stopped it.
- **Event log** (bottom right): point at it to open it; the buttons switch kinds of news on and off.
- **Armies** (right): click one to go to it, Ctrl+click for a quick view.
- **Info** (top left): point at it for the world's details, click to pin it.

## Growing towns
Once a month, places of village size or larger build on as much new ground as
their new people need. Large towns and cities absorb smaller places they reach.
Your own city, places named in a map file, and places an army or errand is
heading to are never absorbed. To see it quickly, use add_population.

## Testing console
Press ~ in a game. `help` lists the commands: money, yesman, add_population,
favour, retainers, office, regard, vassal, food, weeks, instant, enemy,
ally, walls, harbour, clear_armies, capture, goto, plague, flood and clear. Capitals don't matter.

## Logs and performance

A second window, the log console, opens beside the game and shows the log as it is written: loading times, what each new world contains, your actions, a monthly summary, frame rate, memory and any errors or warnings. Tick boxes filter it, **F3** hides it and the choice is remembered.

**Generation test.** The button at the bottom of the start screen builds every map type at every size, twice (once in each style), then every map file. It measures frame rate, plays twelve weeks and saves a picture of each world and a table (`report.tsv`) in `logs/generation_.../`. It takes over an hour; Esc stops it.

**Marking and test mode.** **F2** marks a moment: a picture of the screen, a line in the log and a copy of the game
(listed in Load game as "Marked moment"). The start screen's **Test mode** box keeps saves in their own folder,
turns autosave off and logs every button press and the computer cities' reasons (as debug mode also does). The
log always records the set-up, every battle, changes of honour and, once a year, the great cities and how heavy
the game has grown. **More > Fast forward...** runs from 2 months to 100 years without drawing the map and writes a
report (`century_...log`). The game as it was is kept first, as "Before fast forward" in the load window.

Run from the editor, the game writes to the `logs/` folder (not kept in Git), holding the last ten files of each kind:

- `session_...log`: your PC's details, loading times, the frame rate every 10 seconds, stutters, weekly update times, saves, news and any errors.
- `performance_...log`: made by the performance test (**P**, or More on the bottom bar). It takes about a minute: it moves the camera through a set of views, with V-Sync off, and records the frame rate of each. Weeks pass during the test, so load your save afterwards if that matters.
- `units_...log`: made by the unit test (**U**). It sends 1 to 100 units between settlements, orders 20 at once, then moves crowds of 500 and 2000. It reports frame rate, how long an order holds the game up and how long units wait before setting off. It takes a few minutes.

## How the world works

- **Time** passes in weeks (2 seconds each at 1x, 8 at ¼x; armies march about 22 km a day). A year is 52 weeks.
- **Food**: fields yield at harvest (mostly summer), herds all year. Settlements eat from their stores each week.
- **Trade**: places in the same zone of influence share surplus by cart and barge; zone centres on a coast ship food by sea. Some is lost on the way.
- **Population** grows where stores are full and falls where people go hungry. Places change size class, and zones are redrawn, to match.
- **Vassals**: a zone touching a more populous one may submit to it. It takes a shade of its leader's colour, starts paying tribute (food and luxury goods) after half a year, and has a loyalty score. A new vassal is bound for three years. After that it breaks away only if it is unhappy, not afraid of a stronger unfriendly power nearby, and able to field half its lord's strength. Unhappy vassals of one lord form a liberty faction, pool their men and rise together.
- **Families**: you lead one of five households in your home city: a male head, a female head and up to five children of their own. Ages advance with the clock. What a house is known for is only a description so far.
- **World size** runs from Tiny (79 km across) to Huge (224 km). Tiles are always 50 m, so a bigger world is more land, with more settlements. Map files are always Standard.
- **Saving** keeps the world as first made and everything that has changed since (see Saving above).

The numbers behind all this are in `config.gd`. World types are in `generation/map_types.gd`.

Raw materials (map mode 8): salt three ways (rock salt in the hills, sea-salt pans on warm, dry, low shores, and brine boiled on cool shores or inland); timber in the forests; fish in rivers, lakes and coastal waters; shellfish in warm shallows; grapes, iron, copper, tin, silver, gold, marble and building stone in the hills and mountains. Gold also turns up in upland streams. Tin, silver, marble and gold come in only a few districts. Each settlement's panel lists what lies within 5 km. Clay lies along low ground and is dug for pots and bricks. Map files can list historical deposits (see `maps/MAP_GUIDE.md`), and the five real-world maps do; their positions are approximate. The amounts and patch sizes are in `generation/deposits.gd`.

Advisor (**I**): suggests up to three aims for your city, such as a colony at a particular harbour. "Built-in advice" uses plain rules offline. "Copy request" and "Paste reply" let you use any Claude chat. "Ask Claude" calls the API directly and works only if the `ANTHROPIC_API_KEY` environment variable is set; each question is billed to that key. Nothing acts on the aims yet: that needs the computer-run cities' own AI. The instructions Claude follows are in `advisor/ADVISOR_GUIDE.md`.

Trade routes (map mode 9): orange roads between neighbouring towns, blue dashes for shipping, tan for carts within a zone. A zone short of food buys from its road and sea partners.

Zones of influence now cross the sea by ship, and ground walled in by one power (a centre, its overlord and vassals) is filled in.

On the Family screen and city pages, houses and family members are links to their own pages. The pictures are placeholders drawn by `view/placeholder_art.gd`.

## Layout

Descriptions are written as `##` comments above each declaration. In Godot, hover over a name to read
one, or press F1 and search for a class. Keep this up when adding code.

| Folder | Contents |
|---|---|
| `generation/` | Building the world |
| `sim/` | Clock, food and trade, saving |
| `settlements/` | Populations, religion, zones of influence |
| `maps/` | Map files, and MAP_GUIDE.md on how to make them |
| `tools/` | check_map.gd checks a map file |
| `family/` | People and households |
| `movement/` | Paths on land and sea. Long trips go from settlement to settlement (`router.gd`): only the leg just ahead is planned, on other threads, and each leg is remembered |
| `view/` | Drawing and interface |

## Races

Each race is a JSON file in `races/` (see `races/RACE_GUIDE.md`), and players can add
their own. Humans, Centaurs, Goblins, Minotaurs and Tritons come built in. Races hold
homelands, realms are mostly of one people, large towns have merchant quarters, and
some slaves come from elsewhere. Click a race on a city page to read about it.

## Soldiers, resources and the races map

A city page has a Military tab: every able-bodied male citizen serves, split into six
kinds of unit by class, with readiness from the timber, hides, metal and horses within
reach. One cell of ground can hold several raw materials. The Races map is key 0.

## Stores, trade and coin

`goods/goods.json` is the database of resources. A city's Stores tab shows what it
holds, uses, can store and has spare. Each week towns buy what they are short of from
neighbours and trade partners, by swapping goods or for Silver Drachmas, and strike
new coin from silver when low. Women can be called up per city on the Military tab.

Cities have bills (`sim/bills.gd`): pay for armies in the field and ships at sea, and
upkeep of walls, temples and festivals. An unpaid army drifts home and unpaid ships
return to harbour. Rich towns spend some of their coin abroad, and foreign ships pay
more when coin is scarce, less when it is plentiful. The yearly log line lists where
coin came from and went.

## Workshops, tribute and religion

`goods/industries.json` lists the buildings: what each makes and uses, its workers
(craftsmen are middle class; labourers are slaves and the lower class) and which
sizes of settlement can have it. A shortage is passed along the chain of trading
places, each asking for half as much as the one before, to sell onwards. Each month
lords call on vassals, occupied places and satellites for goods or drachmas.
A city's Industry and Religion tabs show its workshops, faiths and temples.

**Screen convention:** every name on screen opens its full page on a click and a
quick view on Ctrl+click. Keep to this for anything new (`DetailPage.link`).

## Your house, orders and government

**Money.** Each week your house earns from its estates, its share of the city's business, any offices and
kin by marriage, and pays to keep its members. The top bar shows the
treasury and last week's gain or loss, which leaves out your own orders. Finances itemises both.

**Offices.** Stand a grown member of your house from the Holdings screen: the priesthood of the city's god
(where its religion has one, and by its rule on men or women), Treasurer, Master of works, Magistrate,
Strategos, a council or senate seat, or the head of the city. The answer comes in 28 days. Who decides
follows the government: a vote, the council, or the ruler. A crown or a despot's seat is not granted but
seized. Rival houses share out the other posts each spring. Envious houses speak against you; gifts and
marriages win them over. The posts and odds are in `sim/offices.gd`.

**Orders.** The Orders screen sends a rider or a ship to build a workshop, buy goods, give a gift or
propose a marriage. Nothing happens until the messenger arrives, and you only hear the result once the
news is back. Riders cover 40 km a day, ships 80, goods by cart 20 (see `config.gd`). Riders and ships
show as diamonds on the map. Orders move only while the clock runs.

**Family.** People age, marry, have children and die. Choose an heir on the Family screen. Children of
your house marry only when you arrange it.

**Government.** Every settlement has a Politics tab. Hamlets have a village head; villages a head,
elders or a governor; towns elders, a governor or a mayor; cities a monarch, aristocrats, a despot or,
rarely, a democracy. Many large places also have a senate or council of their own.

**Traits.** The common list is in `family/traits.gd`. Test for one with `person.has_trait("Greedy")`.

Tests are in `tests/`; see `tests/README.md`.

## Versions

The version number is shown bottom right. See `CHANGELOG.md` for the history and numbering rules.

## Real regions and the road to war

In the scenario, areas and regions carry their old names, from the spots in
`data/regions.json` (longitude and latitude). Each spot's area grows from the
largest place nearer to it than to any other spot. The sandbox still names them
after their chief towns.

The scenario starts in 434 BC by default (choose 431 BC on the start screen for
the old opening). The events that lead to war are in `data/religion/prelude.json`,
in the same form as `war_events.json`, with two more effects: `ally` and `war`.

## Histories and goals

`data/history` holds the city, house and nation writing. Cities without their own
entry are described from `data/religion/places.json`. The Objectives drop-down
shows your city's and house's goals. See `OBJECTIVES_PLAN.md` for what comes next.

Each goal is broken into steps the game can check (`data/history/steps.json`,
`sim/objectives.gd`). A step pays the city 300 drachmae and lifts its spirits, a
whole goal more; your house's goals pay the house. Nothing is won or lost by
them yet.

## Corinth and Corcyra

With the early start the two are already at war, with fleets (`sim/sea_war.gd`).
Corinth builds ships, Athens sends a squadron, and in 433 BC they meet at
Sybota. A house of Corinth, Corcyra or Athens fights the battle in three
decisions; otherwise it is settled and reported.

