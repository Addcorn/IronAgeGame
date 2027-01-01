class_name Screens
extends PanelContainer
## The full-page views opened from the top bar. They are deliberately simple:
## each one is a few headed blocks of text, ready to be built out.

## The screens.
enum { FAMILY, CITY, HOLDINGS, FINANCES, DIPLOMACY, ORDERS, STANDING, TOWN }

signal changed(screen: int)  ## -1 when closed
## Emitted to show a settlement on the map.
signal show_on_map(settlement: Settlement)
signal subject_pressed(subject: Variant)  ## a house or person was clicked

## The screen open, or -1.
var current := -1
## The running game.
var _game: TerrainGame
## Screen heading.
var _title := Label.new()
## The boxes of information.
var _sections := HFlowContainer.new()
## Jumps to the city on the map.
var _locate := Button.new()
var _pick := {}      ## what is chosen in each list on the Orders screen
var _district := ""  ## the district chosen on the Town screen
## Drop-down lists on the screen, so it isn't redrawn while one is open.
var _lists: Array[OptionButton] = []
var _want := {}       ## values to choose in lists when next drawn
var _town: Settlement ## a town asked for by name, kept in the lists

## Builds the screen.
func setup(game: TerrainGame) -> void:
	_game = game
	var back := UiTheme.box(UiTheme.WOOD, UiTheme.BRONZE, 2, 6.0, 6)
	back.bg_color.a = 1.0  # a full page: nothing shows through
	back.set_content_margin_all(16.0)
	add_theme_stylebox_override("panel", back)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var top := HBoxContainer.new()
	UiTheme.heading(_title, 28)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_locate.focus_mode = Control.FOCUS_NONE
	_locate.pressed.connect(func() -> void:
		var home := _game.family.home
		close()
		show_on_map.emit(home))
	top.add_child(_locate)
	var shut := Button.new()
	shut.text = "Close"
	shut.focus_mode = Control.FOCUS_NONE
	shut.pressed.connect(close)
	top.add_child(shut)
	column.add_child(top)
	column.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override("h_separation", 14)
	_sections.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_sections)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 10.0
	offset_right = -10.0
	offset_top = TopBar.HEIGHT + 10.0
	offset_bottom = -66.0  # leaves the date and speed buttons usable
	hide()

## Opens a screen with some of its lists set, by key and value.
func show_with(screen: int, want: Dictionary) -> void:
	if _game.family == null:
		return
	current = screen
	_want = want
	for key: String in ["place", "seller", "war_target"]:
		if want.has(key):
			_town = want[key]
	if want.has("gift_to"):
		_town = want.gift_to.to
	refresh()
	_want = {}
	show()
	changed.emit(current)

## Opens a screen, or closes it if it is already open.
func toggle(screen: int) -> void:
	if screen == current:
		close()
		return
	if _game.family == null:
		return
	current = screen
	refresh()
	show()
	changed.emit(current)

## Closes the screen.
func close() -> void:
	current = -1
	hide()
	changed.emit(current)

## Redraws the open screen.
func refresh() -> void:
	if current < 0:
		return
	# Don't pull a list out from under the mouse when a week passes.
	for list in _lists:
		if is_instance_valid(list) and list.get_popup().visible:
			return
	_lists.clear()
	for old in _sections.get_children():
		_sections.remove_child(old)
		old.queue_free()
	var home := _game.family.home
	_locate.text = "Show %s on the map" % home.title
	_locate.visible = current == CITY
	match current:
		FAMILY: _family(_game.family)
		CITY: _city(home)
		HOLDINGS: _holdings()
		FINANCES: _finances()
		DIPLOMACY: _diplomacy(home)
		ORDERS: _orders()
		STANDING: _standing()
		TOWN: _town_plan()
	var about: Variant = {FAMILY: _game.family, CITY: home}.get(current)
	if about != null:
		var actions := Actions.box(_game, about, refresh)
		if actions != null:
			_sections.add_child(actions)
			_sections.move_child(actions, 0)

