class_name Military
extends RefCounted
## Who a city could put in the field, in what kind of unit, and how well they
## are equipped. By custom every able-bodied male citizen serves; a city's law
## can narrow or widen that. The figures are mostly in config.gd.

## The laws of service, in the order Settlement.service_law counts them.
const LAWS := ["Citizens", "Men of property only", "All free men", "Arm the slaves too"]
## How well men serving under each law fight.
const LAW_QUALITY := [1.0, 1.15, 0.9, 0.8]
## The usual law.
const CUSTOM := 0
## Every free man of the town's own people, born there or not.
const ALL_FREE := 2
## The kinds of equipment supply.
const MATERIALS := ["Timber", "Hides", "Metal", "Horses"]
## Classes whose men serve.
const _CITIZEN_CLASSES := [Pop.SocialClass.HIGH, Pop.SocialClass.MIDDLE, Pop.SocialClass.LOW]

## Citizens are the free people of the city's own race and culture who were born
## there. Slaves, refugees, merchant quarters and other outsiders are not.
static func is_citizen(city: Settlement, p: Pop, culture: String) -> bool:
	return p.social_class in _CITIZEN_CLASSES and p.race == city.race and p.origin == "" \
		and p.culture == culture

## Whether a group's men are called up under the city's law.
static func serves(city: Settlement, p: Pop, culture: String) -> bool:
	if p.order == WarStory.NEODAMODEIS:
		return true  # freed for this very purpose
	match city.service_law:
		1: return is_citizen(city, p, culture) and p.social_class != Pop.SocialClass.LOW
		ALL_FREE: return p.race == city.race and p.social_class != Pop.SocialClass.SLAVE
		3: return p.race == city.race
	return is_citizen(city, p, culture)

## Everything about a city's soldiers. "partners" are the places it trades with.
static func muster(city: Settlement, all: Array[Settlement], deposits: Deposits,
		partners: Array = []) -> Dictionary:
	var _p := Profiler.fn("Military.muster")
	var race := Races.named(city.race)
	var males := 0.5
	if race.sexes.size() == 1:
		males = 1.0 if race.sexes[0] == "male" else 0.0
	var service_age := maxi(Config.MILITARY_AGE, race.adult_age)
	var young := minf(service_age * race.births_per_1000 / 1000.0 * 0.7, 0.5)
	var culture := city.citizen_culture()

	var units := {}
	for troop: String in Config.TROOPS:
		units[troop] = 0
	var out := {"service_age": service_age, "citizens": 0, "women": 0, "young": 0, "old": 0,
		"unfit": 0, "fighting": 0, "women_fighting": 0, "outsiders": 0, "units": units}
	var called_up := city.women_fight and "female" in race.sexes
	var by_class := {}
	for p in city.pops:
		if serves(city, p, culture):
			# Slaves and refugees under arms fight as the poorest do.
			var rank: int = p.social_class if p.social_class in Config.CLASS_TROOPS else Pop.SocialClass.LOW
			by_class[[rank, p.order]] = by_class.get([rank, p.order], 0) + p.number
		else:
			out.outsiders += p.number
	for kind: Array in by_class:
		var people: int = by_class[kind]
		var men := roundi(people * males)
		var boys := roundi(men * young)
		var elders := roundi(men * Config.PAST_SERVICE_SHARE)
		var unfit := roundi((men - boys - elders) * Config.UNFIT_SHARE)
		var fighting := maxi(men - boys - elders - unfit, 0)
		var women := people - men
		out.citizens += people
		out.young += boys
		out.old += elders
		out.unfit += unfit
		if called_up:  # on the same terms of age and health
			var girls := roundi(women * young)
			var older := roundi(women * Config.PAST_SERVICE_SHARE)
			var unwell := roundi((women - girls - older) * Config.UNFIT_SHARE)
			var serving := maxi(women - girls - older - unwell, 0)
			out.young += girls
			out.old += older
			out.unfit += unwell
			out.women_fighting += serving
			fighting += serving
			women = 0
		out.women += women
		out.fighting += fighting
		var shares := ClassSystems.troops(city, kind[0], kind[1])
		var left := fighting
		var names := shares.keys()
		for n in names.size():
			var number: int = left if n == names.size() - 1 else mini(roundi(fighting * shares[names[n]]), left)
			left -= number
			units[_mounted_as(names[n], race)] += number

	_call_helots(out, city, males, race)

	# What they are worth in a fight, counted in men.
	out["strength"] = out.fighting - out.women_fighting * race.military_dimorphism / 100.0
	out["quality"] = LAW_QUALITY[city.service_law]
	_equip(out, city, race, all, deposits, partners)
	return out

