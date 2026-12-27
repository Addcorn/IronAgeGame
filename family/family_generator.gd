class_name FamilyGenerator
extends RefCounted
# Makes the notable families of a city. The same world and city always give
# the same families. Ages and family sizes are set in config.gd.

const STANDINGS := ["Great landowners", "Wealthy merchants", "Keepers of a priesthood",
	"Soldiers and captains", "Orators and magistrates", "Masters of workshops",
	"Breeders of horses and cattle"]

const GREEK_HOUSES := ["Kleonidai", "Aristidai", "Philaidai", "Lykomidai", "Timonidai",
	"Thrasyllidai", "Eurytidai", "Melanthidai", "Kallistidai", "Damasidai", "Phaidonidai", "Xanthidai"]
const GREEK_MEN := ["Alexandros", "Nikias", "Leon", "Kimon", "Theron", "Demetrios", "Lysander",
	"Andronikos", "Kallias", "Philon", "Diodoros", "Sostratos", "Hipponax", "Menandros",
	"Aristeas", "Glaukos", "Pelagios", "Xenokles", "Euphron", "Straton", "Kritias", "Agathon"]
const GREEK_WOMEN := ["Ariadne", "Kallisto", "Theano", "Melitta", "Phile", "Xanthe", "Chloris",
	"Eirene", "Lysandra", "Nikarete", "Aspasia", "Damarete", "Korinna", "Myrrhine", "Timandra",
	"Praxilla", "Ianthe", "Kleio", "Agariste", "Zoe", "Rhodope", "Hagne"]

# Roman family names, as a man carries them. A woman takes the -a ending.
const ROMAN_HOUSES := ["Aemilius", "Cornelius", "Valerius", "Fabius", "Claudius", "Aurelius",
	"Livius", "Marcius", "Sempronius", "Horatius", "Domitius", "Flaminius"]
const ROMAN_MEN := ["Gaius", "Lucius", "Marcus", "Publius", "Quintus", "Titus", "Aulus",
	"Gnaeus", "Servius", "Decimus", "Manius", "Sextus", "Tiberius", "Spurius"]
const ORDER := ["Prima", "Secunda", "Tertia", "Quarta", "Quinta"]

static func generate(city: Settlement, city_number: int, world_seed: int) -> Array[Family]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, city_number, "families"])
	var culture := "Roman" if city.main_culture() == "Roman" else "Hellenic"
	var houses := _shuffled(ROMAN_HOUSES if culture == "Roman" else GREEK_HOUSES, rng)
	var standings := _shuffled(STANDINGS, rng)
	var families: Array[Family] = []
	for n in Config.NOTABLE_FAMILIES:
		var family := Family.new()
		family.culture = culture
		family.home = city
		family.standing = standings[n % standings.size()]
		_people(family, houses[n], houses, rng)
		families.append(family)
	return families

# Picks everyone's age first, then names them.
static func _people(family: Family, house: String, houses: Array, rng: RandomNumberGenerator) -> void:
	var ages: Array[int] = []
	var count := rng.randi_range(0, Config.MAX_CHILDREN)
	if count > 0:  # the eldest first, so that young households are as common as old
		var eldest := rng.randi_range(0, Config.OLDEST_CHILD)
		ages.append(eldest)
		for i in count - 1:  # brothers and sisters are born within twenty years
			ages.append(rng.randi_range(maxi(eldest - 20, 0), eldest))
		ages.sort()
		ages.reverse()

	var youngest_allowed := Config.ADULT_AGE
	var oldest_allowed := 50  # for a mother with no children
	if count > 0:
		youngest_allowed = maxi(Config.ADULT_AGE, ages[0] + Config.PARENT_GAP)
		oldest_allowed = mini(ages[count - 1] + 44, youngest_allowed + 14)
	var mother := rng.randi_range(youngest_allowed, oldest_allowed)
	var father := clampi(mother + rng.randi_range(-3, 12), youngest_allowed, maxi(75, youngest_allowed))

	# Weeks since each one's birthday. A parent's is never less than a child's,
	# so the gap between them can't dip under the minimum between birthdays.
	var spare: Array[int] = []
	for i in count:
		spare.append(rng.randi_range(0, 51))
	var latest: int = 0 if spare.is_empty() else spare.max()

	var roman := family.culture == "Roman"
	var men := _shuffled(ROMAN_MEN if roman else GREEK_MEN, rng)
	var women := _shuffled(GREEK_WOMEN, rng)
	var nomen := house.trim_suffix("us") + "a"  # Cornelius -> Cornelia
	family.name = house.trim_suffix("us") + "i" if roman else house  # Cornelii
	family.head = Person.new(men.pop_back() + " " + house if roman else men.pop_back(),
		false, _born(father, rng.randi_range(latest, 51)))
	var wife_name: String = women.pop_back()
	if roman:  # she keeps the name of the house she was born into
		var others := houses.filter(func(h: String) -> bool: return h != house)
		wife_name = others[rng.randi() % others.size()].trim_suffix("us") + "a"
	family.wife = Person.new(wife_name, true, _born(mother, rng.randi_range(latest, 51)))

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

static func _born(age: int, weeks: int) -> int:
	return Config.START_WEEK - age * 52 - weeks

static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var copy := list.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = copy[i]
		copy[i] = copy[j]
		copy[j] = swap
	return copy
