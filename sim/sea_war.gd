class_name SeaWar
extends RefCounted
## Corinth's war with Corcyra before the great war: the two fleets, and the
## battle of Sybota, which a house of Corinth, Corcyra or Athens fights in three
## decisions. Ship numbers are scaled down from history (about 150 against 110,
## with 10 Athenians), and the battle's figures are the game's own (see TODO.md).

## Ships each city keeps when the game opens.
const START_SHIPS := {"Corinth": 30, "Corcyra": 40}
## Athens's navy: 300 triremes by Thucydides (2.13), cut down to the most a
## city may keep here. It lies at Piraeus.
const ATHENS_SHIPS := Fleets.MOST
## The most of them she sends to Sybota.
const ATHENS_SQUADRON := 10

## The choices at each stage: words, strength, own losses, what it means.
const ROUNDS := [
	{"title": "The lines meet", "text": "Off the Sybota islands the two lines close, the longest either side has ever drawn up.",
		"choices": [["Grapple and board", 1.0, 1.0, "The old way: the fight is won on the decks."],
			["Ram and wheel away", 1.12, 0.85, "Needs good rowers. Corinth's are new to it."],
			["Hold a tight line", 0.95, 0.75, "Fewer losses, less chance of breaking them."]]},
	{"title": "A wing breaks through", "text": "On your wing the enemy turns and runs, while the other end of the line is hard pressed.",
		"choices": [["Chase them to their camp", 0.88, 1.0, "Rich prizes, but your centre is left alone."],
			["Swing into their centre", 1.2, 1.15, "Where the battle is decided, at a price."],
			["Help your other wing", 1.05, 0.8, "Saves ships."]]},
	{"title": "Dusk on the water", "text": "The wrecks drift thick and the light is going.",
		"choices": [["Press on before night", 1.15, 1.25, "Win outright or lose heavily."],
			["Draw off and set up a trophy", 0.95, 0.75, "Keep what you have and claim the day."]]},
]
## The last choice for an Athenian squadron, there to watch.
const ATHENS_LAST := {"title": "Athens' orders", "text": "You were told to fight only if Corcyra herself was threatened. Her line is giving way.",
	"choices": [["Shield Corcyra, as ordered", 1.0, 0.8, "Corinth takes it badly, but not as war."],
		["Fight in earnest", 1.25, 1.2, "Helps Corcyra far more. Corinth will not forget it."]]}

## Whether this game has the war in it.
static func wanted() -> bool:
	return Scenario.active() and Scenario.early and not Scenario.fantasy

## The town of this name, or null.
static func _named(game: TerrainGame, title: String) -> Settlement:
	for s: Settlement in game.settlements:
		if not s.gone and s.title == title:
			return s
	return null

## A city's war fleet, or {}.
static func fleet_of(game: TerrainGame, title: String) -> Dictionary:
	var town := _named(game, title)
	if town == null:
		return {}
	var index := game.settlements.find(town)
	for f: Dictionary in game.fleets.list:
		if int(f.home) == index:
			return f
	return {}

## Ships a city has at sea or in harbour.
static func ships(game: TerrainGame, title: String) -> int:
	var fleet := fleet_of(game, title)
	return 0 if fleet.is_empty() else int(fleet.ships)

## Gives a city more ships, lying at its own harbour or another's. The city
## keeps them, so they cost a house nothing.
static func add_ships(game: TerrainGame, title: String, number: int, at_town := "") -> void:
	var town := _named(game, title)
	var port := town if at_town == "" else _named(game, at_town)
	if town == null or port == null:
		return
	var at: Vector2 = game.fleets.harbour_of(port)
	if at.x < 0.0:
		return
	var fleet := fleet_of(game, title)
	if fleet.is_empty():
		fleet = game.fleets._new(game.settlements.find(town), 0, at)
	elif at_town != "":
		game.fleets.sail(fleet, at, game.clock.day())
	fleet.ships = int(fleet.ships) + number
	fleet["free"] = int(fleet.get("free", 0)) + number