## Adds a headed box of lines.
func _section(heading: String, lines: Array) -> VBoxContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size.x = 340.0
	var column := VBoxContainer.new()
	box.add_child(column)
	var title := Label.new()
	title.text = heading
	UiTheme.heading(title, 19)
	column.add_child(title)
	column.add_child(HSeparator.new())
	for line: Variant in lines:
		if line is Array:  # [text, subject]: a link to its page
			column.add_child(PlaceholderArt.beside(DetailPage.link(line[0], line[1], subject_pressed.emit,
				_game.hud.quick_view), line[1], _game))
		else:
			var body := Label.new()
			body.text = line
			if str(line).length() > 60:
				body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.custom_minimum_size.x = 420.0
			column.add_child(body)
	_sections.add_child(box)
	return column

## A person as a clickable line.
func _named(person: Person, family: Family) -> Array:
	var age := person.age(_game.clock.week)
	return ["%s, %s%s" % [person.name, "infant" if age < 1 else str(age),
		"" if person.traits.is_empty() else " - " + ", ".join(PackedStringArray(person.traits)).to_lower()],
		[person, family]]

## Your city as it stands (see TownMap), its districts and the bodies in them.
func _town_plan() -> void:
	var city := _game.family.home
	var ties := _game.institutions
	var me := _game.household.player_index()
	_title.text = "The town of " + city.title
	var plan := _section("The town", ["Point at a district or a building. Click a district to see who is there."])
	var map := TownMap.new()
	map.setup(_game, city, _district)
	map.picked.connect(func(district: String) -> void:
		_district = "" if district == _district else district
		refresh.call_deferred())
	plan.add_child(map)
	var town := TownLayout.build(_game, city)
	if _district != "" and not town.seeds.has(_district):
		_district = ""
	var lines: Array = []
	if _district != "":  # what stands there, above who meets there
		lines.append(town.names[_district][1])
		lines.append_array(Array(map.contents(_district, false)))
	for b: Dictionary in Institutions.of(city):
		if _district != "" and TownLayout.place(town, b.district) != _district:
			continue
		var who := ties.patron(b.id)
		lines.append([b.name, {"institution": b.id, "city": city}])
		lines.append("    %s, your regard %d, owes you %d" % [
			"No patron" if who < 0 else ("Your client" if who == me else "Client of " + _game.families[who].name),
			roundi(ties.yours(b.id)), int(ties.obligations.get(b.id, 0))])
	var box := _section("Bodies of the town" if _district == "" else town.names[_district][0],
		lines if not lines.is_empty() else ["Nobody of note."])
	if _district != "":
		_district_deeds(box, town, city)
	var going: Array = ties.happenings.list
	if not going.is_empty():
		var now := _section("Happening now", [])
		for h: Dictionary in going:
			_wrapped(now, "%s. %d weeks to act." % [ties.happenings.words(h), maxi(int(h.until) - _game.clock.week, 0)])
			for choice: Array in ties.happenings.choices(h):
				_deed(now, choice[0], choice[1], choice[2])
	_section("Patronage", ["Do a body favours from its page. With %d regard, and more than any rival, you are its patron." % int(Institutions.PATRON),
		"Each client helps you to office, and will repay what it owes when you call.",
		"Your chance of office from patronage: %+d%%" % roundi(ties.vote_bonus() * 100.0)])

## What you can do from the district picked on the town map.
func _district_deeds(box: VBoxContainer, town: Dictionary, city: Settlement) -> void:
	var ties := _game.institutions
	box.add_child(HSeparator.new())
	for b: Dictionary in Institutions.of(city):
		if TownLayout.place(town, b.district) != _district:
			continue
		var id: String = b.id
		var them := "the " + str(b.name).trim_prefix("The ")
		for kind: String in Institutions.FAVOURS:
			var what: Array = Institutions.FAVOURS[kind]
			_deed(box, "%s: %s%s" % [str(what[0]), them, "" if what[1] == 0 else " (%d drachmae)" % what[1]],
				ties.favour_problem(id, kind), func() -> String: return ties.do_favour(id, kind))
		_deed(box, "Call in what %s owe" % them, ties.call_problem(id), func() -> String: return ties.call_in(id))
	match _district:
		"great_houses":
			_deed(box, "Feast the town's bodies at your house (%d drachmae)" % Institutions.HOST_COST,
				ties.host_problem(), ties.host)
		"agora":
			var feast := Actions._event(_game, "feast", "Hold a public feast")
			_deed(box, feast.text, feast.why, feast.run)
		"sanctuary", "acropolis":
			var cults := Religion.temples(city).map(func(t: Dictionary) -> String: return t.cult)
			if city.religion not in cults:
				cults.push_front(city.religion)
			for cult: String in cults.slice(0, 3):
				if cult not in city.government.get("temples", []):
					_deed(box, "Raise a temple to %s (%d drachmae)" % [cult, Repute.TEMPLE_PRICE],
						_game.repute.temple_problem(cult), func() -> void: _game.repute.build_temple(cult))
		"harbour", "craft":
			_deed(box, "Have something built here...", "",
				func() -> void: _game.hud.show_orders({}))

