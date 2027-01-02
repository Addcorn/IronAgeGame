class_name ArmyWindows
extends RefCounted
## The windows for raising an army and giving it orders, built on EventWindow.

## What each way of commanding means.
const HOW := {
	"auto": "Give it an aim. It sees to it and comes home by itself. New orders go by rider.",
	"semi": "You give it legs: where to go, how long to wait, what to do there. It does no more than that. Orders go by rider.",
	"manual": "One of your house leads it. It goes where you point, at once, and does nothing unasked.",
}
## Aims offered for an army left to itself: label and code.
const AIMS := [["Take a town", "take"], ["Pillage its country", "pillage"], ["Defend a place", "defend"],
	["Destroy an army", "destroy"]]
## Choices of how much of the city's strength to take.
const SHARES := [["None", 0.0], ["A quarter", 0.25], ["Half", 0.5], ["All", 1.0]]

# ---------- Raising ----------

## preset may hold aim and target (a town), from "attack" or "defend" on a menu.
static func raise(game: TerrainGame, preset := {}) -> EventWindow:
	var home := game.household.home()
	var aimed: Settlement = preset.get("target")
	var state := {"command": "auto", "leader": 0, "city": 2 if game.household.commands_city() else 0,
		"house": 1, "muster": preset.get("muster", {"at": [home.pos.x, home.pos.y], "town": game.settlements.find(home)}),
		"aim": preset.get("aim", "take" if game.household.commands_city() else "pillage"),
		"target": aimed, "army": -1, "allies": {}, "sea": false}
	var w := EventWindow.new("Raise an army", "war")
	w.key = "%s %s %s" % [state.aim, "" if aimed == null else aimed.title, state.muster.at]
	_fill_raise(game, w, state)
	return game.hud.popup(w)

## Nearby towns to choose from.
static func _towns(game: TerrainGame, from: Settlement, keep: Settlement) -> Array:
	var near: Array = game.towns().filter(func(s: Settlement) -> bool:
		return s.type >= 2 and Household._km(Vector2(s.pos), Vector2(from.pos)) < 120.0)
	near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(from.pos) < b.pos.distance_squared_to(from.pos))
	near = near.slice(0, 30)
	if keep != null and keep not in near:
		near.append(keep)
	return near

## A count in brief: 850, 4.2k or 41k.
static func _short(n: int) -> String:
	if n < 1000:
		return str(n)
	return "%.1fk" % (n / 1000.0) if n < 10000 else "%dk" % roundi(n / 1000.0)

## A town's name and distance as a list entry.
static func _town_line(s: Settlement, from: Settlement) -> Array:
	return ["%s, %d km" % [s.title, roundi(Household._km(Vector2(s.pos), Vector2(from.pos)))], s]

## Position of a value in a list of options.
static func _index_of(options: Array, value: Variant) -> int:
	for i in options.size():
		if typeof(options[i][1]) == typeof(value) and options[i][1] == value:
			return i
	return 0

