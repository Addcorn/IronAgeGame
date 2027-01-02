class_name WarTalk
extends RefCounted
## The windows for ending wars: offering peace, hearing an enemy's offer, and
## what to do about prisoners.

## Draws up a treaty clause by clause, with the chance of a yes shown as it is built.
static func peace(game: TerrainGame, to: int) -> EventWindow:
	var war := game.war
	var town := war.town(to)
	var here := game.settlements.find(game.family.home)
	var w := EventWindow.new("Peace with %s" % town.title, "war")
	w.kind = "peace"
	w.key = str(to)
	var lead := Peace.score(war, here, to)
	w.text("%s. Tick what the treaty should hold; with nothing ticked, each side keeps what it has. A truce lasts two years unless you ask for longer." % (
		"You have the upper hand" if lead > 0.5 else "They have the upper hand" if lead < -0.5 else "Neither side is clearly ahead"))
	var boxes := {}  # clause -> its tick box
	var likely := Label.new()
	var chosen := func() -> Array:
		return boxes.keys().filter(func(c: String) -> bool: return boxes[c].button_pressed)
	var show_chance := func() -> void:
		likely.text = "Chance they accept: %d%%" % roundi(Peace.chance(war, to, chosen.call()) * 100.0)
	for clause: String in Peace.CLAUSES:
		var why := Peace.clause_problem(war, to, clause)
		if why != "" and clause in ["we_withdraw", "they_withdraw", "release", "captives"]:
			continue  # nothing there to bargain over
		var box := CheckBox.new()
		box.text = Peace.clause_words(war, to, clause)
		box.focus_mode = Control.FOCUS_NONE
		box.disabled = why != ""
		box.tooltip_text = why
		boxes[clause] = box
		w.add(box)
	for clause: String in boxes:
		boxes[clause].toggled.connect(func(on: bool) -> void:
			if on:  # untick whatever it contradicts
				for pair: Array in Peace.CLASH:
					if clause in pair:
						var other: String = pair[1 - pair.find(clause)]
						if boxes.has(other):
							boxes[other].set_pressed_no_signal(false)
			show_chance.call())
	w.add(likely)
	show_chance.call()
	w.choice("Send envoys", func() -> void:
		var days := Peace.offer(war, to, chosen.call(), game.clock.day())
		game.household.note("Envoys ride to %s; an answer is due in %s." % [town.title, Words.days(ceili(days))], true, "war"))
	w.choice("Close", Callable())
	return game.hud.popup(w)

## An enemy asks for peace.
static func sued(game: TerrainGame, from: int, _coin: int) -> EventWindow:
	var war := game.war
	var w := EventWindow.new("%s asks for peace" % war.town(from).title, "war")
	w.kind = "sued"
	w.key = str(from)
	var terms := Peace.their_offer(war, from)
	var lines := PackedStringArray()
	for clause: String in terms:
		lines.append("- " + Peace.clause_words(war, from, clause))
	w.text("Envoys from %s offer this if the fighting stops:\n%s" % [war.town(from).title, "\n".join(lines)])
	w.choice("Accept", func() -> void: Peace.accept(war, from, game.clock.day(), terms))
	w.choice("Offer terms of your own", func() -> void: peace(game, from))
	w.choice("Send them away", Callable())
	return game.hud.popup(w)

## A prisoner has been taken, by them or by you.
static func captive(game: TerrainGame, held: Dictionary) -> EventWindow:
	var war := game.war
	var name: String = held.name
	var w := EventWindow.new("%s is a prisoner" % name, "war")
	w.kind = "captive"
	w.key = name
	if held.ours:
		w.text("%s holds %s and asks %d drachmae. Unransomed, they are let go after two years." % [
			war.town(held.holder).title, name, int(held.price)])
		w.choice("Pay the ransom", func() -> void: Peace.pay_ransom(war, name),
			"" if game.household.treasury >= int(held.price) else "You can't afford it.")
		w.choice("Not now", Callable())
	else:
		w.text("Your men have taken %s of %s." % [name, war.town(held.home).title])
		w.choice("Ransom them for %d drachmae" % int(held.price), func() -> void: Peace.release(war, name, true))
		w.choice("Send them home unharmed", func() -> void: Peace.release(war, name, false))
		w.choice("Keep them for now", Callable())
	return game.hud.popup(w)

