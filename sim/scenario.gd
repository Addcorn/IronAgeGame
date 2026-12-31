class_name Scenario
extends RefCounted
## A set piece: a fixed map, historical houses and rulers, and an opening. The
## static fields say which one is being played; "" means a sandbox game.
##
## Anything the game had to make up is marked with a dagger when the debug
## option is on, so it can be told apart from what is recorded.

## The scenarios on offer.
const LIST := [{"id": "peloponnesian_war", "name": "The Peloponnesian War", "year": 431,
	"map": "res://maps/scenarios/peloponnesian_war.json",
	"full_map": "res://maps/scenarios/peloponnesian_war_full.json",
	"about": "Athens and the Delian League against Sparta and the Peloponnesian League. War comes in 431 BC."}]
## The mark put after made-up names when debugging.
const MADE_UP := " †"
## Share of a sandbox world's villages and hamlets added between the listed cities.
const FILL := 0.6
## Least farmland a scenario town is credited with, against its full need.
const FIELDS := 1.1

static var id := ""           ## the scenario being played, or ""
static var fantasy := false   ## other races live in their own lands
static var full := false      ## the wide map with the west, not Greece alone
static var early := true      ## start before the war, and live through its causes
## The year BC an early start begins in, in the autumn.
const EARLY_YEAR := 434
static var debug := false     ## made-up things are marked

## Whether a scenario is being played.
static func active() -> bool:
	return id != ""

## The entry in LIST for the scenario being played, or {}.
static func info() -> Dictionary:
	for entry: Dictionary in LIST:
		if entry.id == id:
			var shown := entry.duplicate()
			if full:
				shown.map = entry.full_map
			if early:
				shown.year = EARLY_YEAR
			return shown
	return {}

## A name, marked if it was invented and the game is being debugged.
static func made_up(name: String) -> String:
	return name + MADE_UP if active() and debug and not name.ends_with(MADE_UP) else name

## How many real kilometres one kilometre of this map stands for, so that riders,
## carts and armies take as long as they really would.
static func km_scale(data: Dictionary, size: Vector2i) -> float:
	if not active() or not data.has("bounds"):
		return 1.0
	return 1000.0 / (Config.TILE_METRES * Config.DETAIL) / CustomMap.cells_per_km(data, size)

## Settles who lives in each listed place, before the world is built.
static func prepare(data: Dictionary) -> void:
	for place: Dictionary in data.get("settlements", []):
		place["race"] = place.get("fantasy_race", "Human") if fantasy else "Human"

## Gives the places the game added the race of their nearest listed neighbour.
static func people(settlements: Array[Settlement]) -> void:
	var listed := settlements.filter(func(s: Settlement) -> bool: return s.listed)
	for s in settlements:
		if s.listed:
			continue
		var nearest: Settlement = null
		for o: Settlement in listed:
			if nearest == null or s.pos.distance_squared_to(o.pos) < s.pos.distance_squared_to(nearest.pos):
				nearest = o
		s.set_race = nearest.set_race if nearest != null else "Human"

