class_name SiegeWindow
extends RefCounted
## Everything about the siege of your own city, and what you can do about it.

## Opens the window.
static func open(game: TerrainGame) -> EventWindow:
	var war := game.war
	var home := game.family.home
	var camps := Siege.besiegers(war, home)
	if camps.is_empty():
		return null
	var day := game.clock.day()
	var w := EventWindow.new("%s is under siege" % home.title, "war")
	w.kind = "siege_status"
	var body := VBoxContainer.new()
	for line: String in lines(game, camps, day):
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 520
		body.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(body)
	w.add(scroll)
	var id := int(camps[0].id)
	w.choice("Sally forth against them", func() -> void: Siege.sally(war, game.clock.day()), Siege.sally_problem(war))
	w.choice("Seek terms...", func() -> void: TermsWindow.answer(game, war.find(id)))
	var friends := game.dispatches.friends_of(game.leagues.nation(home))
	w.choice("Call on your allies", func() -> void:
		var sent := game.dispatches.call_allies(home, war.town(camps[0].home), game.clock.day())
		game.household.note("Riders slip out for %d allied towns." % sent, true, "war"),
		"" if not friends.is_empty() and game.household.commands_city() else "You can call on no one.")
	w.choice("Share your family's grain with the city", func() -> void: Larder.share(game),
		"" if Larder.stock(game) > 0.01 else "Your larder is empty.")
	w.choice("Show it on the map", func() -> void: game.hud.show_armies(war.find(id)))
	w.choice("Close", Callable())
	return game.hud.popup(w)

## What there is to know, line by line.
static func lines(game: TerrainGame, camps: Array, day: float) -> PackedStringArray:
	var war := game.war
	var home := game.family.home
	var found := PackedStringArray()
	found.append("Outside the walls:")
	var enemy := 0
	for army: Dictionary in camps:
		enemy += int(army.men)
		found.append("   %s men of %s, %s so far" % [Settlement.commas(int(army.men)), war.town(army.home).title,
			Words.days(maxi(int(day - army.get("siege_start", day)), 1))])
	var city := war.available(home)
	var retainers: int = game.household.retinue_free()
	found.append("Your forces: %s of the city's men and %d of your retainers, against %s of theirs." % [
		Settlement.commas(city), retainers, Settlement.commas(enemy)])

	var camp: Dictionary = camps[0]
	var fed := Siege.sea_fed(war, home)
	var left := Siege.weeks_left(war, camp)
	found.append("City food: %s tonnes, eating %.1f a week." % [Settlement.commas(int(camp.get("city_food", home.food))),
		home.food_need() * Siege.RATION])
	if fed:
		found.append("   Ships still bring in grain: the city cannot be starved while the port is open.")
	elif left > 0.0:
		found.append("   It will last about %d weeks. %s: the gates would open about %d weeks after that." % [
			ceili(left), Scenario.made_up("Estimate"), Siege.STARVE_WEEKS])
	else:
		found.append("   The food is gone. The city may open its gates within %d weeks." % maxi(
			Siege.STARVE_WEEKS - int(camp.get("starved", 0)), 1))
	found.append("Your family: %.1f tonnes of grain, enough for %d weeks (%d mouths)." % [
		Larder.stock(game), int(Larder.weeks(game)), Larder.mouths(game)])

	found.append("   After that they live on the city's ration, and starve only when that is gone too.")
	found.append("Opinion in the city:")
	for row: Array in ClassSystems.rows(home):
		found.append("   %s (%s): %s, %d of 100" % [row[0], Settlement.commas(row[1]), _mood(row[2]), int(row[2])])
	var breach := float(home.government.get("breach", 0.0))
	found.append("Walls: %s. %s." % ["unbroken" if breach < 0.01 else "%d%% broken down" % ceili(breach * 100.0),
		Siege.words(home)])
	var port := Siege.port(war, home)
	found.append("Port: %s." % ("none" if port == null else
		("open, at %s" % port.title if fed else "blockaded or cut off")))
	var coming := Siege.relief(war, home, day)
	if coming.is_empty():
		found.append("Relief: no allied force is on the way.")
	else:
		found.append("Relief on the way (times are estimates):")
		for entry: Dictionary in coming:
			found.append("   %s: %s, about %s" % [entry.name, "%s men" % Settlement.commas(entry.men)
				if entry.men > 0 else "not yet answered", Words.days(entry.days)])
	return found

## A mood in a word.
static func _mood(value: float) -> String:
	if value < 20.0:
		return "ready to open the gates"
	if value < 40.0:
		return "angry"
	if value < 60.0:
		return "uneasy"
	return "steady"