## A button for something you can do, greyed with the reason when you can't.
func _deed(box: VBoxContainer, words: String, why: String, run: Callable) -> void:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = why != ""
	button.tooltip_text = why
	button.pressed.connect(func() -> void:
		run.call()
		refresh.call_deferred())
	box.add_child(button)

## A wrapped line of text inside a section already made.
func _wrapped(box: VBoxContainer, words: String) -> void:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 420.0
	box.add_child(label)

## Honour, the gods and overreach compared (see StandingPage).
func _standing() -> void:
	_title.text = "Standing"
	var page := StandingPage.new()
	page.setup(_game, self)
	_sections.add_child(page)

## The family screen.
func _family(family: Family) -> void:
	_title.text = Ours.mark("%s of %s" % [family.title(), family.home.title], family)
	var heads := [[family.title(), family], family.standing, "", _named(family.head, family)]
	if family.partner != null:
		heads.append(_named(family.partner, family))
	_section("Heads of the house", heads)
	var children := []
	for child in family.children:
		children.append(_named(child, family))
		if child.spouse != null:
			children.append(_named(child.spouse, family))
	_section("The younger generation", children if not children.is_empty() else ["No children"])
	if not family.elders.is_empty():
		_section("Elders", family.elders.map(func(p: Person) -> Array: return _named(p, family)))
	var house := _game.household
	if house != null and not family.children.is_empty():
		var box := _section("Heir", ["Who follows the head of the house."])
		var options := [["The eldest grown child", ""]]
		for child in family.children:
			options.append([child.name, child.name])
		var chosen := 0
		for i in options.size():
			if options[i][1] == house.heir:
				chosen = i
		var list := _list(options, chosen)
		list.item_selected.connect(func(i: int) -> void:
			house.heir = options[i][1]
			house.note("%s is named heir." % (options[i][0])))
		box.add_child(list)
	var others := []
	for other in _game.families:
		if other != family:
			others.append(["%s: %s, %s%s" % [other.title(), other.standing.to_lower(),
				_feeling(other.opinion), ", kin by marriage" if other.allied else ""], other])
	_section("Other notable houses", others)

## A word for an opinion score.
static func _feeling(opinion: float) -> String:
	var word := "indifferent"
	if opinion > 40.0: word = "friendly"
	elif opinion > 10.0: word = "warm"
	elif opinion < -30.0: word = "hostile"
	elif opinion < -10.0: word = "cool"
	return "%s (%+d)" % [word, roundi(opinion)]

## Makes a drop-down list.
func _list(options: Array, chosen: int) -> OptionButton:
	var list := OptionButton.new()
	list.focus_mode = Control.FOCUS_NONE
	for option: Array in options:
		list.add_item(option[0])
	if not options.is_empty():
		list.select(clampi(chosen, 0, options.size() - 1))
	_lists.append(list)
	return list

## A labelled list on the order form; returns what is chosen, or null.
func _choice(box: VBoxContainer, label: String, key: String, options: Array) -> Variant:
	var text := Label.new()
	text.text = label
	box.add_child(text)
	if _want.has(key):
		for i in options.size():
			if typeof(options[i][1]) == typeof(_want[key]) and options[i][1] == _want[key]:
				_pick[key] = i
	var chosen: int = clampi(_pick.get(key, 0), 0, maxi(options.size() - 1, 0))
	var list := _list(options, chosen)
	list.item_selected.connect(func(i: int) -> void:
		_pick[key] = i
		refresh.call_deferred())
	box.add_child(list)
	return options[chosen][1] if not options.is_empty() else null