## Sets the war going as the game opens.
static func open(game: TerrainGame) -> void:
	if Scenario.active() and not Scenario.fantasy:
		add_ships(game, "Athens", ATHENS_SHIPS, "Piraeus")
	if not wanted():
		return
	var corinth := _named(game, "Corinth")
	var corcyra := _named(game, "Corcyra")
	if corinth == null or corcyra == null:
		return
	if not game.leagues.hostile(corinth, corcyra):
		game.leagues.open_war([corinth], [corcyra], game.clock.day())
	for title: String in START_SHIPS:
		add_ships(game, title, START_SHIPS[title])
	game.opinions.change(corinth, corcyra, -50.0)
	game.opinions.change(corcyra, corinth, -50.0)

## Sends one city's fleet to another's waters.
static func send(game: TerrainGame, title: String, to: String) -> void:
	var fleet := fleet_of(game, title)
	var port := _named(game, to)
	if not fleet.is_empty() and port != null:
		game.fleets.sail(fleet, game.fleets.harbour_of(port), game.clock.day())
		fleet.avoid = game.clock.day() + 90.0  # no skirmishing before the battle

## The side the player's city fights on: "Corinth", "Corcyra", "Athens" or "".
static func player_side(game: TerrainGame) -> String:
	if game.family == null:
		return ""
	var home: Settlement = game.leagues.nation(game.family.home)
	return home.title if home.title in ["Corinth", "Corcyra", "Athens"] else ""

## The battle of Sybota: fought by the player where their city is in it,
## otherwise settled at once.
static func sybota(game: TerrainGame) -> void:
	var corinth := _named(game, "Corinth")
	var corcyra := _named(game, "Corcyra")
	if corinth == null or corcyra == null or not game.leagues.hostile(corinth, corcyra) \
			or ships(game, "Corinth") <= 0 or ships(game, "Corcyra") <= 0:
		game.household.note("The two fleets never meet at Sybota.", true, "war")
		return
	var side := player_side(game)
	if side == "" or (side == "Athens" and ships(game, "Athens") <= 0):
		resolve(game, "", [])
		return
	game.household.stop("The fleets meet at Sybota.", "war")
	var w := EventWindow.new("The battle of Sybota", "war")
	w.kind = "sybota"
	w.custom_minimum_size.x = 460.0
	var chosen: Array = []
	var settled := [false]
	w.closed.connect(func() -> void:  # shutting it leaves the rest to your captains
		if not settled[0]:
			settled[0] = true
			resolve(game, side, chosen))
	_stage(game, w, side, chosen, settled)
	game.hud.popup(w)

## Fills the window with the next decision.
static func _stage(game: TerrainGame, w: EventWindow, side: String, chosen: Array, settled: Array) -> void:
	w.clear()
	var stage: Dictionary = ATHENS_LAST if chosen.size() == 2 and side == "Athens" else ROUNDS[chosen.size()]
	if chosen.is_empty():
		w.text("Corinth %d ships, Corcyra %d, Athens %d. Your house commands a squadron for %s." % [
			ships(game, "Corinth"), ships(game, "Corcyra"), mini(ships(game, "Athens"), ATHENS_SQUADRON), side])
	w.text("%s. %s" % [stage.title, stage.text])
	for option: Array in stage.choices:
		var button := w.choice(option[0], func() -> void:
			chosen.append(option)
			if chosen.size() >= ROUNDS.size():
				settled[0] = true
				w.close()
				resolve(game, side, chosen)
			else:
				_stage(game, w, side, chosen, settled), "", true)
		button.tooltip_text = option[3]
		w.text("%s: %s" % [option[0], option[3]]).add_theme_font_size_override("font_size", 13)

## What each of a city's ships counts for.
static func _crews(game: TerrainGame, title: String) -> float:
	return Tiers.navy_worth(_named(game, title))

