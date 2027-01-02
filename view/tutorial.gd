class_name Tutorial
extends RefCounted
## The guided tour of the game: basic steps first, then the next level. It sits
## in a small movable window, "Show me" opens what a step talks about, and a
## step that asks you to try something ticks itself off. F1 opens it.
## Keep the words here in step with the game when a mechanic changes.

## Each step: part, title, words, what "Show me" does, what ticks it off.
## Show and done are "screen:<name>", "time", "move", "mapmode" or "".
const STEPS := [
	["Basics", "Welcome",
		"You lead one powerful family in one city. You do not rule the world: you win offices, friends and wealth, and through them steer your city.\n\nThis tour has two parts, the basics and then the next level. The window can be dragged by its title. Press F1 to bring it back where you left it.", "", ""],
	["Basics", "Moving about",
		"Move with W, A, S and D or the arrow keys; hold Shift to go faster. The mouse wheel zooms. M opens the world map and L lists settlements. Escape closes whatever is on top.\n\nTry moving the map now.", "", "move"],
	["Basics", "Time",
		"The game starts paused. Space pauses and resumes; + and - change the speed (up to 16x), as do the buttons below. \"Advance a week\" runs one week and pauses; hold Ctrl for a month. When an event stops the clock the event log lights up to say why. Answering it starts time again; Ctrl+click the answer to stay paused.\n\nOn the map an army's square is blue if it is yours, red if it is against you, green for friends and grey for other people's wars; \"vs\" under it says whom it is fighting, and selecting it draws a red line there.\n\nSaving time: Ctrl+F finds any town, family or person; H goes home; Ctrl+1-9 bookmarks a view and Alt+1-9 returns to it. \"Run until...\" runs on until something happens. \"Steward\" holds your standing orders. Messengers, builders and armies only move while time runs.\n\nPoint at the date to see your next holy day and anything pending. Orders can be given while paused.\n\nStart the clock now.", "", "time"],
	["Basics", "Names and right-click",
		"Click a town or any blue name to open its full page. Ctrl+click gives a quick view.\n\nRight-click a person, family, town, army or god to see everything you can do with it. An entry in grey says why when you point at it.", "", ""],
	["Basics", "Your family",
		"The Family screen (F) shows your house: the head, their partner and children, their traits, who inherits, and the other great houses of the city.\n\nMarriages are arranged from here. Right-click a person to see what they can do.", "screen:Family", "screen:Family"],
	["Basics", "Money",
		"Drachmae are at the top right, with last week's change in brackets. Point at them to see why they changed.\n\nFinances is your account book: income against spending, what the year will bring, what you can change, and your city's own books. Point at a line for its detail. Each family member and retainer must be kept. Your house pays no yearly tax, but the city may ask you to pay for a warship or a chorus, and levies the rich in wartime. Cities have bills too: soldiers in the field, ships at sea, walls, temples and festivals. An unpaid army drifts home.", "screen:Finances", "screen:Finances"],
	["Basics", "Giving orders",
		"Orders sends your people to build, buy, give gifts, hold feasts and seek matches. The order travels by rider or ship, is carried out, and the news travels back.\n\nYou can choose there which reports pause the game.", "screen:Orders", "screen:Orders"],
	["Basics", "Offices",
		"Holdings shows the offices of your city. Stand a family member and the answer comes after the campaign. Your standing, friends and clients win votes.\n\nSome things, such as commanding the city's army, need the right office.", "screen:Holdings", "screen:Holdings"],
	["Basics", "Map modes",
		"Keys 1 to 0 colour the map: height, rain, culture, control, leagues, war, supply and more. The Map modes button lists them all and lets you choose which key does what. 1 returns to the ordinary map.\n\nTry another map mode.", "", "mapmode"],
	["Next level", "Your city",
		"The City screen shows people, mood, stores and defences. The city can buy arms, raise walls and towers, shut its gates against sickness and build.\n\nBuild (B) is the quick way: pick a building, then click the ringed town on the map, yours or another. In the Town screen, the Build button lights the district that takes it.\n\nArms you give the city come from your own store first; any shortfall is bought on the market.\n\nHungry or angry people cause trouble. A year's grain laid in feeds your family through a siege.", "screen:City", "screen:City"],
	["Next level", "Institutions and patrons",
		"The Town screen shows your city as it stands: docks, agora, high town, slums and the rest, with its warehouses, temples, walls and any damage or siege. Point at anything to see what it is, and click a district to meet its bodies: rowers, horsemen, messes, guilds, gangs, temples.\n\nRaise a body's regard for you with favours. At 30, and ahead of the other houses, you are its patron: its members vote your way, and you can call in what they owe. Clients quarrel, and you must take a side or stay out.", "screen:Town", "screen:Town"],
	["Next level", "Acting in your town",
		"Click a district to act there: favours, a feast at your house or in the agora, a temple, building work.\n\nRed marks on the map are things happening now, such as a fire, a brawl or a rival courting. You have four weeks to answer. What your house pays for is ringed in gold.", "screen:Town", "screen:Town"],
	["Next level", "Honour, gods and overreach",
		"Honour (0 to 10) falls with hard deeds. A red skull on a button shows what you would lose before you do it. A justification softens the blow: bare ones move only allies, strong ones move everyone.\n\nFavour of the gods buys boons with a sacrifice. Overreach grows as you take towns.", "screen:Standing", "screen:Standing"],
	["Next level", "Allies and leagues",
		"Diplomacy sums up your wars, vassals, allies and leagues, with long member lists folded away. Right-click a town to offer an alliance, send a gift or declare war. A declaration travels by herald.\n\nWhen an ally calls you to war you may join, refuse, or, with an omen, delay or refuse with less blame. The clock stops for your lord, vassals and near allies; attacks farther off raise a flag under the top bar.", "screen:Diplomacy", "screen:Diplomacy"],
	["Next level", "Raising and moving armies",
		"Right-click your city or a target and choose Raise an army. Pick the men, commander, muster point and aim, and how much you command: the army can act alone, follow legs you set, or wait for your orders.\n\nClick your army to see each unit's strength, morale and supplies; point at one for its figures. Heavy foot hold, horse ride down light troops, and only foot storm walls well. In the open, battles run from skirmish to clash to pursuit; set your wings with Battle plan. Ground, weariness and your commander count, and the report says why you won. You can hire mercenaries by the season. Choose whether your retainers are light, medium or heavy.\n\nEach part of an army has a quality from 1 to 5. Spartans fight better until they lose a battle, and do not pursue a beaten enemy.\n\nSelect an army from the list on the right, then right-click the map to send it.", "", ""],
	["Next level", "Supply and sieges",
		"Armies eat. They are supplied from home or an ally, by road or through a port; forts and enemies can cut the line. Raiding the countryside refills the stores. The supply map mode shows the lines.\n\nWalls cannot simply be stormed. A siege takes months and works best with the port blockaded, and the besiegers suffer too. A banner appears when your own city is besieged.", "", ""],
	["Next level", "Making terms",
		"Besiegers and besieged can seek terms. Add each demand to the list and watch its cost: the dearer the list, the likelier a refusal, and they may offer something else.\n\nTerms can take money, hostages, walls, fleets, land or liberty. Some of them cost honour.", "", ""],
	["Next level", "Omens and holy days",
		"Earthquakes, eclipses, plague and dark oracles are omens. They can excuse a city from war. Sparta will not march in the month of the Karneia, or soon after an earthquake.\n\nMarching on a town during its festival is an insult to its gods.", "", ""],
	["Next level", "Saving and help",
		"F5 saves to the quick slot and F9 loads it. The menu (F10) and the Save button keep named saves.\n\nThe objectives list at the top left gives you aims with rewards. The Advisor (I) writes your position out for an AI to advise on. That is the tour: good luck.", "", ""],
]
## How far the map must move, in pixels, to count as moving it.
const MOVED := 60.0

