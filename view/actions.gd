class_name Actions
extends RefCounted
## Everything your house can do with a town, house, person or cult. The
## right-click menu and the Actions box on each page both come from here.
## Each entry is {text, ok, why, run}.

## Everything that can be done with a subject.
static func of(game: TerrainGame, subject: Variant) -> Array:
	if game.household == null or game.family == null:
		return []
	if subject is Settlement:
		return _town(game, subject)
	if subject is Family:
		return _house(game, subject)
	if subject is Array and subject.size() == 2 and subject[0] is Person:
		return _person(game, subject[0], subject[1])
	if subject is Dictionary and subject.has("army"):
		return _army(game, int(subject.army))
	if subject is Dictionary and subject.has("orders"):
		return _field(game, subject)
	if subject is Dictionary and subject.has("fort"):
		return _fort(game, int(subject.fort))
	if subject is Dictionary and subject.has("faith"):
		return _cult(game, subject.faith)
	if subject is Dictionary and subject.has("temple"):
		return _cult(game, subject.temple.cult)
	if subject is Dictionary and subject.has("person"):
		return _ruler(game, subject.city)
	if subject is Dictionary and subject.has("institution"):
		return _body(game, subject.institution, subject.city)
	return []

## What your house can do with a body of your own city.
static func _body(game: TerrainGame, id: String, city: Settlement) -> Array:
	if city != game.family.home:
		return []
	var ties := game.institutions
	var out := []
	for kind: String in Institutions.FAVOURS:
		var what: Array = Institutions.FAVOURS[kind]
		var price := " (%d drachmae)" % what[1] if what[1] > 0 else ""
		var favour := _act(what[0] + price, func() -> void: ties.do_favour(id, kind), ties.favour_problem(id, kind))
		favour.tip = "Earns their regard. Can be done once every %d weeks." % Institutions.REST
		out.append(favour)
	var gives: String = Institutions.GIVES[Institutions.body(id).gives]
	out.append(_act("Call in what they owe. " + gives, func() -> void: ties.call_in(id), ties.call_problem(id)))
	return out

## The same list as a panel of buttons, or null if there is nothing to do.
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
		button.tooltip_text = action.why if action.why != "" else str(action.get("tip", Tips.for_action(action.text)))
		Shame.mark(game, button, action.get("deeds", []))
		button.pressed.connect(func() -> void:
			action.run.call()
			after.call_deferred())
		if not action.get("stepper", false):
			column.add_child(button)
			continue
		var row := HBoxContainer.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		row.add_child(stepper(game, func() -> void: button.text = retainer_words(game)))
		column.add_child(row)
	return panel

## Heading for a subject's menu.
static func title(game: TerrainGame, subject: Variant) -> String:
	if subject is Dictionary and subject.has("fort"):
		return game.war.fort(int(subject.fort)).get("name", "Fort")
	if subject is Dictionary and (subject.has("army") or subject.has("orders")):
		var army := game.war.find(int(subject.get("army", subject.get("orders", -1))))
		return "Army" if army.is_empty() else "Army of %s (%d)" % [game.war.town(army.home).title, army.men]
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

## Makes one menu entry; a reason in "why" greys it out.
static func _act(text: String, run: Callable, why := "") -> Dictionary:
	return {"text": text, "ok": why == "", "why": why, "run": run}

## An entry that would lower your honour by these deeds (see Shame).
static func _dark(entry: Dictionary, deeds: Array) -> Dictionary:
	entry.deeds = deeds
	return entry

## Opens the Orders screen with its lists already set.
static func _orders(game: TerrainGame, want: Dictionary) -> Callable:
	return func() -> void: game.hud.show_orders(want)

## A callable that opens the marriage search.
static func _marry(game: TerrainGame, person: Person = null, only: Variant = null) -> Callable:
	return func() -> void: game.hud.find_match(person, only)

