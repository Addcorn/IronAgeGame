class_name Console
extends CanvasLayer
## The testing console, opened with the ~ key. Commands ignore capitals.

## command, what follows it, what it does
const COMMANDS := [
	["help", "", "List all commands"],
	["classes", "town usual|spartan|perioikic|serf|helot_land|bound", "Change how a town's people are divided"],
	["observe", "[weeks]", "Watch the computer play and measure where time goes"],
	["money", "X", "Add X drachmae to your treasury (a minus takes it away)"],
	["yesman", "[on|off]", "The computer always says yes to your requests"],
	["add_population", "[X town]", "Add people to a town's largest group (no arguments opens a window)"],
	["favour", "X", "Add X to your favour in the city"],
	["retainers", "X", "Add X armed retainers, free"],
	["office", "strategos|head", "Give the head of your house that office"],
	["regard", "X town", "Add X to what a town's ruler thinks of you"],
	["vassal", "town", "Make a town your city's vassal"],
	["food", "X", "Add X tonnes of food to your city's stores"],
	["weeks", "X", "Run the game forward X weeks"],
	["instant", "", "Finish every march and errand of yours now"],
	["enemy", "[X]", "Send an enemy army of X men against your city"],
	["ally", "town", "Make a town your city's ally"],
	["walls", "town", "Build a town's walls at once"],
	["harbour", "town", "Open a harbour at once"],
	["clear_armies", "", "Remove every army"],
	["capture", "town", "A town takes the head of your house prisoner"],
	["goto", "town", "Move the view to a town"],
	["plague", "town", "Sickness breaks out in a town"],
	["flood", "town", "The river floods a town"],
	["clear", "", "Clear this window"],
]

## The running game.
var _game: TerrainGame
## The console's frame.
var _panel := PanelContainer.new()
## Output text.
var _out := RichTextLabel.new()
## Where commands are typed.
var _line := LineEdit.new()
var _past: Array[String] = []  ## up and down bring back earlier commands
## Position in the command history.
var _at := 0

## Builds the console, hidden.
func setup(game: TerrainGame) -> void:
	_game = game
	layer = 50
	_panel.theme = UiTheme.theme()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_panel.offset_top = TopBar.HEIGHT
	_panel.offset_bottom = TopBar.HEIGHT + 300.0
	var column := VBoxContainer.new()
	_panel.add_child(column)
	_out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_out.scroll_following = true
	_out.selection_enabled = true
	column.add_child(_out)
	_line.placeholder_text = "Type a command (help lists them)"
	_line.keep_editing_on_text_submit = true
	_line.text_submitted.connect(func(text: String) -> void:
		_line.clear()
		run(text))
	column.add_child(_line)
	_panel.visible = false
	say("Testing console. Type help for the commands, ~ or Esc to close.")

## Whether it is showing.
func is_open() -> bool:
	return _panel.visible

## Shows or hides it.
func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_line.grab_focus()
		_line.edit()
	else:
		_line.release_focus()

## Prints a line.
func say(text: String) -> void:
	_out.add_text(text + "\n")

## Handles the ~, Esc and arrow keys.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	if event.physical_keycode == KEY_QUOTELEFT:
		if not event.echo:
			toggle()
	elif is_open() and event.keycode == KEY_ESCAPE:
		toggle()
	elif is_open() and event.keycode in [KEY_UP, KEY_DOWN] and not _past.is_empty():
		_at = clampi(_at + (-1 if event.keycode == KEY_UP else 1), 0, _past.size())
		_line.text = "" if _at == _past.size() else _past[_at]
		_line.caret_column = _line.text.length()
	else:
		return
	get_viewport().set_input_as_handled()

## The town named, ignoring capitals. A unique start of a name will do.
func _town(words: Array) -> Settlement:
	var wanted := " ".join(PackedStringArray(words)).to_lower()
	if wanted == "":
		return null
	var starts: Array = []
	for s: Settlement in _game.towns():
		if s.title.to_lower() == wanted:
			return s
		if s.title.to_lower().begins_with(wanted):
			starts.append(s)
	return starts[0] if starts.size() == 1 else null

## Runs one typed command.
func run(text: String) -> void:
	var words: Array = Array(text.strip_edges().split(" ", false))
	if words.is_empty():
		return
	_past.append(text)
	_at = _past.size()
	say("> " + text)
	var command: String = words.pop_front().to_lower()
	GameLog.write("CHEAT", text)
	var house := _game.household
	if command == "help":
		for entry: Array in COMMANDS:
			say("  %s  -  %s" % [("%s %s" % [entry[0], entry[1]]).strip_edges(), entry[2]])
		return
	if command == "clear":
		_out.clear()
		return
	if house == null:
		say("Start a game first.")
		return
	# The first number given, wherever it is; the other words name a town.
	var number: Variant = null
	var rest: Array = []
	for word: String in words:
		if number == null and word.is_valid_float():
			number = word.to_float()
		else:
			rest.append(word)
	say(_do(command, number, rest))
	_game.hud.screens.refresh()
	_game.hud.redraw()