## The culture of each listed place; unlisted places take the nearest one's.
const CULTURE_OF := {
	"Athenian": ["Athens", "Piraeus", "Eleusis", "Decelea", "Acharnae", "Marathon", "Thorikos", "Salamis",
		"Hephaestia", "Myrina", "Imbros", "Scyros"],
	"Euboean": ["Himera", "Catana", "Leontini", "Messana", "Naxos in Sicily", "Rhegium", "Neapolis", "Cumae", "Elea",
		"Oropus", "Chalcis", "Eretria", "Histiaea", "Carystus", "Torone", "Mende", "Scione",
		"Methone", "Olynthus"],
	"Cycladic": ["Andros", "Tenos", "Delos", "Ceos", "Siphnos", "Paros", "Naxos", "Ios", "Amorgos",
		"Thasos", "Eion", "Stagira", "Acanthus", "Amphipolis"],
	"Ionian": ["Chios", "Samos", "Phocaea", "Clazomenae", "Erythrae", "Teos", "Colophon", "Ephesus",
		"Priene", "Miletus", "Halicarnassus", "Smyrna", "Magnesia", "Cyzicus", "Lampsacus", "Abydos",
		"Sigeum", "Perinthus", "Maronea", "Abdera", "Cardia", "Samothrace", "Phaselis"],
	"Spartan": ["Sparta", "Amyclae", "Gytheion", "Sellasia", "Epidaurus Limera", "Cythera", "Thuria",
		"Mothone", "Cyparissia"],
	"Achaean Helot": ["Helos"], "Messenian": ["Messene", "Naupactus", "Pylos"],
	"Argive": ["Argos", "Epidaurus", "Troezen", "Hermione", "Phlius"],
	"Corinthian": ["Syracuse", "Acrae", "Casmenae", "Camarina",
		"Corinth", "Sicyon", "Corcyra", "Ambracia", "Leucas", "Anactorium", "Potidaea",
		"Apollonia", "Epidamnus", "Aegina"],
	"Megarian": ["Selinus", "Megara Hyblaea", "Minoa",
		"Megara", "Chalcedon", "Byzantium", "Selymbria"],
	"Cretan": ["Cnossus", "Gortyn", "Lyctus", "Cydonia", "Phaestus", "Praesus"],
	"Rhodian": ["Gela", "Akragas", "Lipara",
		"Cos", "Ialysus", "Camirus", "Lindus", "Carpathos", "Cnidus"],
	"Island Dorian": ["Melos", "Thera", "Astypalaea"],
	"Boeotian": ["Thebes", "Tanagra", "Thespiae", "Orchomenus", "Haliartus", "Coronea", "Plataea"],
	"Thessalian": ["Larissa", "Pharsalus", "Pherae", "Tricca", "Pagasae", "Trachis"],
	"Lesbian": ["Mytilene", "Methymna", "Cyme", "Assos", "Antandros", "Sestos", "Aenus"],
	"Arcadian": ["Tegea", "Mantinea", "Orchomenus in Arcadia", "Heraea"],
	"Achaean": ["Croton", "Metapontum", "Poseidonia", "Thurii",
		"Patrae", "Aegium", "Dyme", "Pellene", "Zacynthus", "Cranii", "Pale",
		"Same", "Pronni"],
	"Elean": ["Elis", "Olympia", "Lepreum"],
	"Phocian": ["Delphi", "Elateia"], "Locrian": ["Locri",
		"Opus", "Amphissa"], "Aetolian": ["Thermum"],
	"Acarnanian": ["Stratus", "Oeniadae"],
	"Tarentine": ["Taras", "Heraclea in Italy"], "Sicel": ["Henna", "Morgantina"], "Italic": ["Capua"],
	"Roman": ["Rome"], "Phoenician": ["Motya", "Panormus", "Solus", "Eryx"],
	"Macedonian": ["Aegae", "Pella", "Pydna", "Dium", "Beroea", "Therme"],
	"Epirote": ["Dodona", "Phoenice"], "Illyrian": ["Lychnidos"],
	"Thracian": ["Heraclea", "Uscudama", "Cypsela"],
	"Carian": ["Alabanda", "Caunus"], "Lycian": ["Xanthus"], "Lydian": ["Sardis"],
	"Mysian": ["Pergamum", "Adramyttium", "Dascylium"], "Phrygian": ["Gordium", "Celaenae", "Colossae"],
}
## Places run from Persia, whose great landowners are Persians.
const PERSIAN_RULED := ["Sardis", "Dascylium", "Celaenae", "Gordium", "Colossae", "Pergamum", "Adramyttium"]

