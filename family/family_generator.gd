class_name FamilyGenerator
extends RefCounted
## Makes the notable families of a city. The same world and city always give
## the same families. Ages and family sizes are set in config.gd.

## Descriptions of what a notable family's standing rests on.
const STANDINGS := ["Great landowners", "Wealthy merchants", "Keepers of a priesthood",
	"Soldiers and captains", "Orators and magistrates", "Masters of workshops",
	"Breeders of horses and cattle"]

## Greek house names.
const GREEK_HOUSES := ["Kleonidai", "Aristidai", "Philaidai", "Lykomidai", "Timonidai",
	"Thrasyllidai", "Eurytidai", "Melanthidai", "Kallistidai", "Damasidai", "Phaidonidai", "Xanthidai"]
## Greek male names.
const GREEK_MEN := ["Alexandros", "Nikias", "Leon", "Kimon", "Theron", "Demetrios", "Lysander",
	"Andronikos", "Kallias", "Philon", "Diodoros", "Sostratos", "Hipponax", "Menandros",
	"Aristeas", "Glaukos", "Pelagios", "Xenokles", "Euphron", "Straton", "Kritias", "Agathon"]
## Greek female names.
const GREEK_WOMEN := ["Ariadne", "Kallisto", "Theano", "Melitta", "Phile", "Xanthe", "Chloris",
	"Eirene", "Lysandra", "Nikarete", "Aspasia", "Damarete", "Korinna", "Myrrhine", "Timandra",
	"Praxilla", "Ianthe", "Kleio", "Agariste", "Zoe", "Rhodope", "Hagne"]

## Roman family names, as a man carries them. A woman takes the -a ending.
const ROMAN_HOUSES := ["Aemilius", "Cornelius", "Valerius", "Fabius", "Claudius", "Aurelius",
	"Livius", "Marcius", "Sempronius", "Horatius", "Domitius", "Flaminius"]
## Roman male names.
const ROMAN_MEN := ["Gaius", "Lucius", "Marcus", "Publius", "Quintus", "Titus", "Aulus",
	"Gnaeus", "Servius", "Decimus", "Manius", "Sextus", "Tiberius", "Spurius"]
## Names Roman daughters take by birth order.
const ORDER := ["Prima", "Secunda", "Tertia", "Quarta", "Quinta"]

## Makes the notable families of a city.
static func generate(city: Settlement, city_number: int, world_seed: int) -> Array[Family]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, city_number, "families"])
	var culture := "Roman" if city.main_culture() == "Roman" else "Hellenic"
	# A race that can't form households of its own leaves the city to humans.
	var race := Races.named(city.race)
	if not race.can_form_households():
		race = Races.named("Human")
	var own := _own_names(race)
	var houses := _shuffled(race.houses if own else (ROMAN_HOUSES if culture == "Roman" else GREEK_HOUSES), rng)
	var standings := _shuffled(STANDINGS, rng)
	var families: Array[Family] = []
	for n in Config.NOTABLE_FAMILIES:
		var family := Family.new()
		family.culture = culture
		family.home = city
		family.race = race.name
		family.standing = standings[n % standings.size()]
		_people(family, houses[n % houses.size()], houses, rng)
		for person in family.members():
			person.race = race.name
			person.give_traits(world_seed, Config.START_WEEK)
		for child in family.children:
			child.parents = [family.head.name, family.partner.name]
			Looks.inherit(child, [family.head, family.partner])
		families.append(family)
	if Scenario.active():
		ScenarioHouses.apply_houses(city, families)
	return families

