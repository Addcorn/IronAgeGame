class_name Opinions
extends RefCounted
## What each character and city thinks of each other one, from -100 to 100.
## 0 is neutral: they don't know enough to mind either way. Those who do know
## each other start from a natural view (kinship, neighbourhood, culture, faith,
## alliance); what has happened between them since is stored on top of that,
## and fades with time. A character is a Person (of a notable house, or a ruler);
## a city is a Settlement. A city's opinion is kept apart from its rulers', so
## one may like a ruler and dislike the town, or the reverse.
##
## A notable house (a Family) holds and receives opinions too, apart from those
## of its members. Two numbers the game already had are read and written here
## rather than kept twice: a town ruler's regard for the head of your house
## (shared by all who rule that town) and a rival house's opinion of your house.

## The least an opinion can be.
const LOWEST := -100.0
## The most an opinion can be.
const HIGHEST := 100.0
## How much the wronged think worse of those responsible, by kind of attack.
const WRONGS := {"raid": 15.0, "pillage": 20.0, "take": 30.0, "sack": 20.0}
## Share of that by which the attacking city comes to think worse of its victim.
const RETURNED := 0.25
## Cities further apart than this don't know each other unless tied.
const KNOWN_KM := 60.0
## How much of a stored feeling is forgotten every four weeks.
const FADE := 1.0
## Stored ill will (both ways together) at which two places stop dealing.
const FEUD := -50.0

## The running game.
var _game: TerrainGame
## Holder's key -> {subject's key -> feeling on top of the natural view}.
var held := {}
## Settlement -> its number, as looking it up by search was too slow.
var _numbers := {}
## Ruler's key -> town, and the week it was gathered in.
var _ruled := {}
var _ruled_week := -1  ## week _ruled was gathered in

## Starts with everyone neutral.
func _init(game: TerrainGame) -> void:
	_game = game

## The stored name of a city (a Settlement), a house (a Family) or a character
## (a Person).
func key(who: Variant) -> String:
	if who is Settlement:
		return "c:%d" % _number(who)
	if who is Family:
		return "h:%d:%s" % [_number(who.home), who.name]
	return "p:%s|%d" % [who.name, who.born]

## Settlement -> its key (see _town_key).
var _keys := {}

## A settlement's place in the list.
func _number(town: Settlement) -> int:
	if not _numbers.has(town):
		_numbers.clear()
		for n in _game.settlements.size():
			_numbers[_game.settlements[n]] = n
	return _numbers.get(town, -1)

## Drops what was worked out from the world, after loading a save.
func forget() -> void:
	_numbers.clear()
	_keys.clear()
	_ruled_week = -1

## What "holder" thinks of "subject".
func of(holder: Variant, subject: Variant) -> float:
	var town := _regard_of(holder, subject)
	if town != null:
		return town.government.get("regard", 0.0)
	var house := _house_of(holder, subject)
	if house != null:
		return house.opinion
	return clampf(leaning(holder, subject) + held.get(key(holder), {}).get(key(subject), 0.0), LOWEST, HIGHEST)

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
	var feeling := value - leaning(holder, subject)
	if is_zero_approx(feeling):
		mine.erase(key(subject))
	else:
		mine[key(subject)] = feeling

## Raises or lowers what "holder" thinks of "subject".
func change(holder: Variant, subject: Variant, by: float) -> void:
	put(holder, subject, of(holder, subject) + by)

## The view "holder" takes of "subject" before anything has passed between them.
func leaning(holder: Variant, subject: Variant) -> float:
	var theirs := _house(holder)
	var other := _house(subject)
	if theirs != null and theirs == other:  # kin
		if holder is Person and subject is Person:
			return 50.0
		return 0.0 if holder is Family and subject is Family else 40.0
	var here := _town_of(holder)
	var there := _town_of(subject)
	if here == null or there == null:
		return 0.0
	if here == there:
		if holder is Settlement:
			return 0.0 if subject is Settlement else 20.0
		if subject is Settlement:
			return 20.0 if theirs != null else 30.0  # rulers are proud of their town
		return 5.0  # neighbours
	var between := _between(here, there)
	return between if holder is Settlement and subject is Settlement else between * 0.5