## Fills the raise-army window from the choices made so far.
static func _fill_raise(game: TerrainGame, w: EventWindow, state: Dictionary) -> void:
	var war := game.war
	var house := game.household
	var home := house.home()
	var again := func() -> void: _fill_raise.call_deferred(game, w, state)
	w.clear()

	var commands: Array = War.COMMANDS.keys()
	w.option("Command", commands.map(func(k: String) -> Array: return [War.COMMANDS[k], k]),
		commands.find(state.command), func(i: int) -> void:
			state.command = commands[i]
			state.leader = 0
			again.call())
	w.text(HOW[state.command]).add_theme_color_override("font_color", UiTheme.FADED)

	var leaders := war.commanders(state.command == "manual")
	w.option("Led by", leaders.map(func(c: Dictionary) -> Array: return ["%s, %s" % [c.name, c.title], c]),
		state.leader, func(i: int) -> void:
			state.leader = i
			again.call())
	var can := war.available(home)
	if house.commands_city():
		w.option("City's army", SHARES.map(func(s: Array) -> Array:
			return ["%s (%s)" % [s[0], Settlement.commas(int(can * s[1]))], s[1]]), state.city, func(i: int) -> void:
				state.city = i
				again.call())
	else:
		w.text("The city's army (%s) answers only to its strategos or head." % Settlement.commas(can))
	var free := house.retinue_free()
	w.option("Retinue", [["Leave at home", 0], ["Take all %d" % free if free > 0 else "None at home", free]], state.house, func(i: int) -> void:
		state.house = i
		again.call())

	# Where it gathers.
	var places := [["%s (home)" % home.title, {"at": [home.pos.x, home.pos.y], "town": game.settlements.find(home)}]]
	for s: Settlement in _towns(game, home, null).slice(0, 12):
		if s != home:
			places.append([_town_line(s, home)[0], {"at": [s.pos.x, s.pos.y], "town": game.settlements.find(s)}])
	for f: Dictionary in war.forts:
		if f.built:
			var at := war.fort_tile(f)
			places.append(["%s, %d km" % [f.name, roundi(Household._km(Vector2(at), Vector2(home.pos)))],
				{"at": [at.x, at.y], "town": -1}])
	var chosen := -1
	for i in places.size():
		if places[i][1].at == state.muster.at:
			chosen = i
	if chosen < 0:
		var town := int(state.muster.town)
		places.append([game.settlements[town].title if town >= 0 else "A point on the map", state.muster])
		chosen = places.size() - 1
	w.option("Muster at", places, chosen, func(i: int) -> void:
		state.muster = places[i][1]
		again.call())
	var pick := Button.new()
	pick.text = "Pick the muster point on the map..."
	pick.focus_mode = Control.FOCUS_NONE
	pick.pressed.connect(func() -> void:
		game.hud.pick("Click where the army should gather", w, func(tile: Vector2i, town: Settlement) -> void:
			var at: Vector2i = town.pos if town != null else tile
			state.muster = {"at": [at.x, at.y], "town": game.settlements.find(town)}
			again.call()))
	w.add(pick)

	# What it is for.
	var objective := {"kind": "hold"}
	if state.command == "auto":
		w.option("Aim", AIMS.map(func(a: Array) -> Array: return [a[0], a[1]]), _index_of(AIMS, state.aim),
			func(i: int) -> void:
				state.aim = AIMS[i][1]
				state.target = null
				again.call())
		if state.aim == "destroy":
			var foes: Array = war.armies.filter(func(a: Dictionary) -> bool: return not war.is_mine(a))
			if foes.is_empty():
				w.text("There is no other army in the field.")
			else:
				var lines := foes.map(func(a: Dictionary) -> Array:
					return ["%d men of %s" % [a.men, war.town(a.home).title], int(a.id)])
				var at := _index_of(lines, state.army)
				state.army = lines[at][1]
				w.option("Which", lines, at, func(i: int) -> void:
					state.army = lines[i][1]
					again.call())
				objective = {"kind": "destroy", "army": state.army}
		else:
			var towns := _towns(game, home, state.target).filter(func(s: Settlement) -> bool:
				var ours: bool = s == home or s.suzerain == home or s.overlord == home
				return ours if state.aim == "defend" else not ours)
			if not towns.is_empty():
				var lines := towns.map(func(s: Settlement) -> Array:
					var line := _town_line(s, home)
					var men := game.scouting.defenders(s)
					line[0] = "%s: %s people, %s" % [line[0], _short(s.population),
						"strength unknown" if men < 0 else "%s defenders" % _short(men)]
					return line)
				var at := _index_of(lines, state.target)
				state.target = lines[at][1]
				w.option("Against" if state.aim != "defend" else "Place", lines, at, func(i: int) -> void:
					state.target = lines[i][1]
					again.call())
				objective = {"kind": state.aim, "town": game.settlements.find(state.target)}
				if home.harbour and state.target.harbour and state.aim != "defend":
					var by_sea := CheckBox.new()
					by_sea.text = "Go by sea (one warship to %d men)" % War.MEN_PER_SHIP
					by_sea.focus_mode = Control.FOCUS_NONE
					by_sea.button_pressed = state.sea
					by_sea.toggled.connect(func(on: bool) -> void:
						state.sea = on
						again.call())
					w.add(by_sea)
					if state.sea:
						objective.sea = true

	# Who is asked to come.
	var callable := war.callable(int(objective.get("town", -1)))
	if objective.get("sea", false):
		callable = []  # there is no room aboard for friends
	if not callable.is_empty():
		w.text("Call to the muster:")
		var all := Button.new()
		all.text = "Call all"
		all.focus_mode = Control.FOCUS_NONE
		all.pressed.connect(func() -> void:
			for entry: Dictionary in callable:
				state.allies[entry.name] = true
			again.call())
		w.add(all)
		for entry: Dictionary in callable:
			var tick := _summons_box(entry)
			tick.button_pressed = state.allies.get(entry.name, false)
			tick.toggled.connect(func(on: bool) -> void:
				state.allies[entry.name] = on
				again.call())
			w.add(tick)

	var share: float = SHARES[state.city][1] if house.commands_city() else 0.0
	var leader: Dictionary = leaders[clampi(state.leader, 0, leaders.size() - 1)] if not leaders.is_empty() \
		else {"name": "", "title": "", "traits": []}
	var plan := {"command": state.command, "leader": leader.name, "title": leader.title, "traits": leader.traits,
		"city_men": int(can * share), "house_men": free if state.house == 1 else 0, "muster": state.muster,
		"objective": objective, "allies": callable.filter(func(e: Dictionary) -> bool: return state.allies.get(e.name, false))}
	var why := war.raise_problem(plan)
	if why == "" and state.command == "auto" and objective.kind == "hold":
		why = "Choose what it is to do."
	var total: int = plan.city_men + plan.house_men
	var summary := "%s men of your own" % Settlement.commas(total)
	if not plan.allies.is_empty():
		summary += ", and up to %s more asked for" % Settlement.commas(
			plan.allies.reduce(func(sum: int, e: Dictionary) -> int: return sum + int(e.men), 0))
	var wanted: Settlement = state.target
	if wanted != null and state.aim in ["take", "pillage", "raid"] and not game.scouting.knows(wanted):
		w.text("You know little of %s. Send scouts (right-click the town) to learn its strength." % wanted.title)
	elif wanted != null and state.aim in ["take", "pillage"]:
		var guess := Battles.expected(war, total, home, wanted, state.aim)
		if not guess.is_empty():
			summary += ".\nLoot to hope for at %s: %s. Coin is shared: a third to your house, the rest to the city" % [
				wanted.title, Battles.expected_words(guess)]
	w.text(summary + "." + ("" if why == "" else "\n" + why))
	var deeds: Array = [] if state.command == "manual" or home != game.family.home \
		else game.repute.march_deeds(home, wanted, state.aim)
	var raise_it := func() -> void:
		var force := war.raise(plan, game.clock.day())
		if force.is_empty():
			return
		game.hud.show_armies(force)
		if force.command == "semi":
			leg(game, force)
	if Shame.loss(game, deeds) > 0.005:
		Shame.mark(game, w.choice("Raise the army...", func() -> void:
			game.hud.confirm("March against %s" % wanted.title, "Raise the army and send it?%s" % Shame.warning(game, deeds),
				"war", "Send them", func() -> void:
					raise_it.call()
					w.close()), why, true), deeds)
	else:
		w.choice("Raise the army", raise_it, why)
	w.choice("Cancel", Callable())

