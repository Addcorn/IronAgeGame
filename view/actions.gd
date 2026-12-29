class_name Actions
extends RefCounted
# Everything your house can do with a town, house, person or cult. The
# right-click menu and the Actions box on each page both come from here.
# Each entry is {text, ok, why, run}.

static func of(game: TerrainGame, subject: Variant) -> Array:
	if game.household == null or game.family == null:
		return []
	if subject is Settlement:
		return _town(game, subject)
	if subject is Family:
		return _house(game, subject)
	if subject is Array and subject.size() == 2 and subject[0] is Person:
		return _person(game, subject[0], subject[1])
	if subject is Dictionary and subject.has("faith"):
		return _cult(game, subject.faith)
	if subject is Dictionary and subject.has("temple"):
		return _cult(game, subject.temple.cult)
	if subject is Dictionary and subject.has("person"):
		return _ruler(game, subject.city)
	return []

# The same list as a panel of buttons, or null if there is nothing to do.
static func box(game: TerrainGame, subject: Variant, after: Callable) -> PanelContainer:
	var actions := of(game, subject)
	if actions.is_empty():
		return null
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 320.0
	var column := VBoxContainer.new()
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "Actions"
	UiTheme.heading(heading, 19)
	column.add_child(heading)
	column.add_child(HSeparator.new())
	for action: Dictionary in actions:
		var button := Button.new()
		button.text = action.text
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.disabled = not action.ok
		button.tooltip_text = action.why
		button.pressed.connect(func() -> void:
			action.run.call()
			after.call_deferred())
		column.add_child(button)
	return panel

static func title(game: TerrainGame, subject: Variant) -> String:
	if subject is Settlement:
		return subject.title
	if subject is Family:
		return subject.title()
	if subject is Array:
		return subject[0].name
	if subject is Dictionary and subject.has("faith"):
		return subject.faith
	if subject is Dictionary and subject.has("temple"):
		return subject.temple.name
	if subject is Dictionary and subject.has("person"):
		return "%s %s" % [subject.role, subject.person.name]
	return game.hud.page.brief(subject)[0]  # a race, trait, good or workshop

static func _act(text: String, run: Callable, why := "") -> Dictionary:
	return {"text": text, "ok": why == "", "why": why, "run": run}

# Opens the Orders screen with its lists already set.
static func _orders(game: TerrainGame, want: Dictionary) -> Callable:
	return func() -> void: game.hud.show_orders(want)

static func _marry(game: TerrainGame, person: Person = null, only: Variant = null) -> Callable:
	return func() -> void: game.hud.find_match(person, only)

static func _event(game: TerrainGame, kind: String, text: String, guest := -1) -> Dictionary:
	var order := {"to": game.household.home(), "house": guest}
	var q := game.household.quote(kind, order)
	var why: String = q.why
	if why == "" and not q.ok:
		why = "You can't afford it."
	return _act("%s (%d drachmae)" % [text, q.cost], func() -> void: game.household.send(kind, order), why)

static func _nobody_free(game: TerrainGame) -> String:
	return "" if not game.household.unmarried().is_empty() else "No one of your house is free to marry."

static func _town(game: TerrainGame, s: Settlement) -> Array:
	var house := game.household
	var home := house.home()
	var out := []
	if s == home:
		out.append(_event(game, "feast", "Hold a public feast"))
		out.append(_event(game, "festival", "Sponsor a festival"))
		out.append(_act("Stand for office...", func() -> void: game.hud.show_screen(Screens.HOLDINGS)))
		out.append(_act("Lobby or propose a motion...", _orders(game, {})))
	if s in house.building_places():
		out.append(_act("Build here...", _orders(game, {"kind": "build", "place": s})))
	if s != home:
		var spare := house.sellers_include(s)
		out.append(_act("Buy goods from here...", _orders(game, {"kind": "buy", "good": spare, "seller": s}),
			"" if spare != "" else "They have nothing to spare, or will not trade."))
		var ruled := "" if s.type >= Config.TOWN_TYPE else "Only towns and cities have rulers to deal with."
		out.append(_act("Send a gift to the ruler...", _orders(game, {"kind": "gift",
			"gift_to": {"to": s, "house": -1}}), ruled))
		out.append(_act("Seek a marriage here...", _marry(game, null, s), ruled if ruled != "" else _nobody_free(game)))
		var own := s.overlord == home or s.suzerain == home
		var no_war := "It already answers to your city." if own else \
			("" if not game.war.march_problem(home, s) else "There is no way there.")
		out.append(_act("Raid with your retinue...", _orders(game, {"war_target": s, "war_force": [War.HOUSE, 1.0],
			"war_aim": "raid"}), no_war if no_war != "" else ("" if house.retinue_free() >= 10 else "Raise a retinue first.")))
		out.append(_act("March the city's army on it...", _orders(game, {"war_target": s,
			"war_force": [War.CITY, 0.5], "war_aim": "subdue"}), no_war if no_war != "" else
			("" if house.commands_city() else "Only the strategos or head of the city may.")))
	return out

