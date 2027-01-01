class_name StandingPage
extends VBoxContainer
## The Standing screen: how you compare with the houses and cities around you,
## the justifications you hold, the gods' boons and the rules, each on a tab.

const TABS := ["Houses", "Cities", "Justifications", "Gods", "How it works"]  ## the tabs, in order

var _game: TerrainGame    ## the world
var _screens: Screens     ## the screen this is on

## The tab open, and the column each table is sorted by (-1 as listed).
static var tab := 0  ## position in TABS
static var sorted := -1  ## column sorted by, or -1

## Builds the page.
func setup(game: TerrainGame, screens: Screens) -> void:
	_game = game
	_screens = screens
	add_theme_constant_override("separation", 10)
	var bar := HBoxContainer.new()
	add_child(bar)
	for i in TABS.size():
		var button := _button(TABS[i], func() -> void:
			tab = i
			sorted = -1
			_screens.refresh.call_deferred())
		button.toggle_mode = true
		button.set_pressed_no_signal(i == tab)
		bar.add_child(button)
	match tab:
		0: _houses()
		1: _cities()
		2: _justifications()
		3: _gods()
		4: _rules()

## A button that leaves the keyboard alone.
func _button(text: String, run: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(run)
	return button

## A line of text, wrapped.
func _words(text: String, into: Control = self) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 900.0
	into.add_child(label)
	return label

## A number with a bar under it, out of "most".
func _meter(value: float, most: float, colour: Color, words: String, tip: String) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 170.0
	box.add_theme_constant_override("separation", 1)
	box.tooltip_text = tip
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var label := Label.new()
	label.text = words
	box.add_child(label)
	var meter := ProgressBar.new()
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(150, 7)
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meter.max_value = most
	meter.value = clampf(value, 0.0, most)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = colour
	meter.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.12)
	meter.add_theme_stylebox_override("background", back)
	box.add_child(meter)
	return box

## The three scores of a subject, as table cells.
func _scores(who: Variant) -> Array:
	var repute := _game.repute
	var honour := repute.honour(who)
	var favour := repute.favour(who)
	var reach := repute.overreach(who)
	var gods := PackedStringArray()
	var held := repute.gods(who)
	for god: String in held:
		if held[god] >= 0.5:
			gods.append("%s %d" % [god, roundi(held[god])])
	return [
		_meter(honour, Repute.MOST, Color("e0b84c"), "%s of 10" % String.num(honour, 2), "Honour, 0 to 10."),
		_meter(favour, 100.0, Color("6fb7e8"), str(roundi(favour)),
			"Favour of the gods.\n" + ("\n".join(gods) if not gods.is_empty() else "No god in particular.")),
		_meter(reach, 100.0, Color("e0604c"), "%d, %s" % [roundi(reach), Repute.overreach_words(reach)],
			"Overreach: how grasping others think them.")]

## A table with sortable headings. Each row is {who, name, mine, values (one
## number a column, to sort by), cells (controls)}.
func _table(headings: Array, rows: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = headings.size() + 1
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 9)
	add_child(grid)
	var names := [["Name", "Click to list as before."]] + headings
	for i in names.size():
		var button := _button(names[i][0] + (" ▼" if sorted == i - 1 and i > 0 else ""), func() -> void:
			sorted = i - 1
			_screens.refresh.call_deferred())
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_color_override("font_color", UiTheme.BRONZE.lightened(0.35))
		button.tooltip_text = names[i][1] if i == 0 else names[i][1] + " Click to sort."
		grid.add_child(button)
	if sorted >= 0:
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.values[sorted] > b.values[sorted])
	for row: Dictionary in rows:
		if row.who is Dictionary:  # a league has no page of its own
			var plain := Label.new()
			plain.text = row.name
			grid.add_child(plain)
		else:
			var link := DetailPage.link(row.name, row.who, _screens.subject_pressed.emit, _game.hud.quick_view)
			link.tooltip_text = "Open its page. Ctrl+click for a quick view."
			grid.add_child(link)
		for cell: Control in row.cells:
			grid.add_child(cell)

## A plain cell.
func _cell(text: String, tip := "") -> Label:
	var label := Label.new()
	label.text = text
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	return label

## The houses of your city side by side.
func _houses() -> void:
	var house := _game.household
	var ties := _game.institutions
	_words("The houses of %s side by side. Yours is marked with a star." % _game.family.home.title)
	var rows: Array = []
	for i in _game.families.size():
		var family: Family = _game.families[i]
		var mine := family == _game.family
		var standing := house.standing_of(i)
		var clients := ties.clients(i)
		var named := "\n".join(PackedStringArray(clients.map(func(b: Dictionary) -> String: return b.name)))
		var scores := _scores(family)
		rows.append({"who": family, "name": family.title(),
			"values": [standing, clients.size(), _game.repute.honour(family), _game.repute.favour(family),
				_game.repute.overreach(family), 1000.0 if mine else family.opinion],
			"cells": [_cell(str(roundi(standing)), "Weight in the city: what offices and votes look at."),
				_cell(str(clients.size()), named if named != "" else "No institution looks to them.")]
				+ scores + [_cell("-" if mine else "%+d%s" % [roundi(family.opinion), ", kin" if family.allied else ""],
					"What they think of your house, -100 to 100.")]})
	_table([["Standing", "Weight in the city."], ["Clients", "Institutions that look to the house."],
		["Honour", "0 to 10."], ["Gods' favour", "All gods together."], ["Overreach", "0 to 100."],
		["Thinks of you", "-100 to 100."]], rows)
	_words("Rival houses gain honour, favour and overreach only from what they lead, so most begin level.")