## A button that stays lit while chosen.
static func _summons_box(entry: Dictionary) -> Button:
	var tick := Button.new()
	tick.toggle_mode = true
	tick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tick.focus_mode = Control.FOCUS_NONE
	var kind: String = {"allies": "ally", "vassals": "vassal", "cities": "city"}[entry.kind]
	tick.text = "%s (%s): %d men, %d%%" % [entry.name, kind, entry.men, roundi(entry.chance * 100.0)]
	tick.clip_text = true
	tick.custom_minimum_size.x = EventWindow.WIDTH - 40.0
	tick.tooltip_text = "%s\nThe rider takes %s to reach them." % [tick.text, Words.days(ceili(entry.days))]
	return tick

# ---------- Forts ----------

## Asks for a spot on the map, then confirms the building of a fort there.
static func build_fort(game: TerrainGame) -> void:
	game.hud.pick("Click where the fort should stand", null, func(tile: Vector2i, _town: Settlement) -> void:
		var why := game.war.fort_problem(tile)
		var w := EventWindow.new("Build a fort", "war")
		w.kind = "fort"
		w.key = "new"
		if why == "":
			w.text("Build the %s?\nIt costs %d drachmae and takes %s. Armies and allies can muster there." % [
				game.war.fort_name(tile).replace("Fort", "fort"), War.FORT_COST, Words.days(int(War.FORT_DAYS))])
		else:
			w.text(why)
		w.choice("Build it", func() -> void:
			game.war.build_fort(tile, game.clock.day())
			game.hud.redraw(), why)
		w.choice("Pick another spot", func() -> void: build_fort(game))
		w.choice("Cancel", Callable())
		game.hud.popup(w))