## Menu entry for holding a feast, banquet or festival.
static func _event(game: TerrainGame, kind: String, text: String, guest := -1) -> Dictionary:
	var order := {"to": game.household.home(), "house": guest}
	var q := game.household.quote(kind, order)
	var why: String = q.why
	if why == "" and not q.ok:
		why = "You can't afford it."
	var words := "%s (%d drachmae)" % [text, q.cost]
	var entry := _act(words, func() -> void:
		var what: String = game.household.describe(kind, order)
		game.hud.confirm(Events.KINDS[kind].name, "Arrange %s?\nIt costs %d drachmae and takes %s." % [
			what, q.cost, Words.days(ceili(q.days + q.work))], "feast", "Yes, arrange it",
			func() -> void: game.household.send(kind, order)), why)
	entry.tip = "%s Can be held once every %d weeks." % [Tips.for_action(text), Events.KINDS[kind].wait]
	return entry

## Menu entry that opens the raise-army window.
static func _raise(game: TerrainGame, text: String, preset := {}, why := "") -> Dictionary:
	return _act(text, func() -> void: ArmyWindows.raise(game, preset), why)

## A callable that asks to make someone heir.
static func _heir(game: TerrainGame, person: Person) -> Callable:
	return func() -> void:
		game.hud.confirm("Name an heir", "Name %s heir of your house?" % person.name, person, "Name them heir",
			func() -> void:
				game.household.heir = person.name
				game.household.note("%s is named heir." % person.name))

## Entries for an army.
static func _army(game: TerrainGame, id: int) -> Array:
	var war := game.war
	var army := war.find(id)
	if army.is_empty():
		return []
	var out := [_act("Details...", func() -> void: ArmyWindows.army(game, war.find(id)))]
	if not war.is_mine(army):
		out.append(_raise(game, "Raise an army to destroy it...", {"aim": "destroy"}))
		return out
	var why := "" if war.commandable(army) and army.phase != "return" else \
		("It is already on its way home." if army.phase == "return" else "It does not answer to you.")
	out.append(_act("Select, to give orders", func() -> void: game.hud.select_army(id), why))
	if army.command == "semi":
		out.append(_act("Add a leg to its orders...", func() -> void: ArmyWindows.leg(game, war.find(id)), why))
	out.append(_act("Call others to join it...", func() -> void: ArmyWindows.summons(game, war.find(id)), why))
	out.append(_act("Halt", func() -> void: ArmyWindows.send(game, war.find(id), {"kind": "hold"}), why))
	out.append(_act("Return home", func() -> void: ArmyWindows.send(game, war.find(id), {"kind": "return"}), why))
	if army.phase == "siege" and why == "":
		var day := game.clock.day()
		out.append(_act("Assault the walls",
			func() -> void: Battles.storm(war, war.find(id), game.clock.day()), Siege.storm_problem(war, army, day)))
		out.append(_act("Name your terms...", func() -> void: TermsWindow.propose(game, war.find(id)),
			"" if day >= army.get("terms_after", 0.0) else "They refused not long ago: ask again in %s." % Words.days(ceili(army.get("terms_after", 0.0) - day))))
	if why == "" and army.phase == "hold":
		out.append(_act("Stop foraging" if army.get("forage", false) else "Forage the country here",
			func() -> void: war.find(id).forage = not war.find(id).get("forage", false)))
	out.append(_disband(game, id))
	return out

## Menu entry that stands one of your armies down.
static func _disband(game: TerrainGame, id: int) -> Dictionary:
	var army := game.war.find(id)
	var cannot := "It is in the middle of a battle." if army.phase == "battle" else \
		("It is already going home to disband." if army.get("stand_down", false) else "")
	return _act("Disband the army", func() -> void:
		var force := game.war.find(id)
		if force.is_empty():
			return
		var home_now := game.war.is_home(force, game.clock.day())
		game.hud.confirm("Disband the army", "Stand down these %d men? %s" % [force.men,
				"They go back to their fields at once." if home_now
				else "They march home first and break up there."], "war", "Yes, disband",
			func() -> void:
				var still := game.war.find(id)
				if not still.is_empty():
					game.war.stand_down(still, game.clock.day())), cannot)