## Gives everyone born in a Greek or Anatolian place its own culture in place
## of a broad one. A made-up world gives each city state a Greek culture that
## its zone and colonies share.
static func subcultures(settlements: Array[Settlement], seed_number: int) -> void:
	var named := {}
	for culture: String in CULTURE_OF:
		for title: String in CULTURE_OF[culture]:
			named[title] = culture
	for place: Dictionary in CustomMap.read(info().get("map", "")).data.get("settlements", []):
		if place.has("subculture") and Cultures.TREE.has(place.subculture):
			named[place.name] = place.subculture
	var listed := settlements.filter(func(s: Settlement) -> bool: return s.listed and named.has(s.title))
	var chosen := {}
	for n in settlements.size():
		var s := settlements[n]
		var culture := ""
		if s.listed and named.has(s.title):
			culture = named[s.title]
		elif active():
			var nearest: Settlement = null
			for o: Settlement in listed:
				if nearest == null or s.pos.distance_squared_to(o.pos) < s.pos.distance_squared_to(nearest.pos):
					nearest = o
			culture = named[nearest.title] if nearest != null else ""
		elif s.main_culture() == "Hellenic":
			var root := s
			for hop in 4:
				var up: Settlement = root.overlord if root.overlord != null else root.parent
				if up == null or up == root:
					break
				root = up
			culture = Cultures.SANDBOX[absi(hash([seed_number, root.title])) % Cultures.SANDBOX.size()]
		if culture != "":
			chosen[s] = culture
	for s: Settlement in chosen:
		var foreign: bool = Cultures.TREE[chosen[s]][0] != "Hellenes"
		for pop in s.pops:
			if pop.origin == "" and (pop.culture == "Hellenic" or (foreign and s.listed
					and pop.social_class != Pop.SocialClass.SLAVE)):
				pop.culture = chosen[s]
			if s.listed and s.title in PERSIAN_RULED and pop.social_class == Pop.SocialClass.HIGH:
				pop.culture = "Persian"
	var by_title := {}
	for s: Settlement in chosen:
		by_title[s.title] = chosen[s]
	for s in settlements:  # incomers bring the culture of where they came from
		for pop in s.pops:
			if pop.culture == "Hellenic" and by_title.has(pop.origin):
				pop.culture = by_title[pop.origin]

## The share of each people among slaves bought in from abroad, by the part of
## the world a town is in. These are estimates: see TODO.md.
const SLAVE_MIX := {
	"aegean": {"Thracian": 50, "Carian": 20, "Phrygian": 12, "Lydian": 10, "Illyrian": 8},
	"north_west": {"Illyrian": 60, "Thracian": 30, "Phrygian": 10},
	"north": {"Thracian": 70, "Illyrian": 20, "Phrygian": 10},
	"asia": {"Carian": 35, "Phrygian": 30, "Lydian": 20, "Thracian": 15},
	"west": {"Sicel": 45, "Italic": 35, "Thracian": 20},
}
## The same for free foreigners living in a town.
const SETTLER_MIX := {
	"greek": {"Ionian": 30, "Corinthian": 25, "Cycladic": 20, "Phoenician": 15, "Egyptian": 10},
	"west": {"Corinthian": 30, "Euboean": 30, "Phoenician": 20, "Italic": 20},
}

## Which of SLAVE_MIX a place falls in.
static func _part_of_world(at: Array) -> String:
	if at[0] < 19.0:
		return "west"
	if at[0] > 26.3:
		return "asia"
	if at[1] > 40.0:
		return "north"
	if at[0] < 21.5 and at[1] > 38.5:
		return "north_west"
	return "aegean"

## Splits a group into one group for each people in the mix, by their shares.
static func _split_among(pop: Pop, mix: Dictionary) -> Array[Pop]:
	var total := 0
	for culture: String in mix:
		total += mix[culture]
	var made: Array[Pop] = []
	var left := pop.number
	var names := mix.keys()
	for n in names.size():
		var number: int = left if n == names.size() - 1 else mini(roundi(pop.number * mix[names[n]] / float(total)), left)
		left -= number
		if number > 0:
			made.append(Pop.new(pop.social_class, names[n], pop.race, pop.religion, number, pop.satisfaction))
	return made