## How one city looks on another it has to do with.
func _between(a: Settlement, b: Settlement) -> float:
	var allied: bool = a.government.get("allies", []).any(func(i: Variant) -> bool: return int(i) == _number(b))
	var tied := a.suzerain == b or b.suzerain == a or a.overlord == b or b.overlord == a
	if not allied and not tied and a.pos.distance_to(b.pos) * Config.TILE_METRES > KNOWN_KM * 1000.0:
		return 0.0  # no more than names to each other
	var view: float = [-5.0, 2.0, 6.0, 10.0][Cultures.kinship(a.main_culture(), b.main_culture())]
	view += 5.0 if Religion.path_of(a.religion)[0] == Religion.path_of(b.religion)[0] else -3.0
	view += clampf(Races.named(a.race).relations.get(b.race, 0.0), -20.0, 20.0)
	if allied:
		view += 30.0
	if a.suzerain == b:
		view += (a.loyalty - 50.0) * 0.5
	elif b.suzerain == a:
		view += 15.0
	if a.overlord == b or b.overlord == a:
		view += 20.0
	return view

## The house of your city a character or house belongs to, or null.
func _house(who: Variant) -> Family:
	if who is Settlement or _game.family == null:
		return null
	for house: Family in _game.families:
		if who is Family:
			if key(who) == key(house):
				return house
		else:
			for person: Person in house.members():
				if person.name == who.name and person.born == who.born:
					return house
	return null

## The city someone is, or is of, or null.
func _town_of(who: Variant) -> Settlement:
	if who is Settlement:
		return who
	if who is Family:
		return who.home
	var house := _house(who)
	return house.home if house != null else ruled_by(who)

## Ill will stored between two places, both ways; 0 or less.
func ill_will(a: Settlement, b: Settlement) -> float:
	if held.is_empty():
		return 0.0
	var ka := _town_key(a)
	var kb := _town_key(b)
	var from_a: Variant = held.get(ka)
	var from_b: Variant = held.get(kb)
	return (0.0 if from_a == null else minf(from_a.get(kb, 0.0), 0.0)) \
		+ (0.0 if from_b == null else minf(from_b.get(ka, 0.0), 0.0))

## A town's key, kept: writing it out afresh was most of the cost of asking
## whether two towns would trade.
func _town_key(town: Settlement) -> String:
	var found: Variant = _keys.get(town)
	if found == null:
		found = key(town)
		_keys[town] = found
	return found

## Time heals: stored feelings weaken, and allies who have come to dislike each
## other part. Call once a week.
func week(week_number: int) -> void:
	var _p := Profiler.fn("Opinions.week")
	if week_number % 4 != 0:
		return
	for holder: String in held.keys():
		var mine: Dictionary = held[holder]
		for subject: String in mine.keys():
			mine[subject] = move_toward(mine[subject], 0.0, FADE)
			if is_zero_approx(mine[subject]):
				mine.erase(subject)
		if mine.is_empty():
			held.erase(holder)
	for town: Settlement in _game.settlements:
		if town.government.has("regard"):
			town.government.regard = move_toward(town.government.regard, 0.0, FADE * 0.5)
		if not town.gone and not town.government.get("allies", []).is_empty():
			for friend: Settlement in Alliances.of(_game, town):
				if of(town, friend) <= -30.0:
					Alliances.leave(_game, town, friend)

## Those someone has to do with, whether or not anything has happened.
func _known(who: Variant) -> Array:
	var town := _town_of(who)
	var found := []
	if town == null:
		return found
	var house := _house(who)
	if house != null:
		found.append_array(house.members())
		found.append(house)
	if who is not Settlement:
		found.append(town)
	for other: Family in houses_of(town):
		found.append(other)
	found.append_array(rulers(town))
	if who is Settlement:  # its neighbours, nearest first
		var near: Array = _game.settlements.filter(func(s: Settlement) -> bool:
			return s != town and not s.gone and not s.government.is_empty() \
				and s.pos.distance_to(town.pos) * Config.TILE_METRES <= KNOWN_KM * 1000.0)
		near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
			return a.pos.distance_squared_to(town.pos) < b.pos.distance_squared_to(town.pos))
		found.append_array(near.slice(0, 20))
		for friend: Settlement in Alliances.of(_game, town):
			found.append(friend)
	return found

## The town whose shared regard this pair is, or null.
func _regard_of(holder: Variant, subject: Variant) -> Settlement:
	if not (holder is Person and subject is Person and _is_head(subject)):
		return null
	return ruled_by(holder)