## Entries for a fort.
static func _fort(game: TerrainGame, id: int) -> Array:
	var f := game.war.fort(id)
	if f.is_empty():
		return []
	return [_act("Details...", func() -> void: ArmyWindows.fort(game, id)),
		_raise(game, "Raise an army to muster here...",
			{"muster": {"at": f.at.duplicate(), "town": -1}}, "" if f.built else "It is still being built."),
		_act("Pull it down", func() -> void:
			game.war.demolish(id)
			game.hud.redraw())]

## Orders for the chosen army about whatever was right-clicked.
static func _field(game: TerrainGame, spot: Dictionary) -> Array:
	var war := game.war
	var id := int(spot.orders)
	var army := war.find(id)
	if army.is_empty():
		return []
	var why := "It is already on its way home." if army.phase == "return" else ""
	var give := func(text: String, objective: Dictionary) -> Dictionary:
		var run := func() -> void: ArmyWindows.send(game, war.find(id), objective)
		var deeds: Array = []
		if int(objective.get("town", -1)) >= 0:
			deeds = game.repute.march_deeds(war.town(army.home), war.town(objective.town), objective.kind)
		if Shame.loss(game, deeds) <= 0.005 or war.town(army.home) != game.family.home:
			return _act(text, run, why)
		return _dark(_act(text, func() -> void:
			game.hud.confirm(text, "%s?%s" % [text, Shame.warning(game, deeds)], "war", "Give the order", run),
			why), deeds)
	var out := []
	var s: Settlement = spot.town
	if int(spot.enemy) >= 0:
		out.append(give.call("Hunt down that army", {"kind": "destroy", "army": int(spot.enemy)}))
	if s != null:
		var town := game.settlements.find(s)
		var home := war.town(army.home)
		out.append(give.call("March to %s" % s.title, {"kind": "move", "town": town}))
		if s != home and s.suzerain != home and s.overlord != home:
			for deed: Array in [["Assault %s" % s.title, "take"], ["Pillage its country", "pillage"]]:
				var guess := Battles.expected(war, int(army.men), home, s, deed[1])
				var entry: Dictionary = give.call("%s (loot about %s dr.)" % [deed[0], Settlement.commas(int(guess.coin))],
					{"kind": deed[1], "town": town})
				if not game.scouting.knows(s):
					entry.text = "%s (unscouted)" % deed[0]
				elif why == "":
					entry.tip = "If all goes well: %s." % Battles.expected_words(guess)
				out.append(_dark(entry, game.repute.march_deeds(home, s, deed[1])))
			if home.harbour and s.harbour and home == game.family.home:
				for deed: Array in [["Storm %s from the sea" % s.title, "take"], ["Raid %s from the sea" % s.title, "raid"]]:
					var trip: Dictionary = give.call(deed[0], {"kind": deed[1], "town": town, "sea": true})
					var cannot := "" if int(army.get("ships", 0)) > 0 else war.sea_problem(home, s, int(army.men))
					if cannot != "" and why == "":
						trip.ok = false
						trip.why = cannot
					out.append(_dark(trip, game.repute.march_deeds(home, s, deed[1])))
		out.append(give.call("Defend %s" % s.title, {"kind": "defend", "town": town}))
	else:
		out.append(give.call("March here", {"kind": "move", "at": spot.at}))
	out.append(give.call("Halt", {"kind": "hold"}))
	out.append(give.call("Return home", {"kind": "return"}))
	out.append(_act("About this army...", func() -> void: ArmyWindows.army(game, war.find(id))))
	out.append(_act("Let the army go", func() -> void: game.hud.select_army(-1)))
	out.append(_disband(game, id))
	return out

## Why no marriage can be arranged, or "".
static func _nobody_free(game: TerrainGame) -> String:
	return "" if not game.household.unmarried().is_empty() else "No one of your house is free to marry."

