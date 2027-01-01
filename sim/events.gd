class_name Events
extends RefCounted
## Feasts, private banquets and religious festivals: those your house holds,
## those the rival houses hold, and each city's own yearly festival.

## name, days to prepare and hold, weeks before another of the kind
const KINDS := {
	"feast": {"name": "A public feast", "days": 7.0, "wait": 8},
	"banquet": {"name": "A private banquet", "days": 3.0, "wait": 4},
	"festival": {"name": "Sponsor a festival", "days": 14.0, "wait": 26},
}

## Drachmae an event of this kind costs in this city.
static func cost(kind: String, city: Settlement) -> int:
	match kind:
		"feast": return 60 + city.population / 3000
		"festival": return 80 + city.population / 2000
	return 25

## The week of the year a cult holds its great festival.
static func festival_week(cult: String) -> int:
	return absi(hash(cult)) % 52

## Raises or lowers the mood of everyone in a city.
static func _cheer(city: Settlement, amount: float) -> void:
	for p in city.pops:
		p.satisfaction = clampf(p.satisfaction + amount, 0.0, 100.0)

## Eats from the city's stores. False if there wasn't enough to do it well.
static func _provide(city: Settlement, weeks: float) -> bool:
	var plenty := city.food >= city.food_need() * 4.0 and Hardship.pinch(city) < 0.2
	city.food = maxf(city.food - city.food_need() * weeks, 0.0)
	var wine: float = city.goods.get("Wine", 0.0)
	city.goods["Wine"] = maxf(wine - ceilf(city.population / 4000.0), 0.0)
	return plenty

## What one of your own events does once held. Returns the report.
static func hold(house: Household, game: TerrainGame, kind: String, guest: int) -> String:
	var city := house.home()
	if kind == "banquet":
		if guest < 0 or guest >= game.families.size():
			return "The guests never came."
		var other: Family = game.families[guest]
		var warmth := 12.0
		if other.head.has_trait("Proud"):
			warmth = 7.0
		if game.family.head.has_trait("Charming"):
			warmth += 4.0
		other.opinion = minf(other.opinion + warmth, 100.0)
		return "%s dined with you and left better disposed (+%d)." % [other.title(), warmth]
	var priest := 1.5 if kind == "festival" and house.holds("High priest") else 1.0
	var well := _provide(city, 0.1 if kind == "feast" else 0.2)
	var share := 1.0 if well else 0.35
	var favour := (5.0 if kind == "feast" else 8.0) * share * priest
	var mood := (4.0 if kind == "feast" else 8.0) * share * priest
	house.favour = minf(house.favour + favour, 100.0)
	_cheer(city, mood)
	if kind == "festival":
		game.repute.bless_house(city.religion, 6.0 * share)
		city.government.regard = minf(city.government.regard + 8.0 * share * priest, 100.0)
	else:
		for other: Family in game.families:
			if other != game.family:
				other.opinion = minf(other.opinion + 3.0 * share, 100.0)
	if not well:
		return "The stores were thin and it was a poor affair (favour +%d)." % roundi(favour)
	return "%s ate, drank and remembered who paid (favour +%d)." % [city.title, roundi(favour)]

## Holds whatever festivals the record gives a town this week. A town with many
## gets no more cheer in a year than one with few, only more often.
static func _recorded(game: TerrainGame, s: Settlement, week_number: int) -> void:
	var all := Lore.dated(s.title)
	for f: Dictionary in all:
		if int(f.week) != week_number % 52 or (week_number / 52) % int(f.every) != 0:
			continue
		var well := _provide(s, 0.3 / maxf(all.size(), 2.0))
		_cheer(s, clampf(12.0 / all.size(), 1.0, 6.0) * (1.0 if well else -0.5))
		if well:
			game.repute.bless(s, str(f.get("god", s.religion)), 2.0 / maxf(all.size(), 1.0))
		var house := game.household
		if house != null and s == house.home():
			var name: String = Lore.marked(f.name, f)
			house.note("%s keeps %s %s." % [s.title, name,
				"in splendour" if well else "meanly, with the stores so low"], false, "city")

## A week's happenings that need no orders from you.
static func week(game: TerrainGame, week_number: int, rng: RandomNumberGenerator) -> void:
	var house := game.household
	var of_year := week_number % 52
	var told := {}  # towns whose own festivals are recorded
	for s: Settlement in game.settlements:
		if not s.gone and not Lore.dated(s.title).is_empty():
			told[s] = true
			_recorded(game, s, week_number)
	for s: Settlement in game.settlements:
		if s.gone or s.type == 0 or told.has(s) or festival_week(s.religion) != of_year:
			continue
		var well := _provide(s, 0.15)
		_cheer(s, 6.0 if well else -3.0)
		if well:
			game.repute.bless(s, s.religion, 2.0)
		if house != null and s == house.home():
			var feast: String = Religion.INFO[s.religion][2].get_slice(",", 0)
			house.note("%s keeps %s %s." % [s.title, feast,
				"in splendour" if well else "meanly, with the stores so low"], false, "city")
	if house == null:
		return
	for i in house.renown.keys():
		house.renown[i] = maxf(house.renown[i] - 0.25, 0.0)
	for i in game.families.size():
		var other: Family = game.families[i]
		if other == game.family or rng.randf() >= (0.05 if other.head.has_trait("Ambitious") else 0.025):
			continue
		house.renown[str(i)] = minf(house.renown.get(str(i), 0.0) + 6.0, 20.0)
		var what: String = ["a public feast", "a banquet", "rites at the temple"][rng.randi() % 3]
		if what == "rites at the temple":
			game.repute.bless(other, house.home().religion, 3.0)
		if other.opinion >= 0.0:
			other.opinion = minf(other.opinion + 2.0, 100.0)
			house.note("%s held %s, and your house was among the guests." % [other.title(), what], false, "city")
		else:
			_cheer(house.home(), 1.0)
			house.note("%s held %s and pointedly left your house out." % [other.title(), what], false, "city")