## Adds the helots called to follow their masters, under the law of the city
## that holds them. Slaves already armed by the service law aren't counted twice.
static func _call_helots(out: Dictionary, city: Settlement, males: float, race: Race) -> void:
	out["helots"] = 0
	if not ClassSystems.has_helots(city) or city.service_law == 3:
		return
	var master: Settlement = city.overlord if city.overlord != null else city
	if master.helot_arms <= 0:
		return
	var men := roundi(city.class_total(Pop.SocialClass.SLAVE) * males * ClassSystems.HELOT_SHARE)
	var light := men / 2 if master.helot_arms >= 2 else 0
	out.units[_mounted_as("Skirmishers", race)] += men - light
	out.units[_mounted_as("Light infantry", race)] += light
	out.fighting += men
	out["helots"] = men

## Peoples who are their own mounts serve as cavalry, and those too heavy to
## ride serve on foot.
static func _mounted_as(troop: String, race: Race) -> String:
	if race.cavalry == "never":
		return {"Heavy cavalry": "Heavy infantry", "Light cavalry": "Medium infantry"}.get(troop, troop)
	if race.cavalry == "always":
		return {"Heavy infantry": "Heavy cavalry", "Medium infantry": "Light cavalry",
			"Light infantry": "Light cavalry"}.get(troop, troop)
	return troop

## Readiness: how much of the timber, hides, metal and horses each kind of unit
## needs can be had. Sources are the city's own, those of the places in its zone
## and, at half value, those of its trading partners.
static func _equip(out: Dictionary, city: Settlement, race: Race, all: Array[Settlement],
		deposits: Deposits, partners: Array) -> void:
	var have := {"Timber": 0.0, "Hides": 0.0, "Metal": 0.0, "Horses": 0.0}
	var group: Array[Settlement] = [city]
	if city.overlord == null:
		group.append_array(all.filter(func(s: Settlement) -> bool: return s.overlord == city))
	for s in group:
		_add_sources(have, s, deposits, 1.0)
		have.Hides += s.farm_animals.get("Cattle", 0) + (s.farm_animals.get("Sheep", 0) + s.farm_animals.get("Goats", 0)) * 0.1
		have.Horses += s.farm_animals.get("Horses", 0)
	for partner: Settlement in partners:
		_add_sources(have, partner, deposits, Config.KIT_FROM_PARTNERS)

	var need := {"Timber": 0.0, "Hides": 0.0, "Metal": 0.0, "Horses": 0.0}
	for troop: String in Config.TROOPS:
		var kit := _kit(troop, race)
		for material: String in kit:
			need[material] += kit[material] * out.units[troop]
	var met := {}
	for material: String in MATERIALS:
		met[material] = 1.0 if need[material] <= 0.0 else minf(have[material] / need[material], 1.0)

	var readiness := {}
	var total := 0.0
	for troop: String in Config.TROOPS:
		var kit := _kit(troop, race)
		var sum := 0.0
		var weight := 0.0
		for material: String in kit:
			sum += kit[material] * met[material]
			weight += kit[material]
		# Arms bought outright make up what the country can't supply.
		var bought := clampf(city.armoury / maxf(out.fighting, 1.0), 0.0, 1.0)
		readiness[troop] = lerpf(sum / weight, 1.0, bought)
		total += readiness[troop] * out.units[troop]
	out["readiness"] = readiness
	out["overall"] = total / out.fighting if out.fighting > 0 else 0.0
	out["need"] = need
	out["have"] = have

## The equipment one soldier of a race needs.
static func _kit(troop: String, race: Race) -> Dictionary:
	var kit: Dictionary = Config.KIT[troop].duplicate()
	if race.cavalry == "always":
		kit.erase("Horses")
	return kit

## Adds the supplies from the deposits round a place.
static func _add_sources(have: Dictionary, s: Settlement, deposits: Deposits, share: float) -> void:
	var found := deposits.nearby(s.pos / Config.DETAIL)
	var supply := func(what: int) -> float:
		return Config.KIT_PER_SOURCE[found[what][1]] if found.has(what) else 0.0
	have.Timber += supply.call(Deposits.TIMBER) * share
	# Iron arms men by itself; bronze needs both copper and tin.
	have.Metal += (supply.call(Deposits.IRON) + 2.0 * minf(supply.call(Deposits.COPPER), supply.call(Deposits.TIN))) * share