## Entries for a town.
static func _town(game: TerrainGame, s: Settlement) -> Array:
	var house := game.household
	var home := house.home()
	var out := []
	if s == home:
		var closed := game.nature.gates_shut(s)
		for men: int in Armoury.LOTS:
			out.append(_act(Armoury.words(game, men, true),
				func() -> void: Armoury.buy(game, men, true), Armoury.problem(game, men, true)))
			out.append(_act(Armoury.words(game, men, false),
				func() -> void: Armoury.buy(game, men, false), Armoury.problem(game, men, false)))
		if not Siege.besiegers(game.war, s).is_empty():
			out.append(_act("The siege...", func() -> void: SiegeWindow.open(game)))
		out.append(_act("Lay in a year's grain for your family (%d drachmae)" % Larder.lay_in_cost(game),
			func() -> void: Larder.lay_in(game), Larder.lay_in_problem(game)))
		out.append(_act("Open the gates to traders" if closed else "Shut the gates against sickness",
			func() -> void: game.nature.set_gates(s, not closed),
			"" if house.commands_city() else "Only the city's leader or general may order it."))
	elif s.type >= 2:
		var path_problem := game.works.road_problem(s)
		out.append(_act("Build a road here", func() -> void: game.works.build_road(s), path_problem))
	elif s.overlord == null and s.suzerain == null:
		out.append(_act("Found a colony here (%d drachmae)" % Works.COLONY_PRICE,
			func() -> void:
				if game.works.send_colony(home, s, true):
					house.note("Settlers set out for %s." % s.title, true, "city"),
			game.works.colony_problem(home, s) if house.commands_city() and house.treasury >= Works.COLONY_PRICE
				else ("It costs %d drachmae." % Works.COLONY_PRICE if house.commands_city()
				else "Only the city's leader or general may order it.")))
	var mine := house.commands_city()
	var only := "" if mine else "Only the city's leader or general may order it."
	if (s == home or s.overlord == home) and not s.walled.is_empty():
		for kind: String in Siege.WORKS:
			if kind in s.defences:
				continue
			var work: Dictionary = Siege.WORKS[kind]
			var no_work: String = only
			if Walls._building(s, kind):
				no_work = "Work is already under way."
			elif no_work == "" and home.goods.get(Goods.MONEY, 0.0) < work.price:
				no_work = "The city does not have %d drachmae." % work.price
			out.append(_act("Raise %s (%d drachmae of the city's)" % [work.name, work.price], func() -> void:
				home.goods[Goods.MONEY] -= work.price
				Walls.begin(s, kind, game.clock.week)
				house.note("Work starts on %s at %s." % [work.name, s.title], true, "city"), no_work))
	if s.deme_of == home:
		out.append(_act("Let them choose their own head" if s.deme_appointed else "Appoint its head from " + home.title,
			func() -> void: Demes.set_appointed(game, s, not s.deme_appointed), only))
	elif s != home and (s.overlord == home or s.suzerain == home) and s.type >= 2:
		var no_deme := Demes.problem(game, home, s)
		out.append(_act("Make it a deme of " + home.title, func() -> void:
			game.hud.confirm("A new deme", "Take %s into %s? It will share your assembly, send no tribute and never be able to break away." % [
				s.title, home.title], "council", "Make it so", func() -> void:
					Demes.make(game, home, s, false)
					game._zones_dirty = true),
			no_deme if no_deme != "" else only))
	if WarStory.SITES.has(s.title) and Scenario.active():
		var story := game.war_story
		var held := story.holder(s)
		if held == null:
			var no_fort := story.fortify_problem(s, home)
			if no_fort == "" and house.treasury < WarStory.FORT_COST:
				no_fort = "It costs %d drachmae." % WarStory.FORT_COST
			out.append(_act("Fortify it against the enemy (%d drachmae)" % WarStory.FORT_COST, func() -> void:
				if story.fortify(s, home):
					house._spend(-WarStory.FORT_COST, "fortifying " + s.title),
				no_fort if no_fort != "" else only))
		elif held == game.leagues.nation(home):
			out.append(_act("Give up the fort", func() -> void: story.abandon(s.title, "has been given up"), only))
	if s == home and home.class_system == ClassSystems.SPARTAN:
		var no_free := game.war_story.free_problem(home)
		out.append(_act("Free %d helots to serve as hoplites" % WarStory.FREED,
			func() -> void: game.war_story.free_helots(home), no_free if no_free != "" else only))
	if ClassSystems.has_helots(s) and (s == home or s.overlord == home):
		var master: Settlement = s.overlord if s.overlord != null else s
		if master == home:
			out.append(_act("Stop calling up helots" if home.helot_arms > 0 else "Call up helots to war",
				func() -> void: home.helot_arms = 0 if home.helot_arms > 0 else 1,
				"A treaty holds this law in place." if Laws.locked(home, "helots") else only))
			if home.helot_arms < 2 and home.class_system == ClassSystems.SPARTAN:
				out.append(_act("Propose arming helots as light infantry",
					func() -> void: Politics.propose(house, "helot_arms"), Politics.why_not_propose(house)))
	if s == home:
		out.append_array(_walking_away(game, home, only))
		var cults: Array = home.breakdown("religion").keys()
		cults.sort_custom(func(a: String, b: String) -> bool:
			return home.breakdown("religion")[a] > home.breakdown("religion")[b])
		cults.erase(home.religion)
		cults.push_front(home.religion)
		for cult: String in cults.slice(0, 3):
			if cult not in home.government.get("temples", []):
				out.append(_act("Raise a temple to %s (%d drachmae)" % [cult, Repute.TEMPLE_PRICE],
					func() -> void: game.repute.build_temple(cult), game.repute.temple_problem(cult)))
		out.append(_event(game, "feast", "Hold a public feast"))
		out.append(_event(game, "festival", "Sponsor a festival"))
		out.append(_act("Stand for office...", func() -> void: game.hud.show_screen(Screens.HOLDINGS)))
		out.append(_act("Lobby or propose a motion...", _orders(game, {})))
		out.append(_raise(game, "Raise an army..."))
		if s.coastal:
			out.append(_act("Build %d warships (%d drachmae, %s)" % [Fleets.BATCH, Fleets.BATCH * Fleets.SHIP_PRICE,
				Words.days(int(Fleets.BUILD_DAYS))],
				func() -> void: game.fleets.build(game.clock.day()), game.fleets.build_problem()))
	if s in house.building_places():
		out.append(_act("Build here...", _orders(game, {"kind": "build", "place": s})))
	if s != home:
		if not game.scouting.knows(s):
			out.append(_act("Send scouts (%d drachmae)" % Scouting.COST,
				func() -> void: game.scouting.send(s), game.scouting.problem(s)))
		var spare := house.sellers_include(s)
		out.append(_act("Buy goods from here...", _orders(game, {"kind": "buy", "good": spare, "seller": s}),
			"" if spare != "" else "They have nothing to spare, or will not trade."))
		var ruled := "" if s.type >= Config.TOWN_TYPE else "Only towns and cities have rulers to deal with."
		out.append(_act("Send a gift to the ruler...", _orders(game, {"kind": "gift",
			"gift_to": {"to": s, "house": -1}}), ruled))
		out.append(_act("Seek a marriage here...", _marry(game, null, s), ruled if ruled != "" else _nobody_free(game)))
		if s in Alliances.of(game, home):
			var broken: Array = [["alliance", game.repute.key(s)]]
			out.append(_dark(_act("Break the alliance", func() -> void:
				game.hud.confirm("Break the alliance", "End your city's alliance with %s?%s" % [s.title,
						Shame.warning(game, broken)], "war",
					"Yes, end it", func() -> void:
						game.repute.deed(home, "alliance", s)
						Alliances.leave(game, home, s)
						s.government.regard = maxf(s.government.get("regard", 0.0) - Alliances.BETRAYAL, -100.0)),
				"" if game.household.commands_city() else "Only the city's leader or general can."), broken))
		elif s.type >= Config.TOWN_TYPE:
			out.append(_act("Demand they expel a cursed house...", func() -> void:
				game.hud.confirm("A curse on their house", "Tell %s to drive out a house that lies under a curse?\nChance they give way: %d%%. If they refuse, you have grounds against them." % [
					s.title, roundi(game.omens.demand_chance(s) * 100.0)], "order", "Send the demand",
					func() -> void: game.omens.demand(s)), game.omens.demand_problem(s)))
			out.append(_act("Offer an alliance...", func() -> void:
				game.hud.confirm("Offer an alliance", "Send an envoy to %s?\nChance they accept: %d%%." % [
					s.title, roundi(Alliances.chance(game, s) * 100.0)], "war", "Send the envoy",
					func() -> void:
						var days := Alliances.offer(game, s, game.clock.day())
						game.household.note("An envoy rides to %s; an answer is due in %s." % [s.title, Words.days(ceili(days))])),
				Alliances.problem(game, s)))
		var there := game.settlements.find(s)
		if s.coastal and s.suzerain != home and s.overlord != home:
			var ships: Array = game.fleets.mine()
			out.append(_act("Blockade it with your fleet", func() -> void:
				game.fleets.order(ships[0], "blockade", game.clock.day(), there),
				"" if not ships.is_empty() else "You have no warships."))
		var here := game.settlements.find(home)
		if s.type >= Config.TOWN_TYPE and not Peace.at_war(game.war, here, there):
			var wrong := game.dispatches.declare_problem(home, s)
			if wrong == "" and not house.commands_city():
				wrong = "Only the city's leader or general can."
			out.append(_act("Declare war...", func() -> void:
				var capital := game.leagues.nation(s)
				game.hud.confirm("Declare war", "Send a herald to %s to declare war? Its friends will be called on." \
					% capital.title, "war", "Send the herald",
					func() -> void: game.dispatches.declare(home, s, game.clock.day())), wrong))
		if Peace.at_war(game.war, here, there) and s.type >= Config.TOWN_TYPE:
			out.append(_act("Make peace...", func() -> void: WarTalk.peace(game, there),
				"" if house.commands_city() else "Only the city's leader or general can."))
		var own := s.overlord == home or s.suzerain == home
		var no_war := "It already answers to your city." if own else \
			("" if not game.war.march_problem(home, s) else "There is no way there.")
		if own:
			out.append(_raise(game, "Raise an army to defend it...", {"aim": "defend", "target": s}))
		else:
			out.append(_raise(game, "Raise an army against it...", {"target": s}, no_war))
	return out