## Opens the window for a fort.
static func fort(game: TerrainGame, id: int) -> void:
	var f := game.war.fort(id)
	if f.is_empty():
		return
	var w := EventWindow.new(f.name, "war")
	w.kind = "fort"
	w.key = str(id)
	w.text("Ready. A place for your armies and allies to gather." if f.built
		else "Being built: %s to go." % Words.days(maxi(ceili(f.ready - game.clock.day()), 0)))
	if f.built:
		w.choice("Muster an army here...", func() -> void: muster_at(game, id))
	w.choice("Pull it down", func() -> void:
		game.war.demolish(id)
		game.hud.redraw())
	w.choice("Close", Callable())
	game.hud.popup(w)

## Opens the raise-army window with the muster set to a fort.
static func muster_at(game: TerrainGame, id: int) -> void:
	var at := game.war.fort_tile(game.war.fort(id))
	raise(game, {"muster": {"at": [at.x, at.y], "town": -1}})

# ---------- A standing army ----------

## What an army is doing, in words.
static func doing(game: TerrainGame, force: Dictionary) -> String:
	var war := game.war
	if war.at_home(force):
		return "Standing ready at home; stood down in %s unless used." % Words.days(maxi(
			ceili(force.home_since + War.HOME_DAYS - game.clock.day()), 0))
	match force.phase:
		"return": return "Returning home to %s." % war.town(force.home).title
		"siege":
			var walls := war.town(force.target)
			return "Besieging %s; %s. %.1f of your men to each of theirs." % [walls.title,
				"it is fed by sea" if Siege.sea_fed(war, walls) else "it has bread for about %d weeks" % ceili(Siege.weeks_left(war, force)),
				Siege.ratio(war, force)]
		"battle": return "Fighting; it will be decided in %s." % Words.days(maxi(ceili(force.until - game.clock.day()), 1))
		"raid": return "%s in the country round %s." % ["Plundering" if force.get("burning", false) else "Moving on",
			war.town(force.target).title]
		"march":
			return "Marching to %s: %s to go." % [war.describe(force.objective).trim_prefix("march to "),
				Words.days(maxi(ceili(force.until - game.clock.day()), 0))] if force.objective.kind == "move" \
				else "On the way to %s: %s to go." % [war.describe(force.objective), Words.days(maxi(ceili(force.until - game.clock.day()), 0))]
	if force.has("then"):
		return "Gathering; %d contingents still to come. Then: %s." % [war.expected(force), war.describe(force.then)]
	if force.objective.kind == "defend":
		return "Standing guard."
	return "Waiting for orders."