## The houses of your city, then the rulers of the nearest towns and cities.
func _people_to_deal_with() -> Array:
	var house := _game.household
	var found := []
	for i in _game.families.size():
		if _game.families[i] != _game.family:
			found.append(["%s (here)" % _game.families[i].title(), {"to": house.home(), "house": i}])
	var towns := _game.towns().filter(func(s: Settlement) -> bool:
		return s != house.home() and s.type >= Config.TOWN_TYPE)
	var here: Vector2i = house.home().pos
	towns.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(here) < b.pos.distance_squared_to(here))
	var near := towns.slice(0, 25)
	if _town in towns and _town not in near:
		near.append(_town)
	for s: Settlement in near:
		var ruler := Person.from_data(s.government.rulers[0])
		found.append(["%s %s of %s" % [Government.title_of(s, ruler), ruler.name, s.title], {"to": s, "house": -1}])
	return found

## The orders screen.
func _orders() -> void:
	_title.text = "Orders"
	var house := _game.household
	_motions(house)
	_warfare(house)
	var box := _section("Send an order", ["Treasury: %s drachmae" % Settlement.commas(int(house.treasury))])
	var kind: String = _choice(box, "What", "kind", [["Build in a town", "build"],
		["Buy goods for the city", "buy"], ["Send a gift", "gift"], ["Arrange a marriage", "marry"], ["Hold a feast or festival", "event"]])
	var order := {}
	if kind == "event":
		kind = _choice(box, "Which", "event", Events.KINDS.keys().map(
			func(k: String) -> Array: return [Events.KINDS[k].name, k]))
		order = {"to": house.home(), "house": -1}
		if kind == "banquet":
			var guest: Variant = _choice(box, "For", "guest", _people_to_deal_with().filter(
				func(o: Array) -> bool: return o[1].house >= 0))
			order = {} if guest == null else {"to": house.home(), "house": guest.house}
		var cult: String = house.home().religion
		var until: int = posmod(Events.festival_week(cult) - _game.clock.week, 52)
		var told := Lore.next_festival(house.home().title, _game.clock.week)
		box.add_child(_note("%s's own festival is in %d weeks." % [house.home().title, until] if told.is_empty()
			else "%s: %s is in %d weeks." % [house.home().title, told.name, told.weeks]))
	elif kind == "build":
		var place: Settlement = _choice(box, "Where", "place",
			house.building_places().map(func(s: Settlement) -> Array: return [s.title, s]))
		var industry: Variant = _choice(box, "Building", "industry", [["Warehouse (more storage)", "Warehouse"],
			["Granary (food keeps longer)", "Granary"], ["Market hall (more trade)", "Market"]]
			+ house.buildable(place).map(func(i: Dictionary) -> Array:
				return ["%s (makes %s)" % [i.name, i.makes.to_lower()], i.name]))
		if industry != null:
			order = {"to": place, "industry": industry}
	elif kind == "buy":
		var good: String = _choice(box, "Goods", "good",
			Array(Goods.traded()).map(func(g: String) -> Array: return [g, g]))
		var offering := house.sellers(good)
		if _town != null and _town != house.home() and _town not in offering and Market.surplus(_town, good) >= 1.0 \
				and Diplomacy.will_trade(house.home(), _town):
			offering.append(_town)
		var seller: Variant = _choice(box, "From (nearest with some to spare)", "seller", offering.map(
			func(s: Settlement) -> Array: return ["%s, %s spare" % [s.title,
				Settlement.commas(int(Market.surplus(s, good)))], s]))
		var amount: int = _choice(box, "How many", "amount", [["10", 10], ["50", 50], ["200", 200]])
		if seller != null:
			order = {"to": seller, "good": good, "amount": amount}
		else:
			box.add_child(_note("No one has any to spare."))
	elif kind == "gift":
		var target: Variant = _choice(box, "To", "gift_to", _people_to_deal_with())
		var amount: int = _choice(box, "Value", "gift", [["25 drachmae", 25], ["100 drachmae", 100], ["400 drachmae", 400]])
		if target != null:
			order = {"to": target.to, "house": target.house, "amount": amount}
	elif kind == "marry":
		var person: Variant = _choice(box, "Who", "person",
			house.unmarried().map(func(p: Person) -> Array: return [p.name, p.name]))
		var target: Variant = _choice(box, "Into which family", "marry_to", _people_to_deal_with())
		if person != null and target != null:
			order = {"to": target.to, "house": target.house, "person": person}
		else:
			box.add_child(_note("No one of your house is free to marry."))
	if not order.is_empty():
		var q := house.quote(kind, order)
		var trip := "Delivered in your own city." if q.days == 0.0 else "By %s: %s there." % [q.by, Words.days(ceili(q.days))]
		if q.days < 0.0:
			trip = ""
		var lines := [trip]
		if q.work > 0.0:
			lines.append("%s to carry out." % Words.days(ceili(q.work)))
		if q.back > 0.0:
			lines.append("%s back with the news." % Words.days(ceili(q.back)))
		lines.append("Costs %d drachmae." % q.cost)
		if not q.ok:
			lines.append(q.why)
		box.add_child(_note("\n".join(PackedStringArray(lines.filter(func(l: String) -> bool: return l != "")))))
		var send := Button.new()
		send.text = "Send"
		send.focus_mode = Control.FOCUS_NONE
		send.disabled = not q.ok
		send.pressed.connect(func() -> void:
			var what := house.describe(kind, order)
			_game.hud.confirm("Confirm the order", "%s.\nIt costs %d drachmae.%s" % [
				what.substr(0, 1).to_upper() + what.substr(1), q.cost],
				"marriage" if kind == "marry" else ("feast" if kind in Events.KINDS else "order"),
				"Send it", func() -> void: house.send(kind, order)))
		box.add_child(send)
	var now := _game.clock.day()
	var away := []
	for item: Dictionary in house.orders:
		var stage: String = ["on the way", "being carried out", "coming back"][int(item.phase)]
		away.append("%s: %s, %s" % [item.title.substr(0, 1).to_upper() + item.title.substr(1), stage,
			Words.days(maxi(ceili(item.until - now), 0))])
	_section("Under way", away if not away.is_empty() else ["Nothing.", "Orders are only carried out",
		"while the clock is running."])
	var events := _section("Event log", [])
	var pause := CheckButton.new()
	pause.text = "Pause when a report comes in"
	pause.focus_mode = Control.FOCUS_NONE
	pause.button_pressed = house.auto_pause
	pause.toggled.connect(func(on: bool) -> void: house.auto_pause = on)
	events.add_child(pause)
	for about: String in Household.PAUSE_KINDS:
		var tick := CheckBox.new()
		tick.text = "    for " + String(Household.PAUSE_KINDS[about]).to_lower()
		tick.focus_mode = Control.FOCUS_NONE
		tick.button_pressed = about not in house.quiet
		tick.toggled.connect(func(on: bool) -> void:
			house.quiet.erase(about)
			if not on:
				house.quiet.append(about))
		events.add_child(tick)
	for e: Dictionary in house.log.slice(0, 25):  # below the switch, so it stays on screen
		var entry := Label.new()
		entry.text = "%s, week %d: %s" % [Scenario.year_words(int(e.day / 7.0) / 52 + 1), int(e.day / 7.0) % 52 + 1, e.text]
		events.add_child(entry)
	var fog := CheckButton.new()
	fog.text = "Fog of war"
	fog.focus_mode = Control.FOCUS_NONE
	fog.button_pressed = _game.scouting.on
	fog.toggled.connect(func(on: bool) -> void:
		_game.scouting.on = on
		Settings.set_value("fog", on)
		_game.hud.redraw())
	var rules := _section("Game settings", ["How hard shortages hit:"])
	rules.add_child(fog)
	var hardness := _list(range(Hardship.NAMES.size()).map(func(i: int) -> Array:
		return [Hardship.NAMES[i], i]), Hardship.severity)
	hardness.item_selected.connect(func(i: int) -> void:
		Hardship.severity = i
		Settings.set_value("severity", i))
	rules.add_child(hardness)

