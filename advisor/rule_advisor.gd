class_name RuleAdvisor
extends RefCounted
## The advisor built into the game: a few plain rules over the same report a
## language model would get, answering in the same form. It works offline and
## for free, and is what the game falls back on.

## Most wanted first.
const NEEDED := ["iron", "salt", "timber", "copper", "tin", "stone"]

## Returns aims for the city in this report.
static func advise(report: Dictionary) -> Dictionary:
	var aims := []
	var city: Dictionary = report.city
	if city.going_hungry or city.food_weeks < 20:
		aims.append(_aim("build_food_reserve", "", 1, "Only %d weeks of food in store." % city.food_weeks))
	var lacking: Array = NEEDED.filter(func(m: String) -> bool: return m in report.zone.materials_lacking)
	# The colony that brings the most: what we lack, then shelter and soil.
	var best := {}
	var best_score := 0.0
	for site: Dictionary in report.colony_sites:
		var brings: Array = lacking.filter(func(m: String) -> bool: return m in site.materials)
		var score: float = brings.size() * 3.0 \
			+ {"excellent": 3.0, "sheltered": 2.0, "exposed": 0.0}[site.harbour] \
			+ {"rich": 2.0, "good": 1.5, "fair": 1.0, "poor": 0.0}[site.farming]
		if score > best_score:
			best_score = score
			best = {"site": site, "brings": brings}
	if not best.is_empty() and best_score >= 4.0 and city.population >= 5000:
		var why := "%s harbour, %s farming, %.0f km away" % [best.site.harbour.capitalize(),
			best.site.farming, best.site.km]
		if not best.brings.is_empty():
			why += ", with " + " and ".join(PackedStringArray(best.brings)) + " that we lack"
		aims.append(_aim("found_colony", best.site.id, 2, why + "."))
	if not lacking.is_empty():
		var want: String = lacking[0]
		var seller: Array = report.neighbours.filter(func(n: Dictionary) -> bool: return want in n.materials)
		if seller.is_empty():
			aims.append(_aim("secure_material", want, 2, "Nobody in our zone can get %s." % want))
		else:
			aims.append(_aim("open_trade", seller[0].name, 2, "They have the %s we lack." % want))
	var named := aims.map(func(a: Dictionary) -> String: return a.target)
	for other: Dictionary in report.neighbours:
		if other.name in named:
			continue
		if other.tie == "independent" and other.zone_population > report.zone.population * 1.5 and other.km < 25.0:
			aims.append(_aim("guard_against", other.name, 2, "Much stronger than us and only %.0f km off." % other.km))
			break
		if other.tie == "independent" and other.zone_population < report.zone.population * 0.3 and other.km < 15.0:
			aims.append(_aim("make_vassal", other.name, 3, "A small neighbour within easy reach."))
			break
	return {"assessment": "%s holds %s people across %d places." % [city.name,
		Settlement.commas(report.zone.population), report.zone.settlements], "objectives": aims}

## One aim, in the form advisors answer with.
static func _aim(type: String, target: String, priority: int, reason: String) -> Dictionary:
	return {"type": type, "target": target, "priority": priority, "reason": reason}