## Picks everyone's age first, then names them.
static func _people(family: Family, house: String, houses: Array, rng: RandomNumberGenerator) -> void:
	var ages: Array[int] = []
	var count := rng.randi_range(0, Config.MAX_CHILDREN)
	if count > 0:  # the eldest first, so that young households are as common as old
		var eldest := rng.randi_range(0, mini(Config.OLDEST_CHILD, int(Races.named(family.race).lifespan * 35.0 / 55.0)))
		ages.append(eldest)
		for i in count - 1:  # brothers and sisters are born within twenty years
			ages.append(rng.randi_range(maxi(eldest - 20, 0), eldest))
		ages.sort()
		ages.reverse()

	var race := Races.named(family.race)
	var adult := race.adult_age
	var youngest_allowed := adult + 2  # youngest head of a house
	var oldest_allowed := maxi(int(race.lifespan * 50.0 / 55.0), youngest_allowed)  # a mother with no children
	if count > 0:
		youngest_allowed = maxi(adult + 2, ages[0] + adult)
		oldest_allowed = mini(ages[count - 1] + 44, youngest_allowed + 14)
	var mother := rng.randi_range(youngest_allowed, oldest_allowed)
	var father := clampi(mother + rng.randi_range(-3, 12), youngest_allowed, maxi(int(race.lifespan * 75.0 / 55.0), youngest_allowed))

	# Weeks since each one's birthday. A parent's is never less than a child's,
	# so the gap between them can't dip under the minimum between birthdays.
	var spare: Array[int] = []
	for i in count:
		spare.append(rng.randi_range(0, 51))
	var latest: int = 0 if spare.is_empty() else spare.max()

	var own := _own_names(race)
	var roman := family.culture == "Roman" and not own
	var men := _shuffled(race.male_names if own else (ROMAN_MEN if roman else GREEK_MEN), rng)
	var women := _shuffled(race.female_names if own else GREEK_WOMEN, rng)
	var nomen := house.trim_suffix("us") + "a"  # Cornelius -> Cornelia
	family.name = house.trim_suffix("us") + "i" if roman else house  # Cornelii
	family.head = Person.new(men.pop_back() + " " + house if roman else men.pop_back(),
		false, _born(father, rng.randi_range(latest, 51)))
	var wife_name: String = women.pop_back()
	if roman:  # she keeps the name of the house she was born into
		var others := houses.filter(func(h: String) -> bool: return h != house)
		wife_name = others[rng.randi() % others.size()].trim_suffix("us") + "a"
	family.partner = Person.new(wife_name, true, _born(mother, rng.randi_range(latest, 51)))

	var girls: Array[bool] = []
	for i in count:
		girls.append(rng.randf() < 0.5)
	var daughters := girls.count(true)
	var daughter := 0
	for i in count:
		var given: String
		if not roman:
			given = (women if girls[i] else men).pop_back()
		elif girls[i]:  # daughters share the name, told apart by birth order
			given = nomen if daughters == 1 else "%s %s" % [nomen, ORDER[daughter]]
			daughter += 1
		else:
			given = men.pop_back() + " " + house
		family.children.append(Person.new(given, girls[i], _born(ages[i], spare[i])))

## A name for someone new: a baby, a kinsman or a ruler. "house" is the plural
## family name, needed only for Romans. "taken" holds names to avoid.
static func new_name(culture: String, race_name: String, female: bool, house: String,
		rng: RandomNumberGenerator, taken: Array = []) -> String:
	var race := Races.named(race_name)
	var own := _own_names(race)
	var name := ""
	for attempt in 30:
		if culture == "Roman" and not own:
			var nomen := house.trim_suffix("i") + "us" if house.ends_with("i") else house
			if female:
				name = nomen.trim_suffix("us") + "a"
				if name in taken:
					name += " " + ORDER[rng.randi() % ORDER.size()]
			else:
				name = ROMAN_MEN[rng.randi() % ROMAN_MEN.size()] + " " + nomen
		else:
			var list: Array = (race.female_names if female else race.male_names) if own \
				else (GREEK_WOMEN if female else GREEK_MEN)
			name = list[rng.randi() % list.size()]
		if name not in taken:
			break
	return name

## Whether a race has enough names of its own to fill a household.
static func _own_names(race: Race) -> bool:
	return race.male_names.size() > Config.MAX_CHILDREN and race.female_names.size() > Config.MAX_CHILDREN \
		and race.houses.size() > 0

## The birth week of someone of this age.
static func _born(age: int, weeks: int) -> int:
	return Config.START_WEEK - age * 52 - weeks

## A shuffled copy of a list, using the given random numbers.
static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var copy := list.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = copy[i]
		copy[i] = copy[j]
		copy[j] = swap
	return copy