## Makes a button.
func _button(text: String, enabled: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not enabled
	button.pressed.connect(func() -> void:
		action.call()
		refresh.call_deferred())
	return button

## The war box on the orders screen.
func _warfare(house: Household) -> void:
	var war := _game.war
	var city := house.home()
	var box := _section("War", ["Retinue: %d (%d at home)" % [house.retinue, house.retinue_free()],
		"City can field: %s" % Settlement.commas(war.available(city))])
	var row := HBoxContainer.new()
	var raise := _button(Actions.retainer_words(_game), Actions.most_retainers(_game) > 0,
		func() -> void: Actions.retainers(_game))
	row.add_child(raise)
	var dismiss := _button("Dismiss %d" % mini(_game.hud.retainers, house.retinue_free()), house.retinue_free() > 0,
		func() -> void: house.dismiss_retinue(_game.hud.retainers))
	row.add_child(Actions.stepper(_game, func() -> void:
		raise.text = Actions.retainer_words(_game)
		dismiss.text = "Dismiss %d" % mini(_game.hud.retainers, house.retinue_free())))
	row.add_child(dismiss)
	box.add_child(row)
	box.add_child(_button("Raise an army...", true, func() -> void: ArmyWindows.raise(_game)))
	box.add_child(_button("Build a fort (%d drachmae)..." % War.FORT_COST,
		house.treasury >= War.FORT_COST and war.forts.size() < War.MOST_FORTS,
		func() -> void: ArmyWindows.build_fort(_game)))
	for f: Dictionary in war.forts:
		var fort_id := int(f.id)
		box.add_child(_button(f.name + ("" if f.built else " (building)"), true,
			func() -> void: ArmyWindows.fort(_game, fort_id)))
	var field := war.armies.filter(func(a: Dictionary) -> bool:
		return war.is_mine(a) or war.town(a.target) == city)
	if field.is_empty():
		return
	var out := _section("Armies", [])
	for army: Dictionary in field:
		var id := int(army.id)
		out.add_child(_note("%d men of %s: %s" % [army.men, war.town(army.home).title, ArmyWindows.doing(_game, army)]))
		out.add_child(_button("Orders..." if war.commandable(army) else "Details...", true,
			func() -> void: ArmyWindows.army(_game, war.find(id))))

## What the rulers are weighing, and what your house can do about it.
func _motions(house: Household) -> void:
	var city := house.home()
	var m := Politics.motion(city)
	var senate: Dictionary = city.government.senate
	var heading: String = "Before the %s" % senate.name if not senate.is_empty() else "Before the rulers"
	if not m.is_empty():
		var box := _section(heading, ["Motion to %s%s." % [Politics.MOTIONS[m.kind].name.to_lower(),
				" (yours)" if m.by == "house" else ""],
			"Decided in %d weeks." % maxi(int(m.due) - _game.clock.week, 0),
			"Chance of passing: about %d in 10." % roundi(Politics.chance(city, m, house) * 10.0)])
		var row := HBoxContainer.new()
		for side: Array in [["Back it", true], ["Oppose it", false]]:
			var button := Button.new()
			button.text = "%s (%d)" % [side[0], Politics.SWAY_COST]
			button.focus_mode = Control.FOCUS_NONE
			button.disabled = m.get("swayed", false) or house.treasury < Politics.SWAY_COST
			button.pressed.connect(func() -> void:
				_game.hud.confirm(side[0], "Spend %d drachmae to %s the motion?" % [Politics.SWAY_COST,
					str(side[0]).get_slice(" ", 0).to_lower()], "order", side[0],
					func() -> void: Politics.sway(house, side[1])))
			row.add_child(button)
		box.add_child(row)
		return
	var box := _section(heading, ["Nothing is being weighed."])
	var kind: Variant = _choice(box, "Propose", "motion", Politics.MOTIONS.keys().filter(
		func(k: String) -> bool: return Politics.possible(city, k) and Politics.price(city, k) <= city.goods.get(Goods.MONEY, 0.0)).map(
		func(k: String) -> Array: return [Politics.MOTIONS[k].name, k]))
	var why := Politics.why_not_propose(house)
	if why != "":
		box.add_child(_note(why))
	var button := Button.new()
	button.text = "Put the motion (%d)" % Politics.PROPOSE_COST
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = why != "" or kind == null
	button.pressed.connect(func() -> void:
		_game.hud.confirm("Put a motion", "Move to %s?\nIt costs %d drachmae." % [
			Politics.MOTIONS[kind].name.to_lower(), Politics.PROPOSE_COST], "order", "Put the motion",
			func() -> void: Politics.propose(house, kind)))
	box.add_child(button)

## A plain line of text.
func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label

## The city screen.
func _city(city: Settlement) -> void:
	_title.text = Ours.mark(city.title, city)
	var faith := Religion.path_of(city.religion)
	_section("Overview", [city.type_name(), city.status_text(),
		"Population: " + Settlement.commas(city.population),
		"Satisfaction: %d%%" % roundi(city.satisfaction()),
		["Worships " + faith[2], {"faith": city.religion}]])
	var classes := []
	for c in Pop.SocialClass.values():
		var number := city.class_total(c)
		if number > 0:
			classes.append("%s: %s (%d%% satisfied)" % [Pop.CLASS_NAMES[c],
				Settlement.commas(number), roundi(city.satisfaction(c))])
	_section("Classes", classes)
	var totals := city.breakdown("culture")
	var cultures := []
	for culture: String in totals:
		cultures.append("%s: %s" % [culture, Settlement.commas(totals[culture])])
	_section("Cultures", cultures)
	_section("Stores and land", [
		"Food: %s tonnes" % Settlement.commas(roundi(city.food)),
		"Construction materials: %s cartloads" % Settlement.commas(city.construction_materials),
		"Luxury goods: %s crates" % Settlement.commas(city.luxury_goods),
		"Farmland: %s hectares" % Settlement.commas(city.farmland_hectares),
		"Field fertility: %.2f (%s)" % [city.fertility, Fertility.describe(city.fertility)]])
	var found := _game.world.deposits.nearby(city.pos / Config.DETAIL)
	var materials := []
	for what in range(Deposits.KINDS.size() - 1, 0, -1):
		if found.has(what):
			materials.append("%s: %s, %s hectares" % [Deposits.KINDS[what][0],
				Deposits.RICHNESS[found[what][1]], Settlement.commas(found[what][0])])
	_section("Raw materials within %d km" % (Deposits.REACH / 10), materials)

## The holdings screen.
func _holdings() -> void:
	_title.text = "Holdings"
	var house := _game.household
	var city := house.home()
	var held := []
	for office: String in Offices.open_in(city):
		var holder: int = house.offices.get(office, -1)
		var entry_name := Offices.title(office, city, false)
		if house.posts.has(office):
			var person := house.member(house.posts[office].person)
			if person != null:
				held.append(["%s: %s" % [Offices.title(office, city, person.female), person.name],
					[person, _game.family]])
		elif holder >= 0:
			held.append(["%s: %s" % [entry_name, _game.families[holder].title()], _game.families[holder]])
		else:
			held.append(entry_name + ": not yours")
	_section("Offices of " + city.title, held)
	_stand_form(house, city)
	var standing := ["Your favour in the city: %d of 100" % roundi(house.favour), "", "Standing of the houses:"]
	for i in _game.families.size():
		standing.append(["%s: %d" % [_game.families[i].title(), roundi(house.standing_of(i))], _game.families[i]])
	_section("Standing", standing)

## The form for standing for office.
func _stand_form(house: Household, city: Settlement) -> void:
	var box := _section("Stand for office", [])
	var office: String = _choice(box, "Office", "office", Offices.open_in(city).map(
		func(o: String) -> Array: return [Offices.title(o, city, false), o]))
	var person: Variant = _choice(box, "Who", "candidate", house.candidates().map(
		func(p: Person) -> Array: return ["%s, %d" % [p.name, p.age(_game.clock.week)], p]) \
		if not house.candidates().is_empty() else [["No one is free", null]])
	var lines := [Offices.INFO[office].about, Offices.decider_text(office, city)]
	if Religion.priesthood(city.religion) == "":
		lines.append("%s has no priesthood to stand for." % city.religion)
	var why := "No one of your house is free to stand."
	if person != null:
		why = house.why_not(office, person)
		lines.append("Costs %d drachmae. Answer in %s." % [Offices.cost(office, city), Words.days(Config.CAMPAIGN_DAYS)])
		lines.append("Chance of success: %d%%" % roundi(house.chance(office, person) * 100.0))
	if why != "":
		lines.append(why)
	var note := _note("\n".join(PackedStringArray(lines)))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 340.0
	box.add_child(note)
	var button := Button.new()
	button.text = "Seize it" if Offices.is_claim(office, city) else "Stand"
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = why != ""
	button.pressed.connect(func() -> void:
		_game.hud.confirm("Stand for office", "%s stands for %s?\nIt costs %d drachmae." % [person.name,
			Offices.title(office, city, person.female).to_lower(), Offices.cost(office, city)], person,
			button.text, func() -> void: house.stand(office, person)))
	box.add_child(button)
	for campaign: Dictionary in house.campaigns:
		box.add_child(_note("%s: answer in %s" % [campaign.person,
			Words.days(maxi(ceili(campaign.day - _game.clock.day()), 0))]))

## The finances screen.
func _finances() -> void:
	_title.text = "Finances"
	var house := _game.household
	var comes := []
	var goes := []
	var earned := 0
	var spent := 0
	for line: Array in house.income():
		var text := "%s: %+d" % [line[0], line[1]]
		var row: Variant = text if line[2] == null else [text, line[2]]
		if line[1] >= 0:
			comes.append(row)
			earned += line[1]
		else:
			goes.append(row)
			spent += line[1]
	comes.append_array(["", "Total: %+d" % earned])
	goes.append_array(["", "Total: %+d" % spent])
	_section("Treasury", ["%s drachmae" % Settlement.commas(int(house.treasury)),
		"Last week: %+d" % house.last_change, "Next week: %+d expected" % (earned + spent),
		"", "Orders are not counted", "in the weekly figures."])
	_section("Income each week", comes)
	_section("Expenses each week", goes)
	var own := house.ledger.slice(0, 15).map(func(e: Dictionary) -> String:
		var what: String = e.what
		return "%s, week %d: %+d, %s" % [Scenario.year_words(int(e.day / 7.0) / 52 + 1), int(e.day / 7.0) % 52 + 1,
			int(e.amount), what])
	_section("Your own spending", own if not own.is_empty() else ["Nothing yet."])

## The diplomacy screen.
func _diplomacy(city: Settlement) -> void:
	_title.text = "Diplomacy"
	_section("Your house", ["No dealings with anyone yet."])
	var centre := city.overlord if city.overlord != null else city
	var standing := []
	if centre != city:
		standing.append("%s lies in the zone of %s." % [city.title, centre.title])
	if centre.suzerain != null:
		standing.append("%s is a vassal of %s." % [centre.title, centre.suzerain.title])
		standing.append("Loyalty: %d%% (%s)" % [roundi(centre.loyalty), Diplomacy.mood(centre.loyalty)])
	else:
		standing.append("%s answers to no one." % centre.title)
	_section("Your city's standing", standing)
	var vassals := []
	for vassal in _game.diplomacy.vassals_of(centre):
		vassals.append(["%s, loyalty %d%%" % [vassal.title, roundi(vassal.loyalty)], vassal])
	_section("Vassals of " + centre.title, vassals if not vassals.is_empty() else ["None"])
	var allies := Alliances.of(_game, centre).map(func(s: Settlement) -> Array: return [s.title, s])
	_section("Allies of " + centre.title, allies if not allies.is_empty() else ["None"])
	LeagueWindow.section(self, _game, city)
	var demands := city.tribute_log.slice(0, 10).map(func(d: Dictionary) -> Array: return [d.text, d["with"]])
	_section("Recent tribute demands", demands if not demands.is_empty() else ["None yet"])