## Your army has taken a town: what is to become of its people?
static func conquered(game: TerrainGame, army: Dictionary) -> void:
	var war := game.war
	var target := war.town(army.target)
	var home := war.town(army.home)
	var window := EventWindow.new("%s is taken" % target.title, "war")
	window.kind = "conquest"
	window.key = str(army.id)
	window.text(("Your men hold %s. What is to become of its people?\n\n" % target.title) \
		+ "Mercy wins goodwill. Slaves (%d%% of the free) go to %s and are sold for coin. " % [
			roundi(Conquest.ENSLAVED * 100.0), home.title] \
		+ "Driving out %d%% leaves their goods for your men. Both will be remembered." % roundi(Conquest.EXPELLED * 100.0))
	var them := game.repute.key(target)
	var tips := {"mercy": "Nobody is harmed. Honour rises and they think better of you.",
		"enslave": "Captives go to your city and are sold; your house takes a share.",
		"expel": "Many are driven out and their goods go to your men."}
	for fate: String in Conquest.FATES:
		var run := func() -> void: Conquest.apply(war, army, target, fate)
		var deeds: Array = [] if fate == "mercy" else [["slaves", them]]
		if Shame.loss(game, deeds) > 0.005:  # ask first
			var asked := window.choice(Conquest.FATES[fate] + "...", func() -> void:
				game.hud.confirm(Conquest.FATES[fate], "%s at %s?%s" % [Conquest.FATES[fate], target.title,
					Shame.warning(game, deeds)], "war", "Do it", func() -> void:
						run.call()
						window.close()), "", true)
			asked.tooltip_text = tips[fate]
			Shame.mark(game, asked, deeds)
		else:
			window.choice(Conquest.FATES[fate], run).tooltip_text = tips[fate]
	Shame.mark(game, window.choice("Plunder its temples (%d drachmae)..." % int(target.population * Repute.PLUNDER_PER_HEAD), func() -> void:
		game.hud.confirm("Sacrilege", "Strip the temples of %s? Gods and men will remember it." % target.title + Shame.warning(game, [["sacrilege", them]]), "war",
			"Plunder them", func() -> void: game.repute.plunder(home, target)), "", true), [["sacrilege", them]])
	Shame.mark(game, window.choice("Drag suppliants from the sanctuaries (%d drachmae)..." % int(target.population * Repute.PLUNDER_PER_HEAD / 2.0),
		func() -> void:
			game.hud.confirm("Suppliants", "Drag those sheltering in the temples of %s out and hold them to ransom?" % target.title + Shame.warning(game, [["suppliants", them]]),
				"war", "Drag them out", func() -> void: game.repute.drag_out(home, target)), "", true), [["suppliants", them]])
	Shame.mark(game, window.choice("Enslave the whole city...", func() -> void:
		game.hud.confirm("A serf town", "Bind the people of %s to the land under masters from %s? It cannot be undone." \
			% [target.title, home.title] + Shame.warning(game, [["enslave", them]]), "war", "Enslave them", func() -> void: Ruin.enslave(war, target, home)),
		"" if Terms.problem(war, home, target, "enslave") == "" else Terms.problem(war, home, target, "enslave"), true), [["enslave", them]])
	Shame.mark(game, window.choice("Raze it and scatter its people...", func() -> void:
		game.hud.confirm("Destroy the city", "Raze %s and scatter its people to the winds? It cannot be undone." \
			% target.title + Shame.warning(game, [["raze", them]]), "war", "Destroy it", func() -> void: Ruin.destroy(war, target, home)),
		Terms.problem(war, home, target, "destroy"), true), [["raze", them]])
	game.hud.popup(window)