## Opens the window for an army.
static func army(game: TerrainGame, chosen: Dictionary) -> EventWindow:
	var war := game.war
	var against := ArmySides.words(war, chosen, game.clock.day())
	var w := EventWindow.new(("Army of %s %s" % [war.town(chosen.home).title, against]).strip_edges(), "war")
	w.kind = "army"
	w.key = str(chosen.id)
	var lines := PackedStringArray(["%s men%s" % [Settlement.commas(int(chosen.men)),
		"" if chosen.leader == "" else ", led by %s, %s" % [chosen.leader, chosen.leader_title]]])
	if chosen.parts.size() > 1:
		lines.append("From: " + ", ".join(PackedStringArray(chosen.parts.map(func(p: Dictionary) -> String:
			return "%s %d" % ["your retinue" if p.lord == War.HOUSE else (p.name if p.lord == Mercenaries.LORD else war.town(p.home).title), p.men]))))
	if chosen.command != "":
		lines.append("Command: %s" % War.COMMANDS[chosen.command].to_lower())
	lines.append(doing(game, chosen))
	lines.append(Scenario.made_up("Supplies") + ": " + Supply.words(war, chosen))
	for step: Dictionary in chosen.queue:
		lines.append("Next: %s%s" % [war.describe(step.objective),
			" after %s" % Words.days(step.wait) if step.wait > 0 else ""])
	for message: Dictionary in chosen.post:
		lines.append("A rider is on the way (%s): %s." % [Words.days(maxi(ceili(message.arrives - game.clock.day()), 0)),
			war.describe(message.objective)])
	lines.append_array(BattleReports.army_lines(chosen, war.town(chosen.home), false))
	if Tiers.unbeaten(war.town(chosen.home)):
		lines.append("Spartans who have never been beaten: they fight %d%% better." % roundi((Tiers.UNBEATEN - 1.0) * 100.0))
	lines.append("Battle plan: %s" % (Tactics.plan_words(Tactics.plan_of(chosen)) if chosen.has("formation") else "left to the commander"))
	if chosen.get("fatigue", 0.0) >= 0.1:
		lines.append("Weary: %d%% (fights %d%% worse until rested)." % [roundi(chosen.fatigue * 100), roundi(chosen.fatigue * Tactics.TIRED * 100)])
	if chosen.get("victories", 0) > 0:
		lines.append("Seasoned by %d victories." % chosen.victories)
	w.add(ArmyUnits.new(war, chosen))
	w.text("\n".join(lines))
	var id := int(chosen.id)
	if chosen.has("report"):
		w.choice("Last battle report", func() -> void: BattleReports.open(game, war.find(id).report))
	w.choice("Show it on the map", func() -> void: game.hud.show_armies(war.find(id)))
	if war.commandable(chosen) and chosen.phase != "return":
		if chosen.command == "semi":
			w.choice("Add a leg to its orders...", func() -> void: leg(game, war.find(id)))
		w.choice("Call others to join it...", func() -> void: summons(game, war.find(id)))
		w.choice("Battle plan...", func() -> void: battle_plan(game, war.find(id)))
		w.choice("Hire mercenaries...", func() -> void: hire(game, war.find(id)))
		if Battles.holds_ranks(war.town(chosen.home)):
			_pursuit(game, w, chosen)
		if chosen.phase == "siege":
			var day := game.clock.day()
			w.choice("Assault the walls",
				func() -> void: Battles.storm(war, war.find(id), game.clock.day()), Siege.storm_problem(war, chosen, day))
			w.choice("Name your terms...", func() -> void: TermsWindow.propose(game, war.find(id)),
				"" if day >= chosen.get("terms_after", 0.0) else "They refused not long ago: ask again in %s." % Words.days(ceili(chosen.get("terms_after", 0.0) - day)))
		if chosen.phase == "hold" and not war.at_home(chosen):
			w.choice("Stop foraging" if chosen.get("forage", false) else "Forage the country here",
				func() -> void: war.find(id).forage = not war.find(id).get("forage", false))
		if war.at_home(chosen):
			w.choice("Stand them down", func() -> void:
				war.disband(war.find(id))
				game.hud.redraw())
		else:
			w.choice("Send it home", func() -> void: send(game, war.find(id), {"kind": "return"}))
	w.choice("Close", Callable())
	return game.hud.popup(w)

