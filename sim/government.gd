class_name Government
extends RefCounted
## Who rules each settlement, and the council or senate beside them. Held as
## plain data on settlement.government so it saves as it is:
##   {form, rulers: [person data], since, senate: {name, seats, factions, voices} or {}, regard}
## Rulers are separate from the notable houses for now.

## form -> [title of each ruler, how many, years a term lasts (0 = for life), meaning]
const FORMS := {
	"Overseer": ["Overseer", 1, 4, "Put in charge of the workings and answerable to whoever owns them."],
	"Village head": ["Village head", 1, 0, "The most respected elder, who settles quarrels and speaks for all."],
	"Council of elders": ["Elder", 5, 0, "The heads of the old families decide together."],
	"Governor": ["Governor", 1, 3, "Appointed from a greater city to rule on its behalf."],
	"Mayor": ["Mayor", 1, 4, "Chosen by the townsmen to run its affairs for a set time."],
	"Monarchy": ["King", 1, 0, "One family rules, and the crown passes to the heir."],
	"Aristocratic council": ["Councillor", 6, 0, "The great families rule among themselves."],
	"Democracy": ["Archon", 3, 1, "The citizens' assembly decides; its officers serve for a year."],
	"Deme": ["Demarch", 1, 1, "A district of a greater city. Its people sit in that city's assembly; its head sees to local business."],
	"Despotism": ["Despot", 1, 0, "One who seized power and holds it by force and favour."],
}
## Family names given to rulers.
const HOUSES := ["Akamantidai", "Bakchiadai", "Kodridai", "Penthilidai", "Neleidai", "Gephyraioi",
	"Julii", "Junii", "Manlii", "Papirii", "Quinctii", "Servilii"]
## The parties a council or senate divides into.
const FACTIONS := ["Landowners", "Merchants", "Priesthoods", "The commons"]

## Gives a new settlement its rulers.
static func found(s: Settlement, number: int, world_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, number, "government"])
	var roll := rng.randf()
	var appointed := s.overlord != null or s.parent != null
	var form := "Overseer"
	if s.type == 1:
		form = "Village head"
	elif s.type == Config.VILLAGE_TYPE:
		form = "Governor" if appointed and roll < 0.2 else ("Council of elders" if roll < 0.5 else "Village head")
	elif s.type == 3 or s.type == 4:
		form = "Governor" if appointed and roll < 0.35 else ("Council of elders" if roll < 0.65 else "Mayor")
	elif s.type >= 5:
		form = "Monarchy" if roll < 0.35 else ("Aristocratic council" if roll < 0.65 else
			("Despotism" if roll < 0.9 else "Democracy"))
	var rulers := []
	for i in FORMS[form][1]:
		rulers.append(_someone(s, rng, Config.START_WEEK, "").to_data())
	var senate := {}
	if form == "Democracy" or (s.type >= 5 and rng.randf() < 0.75) or (s.type == 4 and rng.randf() < 0.25):
		senate = _senate(s, form, rng)
	s.government = {"form": form, "rulers": rulers, "since": Config.START_WEEK - rng.randi_range(0, 150),
		"senate": senate, "regard": 0.0}

## The council or senate that goes with a form of government.
static func _senate(s: Settlement, form: String, rng: RandomNumberGenerator) -> Dictionary:
	var name := "Senate" if s.main_culture() == "Roman" else "Boule"
	if form == "Democracy":
		name = "Assembly of citizens"
	elif form == "Monarchy":
		name = "Royal council"
	var shares := {}
	var total := 0.0
	for faction: String in FACTIONS:
		shares[faction] = rng.randf_range(0.5, 2.0)
		total += shares[faction]
	for faction: String in FACTIONS:
		shares[faction] = roundi(shares[faction] / total * 100.0)
	var voices := []
	for i in 3:
		var person := _someone(s, rng, Config.START_WEEK, "")
		voices.append([FACTIONS[rng.randi() % FACTIONS.size()], person.to_data()])
	return {"name": name, "seats": maxi(roundi(s.population / 6000.0) * 10, 1000 if form == "Democracy" else 30),
		"factions": shares, "voices": voices}

## A new holder of power. An heir keeps the house name of the one before.
static func _someone(s: Settlement, rng: RandomNumberGenerator, week: int, house: String, taken: Array = []) -> Person:
	var culture := "Roman" if s.main_culture() == "Roman" else "Hellenic"
	var race := Races.named(s.race)
	if not race.can_form_households():
		race = Races.named("Human")
	if house == "":
		house = HOUSES[rng.randi() % HOUSES.size()] if race.houses.is_empty() else race.houses[rng.randi() % race.houses.size()]
	var female := rng.randf() < 0.12
	var person := Person.new(FamilyGenerator.new_name(culture, race.name, female, house, rng, taken), female,
		week - (race.adult_age + 8 + rng.randi() % 30) * 52 - rng.randi() % 52)
	person.race = race.name
	person.give_traits([s.title, house], week)
	person.parents = [house]  # for rulers, the name of their house
	return person

## What a ruler is called, e.g. "Queen".
static func title_of(s: Settlement, person: Person) -> String:
	var title: String = FORMS[s.government.form][0]
	return "Queen" if title == "King" and person.female else title

## Once a year for each place: the old die and terms run out.
static func tick(week: int, s: Settlement, rng: RandomNumberGenerator, news: PackedStringArray,
		keep: Array = []) -> void:
	var _p := Profiler.fn("Government.tick")
	var rule: Array = FORMS[s.government.form]
	var term_over: bool = rule[2] > 0 and week - s.government.since >= rule[2] * 52
	var overthrown: bool = s.government.form == "Despotism" and rng.randf() < 0.04
	var lifespan := Races.named(s.race).lifespan
	for i in s.government.rulers.size():
		var person := Person.from_data(s.government.rulers[i])
		if keep.any(func(k: Array) -> bool: return k[0] == person.name and k[1] == person.born):
			continue
		var died := rng.randf() < Dynasty.death_chance(person.age(week), lifespan)
		if not (died or term_over or overthrown):
			continue
		var heir_of: String = person.parents[0] if s.government.form == "Monarchy" and not person.parents.is_empty() else ""
		var next := _someone(s, rng, week, heir_of, [person.name])
		var tries := 0  # a treaty may keep a house or a man from power
		while tries < 30 and not next.parents.is_empty() \
				and Terms.barred(s, next.name, next.parents[0], Offices.HEAD):
			next = _someone(s, rng, week, "", [person.name, next.name])
			tries += 1
		s.government.rulers[i] = next.to_data()
		s.government.regard = 0.0
		var how := "has died" if died else ("has been overthrown" if overthrown else "has stepped down")
		news.append("%s: %s %s; %s now holds the office of %s." % [s.title, person.name, how, next.name,
			title_of(s, next).to_lower()])
	if term_over:
		s.government.since = week