## A declaration of war has reached your city: time to arm and call your friends.
static func warned(game: TerrainGame, entry: Dictionary) -> EventWindow:
	var from := game.war.town(entry.from)
	game.household.stop("%s has declared war on %s." % [from.title, game.family.home.title], "war")
	var w := EventWindow.new("War is declared", "war")
	w.kind = "warned"
	w.key = str(entry.from)
	w.text("A herald of %s stands before the council. He declares war upon %s, and rides away without waiting for an answer." % [
		from.title, game.family.home.title])
	var friends := game.dispatches.friends_of(game.leagues.nation(game.family.home))
	w.text("Time is paused. You may call on %d friends; each call rides at the speed of a messenger." % friends.size() \
		if not friends.is_empty() else "Time is paused. Your city has no friends to call on.")
	var commands := "" if game.household.commands_city() else "Only the city's leader or general can."
	w.choice("Raise an army...", func() -> void: ArmyWindows.raise(game, {"aim": "defend",
		"target": game.family.home}), "", true)
	var call_button: Array = []
	call_button.append(w.choice("Call on your allies", func() -> void:
		var sent := game.dispatches.call_allies(game.family.home, from, game.clock.day())
		game.household.note("Riders leave for %d allied towns." % sent, true, "war")
		call_button[0].disabled = true,
		"You have none to call." if friends.is_empty() else commands, true))
	if commands != "":  # the city's leaders call for help without you
		game.dispatches.call_allies(game.family.home, from, game.clock.day())
	w.choice("Close", Callable())
	return game.hud.popup(w)

## A friend asks your city to join its war.
static func called(game: TerrainGame, entry: Dictionary) -> EventWindow:
	var from := game.war.town(entry.from)
	var foe := game.war.town(entry.about)
	if not game.household.commands_city():  # the choice isn't yours
		game.dispatches.join(entry, game.clock.day())
		return null
	game.household.stop("%s calls %s to war against %s." % [from.title, game.family.home.title, foe.title], "war")
	var w := EventWindow.new("A call to arms", "war")
	w.kind = "called"
	w.key = "%d %d" % [entry.from, entry.about]
	w.text("An envoy of %s asks %s to join the war against %s." % [from.title, game.family.home.title, foe.title])
	w.choice("Join the war", func() -> void:
		game.dispatches.join(entry, game.clock.day())
		ArmyWindows.raise(game, {"aim": "defend" if entry.side == "defenders" else "take",
			"target": from if entry.side == "defenders" else foe}))
	var sign := game.omens.held()
	var them := game.repute.key(from)
	var bare: Array = [["refuse", them, true]]
	var refuse := w.choice("Refuse...", func() -> void:
		game.hud.confirm("Refuse the call", "Tell %s that your city will not fight? The alliance ends.%s" % [
			from.title, Shame.warning(game, bare)], "war", "Refuse them", func() -> void:
				game.repute.use(game.family.home, "refuse", "any")  # refusing outright wastes any sign
				game.repute.deed(game.family.home, "refuse", from)
				game.opinions.change(from, game.family.home, -20.0)
				Alliances.leave(game, game.family.home, from)
				w.close()), "", true)
	refuse.tooltip_text = "They think the worse of you and the alliance ends."
	Shame.mark(game, refuse, bare)
	if sign != "":
		var excused: Array = [["refuse", them]]
		var by_omen := w.choice("Refuse: the omens forbid it (%s)..." % sign, func() -> void:
			game.hud.confirm("Refuse the call", "Tell %s that the signs forbid it? You stay allies.%s" % [
				from.title, Shame.warning(game, excused)], "temple", "Refuse them", func() -> void:
					game.repute.deed(game.family.home, "refuse", from)
					game.opinions.change(from, game.family.home, -20.0 * (1.0 - Repute.RELIEF[sign].ally))
					w.close()), "", true)
		by_omen.tooltip_text = "The omen takes most of the sting out, and the alliance stands."
		Shame.mark(game, by_omen, excused)
		w.choice("Delay: the omens say wait (%d weeks)" % Omens.DELAY_WEEKS,
			func() -> void: game.omens.delay(entry)).tooltip_text = "Costs nothing. They ask again later if the war goes on."
	return game.hud.popup(w)
