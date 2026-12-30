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
	for fate: String in Conquest.FATES:
		window.choice(Conquest.FATES[fate], func() -> void: Conquest.apply(war, army, target, fate))
	game.hud.popup(window)
