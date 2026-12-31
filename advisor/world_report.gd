class_name WorldReport
extends RefCounted
## Sums up one city's situation for an advisor, small enough to send to a
## language model: a few thousand words at most, and no map.

## How many neighbouring cities to describe.
const NEIGHBOURS := 10
const KM := Config.TILE_METRES / 1000.0  ## km per tile

## {"report": ..., "places": {target name -> tile}} - places are kept back, so
## the game knows where a named thing is without trusting the reply for it.
static func build(game: TerrainGame, city: Settlement) -> Dictionary:
	var places := {}
	var centre := city.overlord if city.overlord != null else city
	var zone := game.settlements.filter(func(s: Settlement) -> bool:
		return s == centre or s.overlord == centre)
	zone.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	var held := {}
	var zone_people := 0
	for s: Settlement in zone:
		zone_people += s.population
		held.merge(_materials(game, s.pos / Config.DETAIL))
	var missing := Advice.MATERIALS.filter(func(m: String) -> bool: return not held.has(m))

	var sites := []
	for found: Dictionary in Sites.harbours(game, city):
		var id := "site_%d" % (sites.size() + 1)
		var tile: Vector2i = found.cell * Config.DETAIL
		places[id] = tile
		var nearest: Settlement = found.nearest
		sites.append({"id": id, "km": _km(city.pos, tile), "across_sea": game.island_at(tile) != city.island,
			"harbour": "excellent" if found.harbour > 0.8 else ("sheltered" if found.harbour > 0.5 else "exposed"),
			"farming": Fertility.describe(found.fertility),
			"materials": _materials(game, found.cell).keys(),
			"nearest_settlement": nearest.title, "nearest_km": _km(nearest.pos, tile)})

	var others := game.towns().filter(func(s: Settlement) -> bool:
		return s != centre and s.overlord == null and s.type >= Config.ZONE_MIN_TYPE)
	others.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return (a.pos - city.pos).length_squared() < (b.pos - city.pos).length_squared())
	var neighbours := []
	for s: Settlement in others.slice(0, NEIGHBOURS):
		places[s.title] = s.pos
		var people := 0
		for member in game.settlements:
			if member == s or member.overlord == s:
				people += member.population
		var tie := "independent"
		if s.suzerain == centre:
			tie = "our vassal"
		elif centre.suzerain == s:
			tie = "we are its vassal"
		elif s.suzerain != null:
			tie = "vassal of " + s.suzerain.title
		neighbours.append({"name": s.title, "city_population": s.population, "zone_population": people,
			"km": _km(city.pos, s.pos), "across_sea": s.island != city.island, "culture": s.main_culture(),
			"tie": tie, "food_weeks": _weeks(s), "materials": _materials(game, s.pos / Config.DETAIL).keys()})

	var classes := {}
	for c in Pop.SocialClass.values():
		classes[Pop.CLASS_NAMES[c]] = city.class_total(c)
	var report := {
		"date": game.clock.date_text(),
		"city": {"name": city.title, "type": city.type_name(), "standing": city.status_text(),
			"culture": city.main_culture(), "population": city.population, "classes": classes,
			"satisfaction_percent": roundi(city.satisfaction()), "food_weeks": _weeks(city),
			"going_hungry": city.hunger > 0.01, "food_grown_last_week_t": roundi(city.produced),
			"food_brought_in_last_week_t": roundi(city.traded), "farmland_hectares": city.farmland_hectares,
			"farming": Fertility.describe(city.fertility), "materials": _materials(game, city.pos / Config.DETAIL)},
		"zone": {"settlements": zone.size(), "population": zone_people, "materials": held,
			"materials_lacking": missing},
		"neighbours": neighbours,
		"colony_sites": sites,
	}
	report["setting"] = _setting(game, centre)
	return {"report": report, "places": places}

## The story the city is in: its nation's goals, its house's if it is the
## player's, and who it is at war with.
static func _setting(game: TerrainGame, centre: Settlement) -> Dictionary:
	var out := {"scenario": Scenario.id if Scenario.active() else "sandbox",
		"at_war_with": game.leagues.enemies(centre).slice(0, 12).map(func(s: Settlement) -> String: return s.title)}
	if Scenario.active():
		var nation := Histories.nation(centre)
		out["nation"] = nation.name
		out["standing_goals"] = nation.goals
		out["year_bc"] = int(Scenario.info().year) - game.clock.year() + 1
		out["history_may_differ"] = true
		for name: String in Histories.nations():
			if name == nation.name and centre.overlord == null:
				out["goal_progress"] = game.objectives.report(game.objectives._goals(name, nation.goals, centre))
	if game.family != null and game.family.home == centre:
		out["player_house_goals"] = game.objectives.report(game.objectives.house_goals())
	return out

## Material -> richness within a day's work of a place, with the salts as one.
static func _materials(game: TerrainGame, cell: Vector2i) -> Dictionary:
	var best := {}
	var found := game.world.deposits.nearby(cell)
	for name: String in Deposits.FILE_NAMES:
		var kind: int = Deposits.FILE_NAMES[name]
		if found.has(kind):
			var shown := "salt" if kind >= Deposits.ROCK_SALT else name
			best[shown] = maxi(best.get(shown, 0), found[kind][1])
	for name: String in best:
		best[name] = Deposits.RICHNESS[best[name]]
	return best

## Weeks of food a settlement has in store.
static func _weeks(s: Settlement) -> int:
	return roundi(s.food / maxf(s.food_need(), 0.000001))

## Distance between two tiles in km, to one decimal place.
static func _km(a: Vector2i, b: Vector2i) -> float:
	return snappedf(Vector2(a - b).length() * KM, 0.1)