## A world is first peopled with foreigners from anywhere. This replaces them
## with a mix of the peoples really met where each town stands: slaves mostly
## Thracians and Anatolians, free settlers mostly other Greeks.
static func cultures(settlements: Array[Settlement], data: Dictionary) -> void:
	var places := {}
	for place: Dictionary in data.get("settlements", []):
		places[place.name] = place.at
	var listed := settlements.filter(func(s: Settlement) -> bool: return s.listed and places.has(s.title))
	for s in settlements:
		var nearest: Settlement = null
		for o: Settlement in listed:
			if nearest == null or s.pos.distance_squared_to(o.pos) < s.pos.distance_squared_to(nearest.pos):
				nearest = o
		if nearest == null:
			continue
		var part := _part_of_world(places[nearest.title])
		var home := s.main_culture()
		var kept: Array[Pop] = []
		for pop in s.pops:
			if pop.culture == "Hellenic" or pop.culture == home:
				kept.append(pop)
				continue
			var bound := pop.social_class == Pop.SocialClass.SLAVE or pop.social_class == Pop.SocialClass.REFUGEE
			var mix: Dictionary = SLAVE_MIX[part] if bound else SETTLER_MIX["west" if part == "west" else "greek"]
			kept.append_array(_split_among(pop, mix))
		s.pops = kept
		s.recount()

## The year as written on screen, counting down towards nought.
static func year_words(year: int) -> String:
	return "%d BC" % (int(info().year) - year + 1) if active() else "Year %d" % year

## Which side a listed city starts on: "D" the Delian League, "P" the
## Peloponnesian, "A" an ally of Athens, "N" neutral.
static func side_of(title: String) -> String:
	for place: Dictionary in CustomMap.read(info().get("map", "")).data.get("settlements", []):
		if place.name == title:
			return place.side
	return "N"

## The places that really were part of another city's state. Every other
## listed place runs itself, however close its greater neighbour lies.
const SUBJECTS := {
	"Athens": ["Piraeus", "Eleusis", "Acharnae", "Marathon", "Thorikos", "Salamis", "Oropus", "Decelea"],
	"Sparta": ["Amyclae", "Gytheion", "Helos", "Sellasia", "Epidaurus Limera", "Messene", "Thuria", "Mothone",
		"Cythera", "Cyparissia", "Pylos"],
	"Mytilene": ["Assos", "Antandros"],
	"Elis": ["Olympia"],
}

## Settlement number -> the number of the city it belongs to (-1: its own), for
## every listed place. Zones of influence only decide this for the others.
static func ties(settlements: Array[Settlement]) -> Dictionary:
	var number := {}
	for n in settlements.size():
		if settlements[n].listed:
			number[settlements[n].title] = n
	var found := {}
	for title: String in number:
		found[number[title]] = -1
	for city: String in SUBJECTS:
		for title: String in SUBJECTS[city]:
			if number.has(title) and number.has(city):
				found[number[title]] = number[city]
	for place: Dictionary in CustomMap.read(info().get("map", "")).data.get("settlements", []):
		if number.has(place.name) and number.has(place.get("subject_of", "")):
			found[number[place.name]] = number[place.subject_of]
	return found