## Your city beside its leagues, friends and enemies.
func _cities() -> void:
	var home := _game.family.home
	_words("Your city, its leagues and the cities bound to it or fighting it.")
	var shown := {home: "Yours"}
	for other: Settlement in Alliances.of(_game, home):
		shown.get_or_add(other, "Ally")
	for entry: Dictionary in _game.leagues.entries_of(home):
		for member: Settlement in _game.leagues.members(entry):
			shown.get_or_add(member, "Same league")
	for other: Settlement in _game.settlements:
		if other.gone or other.type < Config.TOWN_TYPE:
			continue
		if other.suzerain == home:
			shown.get_or_add(other, "Your vassal")
		elif home.suzerain == other:
			shown.get_or_add(other, "Your lord")
		elif _game.leagues.hostile(home, other):
			shown.get_or_add(other, "At war with you")
	var rows: Array = []
	for city: Settlement in shown:
		var regard := _game.opinions.of(city, home)
		rows.append({"who": city, "name": city.title,
			"values": [0.0, _game.repute.honour(city), _game.repute.favour(city), _game.repute.overreach(city),
				1000.0 if city == home else regard],
			"cells": [_cell(shown[city])] + _scores(city)
				+ [_cell("-" if city == home else "%+d" % roundi(regard), "What they think of your city.")]})
	for entry: Dictionary in _game.leagues.entries_of(home):
		rows.append({"who": entry, "name": entry.name,
			"values": [0.0, _game.repute.honour(entry), _game.repute.favour(entry), _game.repute.overreach(entry), -1000.0],
			"cells": [_cell("League")] + _scores(entry) + [_cell("-")]})
	_table([["Tie", "How they stand to you."], ["Honour", "0 to 10."], ["Gods' favour", "All gods together."],
		["Overreach", "0 to 100."], ["Thinks of you", "-100 to 100."]], rows)

## What you hold, and how to look for more.
func _justifications() -> void:
	for line: String in Standing.held(_game):
		_words(line)
	var can := _game.household.commands_city()
	var look := _button("Seek a justification...", func() -> void:
		_screens.close()
		Standing.seek(_game))
	look.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	look.disabled = not can
	look.tooltip_text = "Ask an oracle or the council, or forge one." if can else "Only the city's leader or general can."
	add_child(look)
	add_child(HSeparator.new())
	for line: String in Standing.grades():
		_words(line)

## Favour god by god, and the boons it buys.
func _gods() -> void:
	var gods := _game.repute.gods(_game.family)
	_words("A boon spends %d favour with that god and %d drachmae of beasts." % [int(Omens.FAVOUR_COST),
		Omens.SACRIFICE_PRICE])
	if gods.is_empty():
		_words("Your house has no favour yet. Give to a temple or sponsor a festival.")
	for god: String in gods:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		add_child(row)
		var named := DetailPage.link(god, {"faith": god}, _screens.subject_pressed.emit, _game.hud.quick_view)
		named.custom_minimum_size.x = 220.0
		row.add_child(named)
		row.add_child(_meter(gods[god], 100.0, Color("6fb7e8"), str(roundi(gods[god])), "Your house's favour."))
		var why := _game.omens.boon_problem(god)
		var ask := _button(Omens.boon_words(god), func() -> void:
			_game.omens.ask(god)
			_screens.refresh.call_deferred())
		ask.disabled = why != ""
		ask.tooltip_text = why if why != "" else "Spends favour and coin now."
		row.add_child(ask)
	add_child(HSeparator.new())
	for line: String in Standing.gods_help():
		_words(line)

## The rules, and what has happened lately.
func _rules() -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	add_child(columns)
	var lower := Standing.costs()
	for part: Array in [["What lowers honour", lower], ["What raises honour", Standing.gains()],
			["Lately", _game.repute.log.slice(0, 14).map(func(e: Array) -> String: return e[1])]]:
		var column := VBoxContainer.new()
		columns.add_child(column)
		var title := Label.new()
		title.text = part[0]
		UiTheme.heading(title, 19)
		column.add_child(title)
		for line: String in part[1]:
			_words(line, column).custom_minimum_size.x = 440.0
	_words("Overreach grows when you take a town and fades by %s a week. Your allies bear %d%% of yours; vassals none. It does not limit you yet." % [
		String.num(Repute.FADE, 2), roundi(Repute.ALLY_SHARE * 100.0)])