## Sets what each wing does when the army next fights in the open.
static func battle_plan(game: TerrainGame, chosen: Dictionary) -> EventWindow:
	var w := EventWindow.new("Battle plan", "war")
	w.kind = "formation"
	w.key = str(chosen.id)
	_fill_plan(game, w, int(chosen.id))
	return game.hud.popup(w)

## Fills the battle plan window.
static func _fill_plan(game: TerrainGame, w: EventWindow, id: int) -> void:
	var found := game.war.find(id)
	w.clear()
	if found.is_empty():
		return
	var again := func() -> void: _fill_plan.call_deferred(game, w, id)
	var plan := Tactics.plan_of(found)
	var orders: Array = Tactics.ORDERS.keys()
	var said := PackedStringArray()
	for order: String in orders:
		said.append("%s: %s" % [order.capitalize(), Tactics.ORDERS[order]])
	w.text("\n".join(said))
	for wing: String in Tactics.WINGS:
		var list := orders.filter(func(o: String) -> bool: return wing != "centre" or o != "outflank")
		w.option("%s wing" % wing.capitalize() if wing != "centre" else "Centre",
			list.map(func(o: String) -> Array: return [o.capitalize(), o]), maxi(list.find(plan[wing]), 0),
			func(i: int) -> void:
				var set_plan := Tactics.plan_of(game.war.find(id))
				set_plan[wing] = list[i]
				game.war.find(id).formation = set_plan
				again.call())
	var back := CheckBox.new()
	back.text = "Keep a reserve"
	back.focus_mode = Control.FOCUS_NONE
	back.button_pressed = plan.reserve
	back.toggled.connect(func(on: bool) -> void:
		var set_plan := Tactics.plan_of(game.war.find(id))
		set_plan.reserve = on
		game.war.find(id).formation = set_plan)
	w.add(back)
	if found.has("formation"):
		w.choice("Leave it to the commander", func() -> void: game.war.find(id).erase("formation"))
	w.choice("Done", Callable())

## Foreign bands that can be signed on to an army.
static func hire(game: TerrainGame, chosen: Dictionary) -> EventWindow:
	var id := int(chosen.id)
	var w := EventWindow.new("Mercenaries", "war")
	w.kind = "mercenaries"
	w.key = str(id)
	var payer := "your house" if Mercenaries.house_pays(game, chosen) else "the city"
	w.text("A band serves one season and is paid every week by %s. Unpaid, they walk off." % payer)
	for i in Mercenaries.BANDS.size():
		var band: Array = Mercenaries.BANDS[i]
		w.choice("%s, %d men: %d dr., then %d a week" % [Mercenaries.title(i), band[3], ceili(band[3] * band[4]), ceili(band[3] * band[5])],
			func() -> void:
				Mercenaries.hire(game, game.war.find(id), i)
				game.hud.redraw(),
			Mercenaries.problem(game, chosen, i))
	w.choice("Close", Callable())
	return game.hud.popup(w)

## The order Spartans do not give lightly: to chase a beaten enemy.
static func _pursuit(game: TerrainGame, w: EventWindow, chosen: Dictionary) -> void:
	var id := int(chosen.id)
	if chosen.get("pursue", false):
		w.choice("Hold the ranks after a victory", func() -> void:
			game.war.find(id).erase("pursue")
			game.hud.redraw())
		return
	var deeds := [["pursue", "", false]]
	var button := w.choice("Order a pursuit of beaten enemies...", func() -> void:
		game.hud.confirm("Pursue the beaten?", "Spartans do not chase a beaten enemy. With this order they will run one down after each victory in the field.%s" % Shame.warning(game, deeds), "war",
			"Order the pursuit", func() -> void:
				var force := game.war.find(id)
				if not force.is_empty():
					force.pursue = true
					force.erase("let_go")
				game.hud.redraw()))
	Shame.mark(game, button, deeds)

