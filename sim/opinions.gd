class_name Opinions
extends RefCounted
## What each character and city thinks of each other one, from -100 to 100.
## 0 is neutral: they don't know enough to mind either way, and only other
## values are stored. A character is a Person (of a notable house, or a ruler);
## a city is a Settlement. A city's opinion is kept apart from its rulers', so
## one may like a ruler and dislike the town, or the reverse.
##
## Two numbers the game already had are opinions of the head of your house, and
## are read and written here rather than kept twice: a town ruler's regard
## (shared by all who rule that town) and a rival house head's opinion.

## The least an opinion can be.
const LOWEST := -100.0
## The most an opinion can be.
const HIGHEST := 100.0
## How much the wronged think worse of those responsible, by kind of attack.
const WRONGS := {"raid": 15.0, "pillage": 20.0, "take": 30.0, "sack": 20.0}
## Share of that by which the attacking city comes to think worse of its victim.
const RETURNED := 0.25

## The running game.
var _game: TerrainGame
## Holder's key -> {subject's key -> opinion}.
var held := {}

## Starts with everyone neutral.
func _init(game: TerrainGame) -> void:
	_game = game

## The stored name of a city (a Settlement) or a character (a Person).
func key(who: Variant) -> String:
	if who is Settlement:
		return "c:%d" % _game.settlements.find(who)
	return "p:%s|%d" % [who.name, who.born]

## What "holder" thinks of "subject".
func of(holder: Variant, subject: Variant) -> float:
	var town := _regard_of(holder, subject)
	if town != null:
		return town.government.get("regard", 0.0)
	var house := _house_of(holder, subject)
	if house != null:
		return house.opinion
	return held.get(key(holder), {}).get(key(subject), 0.0)

## Sets what "holder" thinks of "subject".
func put(holder: Variant, subject: Variant, value: float) -> void:
	value = clampf(value, LOWEST, HIGHEST)
	var town := _regard_of(holder, subject)
	if town != null:
		town.government.regard = value
		return
	var house := _house_of(holder, subject)
	if house != null:
		house.opinion = value
		return
	var mine: Dictionary = held.get_or_add(key(holder), {})
	if is_zero_approx(value):
		mine.erase(key(subject))
	else:
		mine[key(subject)] = value

## Raises or lowers what "holder" thinks of "subject".
func change(holder: Variant, subject: Variant, by: float) -> void:
	put(holder, subject, of(holder, subject) + by)

## The town whose shared regard this pair is, or null.
func _regard_of(holder: Variant, subject: Variant) -> Settlement:
	if not (holder is Person and subject is Person and _is_head(subject)):
		return null
	return ruled_by(holder)

## The rival house whose own opinion this pair is, or null.
func _house_of(holder: Variant, subject: Variant) -> Family:
	if not (holder is Person and subject is Person and _is_head(subject)):
		return null
	for house: Family in _game.families:
		if house != _game.family and key(house.head) == key(holder):
			return house
	return null

## Whether this is the head of the player's house.
func _is_head(who: Person) -> bool:
	return _game.family != null and key(who) == key(_game.family.head)

## The rulers of a town.
static func rulers(town: Settlement) -> Array:
	return town.government.get("rulers", []).map(func(data: Array) -> Person: return Person.from_data(data))

## The town this character helps to rule, or null.
func ruled_by(who: Person) -> Settlement:
	for town: Settlement in _game.settlements:
		for data: Array in town.government.get("rulers", []):
			var ruler := Person.from_data(data)
			if ruler.name == who.name and ruler.born == who.born:
				return town
	return null

## The city or character a stored name stands for, in the form its page takes:
## a Settlement, [person, house] or {person, city, role}. Null if they are gone.
func page_of(name: String) -> Variant:
	if name.begins_with("c:"):
		var i := int(name.substr(2))
		return _game.settlements[i] if i >= 0 and i < _game.settlements.size() else null
	for house: Family in _game.families:
		for person: Person in house.members():
			if key(person) == name:
				return [person, house]
	for town: Settlement in _game.settlements:
		for ruler: Person in rulers(town):
			if key(ruler) == name:
				return {"person": ruler, "city": town, "role": Government.title_of(town, ruler)}
	return null

## The city or character itself behind what a page is about.
static func party(page: Variant) -> Variant:
	if page is Array:
		return page[0]
	if page is Dictionary:
		return page.person
	return page

## [name, opinion] for all that "holder" is not neutral about.
func thinks(holder: Variant) -> Array:
	var found := {}
	for name: String in held.get(key(holder), {}):
		found[name] = held[key(holder)][name]
	if holder is Person and _game.family != null:  # the two kept elsewhere
		var head := _game.family.head
		var regard := of(holder, head)
		if not is_zero_approx(regard):
			found[key(head)] = regard
	return _sorted(found)

## [name, opinion] for all who are not neutral about "who".
func thought_of(who: Variant) -> Array:
	var name := key(who)
	var found := {}
	for holder: String in held:
		if held[holder].has(name):
			found[holder] = held[holder][name]
	if who is Person and _is_head(who):
		for town: Settlement in _game.settlements:
			if not is_zero_approx(town.government.get("regard", 0.0)):
				for ruler: Person in rulers(town):
					found[key(ruler)] = town.government.regard
		for house: Family in _game.families:
			if house != _game.family and not is_zero_approx(house.opinion):
				found[key(house.head)] = house.opinion
	return _sorted(found)

## Strongest feelings first.
static func _sorted(found: Dictionary) -> Array:
	var list := found.keys().map(func(name: String) -> Array: return [name, found[name]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	return list

## An army has attacked "victim": it, its rulers and (in your own city) its
## notable houses think worse of the city the army came from and of whoever is
## answerable for it. "leader" is the army's commander, if it has a named one.
func wrong(victim: Settlement, from: Settlement, leader: String, kind: String) -> void:
	if victim == from:
		return
	var cost: float = WRONGS[kind]
	var culprits: Array = []
	if _game.family != null and leader != "":
		for person: Person in _game.family.members():
			if person.name == leader:
				culprits = [person]
				if person != _game.family.head:
					culprits.append(_game.family.head)  # the house answers for its own
	if culprits.is_empty() and not rulers(from).is_empty():
		culprits = [rulers(from)[0]]  # whoever sent them
	change(victim, from, -cost)
	change(from, victim, -cost * RETURNED)
	var wronged: Array = rulers(victim)
	if _game.family != null and victim == _game.family.home:
		wronged.append_array(_game.family.members())
		for house: Family in _game.families:
			if house != _game.family:
				wronged.append(house.head)
	for culprit: Person in culprits:
		change(victim, culprit, -cost)
	var shared_done := false  # a town's regard for your head is one number
	for holder: Person in wronged:
		change(holder, from, -cost)
		for culprit: Person in culprits:
			if _is_head(culprit) and ruled_by(holder) == victim:
				if shared_done:
					continue
				shared_done = true
			change(holder, culprit, -cost)