## Works out who won, takes off the losses and tells the story.
static func resolve(game: TerrainGame, side: String, chosen: Array) -> void:
	var rng: RandomNumberGenerator = game.war._rng
	var corinth_ships := ships(game, "Corinth")
	var corcyra_ships := ships(game, "Corcyra")
	var athens_ships := mini(ships(game, "Athens"), ATHENS_SQUADRON)
	var power := {"Corinth": corinth_ships * _crews(game, "Corinth") * rng.randf_range(0.85, 1.15),
		"Corcyra": (corcyra_ships * _crews(game, "Corcyra") + athens_ships * _crews(game, "Athens") * 0.5)
			* rng.randf_range(0.85, 1.15)}
	var mine := "Corcyra" if side == "Athens" else side
	var care := 1.0  ## how heavily the player's ships suffer
	var bold := false
	for n in chosen.size():
		var option: Array = chosen[n]
		var strength: float = option[1]
		if side == "Corinth" and option[0] == "Ram and wheel away":
			strength = 0.9
		# A squadron of ten can only turn part of the battle.
		power[mine] *= 1.0 + (strength - 1.0) * (0.5 if side == "Athens" else 1.0)
		care *= float(option[2])
		bold = bold or option[0] == "Fight in earnest"
	var winner: String = "Corinth" if power.Corinth > power.Corcyra else "Corcyra"
	var report := {"kind": "sea", "title": "The battle of Sybota", "day": game.clock.day(), "ids": [-1],
		"mine": side != "", "sides": [], "names": [], "lines": [], "loot": {"coin": 0.0, "food": 0.0, "goods": {}}}
	for title: String in ["Corinth", "Corcyra", "Athens"]:
		var fleet := fleet_of(game, title)
		if fleet.is_empty():
			continue
		var share := rng.randf_range(0.08, 0.16) if title == winner or (title == "Athens" and winner == "Corcyra") \
			else rng.randf_range(0.25, 0.4)
		if title == "Athens" and not bold:
			share *= 0.5
		if title == side:
			share *= care
		var there := athens_ships if title == "Athens" else int(fleet.ships)
		var sunk := mini(ceili(there * share), int(fleet.ships) - 1)
		Battles.side(report, "Ships of %s" % title, there, {"ships": sunk})
		fleet.ships = int(fleet.ships) - sunk
		fleet["free"] = mini(int(fleet.get("free", 0)), int(fleet.ships))
		game.fleets.order(fleet, "return", game.clock.day())
		fleet.avoid = game.clock.day() + 30.0
	var loser := "Corcyra" if winner == "Corinth" else "Corinth"
	for pair: Array in [[winner, 6.0], [loser, -6.0]]:
		for pop in _named(game, pair[0]).pops:
			pop.satisfaction = clampf(pop.satisfaction + pair[1], 0.0, 100.0)
	var athens := _named(game, "Athens")
	if athens != null and athens_ships > 0:
		var bitter := -30.0 if bold else -10.0
		game.opinions.change(_named(game, "Corinth"), athens, bitter)
	report.lines.append("%s has the better of it, though both sides set up trophies." % winner)
	if side != "":
		var household := game.household
		if winner == mine:
			var chased := chosen.any(func(o: Array) -> bool: return o[0] == "Chase them to their camp")
			var prize := 250 if chased else 150
			household._spend(prize, "prizes from Sybota")
			household.favour = clampf(household.favour + 8.0, 0.0, 100.0)
			report.loot.coin = float(prize)
			report.lines.append("Your squadron comes home with prizes, and your standing rises.")
		else:
			household.favour = clampf(household.favour - 3.0, 0.0, 100.0)
			report.lines.append("Your squadron comes home battered.")
	game.war_story.sybota = winner
	game.household.note("Sybota: %s" % report.lines[0], side != "", "war")
	game.war.reported.emit(report)