## Leaving a war or a league, or for a vassal going over to its lord's enemy.
static func _walking_away(game: TerrainGame, home: Settlement, only: String) -> Array:
	var out := []
	var quits: Array = [["leave", ""]]
	if Secession.war_problem(game, home) == "":
		out.append(_dark(_act("Leave the war...", func() -> void:
			game.hud.confirm("Leave the war", "Take %s out of the war? Those left fighting will not forget it." \
				% home.title + Shame.warning(game, quits), "war", "Leave",
				func() -> void: Secession.leave_war(game, home)), only), quits))
	if not Secession.leagues_to_leave(game, home).is_empty():
		out.append(_dark(_act("Leave the league...", func() -> void:
			game.hud.confirm("Leave the league", "Take %s out of every league it does not lead?" % home.title
					+ Shame.warning(game, quits),
				"council", "Leave", func() -> void: Secession.leave_league(game, home)), only), quits))
	var foes := Secession.enemies_of_lord(game, home)
	if not foes.is_empty():
		var can := foes.any(func(f: Settlement) -> bool: return Secession.defect_problem(game, home, f) == "")
		out.append(_act("Go over to your lord's enemy...", func() -> void: defection(game, home),
			only if only != "" or can else Secession.defect_problem(game, home, foes[0])))
	return out