## Carries out a game command and says what happened.
func _do(command: String, number: Variant, rest: Array) -> String:
	if command == "classes":
		return _classes(rest)
	if command == "observe":
		_game.run_observer(maxi(int(number) if number != null else 52, 4))
		return "Watching."
	var house := _game.household
	var war := _game.war
	var home := house.home()
	match command:
		"money":
			if number == null:
				return "Say how much: money 500"
			house.treasury = maxf(house.treasury + number, 0.0)
			return "Treasury: %d drachmae." % int(house.treasury)
		"yesman":
			var said: String = "" if rest.is_empty() else rest[0].to_lower()
			Cheats.yes_man = not Cheats.yes_man if said == "" else said == "on"
			return "YesMan is %s." % ("on" if Cheats.yes_man else "off")
		"add_population":
			if number == null and rest.is_empty():
				toggle()
				add_population_window(_game, home)
				return "Opening the window."
			var s := _town(rest)
			if s == null or number == null:
				return "Use: add_population 500 townname"
			return add_people(_game, s, int(number))
		"favour":
			house.favour = clampf(house.favour + (number if number != null else 10.0), 0.0, 100.0)
			return "Favour: %d." % int(house.favour)
		"retainers":
			house.retinue = maxi(house.retinue + int(number if number != null else 50), 0)
			return "Retinue: %d." % house.retinue
		"office":
			var office := Offices.HEAD if not rest.is_empty() and rest[0].to_lower() == "head" else "Strategos"
			var head := _game.family.head
			house.posts[office] = {"person": head.name, "born": head.born, "until": 0}
			house.offices[office] = house.player_index()
			return "%s now holds the office of %s." % [head.name, office.to_lower()]
		"regard":
			var s := _town(rest)
			if s == null or number == null:
				return "Use: regard 50 townname"
			s.government.regard = clampf(s.government.get("regard", 0.0) + number, -100.0, 100.0)
			return "The ruler of %s now regards you at %d." % [s.title, int(s.government.regard)]
		"plague":
			var s := _town(rest)
			if s == null:
				return "Use: plague townname"
			_game.nature.immune.erase(str(_game.settlements.find(s)))
			_game.nature.infect(s)
			return "%s is %s." % [s.title, "sick" if _game.nature.ill(s) else "untouched"]
		"flood":
			var s := _town(rest)
			if s == null:
				return "Use: flood townname"
			_game.nature.flood(s)
			return "%s is flooded." % s.title
		"vassal":
			var s := _town(rest)
			if s == null or s == home:
				return "Name another town: vassal townname"
			s.suzerain = home
			s.loyalty = 60.0
			return "%s is now a vassal of %s." % [s.title, home.title]
		"food":
			home.food = maxf(home.food + (number if number != null else 100.0), 0.0)
			return "%s holds %d tonnes of food." % [home.title, int(home.food)]
		"weeks":
			var count := clampi(int(number if number != null else 1.0), 1, 260)
			for i in count:
				_game.clock.week += 1
				_game._on_week()
				_game.economy.market.flush()
				house.advance(_game.clock.day())
				for d in range(6, -1, -1):  # a day at a time, so nothing is skipped
					war.advance(_game.clock.day() - d)
			return "%d weeks on: %s." % [count, _game.clock.date_text()]
		"instant":
			var day := _game.clock.day()
			for order: Dictionary in house.orders:
				order.until = day
				order.work = 0.0
				order.back = 0.0
				order.days = 0.0
			house.advance(day + 1.0)
			for summons: Dictionary in war.calls:
				summons.arrives = day
			war.advance(day)
			for army: Dictionary in war.armies:
				if war.is_mine(army) and army.phase in ["march", "return"]:
					army.until = day
			war.advance(day)
			return "Done."
		"enemy":
			var near: Array = _game.towns().filter(func(s: Settlement) -> bool:
				return s != home and s.type >= 2 and s.suzerain != home and s.overlord != home and s.island == home.island)
			near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
				return a.pos.distance_squared_to(home.pos) < b.pos.distance_squared_to(home.pos))
			var men := int(number if number != null else 500.0)
			for s: Settlement in near:
				var army := war.march(s, "ally", men, home, "raid", _game.clock.day(), 1.0)
				if not army.is_empty():
					return "%d men of %s are marching on you: %s." % [men, s.title, Words.days(ceili(army.march_days))]
			return "No one can reach you."
		"ally":
			var friend := _town(rest)
			if friend == null or friend == _game.family.home:
				return "No other town of that name."
			Alliances.join(_game, _game.family.home, friend)
			return "Done."
		"walls", "harbour":
			var town := _town(rest)
			if town == null:
				return "No town of that name."
			if command == "harbour" and not town.coastal:
				return "%s is not on the sea." % town.title
			Walls.finish(_game, town, command)
			return "Done."
		"capture":
			var holder := _town(rest)
			if holder == null or holder == home:
				return "Name another town: capture townname"
			var head := _game.family.head.name
			if Peace.captive(war, head):
				return "%s is already a prisoner." % head
			Peace.take(war, head, _game.settlements.find(holder), _game.settlements.find(home))
			return "%s is now held by %s." % [head, holder.title]
		"clear_armies":
			# Send the men home first, so no town loses them.
			for army: Dictionary in war.armies.duplicate():
				war.disband(army)
			war.calls.clear()
			return "The field is empty."
		"goto":
			var s := _town(rest)
			if s == null:
				return "No single town by that name."
			toggle()
			_game.focus_on(s)
			return "Looking at %s." % s.title
	return "Unknown command. Type help."