static func _house(game: TerrainGame, family: Family) -> Array:
	var house := game.household
	var out := []
	if family == game.family:
		out.append(_act("Arrange a marriage...", _marry(game), _nobody_free(game)))
		out.append(_event(game, "feast", "Hold a public feast"))
		out.append(_act("Stand for office...", func() -> void: game.hud.show_screen(Screens.HOLDINGS)))
		var cost := 25 * War.RETINUE_PRICE
		out.append(_act("Raise 25 retainers (%d drachmae)" % cost, func() -> void: house.raise_retinue(25),
			"" if house.treasury >= cost and house.retinue + 25 <= War.RETINUE_MAX else "You can't afford more, or have the most allowed."))
		return out
	var i := game.families.find(family)
	if i >= 0:
		out.append(_event(game, "banquet", "Invite them to a banquet", i))
		out.append(_act("Send them a gift...", _orders(game, {"kind": "gift", "gift_to": {"to": house.home(), "house": i}})))
	out.append(_act("Seek a marriage with them...", _marry(game, null, family), _nobody_free(game)))
	if family.home != house.home():
		out.append(_act("Show their city", func() -> void: game.hud.show_page(family.home)))
	return out

static func _person(game: TerrainGame, person: Person, family: Family) -> Array:
	var house := game.household
	var out := []
	if family != game.family:
		out.append(_act("Propose a match with your house...", _marry(game, null, family),
			"They are already married." if person.spouse != null or person == family.partner else _nobody_free(game)))
		out.append_array(_house(game, family).filter(func(a: Dictionary) -> bool:
			return "marriage" not in a.text))
		return out
	var free := person in house.unmarried()
	out.append(_act("Arrange a marriage...", _marry(game, person), "" if free else
		("Already married." if person.spouse != null or person == family.partner or person == family.head else "Not yet of age, or not free to marry.")))
	out.append(_act("Stand for office...", func() -> void: game.hud.show_screen(Screens.HOLDINGS, {"candidate": person}),
		"" if person in house.candidates() else "Too young, or already busy."))
	if person in family.children:
		out.append(_act("Name as heir", func() -> void:
			house.heir = person.name
			house.note("%s is named heir." % person.name), "Already your heir." if house.heir == person.name else ""))
	return out

static func _ruler(game: TerrainGame, city: Settlement) -> Array:
	var out := []
	var home := city == game.household.home()
	if not home:
		out.append(_act("Send a gift...", _orders(game, {"kind": "gift", "gift_to": {"to": city, "house": -1}})))
		out.append(_act("Seek a marriage into their family...", _marry(game, null, city), _nobody_free(game)))
	out.append(_act("Show their city", func() -> void: game.hud.show_page(city)))
	return out

static func _cult(game: TerrainGame, cult: String) -> Array:
	var city := game.household.home()
	var ours := city.religion == cult
	var out := []
	var festival := _event(game, "festival", "Sponsor a festival in its honour")
	if not ours:
		festival.ok = false
		festival.why = "%s does not keep this cult." % city.title
	out.append(festival)
	out.append(_act("Stand for its priesthood...", func() -> void:
		game.hud.show_screen(Screens.HOLDINGS, {"office": Offices.PRIEST}),
		"" if ours and Religion.priesthood(cult) != "" and Offices.PRIEST in Offices.open_in(city)
		else "Your city has no priesthood of this cult to stand for."))
	return out