## The step shown, and those tried.
static var step := 0  ## the step shown
static var done := {}  ## step number -> true once tried

## Opens the tour where it was left.
static func open(game: TerrainGame) -> EventWindow:
	var window := EventWindow.new("How to play", null)
	window.kind = "tutorial"
	var from := [game.camera_spot()]
	var clock := Timer.new()
	clock.wait_time = 0.25
	clock.autostart = true
	window.add_child(clock)
	_fill(game, window, from)
	clock.timeout.connect(func() -> void:
		var wanted: String = STEPS[step][4]
		if wanted != "" and not done.has(step) and _met(game, wanted, from[0]):
			done[step] = true
			_fill(game, window, from))
	return game.hud.popup(window)

## Whether what a step asks for has happened.
static func _met(game: TerrainGame, wanted: String, from: Vector2) -> bool:
	if wanted == "move":
		return game.camera_spot().distance_to(from) > MOVED
	if wanted == "time":
		return game.clock.speed > 0
	if wanted == "mapmode":
		return game.renderer.mode != 0
	var screen := TopBar.SCREENS.find(wanted.trim_prefix("screen:"))
	return screen >= 0 and game.hud.screens.current == screen

## Writes the current step into the window.
static func _fill(game: TerrainGame, window: EventWindow, from: Array) -> void:
	window.clear()
	var entry: Array = STEPS[step]
	var head := window.text("%s, %d of %d: %s%s" % [entry[0], step + 1, STEPS.size(), entry[1],
		"   ✓ done" if done.has(step) else ""])
	UiTheme.heading(head, 16)
	window.text(entry[2])
	var titles := STEPS.map(func(s: Array) -> Array: return ["%s: %s" % [s[0], s[1]], s])
	var go := func(to: int) -> void:
		step = clampi(to, 0, STEPS.size() - 1)
		from[0] = game.camera_spot()
		_fill.call_deferred(game, window, from)
	window.option("Jump to", titles, step, go)
	var show: String = entry[3]
	if show != "":
		window.choice("Show me", func() -> void:
			game.hud.show_screen(TopBar.SCREENS.find(show.trim_prefix("screen:"))), "", true)
	if step + 1 < STEPS.size():
		window.choice("Next", func() -> void: go.call(step + 1), "", true)
	if step > 0:
		window.choice("Back", func() -> void: go.call(step - 1), "", true)
	window.choice("Close the tour", Callable())