## Opens one window to choose whom a vassal goes over to, and on what terms.
static func defection(game: TerrainGame, home: Settlement) -> void:
	var foes := Secession.enemies_of_lord(game, home)
	var window := EventWindow.new("Go over to the enemy", "war")
	window.key = "defection"
	window.text("Break from your lord and join one of those at war with it. Your city's ruling family will be replaced.")
	var lists: Array[OptionButton] = []
	for choices: Array in [foes.map(func(f: Settlement) -> String: return "Join " + f.title),
			["As its vassal", "As a free city"], ["Rulers from our own city", "Rulers sent from there"]]:
		var list := OptionButton.new()
		list.focus_mode = Control.FOCUS_NONE
		for words: String in choices:
			list.add_item(words)
		lists.append(list)
		window.add(list)
	var betrayal: Array = [["turncoat", game.repute.key(home.suzerain)]]
	var button := window.choice("Break free...", func() -> void:
		var foe: Settlement = foes[lists[0].selected]
		var free := lists[1].selected == 1
		var theirs := lists[2].selected == 1
		var why := Secession.defect_problem(game, home, foe)
		if why != "":
			game.toolbar.say(why)
			return
		game.hud.confirm("Break free", "Go over to %s %s, with rulers %s?%s" % [foe.title,
				"as a free city" if free else "as its vassal", "sent from there" if theirs else "from our own city",
				Shame.warning(game, betrayal)],
			"war", "Break free", func() -> void: Secession.defect(game, home, foe, free, theirs)))
	Shame.mark(game, button, betrayal)
	window.choice("Cancel", Callable())
	game.hud.popup(window)