## Adds people to a town's largest group and lets it spread.
static func add_people(game: TerrainGame, s: Settlement, count: int) -> String:
	if s.pops.is_empty() or count == 0:
		return "Nothing to add to."
	var largest: Pop = s.pops[0]
	for p in s.pops:
		if p.number > largest.number:
			largest = p
	var group := "%s %s %ss" % [largest.culture, Pop.SocialClass.keys()[largest.social_class].to_lower() + " class",
		largest.race]
	game.manager.change_pop(s, largest, count)
	var text := "%s: %s %s now number %s; %s people in all." % [s.title, "+%d," % count if count > 0 else "%d," % count,
		group, Settlement.commas(largest.number), Settlement.commas(s.population)]
	var before := s.cells.size()
	var taken := Growth.spread(game)
	if s.cells.size() > before:
		text += " The town spreads over %d more hectares." % (s.cells.size() - before)
	if not taken.is_empty():
		text += " Absorbed: %s." % ", ".join(taken.map(func(p: Array) -> String: return p[1].title))
	return text

## Pick a town, say how many, add them to its largest group.
static func add_population_window(game: TerrainGame, chosen: Settlement) -> EventWindow:
	var w := EventWindow.new("Add population", "order")
	var towns: Array = game.towns()
	towns.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)
	var find := LineEdit.new()
	find.placeholder_text = "Find a town"
	w.add(find)
	var listed: Array = []
	var state := {"town": chosen}
	var picker := w.option("Town", [], 0, func(i: int) -> void: state.town = listed[i])
	var fill := func(text: String) -> void:
		picker.clear()
		listed.clear()
		for s: Settlement in towns:
			if text == "" or s.title.to_lower().contains(text.to_lower()):
				listed.append(s)
				picker.add_item("%s (%s)" % [s.title, Settlement.commas(s.population)])
		if not listed.is_empty():
			var at := maxi(listed.find(state.town), 0)
			picker.select(at)
			state.town = listed[at]
	find.text_changed.connect(fill)
	fill.call("")
	var amount := LineEdit.new()
	amount.placeholder_text = "How many people"
	amount.text = "1000"
	w.add(amount)
	var result := w.text("")
	w.choice("Add them", func() -> void:
		if not amount.text.is_valid_int():
			result.text = "Give a whole number."
			return
		result.text = add_people(game, state.town, amount.text.to_int())
		game.hud.screens.refresh(), "", true)
	w.choice("Close", Callable())
	return game.hud.popup(w)

## "classes <town> <usual | spartan | perioikic | serf | helot_land | bound>"
func _classes(rest: Array) -> String:
	var systems := {"usual": "", "spartan": "spartan", "perioikic": "perioikic", "serf": "serf", "helot_land": "helot_land",
		"bound": "bound"}
	if rest.size() < 2 or not systems.has(str(rest[-1]).to_lower()):
		return "Use: classes <town> <usual|spartan|perioikic|serf|helot_land|bound>"
	var town := _town(rest.slice(0, -1))
	if town == null:
		return "No such town."
	ClassSystems.set_system(town, systems[str(rest[-1]).to_lower()])
	_game.manager.changed.emit(town)
	return "%s now has the %s ordering." % [town.title, ClassSystems.SYSTEMS[town.class_system].name]
