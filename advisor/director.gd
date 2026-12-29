class_name Director
extends RefCounted
## Holds what each city has been advised to aim for, like the director in a
## stealth game: it sees more than the player's rivals do and nudges them with
## goals, but the game's own AI has to carry them out. That AI doesn't exist yet,
## so for now objectives are only recorded and checked off if they come true.

const LASTS := 52          ## weeks before old advice is forgotten
## Weeks of food a city should hold before the reserve aim counts as done.
const RESERVE_WEEKS := 26

var advice := {}  ## city name -> {"source", "week", "assessment", "objectives"}
## The running game.
var _game: TerrainGame

## Remembers the game it is advising.
func _init(game: TerrainGame) -> void:
	_game = game

## Checks a reply against the report it answers and keeps what survives.
## Returns the reasons for anything refused.
func accept(city: Settlement, reply: Dictionary, asked: Dictionary, source: String) -> PackedStringArray:
	var checked := Advice.check(reply, asked.report)
	for aim: Dictionary in checked.objectives:
		aim["done"] = false
		if asked.places.has(aim.target):
			var tile: Vector2i = asked.places[aim.target]
			aim["at"] = [tile.x, tile.y]
	advice[city.title] = {"source": source, "week": _game.clock.week, "date": _game.clock.date_text(),
		"assessment": checked.assessment, "objectives": checked.objectives}
	GameLog.write("TEST", "Advice for %s from %s: %s" % [city.title, source,
		", ".join(PackedStringArray(checked.objectives.map(func(a: Dictionary) -> String:
			return ("%s %s" % [a.type, a.target]).strip_edges())))])
	for why in checked.dropped:
		GameLog.write("TEST", "  refused: " + why)
	_mark_done(city.title)
	return checked.dropped

## Once a week: forget stale advice and note what has come about.
func review(week: int) -> void:
	for name: String in advice.keys():
		if week - int(advice[name].week) >= LASTS:
			advice.erase(name)
		else:
			_mark_done(name)

## Ticks off any of a city's objectives that have now been met.
func _mark_done(name: String) -> void:
	var city := _named(name)
	if city == null:
		return
	for aim: Dictionary in advice[name].objectives:
		match aim.type:
			"build_food_reserve":
				aim.done = city.food >= city.food_need() * RESERVE_WEEKS
			"make_vassal":
				var other := _named(aim.target)
				aim.done = other != null and other.suzerain == city

## The settlement with this name, or null.
func _named(name: String) -> Settlement:
	for s in _game.settlements:
		if s.title == name:
			return s
	return null