## Opens the window for a fleet.
static func fleet(game: TerrainGame, id: int) -> EventWindow:
	var f := game.fleets.find(id)
	if f.is_empty():
		return null
	var w := EventWindow.new("Fleet of %s" % game.fleets.owner_of(f) if int(f.home) >= 0 else "Pirates", null)
	w.kind = "fleet"
	w.key = str(id)
	var busy: String = {"station": "Lying at anchor.", "hunt": "Hunting pirates.", "return": "Making for home.",
		"blockade": "Blockading %s." % (game.settlements[int(f.target)].title if int(f.target) >= 0 else "")}[f.order]
	var crews := ""
	if int(f.home) >= 0:
		crews = "\n%s: tier %s" % [Scenario.made_up("Crews"), Tiers.words(Tiers.of(game.settlements[int(f.home)], Tiers.NAVY))]
	w.text("%d ships. %s\nPrizes aboard: %d drachmae.%s" % [int(f.ships), busy, int(f.loot), crews])
	if f in game.fleets.mine():
		w.choice("Hunt pirates", func() -> void: game.fleets.order(game.fleets.find(id), "hunt", game.clock.day()))
		w.choice("Blockade a town...", func() -> void:
			game.hud.pick("Click the coastal town to blockade", null, func(_tile: Vector2i, town: Settlement) -> void:
				if town != null and town.coastal and town != game.family.home:
					game.fleets.order(game.fleets.find(id), "blockade", game.clock.day(), game.settlements.find(town))
				else:
					game.toolbar.say("That is no town on the coast to blockade.")))
		w.choice("Return home", func() -> void: game.fleets.order(game.fleets.find(id), "return", game.clock.day()))
	w.choice("Close", Callable())
	return game.hud.popup(w)

## Sends an order and says how long it will take to get there.
static func send(game: TerrainGame, force: Dictionary, objective: Dictionary, leg_of_many := false, wait := 0.0) -> void:
	if force.is_empty():
		return
	var delay := game.war.order(force, objective, game.clock.day(), leg_of_many, wait)
	game.toolbar.say("Order given." if delay <= 0.0 else "A rider takes the order: %s." % Words.days(ceili(delay)))
	game.hud.redraw()

## One leg for a guided army.
static func leg(game: TerrainGame, force: Dictionary) -> EventWindow:
	if force.is_empty():
		return null
	var w := EventWindow.new("Add a leg", "war")
	w.key = str(force.id)
	var home := game.war.town(force.home)
	var state := {"at": null, "town": null, "wait": 0, "then": "move"}
	_fill_leg(game, w, int(force.id), state, home)
	return game.hud.popup(w)

## Fills the part of an army window for adding a leg to its route.
static func _fill_leg(game: TerrainGame, w: EventWindow, id: int, state: Dictionary, home: Settlement) -> void:
	var again := func() -> void: _fill_leg.call_deferred(game, w, id, state, home)
	w.clear()
	var towns := _towns(game, home, state.town).map(func(s: Settlement) -> Array: return _town_line(s, home))
	if state.at == null and state.town == null:
		state.town = towns[0][1]
	if state.at != null:
		towns.append(["A point on the map", null])
	w.option("Go to", towns, towns.size() - 1 if state.at != null else _index_of(towns, state.town), func(i: int) -> void:
		state.town = towns[i][1]
		if state.town != null:
			state.at = null
		again.call())
	var pick := Button.new()
	pick.text = "Pick a point on the map..."
	pick.focus_mode = Control.FOCUS_NONE
	pick.pressed.connect(func() -> void:
		game.hud.pick("Click where this leg should end", w, func(tile: Vector2i, town: Settlement) -> void:
			state.town = town
			state.at = null if town != null else [tile.x, tile.y]
			again.call()))
	w.add(pick)
	var waits := [0, 3, 7, 14, 30]
	w.option("Set off", waits.map(func(d: int) -> Array: return ["At once" if d == 0 else "After %d days" % d, d]),
		waits.find(state.wait), func(i: int) -> void: state.wait = waits[i])
	var deeds := [["Wait for orders", "move"]]
	if state.town != null:
		deeds.append_array([["Pillage the country", "pillage"], ["Assault it", "take"], ["Defend it", "defend"]])
	deeds.append(["Come home", "return"])
	w.option("Once there", deeds, _index_of(deeds, state.then), func(i: int) -> void: state.then = deeds[i][1])
	w.choice("Add this leg", func() -> void:
		var objective := {"kind": state.then if state.then != "return" else "move"}
		if state.town != null:
			objective.town = game.settlements.find(state.town)
			if state.then not in deeds.map(func(d: Array) -> String: return d[1]):
				objective.kind = "move"
		else:
			objective.at = state.at
			objective.kind = "move"
		var add := func() -> void:
			send(game, game.war.find(id), objective, true, state.wait)
			if state.then == "return":
				send(game, game.war.find(id), {"kind": "return"}, true, 0.0)
			leg(game, game.war.find(id))
		var dark: Array = []  # deeds that would shame the city
		if state.town != null and home == game.family.home:
			dark = game.repute.march_deeds(home, state.town, objective.kind)
		if Shame.loss(game, dark) > 0.005:
			game.hud.confirm("Add this leg", "Add it to the army's orders?%s" % Shame.warning(game, dark), "war",
				"Add it", add)
		else:
			add.call())
	w.choice("Done", Callable())

