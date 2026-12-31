class_name Demes
extends RefCounted
## A deme is a town that is part of another city's state, not a subject of it.
## It shares that city's assembly, sends no tribute, cannot revolt and has no
## dealings of its own. Its head is either one of its own people or someone the
## city sends. Any city can take a town of its own culture as a deme.

## The historical demes of the scenario: city -> {town: whether the city sends
## its head}. Athens sent an archon to Salamis and a demarch to Piraeus
## (Constitution of the Athenians, 54); Sparta sent an officer to Cythera
## (Thucydides 4.53). Sparta's other towns are her perioikic neighbours.
const SCENARIO := {
	"Athens": {"Piraeus": true, "Salamis": true, "Eleusis": false, "Acharnae": false,
		"Marathon": false, "Thorikos": false},
	"Sparta": {"Amyclae": false, "Gytheion": false, "Sellasia": false, "Epidaurus Limera": false,
		"Cythera": true, "Thuria": false, "Mothone": false, "Cyparissia": false, "Helos": true},
	"Elis": {"Olympia": true},
}
## Listed towns standing for each side of Mount Taygetus, to tell the two
## kinds of helot apart.
const LACONIA := ["Sparta", "Amyclae", "Gytheion", "Helos", "Sellasia", "Epidaurus Limera"]
## Listed towns on the Messenian side, west of the mountain.
const MESSENIA := ["Messene", "Thuria", "Mothone", "Cyparissia", "Pylos"]
## How far off, in kilometres of this map, a town can be taken as a deme.
const REACH_KM := 12.0
## Weeks a contented vassal must have served before a computer city takes it in.
const SERVED := 104

## The demes of a city.
static func of(game: TerrainGame, lord: Settlement) -> Array:
	return game.settlements.filter(func(s: Settlement) -> bool: return not s.gone and s.deme_of == lord)

## Sets up the scenario's demes and the Spartan ordering of society. Call once
## the governments exist.
static func establish(game: TerrainGame) -> void:
	var named := {}
	for s: Settlement in game.settlements:
		if s.listed and not s.gone:
			named[s.title] = s
	for city: String in SCENARIO:
		for town: String in SCENARIO[city]:
			if named.has(city) and named.has(town):
				make(game, named[city], named[town], SCENARIO[city][town], false)
	var sparta: Settlement = named.get("Sparta")
	if sparta == null:
		return
	for s: Settlement in game.settlements:
		if s.gone or not (s == sparta or s.overlord == sparta or s.deme_of == sparta):
			continue
		if s == sparta or s.title == "Amyclae":
			ClassSystems.set_system(s, ClassSystems.SPARTAN, _helots(s, named))
		elif s.title in ["Helos", "Messene"]:
			ClassSystems.set_system(s, ClassSystems.SERF, _helots(s, named), "Spartan")
		elif s.deme_of == sparta:
			ClassSystems.set_system(s, ClassSystems.PERIOIKIC)
		else:
			ClassSystems.set_system(s, ClassSystems.HELOT_LAND, _helots(s, named))
			for p in s.pops:  # the free are never counted as helots
				if p.social_class != Pop.SocialClass.SLAVE and Cultures.LEAF.get(p.culture, "") == "Helot":
					p.culture = "Spartan"

## Which helots work the land here: Messenian if the nearest of these towns is
## Messenian, else Achaean (Laconian).
static func _helots(s: Settlement, named: Dictionary) -> String:
	var best := "Achaean Helot"
	var near := INF
	for side: Array in [["Achaean Helot", LACONIA], ["Messenian Helot", MESSENIA]]:
		for title: String in side[1]:
			if named.has(title) and s.pos.distance_squared_to(named[title].pos) < near:
				near = s.pos.distance_squared_to(named[title].pos)
				best = side[0]
	return best

## Why "lord" can't take this town as a deme, or "".
static func problem(_game: TerrainGame, lord: Settlement, s: Settlement) -> String:
	if s == lord or s.gone or lord.gone:
		return "Not possible."
	if s.deme_of != null:
		return "%s is already a deme of %s." % [s.title, s.deme_of.title]
	if lord.deme_of != null:
		return "%s is itself a deme." % lord.title
	if s.overlord != lord and s.suzerain != lord:
		return "%s is neither your vassal nor in your land." % s.title
	if s.citizen_culture() != lord.citizen_culture():
		return "A deme must share your culture: they are %s, you are %s." % [s.citizen_culture(), lord.citizen_culture()]
	if s.pos.distance_to(lord.pos) * Config.TILE_METRES * Config.DETAIL / 1000.0 > REACH_KM + (s.radius + lord.radius) * Config.TILE_METRES / 1000.0:
		return "Too far off to share your assembly."
	return ""

## Makes "s" a deme of "lord". "tell" adds it to the news.
static func make(game: TerrainGame, lord: Settlement, s: Settlement, appointed: bool, tell := true) -> void:
	var list := game.settlements
	s.deme_of = lord
	s.suzerain = null
	s.loyalty = 0.0
	s.tribute = 0.0
	s.faction = false
	s.overlord = lord
	Influence.ties[list.find(s)] = list.find(lord)
	if not Influence.ties.has(list.find(lord)) and Scenario.active():
		Influence.ties[list.find(lord)] = -1
	for other: Settlement in list:  # its own villages now answer to the city
		if other.overlord == s:
			other.overlord = lord
	_govern(game, s, appointed)
	if tell:
		if game.leagues != null:
			for entry: Dictionary in game.leagues.entries_of(s):
				game.leagues.depart(entry, s)
		var text := "%s is now a deme of %s." % [s.title, lord.title]
		GameLog.write("NEWS", text)
		if game.chronicle != null:
			game.chronicle.add("city", text, lord)

## Gives a deme its head and the shared assembly.
static func _govern(game: TerrainGame, s: Settlement, appointed: bool) -> void:
	s.deme_appointed = appointed
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([game.world_seed, s.title, appointed, "deme"])
	var from := s.deme_of if appointed else s
	var now: int = game.clock.week if game.clock != null else Config.START_WEEK
	var head := Government._someone(from, rng, now, "")
	s.government = {"form": "Deme", "rulers": [head.to_data()], "since": now,
		"senate": s.deme_of.government.get("senate", {}), "regard": 0.0}

## Changes whether the city sends the deme's head or its people choose one.
static func set_appointed(game: TerrainGame, s: Settlement, appointed: bool) -> void:
	_govern(game, s, appointed)
	GameLog.write("NEWS", "%s %s." % [s.title,
		("now has its head sent from " + s.deme_of.title) if appointed else "now chooses its own head"])

## Weekly: keeps each deme's assembly the city's own, and lets computer cities
## take in a long-contented neighbour of their own culture.
static func week(game: TerrainGame, week_number: int) -> void:
	for s: Settlement in game.settlements:
		if s.deme_of != null:
			if s.gone:
				s.deme_of = null
				continue
			s.government["senate"] = s.deme_of.government.get("senate", {})
			s.government.erase("motion")
		elif week_number % 13 == 0 and not s.gone and s.suzerain != null and s.loyalty >= 80.0 \
				and week_number - s.vassal_since >= SERVED \
				and (game.family == null or s.suzerain != game.family.home and s != game.family.home) \
				and problem(game, s.suzerain, s) == "":
			make(game, s.suzerain, s, false)
