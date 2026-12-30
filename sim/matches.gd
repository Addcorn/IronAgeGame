class_name Matches
extends RefCounted
## Who your house could marry: grown, unmarried people of your race and the
## other sex. Some are children of the houses in your city, who live their lives
## in the game. Others belong to houses elsewhere: the same people each time you
## look, with a new generation every GENERATION years.

## Years between new generations of possible matches outside your city.
const GENERATION := 15
## Oldest age offered, for a race that lives about 55 years.
const OLDEST := 45
const TOWNS := 25  ## how many of the nearest towns are searched
## Where a possible match comes from, in words.
const SOURCES := {"local": "A house of your city", "notable": "A notable house elsewhere",
	"ruler": "A ruling family"}

## A key that tells one candidate from another.
static func key(person: Person) -> String:
	return "%s|%d" % [person.name, person.born]

## Everyone who could be matched with "mine": {person, house, to, kin, source, km}.
## "house" is their index in the local houses, or -1 for one living elsewhere.
static func find(game: TerrainGame, mine: Person) -> Array:
	var week := game.clock.week
	var race := Races.named(game.family.race)
	var taken: Array = game.household.taken
	var home := game.household.home()
	var found := []
	var offer := func(person: Person, house: int, to: Settlement, kin: String, source: String) -> void:
		var age := person.age(week)
		if person.female != mine.female and person.race == game.family.race and person.spouse == null \
				and age >= race.adult_age and age <= maxi(OLDEST * int(race.lifespan) / 55, race.adult_age + 5) \
				and key(person) not in taken:
			found.append({"person": person, "house": house, "to": to, "kin": kin, "source": source,
				"km": home.pos.distance_to(to.pos) * Config.TILE_METRES / 1000.0})
	for i in game.families.size():
		var family: Family = game.families[i]
		if family != game.family:
			for child in family.children:
				offer.call(child, i, home, family.name, "local")

	var generation := (week - Config.START_WEEK) / (GENERATION * 52)
	var later := generation * GENERATION * 52
	var towns := game.towns().filter(func(s: Settlement) -> bool:
		return s != home and s.type >= Config.TOWN_TYPE and not s.government.is_empty())
	towns.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(home.pos) < b.pos.distance_squared_to(home.pos))
	for s: Settlement in towns.slice(0, TOWNS):
		var number := game.settlements.find(s)
		if s.type >= Config.START_CITY_TYPE:
			for family: Family in FamilyGenerator.generate(s, number, game.world_seed + generation):
				for child in family.children:
					child.born += later
					offer.call(child, -1, s, family.name, "notable")
		for person: Person in _ruling_kin(game, s, number, generation):
			offer.call(person, -1, s, person.parents[0], "ruler")
	return found

## Sons and daughters of a town's ruling house.
static func _ruling_kin(game: TerrainGame, s: Settlement, number: int, generation: int) -> Array:
	var ruler := Person.from_data(s.government.rulers[0])
	if ruler.parents.is_empty():
		return []
	var house: String = ruler.parents[0]
	var culture := "Roman" if s.main_culture() == "Roman" else "Hellenic"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([game.world_seed, number, house, generation, "kin"])
	var found := []
	var names := []
	for n in 3:
		var female := rng.randf() < 0.5
		var adult := Races.named(ruler.race).adult_age
		var born := Config.START_WEEK + generation * GENERATION * 52 - (adult + rng.randi() % 10 - 4) * 52 - rng.randi() % 52
		var person := Person.new(FamilyGenerator.new_name(culture, ruler.race, female, house, rng, names), female, born)
		person.race = ruler.race
		person.give_traits([s.title, house, n], game.clock.week)
		person.parents = [house]
		names.append(person.name)
		found.append(person)
	return found

## How likely they are to say yes.
static func chance(game: TerrainGame, match_: Dictionary) -> float:
	var regard: float = game.families[match_.house].opinion if match_.house >= 0 \
		else (match_.to as Settlement).government.regard
	if Cheats.yes_man:
		return 1.0
	var to: Settlement = match_.to
	var city := 0.0 if to == game.family.home else game.opinions.of(to, game.family.home) / 300.0
	return clampf(0.35 + regard / 100.0 + game.household.favour / 200.0 + city, 0.05, 0.95)

## What to send as the order.
static func order(match_: Dictionary, mine: String) -> Dictionary:
	return {"to": match_.to, "house": match_.house, "person": mine,
		"match": (match_.person as Person).to_data(), "kin": match_.kin}