## The rival house of your city whose own opinion this pair is, or null.
func _house_of(holder: Variant, subject: Variant) -> Family:
	if not (holder is Family and subject is Family and _game.family != null
			and key(subject) == key(_game.family) and key(holder) != key(_game.family)):
		return null
	for house: Family in _game.families:
		if key(house) == key(holder):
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
	if _ruled_week != _game.clock.week:
		_ruled_week = _game.clock.week
		_ruled.clear()
		for town: Settlement in _game.settlements:
			for data: Array in town.government.get("rulers", []):
				_ruled[key(Person.from_data(data))] = town
	return _ruled.get(key(who))

## The city or character a stored name stands for, in the form its page takes:
## a Settlement, Family, [person, house] or {person, city, role}. Null if they
## are gone.
func page_of(name: String) -> Variant:
	if name.begins_with("c:"):
		var i := int(name.substr(2))
		return _game.settlements[i] if i >= 0 and i < _game.settlements.size() else null
	if name.begins_with("h:"):
		var at := int(name.get_slice(":", 1))
		if at >= 0 and at < _game.settlements.size():
			for house: Family in houses_of(_game.settlements[at]):
				if key(house) == name:
					return house
		return null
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
	if page is Dictionary and page.has("person"):
		return page.person
	return page

## [name, opinion] for all that "holder" is not neutral about.
func thinks(holder: Variant) -> Array:
	var _p := Profiler.fn("Opinions.thinks")
	var subjects := {}
	for name: String in held.get(key(holder), {}):
		subjects[name] = page_of(name)
	for who: Variant in _known(holder):
		subjects[key(who)] = who
	if _game.family != null:  # the two kept elsewhere
		subjects[key(_game.family.head)] = _game.family.head
		subjects[key(_game.family)] = _game.family
	var found := {}
	for name: String in subjects:
		if name != key(holder) and subjects[name] != null:
			var value := of(holder, party(subjects[name]))
			if not is_zero_approx(value):
				found[name] = value
	return _sorted(found)

## [name, opinion] for all who are not neutral about "who".
func thought_of(who: Variant) -> Array:
	var name := key(who)
	var holders := {}
	for holder: String in held:
		if held[holder].has(name):
			holders[holder] = page_of(holder)
	for other: Variant in _known(who):
		holders[key(other)] = other
	if who is Person and _is_head(who):
		for town: Settlement in _game.settlements:
			if not is_zero_approx(town.government.get("regard", 0.0)):
				for ruler: Person in rulers(town):
					holders[key(ruler)] = ruler
	if who is Family and _game.family != null and name == key(_game.family):
		for house: Family in _game.families:
			holders[key(house)] = house
	var found := {}
	for holder: String in holders:
		if holder != name and holders[holder] != null:
			var value := of(party(holders[holder]), who)
			if not is_zero_approx(value):
				found[holder] = value
	return _sorted(found)

## Strongest feelings first.
static func _sorted(found: Dictionary) -> Array:
	var list := found.keys().map(func(name: String) -> Array: return [name, found[name]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	return list

## The notable houses of a town: yours and its rivals at home, and elsewhere
## those the world gave it.
func houses_of(town: Settlement) -> Array[Family]:
	if _game.family != null and town == _game.family.home:
		return _game.families
	if town.type < Config.START_CITY_TYPE:
		var none: Array[Family] = []
		return none
	return FamilyGenerator.generate(town, _game.settlements.find(town), _game.world_seed)

## An army has attacked "victim": it, its rulers, its notable houses and (in your
## own city) your family think worse of the city the army came from and of
## whoever is answerable for it, your house included if one of yours led it.
## "leader" is the army's commander, if it has a named one.
func wrong(victim: Settlement, from: Settlement, leader: String, kind: String) -> void:
	if victim == from:
		return
	var cost: float = WRONGS[kind]
	var culprits: Array = []
	var ours := false  # whether your house is answerable
	if _game.family != null and leader != "":
		for person: Person in _game.family.members():
			if person.name == leader:
				ours = true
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
	for house: Family in houses_of(victim):
		wronged.append(house)
	for culprit: Person in culprits:
		change(victim, culprit, -cost)
	if ours:
		change(victim, _game.family, -cost)
	var shared_done := false  # a town's regard for your head is one number
	for holder: Variant in wronged:
		change(holder, from, -cost)
		if ours and not (holder is Family and key(holder) == key(_game.family)):
			change(holder, _game.family, -cost)
		for culprit: Person in culprits:
			if holder is Person and _is_head(culprit) and ruled_by(holder) == victim:
				if shared_done:
					continue
				shared_done = true
			change(holder, culprit, -cost)
