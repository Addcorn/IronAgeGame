class_name LeagueWindow
extends RefCounted
## The windows for leagues: reading and changing their rules, and founding one.

## Adds a box about each league and pact of your city to the Diplomacy screen.
static func section(screen: Screens, game: TerrainGame, city: Settlement) -> void:
	var leagues := game.leagues
	var centre := leagues.nation(city)
	var found := leagues.entries_of(centre)
	for entry: Dictionary in found:
		var head := leagues.town(entry.leader)
		var lines := ["%s, led by %s" % [Leagues.KINDS[entry.kind][0], head.title], ["Head: " + head.title, head]]
		if entry.kind == "league":
			lines.append("Treasury: %s drachmae at %s%s" % [Settlement.commas(int(entry.coin)),
				leagues.treasury_site(entry), Scenario.MADE_UP if Scenario.debug and entry.get("guessed", false) else ""])
		var members := leagues.members(entry)
		lines.append("%d members:" % members.size())
		for s in members:
			lines.append([s.title, s])
		var box := screen._section(entry.name, lines)
		var rules := screen._button("Rules of the %s..." % Leagues.KINDS[entry.kind][0].to_lower(), true,
			func() -> void: open(game, entry))
		box.add_child(rules)
		box.move_child(rules, 2)
	if found.is_empty():
		var box := screen._section("Leagues and pacts", ["%s belongs to none." % centre.title])
		var allies := Alliances.of(game, centre)
		var why := "" if game.household.commands_city() and centre == game.family.home else \
			"Only the leader or general of a city can found one."
		if why == "" and allies.is_empty():
			why = "First make an alliance: a league is founded with your allies and vassals."
		var make := screen._button("Found a league or pact...", why == "", func() -> void: found_window(game))
		make.tooltip_text = why
		box.add_child(make)

## The rules of one league or pact, with a list for each that you may change.
static func open(game: TerrainGame, entry: Dictionary) -> EventWindow:
	var w := EventWindow.new(entry.name, "aegean")
	w.kind = "league"
	w.key = str(entry.id)
	game.hud.popup(w)
	_fill(w, game, entry, "")
	return w

## Writes, or rewrites, the contents of a league window.
static func _fill(w: EventWindow, game: TerrainGame, entry: Dictionary, said: String) -> void:
	if not is_instance_valid(w):
		return
	w.clear()
	var leagues := game.leagues
	w.text("%s Head: %s." % [Leagues.KINDS[entry.kind][1], leagues.town(entry.leader).title])
	w.text(game.repute.words(entry))
	var why := leagues.change_problem(entry)
	if said != "":
		w.text(said)
	if entry.kind == "league":
		w.text("Treasury: %s drachmae at %s, in the care of %s." % [Settlement.commas(int(entry.coin)),
			leagues.treasury_site(entry), leagues.town(entry.leader).title])
		for key: String in Leagues.POLICIES:
			var rule: Array = Leagues.POLICIES[key]
			var chosen := 0
			for n in rule[1].size():
				if rule[1][n][0] == entry.policy[key]:
					chosen = n
			var options := (rule[1] as Array).map(func(pair: Array) -> Array: return [pair[1], pair[0]])
			w.text(rule[0])
			var list := w.option("", options, chosen, func(n: int) -> void:
				var result := leagues.propose(entry, key, rule[1][n][0])
				_fill.call_deferred(w, game, entry, result))
			list.disabled = why != ""
			list.tooltip_text = why
		if why != "":
			w.text(why)
	var home := game.family.home
	if game.household.commands_city() and leagues.entries_of(home).has(entry):
		var head := leagues.town(entry.leader) == home
		var quits: Array = [["leave", ""]]
		var leaving := w.choice("Break it up..." if head else "Leave it...", func() -> void:
			game.hud.confirm(entry.name, "%s the %s? Its members will think the less of you.%s" % [
				"Break up" if head else "Take your city out of", entry.name, Shame.warning(game, quits)],
				"war", "Yes, do it", func() -> void:
					game.repute.deed(home, "leave")
					for s in leagues.members(entry):
						if s != home:
							game.opinions.change(s, home, -25.0)
					if head:
						leagues.dissolve(entry)
					else:
						leagues.depart(entry, home)
					game.chronicle.add("diplomacy", "%s %s the %s." % [home.title,
						"breaks up" if head else "leaves", entry.name], home)))
		Shame.mark(game, leaving, quits)
	w.choice("Close", Callable())

## Founding a league or pact with your city's allies and vassals.
static func found_window(game: TerrainGame) -> void:
	var home := game.family.home
	var others: Array = Alliances.of(game, home)
	others.append_array(game.diplomacy.vassals_of(home))
	var w := EventWindow.new("Found a league", "aegean")
	w.kind = "found_league"
	w.text("With %s. You will lead it." % ", ".join(others.map(func(s: Settlement) -> String: return s.title)))
	for kind: String in Leagues.KINDS:
		w.text("%s: %s" % Leagues.KINDS[kind])
		w.choice("Found a " + Leagues.KINDS[kind][0].to_lower(), func() -> void:
			var signers: Array = [home]
			signers.append_array(others)
			var title := "%s %s" % ["League of" if kind == "league" else Leagues.KINDS[kind][0] + " of", home.title]
			game.leagues.found_one(title, kind, signers, "c9962f")
			game.chronicle.add("diplomacy", "The %s is founded." % title, home))
	game.hud.popup(w)
