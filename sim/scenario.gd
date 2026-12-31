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
