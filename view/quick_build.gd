class_name QuickBuild
extends RefCounted
## Building in a few clicks, in the manner of EU4: choose what to put up, then
## click where it should go, on your town's plan or on any city on the map.
## It is the same order your house could always give (see Household), so the
## builders still have to get there and do the work.

const PLAIN := ["Warehouse", "Granary", "Market"]  ## buildings that aren't workshops

## Everything that could be built somewhere: plain buildings, then workshops.
static func all_kinds() -> Array:
	var out: Array = PLAIN.duplicate()
	for industry: Dictionary in Goods.industries():
		out.append(industry.name)
	return out

## Whether this city could take one at all (cheap enough to ask every frame).
static func suits(city: Settlement, what: String) -> bool:
	if city.gone:
		return false
	if what == "Granary":
		return city.granaries < Config.GRANARIES_MOST
	if what == "Market":
		return not city.market_hall
	if what == "Warehouse":
		return true
	return Workshops.suits(city, Goods.industry(what))

## The kinds your town could take now.
static func kinds_for(city: Settlement) -> Array:
	return all_kinds().filter(func(what: String) -> bool: return suits(city, what))

## Why it can't be ordered there, or "".
static func why(game: TerrainGame, city: Settlement, what: String) -> String:
	if not suits(city, what):
		return "%s can't take one." % city.title
	var q := game.household.quote("build", {"to": city, "industry": what, "house": -1})
	if q.why != "":
		return q.why
	return "" if game.household.treasury >= q.cost else "It costs %d drachmae." % q.cost

## Orders it. Returns what to tell the player.
static func build(game: TerrainGame, city: Settlement, what: String) -> String:
	var problem := why(game, city, what)
	if problem != "":
		return problem
	var order := {"to": city, "industry": what, "house": -1}
	var q := game.household.quote("build", order)
	game.household.send("build", order)
	return "%s ordered in %s for %d drachmae, ready in about %s." % [what, city.title, q.cost,
		Words.days(ceili(q.days + q.work))]

## The button words for a kind in your own town.
static func words(game: TerrainGame, city: Settlement, what: String) -> String:
	var q := game.household.quote("build", {"to": city, "industry": what, "house": -1})
	return "%s  (%d drachmae)" % [what, q.cost]

## A small window listing every building. Picking one starts building mode.
static func open(game: TerrainGame) -> void:
	if game.household == null:
		return
	var window := EventWindow.new("Quick build", "order")
	window.key = "quick_build"
	window.text("Pick a building, then click any ringed city on the map. Click as many as you like; Esc or right-click stops.")
	for what: String in all_kinds():
		window.choice(what, func() -> void: game.hud.start_building(what))
	window.choice("Close", Callable())
	game.hud.popup(window)
