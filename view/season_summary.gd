class_name SeasonSummary
extends RefCounted
## A short account of the season just ended: money, your city and the news. It
## never stops the clock.

const NEWS_MOST := 7

## Remembers how things stand, to measure the next season from.
static func take_stock(game: TerrainGame) -> void:
	game.household.stock = {"day": game.clock.day(), "treasury": game.household.treasury,
		"people": game.family.home.population}

## The account since stock was last taken, as lines.
static func lines(game: TerrainGame) -> PackedStringArray:
	var house := game.household
	var home := game.family.home
	var since: float = house.stock.day
	var change := int(house.treasury - house.stock.treasury)
	var found := PackedStringArray(["Purse: %d drachmae (%s%d)." % [int(house.treasury), "+" if change >= 0 else "", change]])
	var spent := {}
	for entry: Dictionary in house.ledger:
		if entry.day >= since and entry.amount < 0:
			spent[entry.what] = spent.get(entry.what, 0) - int(entry.amount)
	var names := spent.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return spent[a] > spent[b])
	for what: String in names.slice(0, 3):
		found.append("  spent %d: %s" % [spent[what], what])
	var people: int = home.population - int(house.stock.people)
	found.append("%s: %s people (%s%d), food for %d weeks, %d%% content." % [home.title, Settlement.commas(home.population),
		"+" if people >= 0 else "", people, int(home.food / maxf(home.food_need(), 0.001)), int(home.satisfaction())])
	# News of your own city first, then the wars of the world.
	var index := game.settlements.find(home)
	var recent := game.chronicle.entries.filter(func(e: Dictionary) -> bool: return e.day >= since)
	var near := recent.filter(func(e: Dictionary) -> bool: return int(e.place) == index or home.title in e.text)
	var wars := recent.filter(func(e: Dictionary) -> bool: return e.kind == "war" and e not in near)
	for e: Dictionary in (near + wars).slice(0, NEWS_MOST):
		found.append("- " + e.text)
	return found

## At the turn of a season, shows the account and starts the next.
static func week(game: TerrainGame, week_number: int) -> void:
	if game.household == null or game.family == null or game.chronicle == null:
		return
	if game.household.stock.is_empty():
		take_stock(game)
	if week_number % 13 != 0:
		return
	if game.household.summary and game.clock.fast <= 0.0 and game.hud.visible:
		var w := EventWindow.new("The season past")
		w.kind = "season"
		w.passive = true  # closing it has nothing to do with the clock
		w.text("\n".join(lines(game)))
		w.choice("Close", Callable())
		w.choice("Don't show these again", func() -> void: game.household.summary = false)
		var shown := game.hud.popup(w)
		_place.call_deferred(shown)
	take_stock(game)

## Puts it in the bottom left corner, clear of town pages and the lists on the right.
static func _place(window: Control) -> void:
	if is_instance_valid(window):
		var view := window.get_viewport_rect().size
		window.position = Vector2(12.0, view.y - window.size.y - 72.0)