## The two leagues, Athens's separate pacts, and the war they begin with.
static func found_leagues(game: TerrainGame) -> void:
	var sides := {"D": [], "P": [], "A": [], "N": []}
	var named := {}
	for place: Dictionary in CustomMap.read(info().map).data.settlements:
		named[place.name] = place.side
	for s: Settlement in game.settlements:
		if not s.gone and s.listed and named.has(s.title) and s.overlord == null:
			sides[named[s.title]].append(s)
	var head := func(members: Array, title: String) -> void:
		for s: Settlement in members:
			if s.title == title:
				members.erase(s)
				members.push_front(s)
				return
	head.call(sides.D, "Athens")
	head.call(sides.P, "Sparta")
	var leagues := game.leagues
	var delian := leagues.found_one("Delian League", "league", sides.D, "3f7fd0",
		{"wars": "bound", "changes": "leader", "ties": "leader", "dues": "light", "treasury": "delos"})
	delian.coin = 6000.0
	delian["guessed"] = true
	leagues.found_one("Peloponnesian League", "league", sides.P, "c0453a",
		{"wars": "vote", "changes": "council", "ties": "free", "dues": "none", "treasury": "leader"})
	var athens: Settlement = sides.D[0]
	for s: Settlement in sides.A:  # Athens's friends outside the tribute
		var kind := "defensive" if s.title == "Corcyra" else "full"
		if early and s.title == "Corcyra":
			continue  # that alliance is one of the things still to happen
		leagues.found_one("%s of Athens and %s" % [Leagues.KINDS[kind][0], s.title], kind, [athens, s], "5fa8b8")
	if not early:
		begin_war(game)
	for members: Array in [sides.D, sides.P]:
		for s: Settlement in members:
			if s != members[0]:
				game.opinions.change(s, members[0], 10.0)
				game.opinions.change(members[0], s, 15.0)

## Opens the war between Sparta's league and Athens with all her friends.
static func begin_war(game: TerrainGame) -> void:
	var leagues := game.leagues
	var peloponnese: Array = []
	var athenians: Array = []
	for entry: Dictionary in leagues.list:
		var held := leagues.members(entry)
		if held.is_empty():
			continue
		if entry.name == "Peloponnesian League":
			peloponnese = held
		elif entry.name == "Delian League" or (held[0].title == "Athens" and entry.name.contains("Athens")):
			for s in held:
				if s not in athenians:
					athenians.append(s)
	if peloponnese.is_empty() or athenians.is_empty() or leagues.hostile(peloponnese[0], athenians[0]):
		return
	leagues.open_war(peloponnese, athenians, game.clock.day())
	for a: Settlement in peloponnese:
		for b: Settlement in athenians:
			game.opinions.change(a, b, -40.0)
			game.opinions.change(b, a, -40.0)

## The event that sets the scene, told from the player's side.
static func opening(game: TerrainGame) -> EventWindow:
	var home := game.family.home
	var side := side_of(home.overlord.title if home.overlord != null else home.title)
	var w := EventWindow.new("Uneasy peace, %d BC" % EARLY_YEAR if early else "The war begins, 431 BC", "aegean")
	w.kind = "opening"
	w.text("Fifty years ago Athens and Sparta turned the Persians back together. Since then the league Athens founded at Delos to carry on that war has become her empire: the allies pay tribute, their treasury has grown fat, and those who try to leave are besieged.")
	w.text("Sworn for thirty years, the peace with Sparta has lasted barely twelve. In the north-west Corinth and Corcyra have come to blows over Epidamnos, and Corinth is building ships as fast as the timber comes. You have perhaps two summers to make friends, fill your stores and choose where you will stand." if early else "Sparta and her Peloponnesian allies have watched with growing dread. Corinth is bitter over Corcyra's alliance with Athens and the siege of her colony Potidaea; Megara is starved by an Athenian ban from every harbour of the empire. This spring the Thebans fell upon Plataea by night. The Thirty Years' Peace is broken, and King Archidamos is gathering the army at the Isthmus.")
	var stake: String
	match side:
		"D", "A":
			stake = "Your hope: to keep the sea, the tribute and the allies. Hold behind your walls, let the fleet strike the Peloponnesian coast, and outlast them. If Athens wins, no power in Hellas can gainsay her, and your house will rise with her."
		"P":
			stake = "Your hope: to free the Greeks from Athens, as the heralds put it, and to humble a rival before she grows beyond reach. Waste Attica, raise her subjects in revolt, and win a place for your house in the new order."
		_:
			stake = "Your hope: to come through with your freedom and a profit. Both leagues will court you and threaten you by turns. Choose your moment, or your friend, with care."
	w.text(stake)
	w.choice("So it begins", Callable())
	return game.hud.popup(w)