## Calling others to a host already in the field.
static func summons(game: TerrainGame, host: Dictionary) -> EventWindow:
	if host.is_empty():
		return null
	var war := game.war
	var w := EventWindow.new("Call to arms", "war")
	w.key = str(host.id)
	var callable := war.callable(int(host.get("target", -1)))
	var wanted := {}
	if callable.is_empty():
		w.text("There is no one you can call on.")
	else:
		w.text("They march to the army wherever it is.")
		var boxes: Array = []
		var all := Button.new()
		all.text = "Call all"
		all.focus_mode = Control.FOCUS_NONE
		w.add(all)
		for entry: Dictionary in callable:
			var tick := _summons_box(entry)
			tick.toggled.connect(func(on: bool) -> void: wanted[entry.name] = on)
			boxes.append(tick)
			w.add(tick)
		all.pressed.connect(func() -> void:
			for tick: Button in boxes:
				tick.button_pressed = true)
		var id := int(host.id)
		w.choice("Send the riders", func() -> void:
			var force := war.find(id)
			if not force.is_empty():
				war.summon(force, callable.filter(func(e: Dictionary) -> bool: return wanted.get(e.name, false)),
					game.clock.day())
				game.toolbar.say("Riders are on their way."))
	w.choice("Cancel", Callable())
	return game.hud.popup(w)

## What a merchant is carrying, where from and where to.
static func merchant(game: TerrainGame, id: int) -> EventWindow:
	var found := game.caravans.list.filter(func(c: Dictionary) -> bool: return int(c.id) == id)
	if found.is_empty():
		return null
	var c: Dictionary = found[0]
	var from := game.settlements[int(c.home)]
	var to := game.settlements[int(c.to)]
	var w := EventWindow.new("%s of %s" % ["Trader" if c.by == "ship" else "Carts", from.title])
	w.kind = "merchant"
	w.key = str(id)
	var day := game.clock.day()
	w.text("From %s to %s, %s." % [from.title, to.title,
		"on the way there" if c.phase == "out" else "on the way home"])
	w.text("Arrives in %s." % Words.days(maxi(ceili(float(c.until) - day), 0)))
	for part: Array in [["Cargo", c.load], ["Bought for the way home", c.back], ["Unsold", c.unsold]]:
		var words := Caravans.words(part[1])
		if words != "":
			w.text("%s: %s" % [part[0], words])
	w.text("Coin carried: %d drachmae. Cargo worth about %d." % [int(c.coin), int(game.caravans.cargo_value(c))])
	w.choice("Go to %s" % to.title, func() -> void: game.focus_on(to))
	w.choice("Close", Callable())
	return game.hud.popup(w)