## Entries for a house.
static func _house(game: TerrainGame, family: Family) -> Array:
	var house := game.household
	var out := []
	if family == game.family:
		out.append(_act("Arrange a marriage...", _marry(game), _nobody_free(game)))
		out.append(_event(game, "feast", "Hold a public feast"))
		out.append(_act("Stand for office...", func() -> void: game.hud.show_screen(Screens.HOLDINGS)))
		out.append(_raise(game, "Raise an army..."))
		var more := _act(retainer_words(game), func() -> void: retainers(game),
			"" if most_retainers(game) > 0 else "You can't afford more, or have the most allowed.")
		more.stepper = true
		out.append(more)
		out.append(_act("Retainers' arms: %s..." % house.retinue_type.get_slice(" ", 0).to_lower(),
			func() -> void: retainer_kind(game)))
		out.append(_act("Lay in arms for your house (100 men)", func() -> void: Armoury.stock_house(game, 100),
			Armoury.stock_problem(game, 100)))
		return out
	var i := game.families.find(family)
	if i >= 0:
		out.append(_event(game, "banquet", "Invite them to a banquet", i))
		out.append(_act("Send them a gift...", _orders(game, {"kind": "gift", "gift_to": {"to": house.home(), "house": i}})))
		for scheme: Array in [["slander", "Spread stories about them", Intrigue.SLANDER_COST],
				["bribe", "Buy votes against them", Intrigue.BRIBE_COST]]:
			out.append(_act("%s (%d drachmae)" % [scheme[1], scheme[2]], func() -> void: Intrigue.scheme(game, i, scheme[0]),
				"" if house.treasury >= scheme[2] else "You can't afford it."))
	out.append(_act("Seek a marriage with them...", _marry(game, null, family), _nobody_free(game)))
	if family.home != house.home():
		out.append(_act("Show their city", func() -> void: game.hud.show_page(family.home)))
	return out

const STEP := 25  ## retainers added or taken by one press of + or -

## Most retainers you can raise and pay for now.
static func most_retainers(game: TerrainGame) -> int:
	return mini(War.RETINUE_MAX - game.household.retinue, int(game.household.treasury / game.household.retinue_price()))

## The number the stepper is set to, kept within what you can do.
static func retainer_count(game: TerrainGame) -> int:
	return clampi(game.hud.retainers, 0, maxi(most_retainers(game), 0))

## Button text for raising retainers.
static func retainer_words(game: TerrainGame) -> String:
	var men := retainer_count(game)
	return "Raise %d retainers (%d drachmae)" % [men, men * game.household.retinue_price()]

