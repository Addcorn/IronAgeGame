class_name Dynasty
extends RefCounted
## Family life: each house is looked at in the week of each member's birthday,
## when they may die, have a child or marry. Returns news of what happened.

## Ages a house: deaths, births and marriages.
static func tick(week: int, house: Family, others: Array[Family], heir: String,
		rng: RandomNumberGenerator) -> PackedStringArray:
	var news := PackedStringArray()
	var race := Races.named(house.race)
	for person in house.members():
		if posmod(week - person.born, 52) != 0 or person not in house.members():
			continue
		if rng.randf() < death_chance(person.age(week), race.lifespan):
			_die(week, house, person, heir, rng, news)
	# A child, to a couple young enough for it.
	var mother: Person = null
	for p in [house.head, house.partner]:
		if p != null and p.female:
			mother = p
	if mother != null and house.partner != null and house.head.female != house.partner.female \
			and posmod(week - mother.born, 52) == 26 and house.children.size() < 7:
		var age := mother.age(week)
		if age >= race.adult_age and age <= race.lifespan * 0.75 and rng.randf() < 0.22:
			var female := rng.randf() < 0.5
			var baby := Person.new(FamilyGenerator.new_name(house.culture, house.race, female, house.name,
				rng, _names(house)), female, week)
			baby.race = house.race
			baby.give_traits(rng.seed, week)
			baby.parents = [house.head.name, house.partner.name]
			Looks.inherit(baby, [house.head, house.partner])
			house.children.append(baby)
			news.append("%s: a %s, %s, is born." % [house.title(), "daughter" if female else "son", baby.name])
	# Grown children of other houses marry out in their own time. The player
	# arranges their own.
	if not others.is_empty():
		for child in house.children.duplicate():
			if child.spouse == null and child.age(week) >= race.adult_age + 2 \
					and posmod(week - child.born, 52) == 13 and rng.randf() < 0.1:
				house.children.erase(child)
				news.append("%s: %s has married out of the house." % [house.title(), child.name])
	return news

## Chance of dying this year at an age.
static func death_chance(age: int, lifespan: float) -> float:
	var through := age / lifespan
	if age < 5:
		return 0.015
	return 0.004 if through < 0.75 else minf(0.015 + (through - 0.75) * 0.22, 0.6)

## The names already used in a house.
static func _names(house: Family) -> Array:
	return house.members().map(func(p: Person) -> String: return p.name)

## Removes someone who has died, passing on headship if needed.
static func _die(week: int, house: Family, person: Person, heir: String,
		rng: RandomNumberGenerator, news: PackedStringArray) -> void:
	news.append("%s: %s has died, aged %d." % [house.title(), person.name, person.age(week)])
	if person == house.head:
		_succeed(week, house, heir, rng, news)
		return
	if person == house.partner:
		house.partner = null
	house.children.erase(person)
	house.elders.erase(person)
	for child in house.children:
		if child.spouse == person:
			child.spouse = null

## The named heir, else the eldest grown child, else the widow or widower, else
## the eldest child, else some cousin. The house never dies out.
static func _succeed(week: int, house: Family, heir: String, rng: RandomNumberGenerator,
		news: PackedStringArray) -> void:
	var adult := Races.named(house.race).adult_age
	var next: Person = null
	for child in house.children:
		if child.name == heir:
			next = child
	if next == null:
		for child in house.children:
			if child.age(week) >= adult and (next == null or child.born < next.born):
				next = child
	if next == null and house.partner != null:
		next = house.partner
		house.partner = null
	if next == null and not house.children.is_empty():
		next = house.children[0]
	if next == null:
		var female := rng.randf() < 0.5
		next = Person.new(FamilyGenerator.new_name(house.culture, house.race, female, house.name, rng),
			female, week - (adult + 4 + rng.randi() % 12) * 52)
		next.race = house.race
		next.give_traits(rng.seed, week)
		news.append("%s: a cousin, %s, is called to lead the house." % [house.title(), next.name])
	house.children.erase(next)
	house.head = next
	if next.spouse != null:
		if house.partner != null:
			house.elders.append(house.partner)
		house.partner = next.spouse
		next.spouse = null
	elif house.partner != null:
		house.elders.append(house.partner)
		house.partner = null
	news.append("%s: %s now leads the house." % [house.title(), next.name])
