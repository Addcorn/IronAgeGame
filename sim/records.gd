class_name Records
extends RefCounted
## A weekly note of how your city and purse are doing, for the graphs, and the
## reasons behind each figure in words. Kept in the home city's government, so
## it is saved with the world.

## Weeks remembered.
const KEPT := 156
## The things recorded: key -> title.
const SERIES := {"treasury": "Your drachmae", "people": "People of your city", "food": "Weeks of food in store",
	"mood": "Contentment of your city", "loyalty": "Average loyalty of your vassals"}

## The towns sworn to your city.
static func _vassals(game: TerrainGame) -> Array:
	var home := game.family.home
	return game.settlements.filter(func(s: Settlement) -> bool: return not s.gone and s.suzerain == home)

## The figures as they stand.
static func now(game: TerrainGame) -> Dictionary:
	var home := game.family.home
	var found := {"treasury": game.household.treasury, "people": float(home.population),
		"food": home.food / maxf(home.food_need(), 0.001), "mood": home.satisfaction()}
	var vassals := _vassals(game)
	if not vassals.is_empty():
		var total := 0.0
		for s: Settlement in vassals:
			total += s.loyalty
		found.loyalty = total / vassals.size()
	return found

## Notes this week's figures.
static func week(game: TerrainGame) -> void:
	if game.family == null or game.household == null:
		return
	var kept: Array = game.family.home.government.get("records", [])
	var entry := now(game)
	entry.week = game.clock.week
	kept.append(entry)
	if kept.size() > KEPT:
		kept.pop_front()
	game.family.home.government["records"] = kept

## One figure over time, oldest first.
static func series(game: TerrainGame, what: String) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	for entry: Dictionary in game.family.home.government.get("records", []):
		if entry.has(what):
			found.append(float(entry[what]))
	return found

## Why a figure is what it is, one reason to a line.
static func why(game: TerrainGame, what: String) -> PackedStringArray:
	var home := game.family.home
	var found := PackedStringArray()
	match what:
		"treasury":
			found.append("Last week's usual income and upkeep: %+d drachmae." % game.household.last_change)
			for item: Dictionary in game.household.ledger.slice(0, 5):
				found.append("%+d: %s" % [int(item.amount), item.what])
		"people":
			if home.hunger > 0.01:
				found.append("People are going hungry: some die and others leave.")
			elif home.food > home.food_need() * Config.GROWTH_STORE_WEEKS:
				found.append("Stores are full enough for families to grow, about 1%% a year times %.1f." % home.growth_factor())
			else:
				found.append("No growth: under %d weeks of food in store." % Config.GROWTH_STORE_WEEKS)
			if game.war.armies.any(func(a: Dictionary) -> bool: return game.war.town(a.home) == home):
				found.append("Some of its men are away under arms.")
		"food":
			found.append("It eats %.1f tonnes a week and holds %.0f." % [home.food_need(), home.food])
			found.append("Its stores can keep %.0f weeks before food spoils." % Hardship.food_weeks(home))
			if home.blighted_until > game.clock.week:
				found.append("Blight has ruined the harvest.")
		"mood":
			var glory: float = game.household.intrigue.get("glory", 0.0)
			if absf(glory) >= 1.0:
				found.append("Your house's %s in war (%+d) sways the city's votes." % ["glory" if glory > 0 else "disgrace", roundi(glory)])
			if home.hunger > 0.01:
				found.append("Hunger is turning people against their rulers.")
			if Hardship.pinch(home) > 0.0:
				found.append("Goods they expect are missing: %s." % ", ".join(PackedStringArray(home.lacking.keys())))
			if home.is_occupied():
				found.append("It is occupied, which breeds unrest.")
			if found.is_empty():
				found.append("Nothing unusual troubles them; moods drift back to what is usual for each class.")
		"loyalty":
			var vassals := _vassals(game)
			if vassals.is_empty():
				found.append("No town is sworn to your city.")
			for s: Settlement in vassals:
				found.append("%s: %d%%%s" % [s.title, roundi(s.loyalty), ", hungry" if s.hunger > 0.01 else ""])
	return found