## [-] [+] beside a button; "changed" is called so it can reword itself.
static func stepper(game: TerrainGame, changed: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	for way: int in [-1, 1]:
		var button := Button.new()
		button.text = " - " if way < 0 else " + "
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = "%d %s" % [STEP, "fewer" if way < 0 else "more"]
		button.pressed.connect(func() -> void:
			var most := maxi(most_retainers(game), 0)
			var now := retainer_count(game)
			if way > 0:
				game.hud.retainers = mini((now / STEP + 1) * STEP, most)
			else:
				game.hud.retainers = maxi((ceili(now / float(STEP)) - 1) * STEP, mini(STEP, most))
			changed.call())
		row.add_child(button)
	return row

## Opens the raise-retainers window.
static func retainers(game: TerrainGame) -> void:
	var window := EventWindow.new("Raise retainers", "war")
	window.key = "retainers"
	var words := window.text("")
	var say := func() -> void:
		var men := retainer_count(game)
		words.text = "Arm %d more men for your house?\nIt costs %d drachmae now and %d a week after." % [
			men, men * game.household.retinue_price(), ceili(men * game.household.retinue_upkeep())]
	var kinds := OptionButton.new()
	kinds.focus_mode = Control.FOCUS_NONE
	for kind: String in Units.RETAINERS:
		kinds.add_item(kind)
		kinds.set_item_tooltip(kinds.item_count - 1, Units.words(kind))
	kinds.select(Units.RETAINERS.keys().find(game.household.retinue_type))
	kinds.item_selected.connect(func(n: int) -> void:
		var kind: String = Units.RETAINERS.keys()[n]
		var why := game.household.retype_problem(kind)
		if why == "":
			game.household.retype(kind)
		else:
			game.toolbar.say(why)
		kinds.select(Units.RETAINERS.keys().find(game.household.retinue_type))
		say.call())
	window.add(kinds)
	window.add(stepper(game, say))
	say.call()
	window.choice("Arm them", func() -> void:
		game.household.raise_retinue(retainer_count(game))
		game.hud.screens.refresh())
	window.choice("Cancel", Callable())
	game.hud.popup(window)

## Opens a window to choose how all your retainers are armed.
static func retainer_kind(game: TerrainGame) -> void:
	var house := game.household
	var window := EventWindow.new("Retainers' arms", "war")
	window.key = "retainer_kind"
	window.text("You keep %d %s. How should they be armed? Hover over a choice for its figures." % [
		house.retinue, house.retinue_type.to_lower()])
	for kind: String in Units.RETAINERS:
		var row: Array = Units.RETAINERS[kind]
		var button := window.choice("%s: %d drachmae a man, %.2f a week%s" % [kind, row[0], row[1],
			"" if house.retype_cost(kind) == 0 else " (re-arming costs %d)" % house.retype_cost(kind)], func() -> void:
				house.retype(kind)
				game.hud.screens.refresh(), house.retype_problem(kind))
		if house.retype_problem(kind) == "":
			button.tooltip_text = Units.words(kind)
	window.choice("Close", Callable())
	game.hud.popup(window)

## Entries for a person.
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
		out.append(_act("Name as heir", _heir(game, person), "Already your heir." if house.heir == person.name else ""))
	return out

## Entries for a town's ruler.
static func _ruler(game: TerrainGame, city: Settlement) -> Array:
	var out := []
	var home := city == game.household.home()
	if not home:
		out.append(_act("Send a gift...", _orders(game, {"kind": "gift", "gift_to": {"to": city, "house": -1}})))
		out.append(_act("Seek a marriage into their family...", _marry(game, null, city), _nobody_free(game)))
	out.append(_act("Show their city", func() -> void: game.hud.show_page(city)))
	return out

## Entries for a religious cult.
static func _cult(game: TerrainGame, cult: String) -> Array:
	var city := game.household.home()
	var ours := city.religion == cult
	var out := []
	out.append(_act(Omens.boon_words(cult), func() -> void: game.omens.ask(cult), game.omens.boon_problem(cult)))
	for gift: int in Repute.GIFTS:
		out.append(_act("Give %d drachmae to the temple of %s" % [gift, cult],
			func() -> void: game.repute.give(cult, gift), game.repute.gift_problem(gift)))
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
