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
	"about": "431 BC. Athens and the Delian League against Sparta and the Peloponnesian League."}]
## The mark put after made-up names when debugging.
const MADE_UP := " †"
## Share of a sandbox world's villages and hamlets added between the listed cities.
const FILL := 0.6
## Least farmland a scenario town is credited with, against its full need.
const FIELDS := 1.1

static var id := ""           ## the scenario being played, or ""
static var fantasy := false   ## other races live in their own lands
static var debug := false     ## made-up things are marked

## Whether a scenario is being played.
static func active() -> bool:
	return id != ""

## The entry in LIST for the scenario being played, or {}.
static func info() -> Dictionary:
	for entry: Dictionary in LIST:
		if entry.id == id:
			return entry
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

## Peoples met around the Aegean, as slaves, hired hands and settlers.
const NEIGHBOURS := ["Thracian", "Illyrian", "Persian"]

## The culture of each listed place; unlisted places take the nearest one's.
const CULTURE_OF := {
	"Athenian": ["Athens", "Piraeus", "Eleusis", "Acharnae", "Marathon", "Thorikos", "Salamis",
		"Hephaestia", "Myrina", "Imbros", "Scyros"],
	"Euboean": ["Oropus", "Chalcis", "Eretria", "Histiaea", "Carystus", "Torone", "Mende", "Scione",
		"Methone", "Olynthus"],
	"Cycladic": ["Andros", "Tenos", "Delos", "Ceos", "Siphnos", "Paros", "Naxos", "Ios", "Amorgos",
		"Thasos", "Eion", "Stagira", "Acanthus", "Amphipolis"],
	"Ionian": ["Chios", "Samos", "Phocaea", "Clazomenae", "Erythrae", "Teos", "Colophon", "Ephesus",
		"Priene", "Miletus", "Halicarnassus", "Smyrna", "Magnesia", "Cyzicus", "Lampsacus", "Abydos",
		"Sigeum", "Perinthus", "Maronea", "Abdera", "Cardia", "Samothrace", "Phaselis"],
	"Spartan": ["Sparta", "Amyclae", "Gytheion", "Sellasia", "Epidaurus Limera", "Cythera", "Thuria",
		"Mothone", "Cyparissia"],
	"Achaean Helot": ["Helos"], "Messenian": ["Messene", "Naupactus"],
	"Argive": ["Argos", "Epidaurus", "Troezen", "Hermione", "Phlius"],
	"Corinthian": ["Corinth", "Sicyon", "Corcyra", "Ambracia", "Leucas", "Anactorium", "Potidaea",
		"Apollonia", "Epidamnus", "Aegina"],
	"Megarian": ["Megara", "Chalcedon", "Byzantium", "Selymbria"],
	"Cretan": ["Cnossus", "Gortyn", "Lyctus", "Cydonia", "Phaestus", "Praesus"],
	"Rhodian": ["Cos", "Ialysus", "Camirus", "Lindus", "Carpathos", "Cnidus"],
	"Island Dorian": ["Melos", "Thera", "Astypalaea"],
	"Boeotian": ["Thebes", "Tanagra", "Thespiae", "Orchomenus", "Haliartus", "Coronea", "Plataea"],
	"Thessalian": ["Larissa", "Pharsalus", "Pherae", "Tricca", "Pagasae", "Trachis"],
	"Lesbian": ["Mytilene", "Methymna", "Cyme", "Assos", "Antandros", "Sestos", "Aenus"],
	"Arcadian": ["Tegea", "Mantinea", "Orchomenus in Arcadia", "Heraea"],
	"Achaean": ["Patrae", "Aegium", "Dyme", "Pellene", "Zacynthus", "Cranii"],
	"Elean": ["Elis", "Olympia", "Lepreum"],
	"Phocian": ["Delphi", "Elateia"], "Locrian": ["Opus", "Amphissa"], "Aetolian": ["Thermum"],
	"Acarnanian": ["Stratus"],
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
			if pop.origin == "" and (pop.culture == "Hellenic" or (foreign and s.listed)):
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

## Swaps the peoples of far-off lands for those who really lived nearby.
static func cultures(settlements: Array[Settlement]) -> void:
	for n in settlements.size():
		for pop in settlements[n].pops:
			if pop.culture != "Hellenic" and not pop.culture in NEIGHBOURS:
				pop.culture = NEIGHBOURS[absi(hash(pop.culture) + n) % NEIGHBOURS.size()]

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
	"Athens": ["Piraeus", "Eleusis", "Acharnae", "Marathon", "Thorikos", "Salamis", "Oropus"],
	"Sparta": ["Amyclae", "Gytheion", "Helos", "Sellasia", "Epidaurus Limera", "Messene", "Thuria", "Mothone",
		"Cythera", "Cyparissia"],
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
		leagues.found_one("%s of Athens and %s" % [Leagues.KINDS[kind][0], s.title], kind, [athens, s], "5fa8b8")
	var athenians: Array = sides.D.duplicate()
	athenians.append_array(sides.A)
	leagues.open_war(sides.P, athenians, game.clock.day())
	for a: Settlement in sides.P:
		for b: Settlement in athenians:
			game.opinions.change(a, b, -40.0)
			game.opinions.change(b, a, -40.0)
	for members: Array in [sides.D, sides.P]:
		for s: Settlement in members:
			if s != members[0]:
				game.opinions.change(s, members[0], 10.0)
				game.opinions.change(members[0], s, 15.0)

## The event that sets the scene, told from the player's side.
static func opening(game: TerrainGame) -> EventWindow:
	var home := game.family.home
	var side := side_of(home.overlord.title if home.overlord != null else home.title)
	var w := EventWindow.new("The war begins, 431 BC", "aegean")
	w.kind = "opening"
	w.text("Fifty years ago Athens and Sparta turned the Persians back together. Since then the league Athens founded at Delos to carry on that war has become her empire: the allies pay tribute, their treasury has grown fat, and those who try to leave are besieged.")
	w.text("Sparta and her Peloponnesian allies have watched with growing dread. Corinth is bitter over Corcyra's alliance with Athens and the siege of her colony Potidaea; Megara is starved by an Athenian ban from every harbour of the empire. This spring the Thebans fell upon Plataea by night. The Thirty Years' Peace is broken, and King Archidamos is gathering the army at the Isthmus.")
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
