class_name ClassSystems
extends RefCounted
## Ways of ordering a town's society. The five classes underneath are the same
## everywhere; a system renames them, sets who fights as what, and can mark a
## group within a class (Pop.order), such as the perioikoi living in Sparta.
## Set one on any town with set_system(), or with "classes" in the console.

const USUAL := ""             ## the ordinary classes
const SPARTAN := "spartan"    ## Sparta itself
const PERIOIKIC := "perioikic"  ## a free town of Sparta's neighbours
const SERF := "serf"          ## a helot town under a few Spartan families
const HELOT_LAND := "helot_land"  ## ordinary classes, but the slaves are helots
const BOUND := "bound"        ## a conquered city made into a serf town

## Share of helot men who go to war when helots are called.
const HELOT_SHARE := 0.2

## The order of free neighbours living in Sparta.
const PERIOIKOI := "Perioikoi"
## Those only passing through, who are not citizens.
const VISITORS := "Visiting perioikoi"

## system -> {name, classes: names in Pop.SocialClass order}
const SYSTEMS := {
	USUAL: {"name": "usual", "classes": ["High", "Middle", "Low", "Slave", "Refugee"]},
	SPARTAN: {"name": "Spartan", "classes": ["Kings and nobles", "Spartiates", "Hypomeiones", "Helots", "Refugee"]},
	PERIOIKIC: {"name": "perioikic", "classes": ["High", "Perioikoi", "Poor", "Slave", "Refugee"]},
	SERF: {"name": "helot town", "classes": ["Spartan families", "Overseers", "Freedmen", "Helots", "Refugee"]},
	BOUND: {"name": "serf town", "classes": ["Masters", "Overseers", "Freedmen", "Serfs", "Refugee"]},
	HELOT_LAND: {"name": "helot country", "classes": ["High", "Middle", "Low", "Helots", "Refugee"]},
}
## Who fights as what where it differs from Config.CLASS_TROOPS.
const TROOPS := {
	SPARTAN: {Pop.SocialClass.HIGH: {"Heavy infantry": 1.0},
		Pop.SocialClass.MIDDLE: {"Medium infantry": 1.0},
		Pop.SocialClass.LOW: {"Medium infantry": 0.5, "Light infantry": 0.5}},
	PERIOIKIC: {Pop.SocialClass.HIGH: {"Heavy infantry": 1.0},
		Pop.SocialClass.MIDDLE: {"Heavy infantry": 1.0},
		Pop.SocialClass.LOW: {"Skirmishers": 1.0}},
	SERF: {Pop.SocialClass.HIGH: {"Heavy infantry": 1.0},
		Pop.SocialClass.MIDDLE: {"Medium infantry": 1.0},
		Pop.SocialClass.LOW: {"Skirmishers": 1.0}},
	BOUND: {Pop.SocialClass.HIGH: {"Heavy infantry": 1.0},
		Pop.SocialClass.MIDDLE: {"Medium infantry": 1.0},
		Pop.SocialClass.LOW: {"Skirmishers": 1.0}},
}
## The perioikoi living in Sparta fight partly as hoplites of the line.
const PERIOIKOI_TROOPS := {"Heavy infantry": 0.5, "Medium infantry": 0.5}

## Shares of a whole town when a system is put on it: [class, order, share].
const SHAPES := {
	SPARTAN: [[Pop.SocialClass.HIGH, "", 0.02], [Pop.SocialClass.MIDDLE, "", 0.26],
		[Pop.SocialClass.MIDDLE, PERIOIKOI, 0.09], [Pop.SocialClass.MIDDLE, VISITORS, 0.02],
		[Pop.SocialClass.LOW, "", 0.04], [Pop.SocialClass.SLAVE, "", 0.57]],
	PERIOIKIC: [[Pop.SocialClass.HIGH, "", 0.03], [Pop.SocialClass.MIDDLE, "", 0.55],
		[Pop.SocialClass.LOW, "", 0.24], [Pop.SocialClass.SLAVE, "", 0.18]],
	SERF: [[Pop.SocialClass.HIGH, "", 0.015], [Pop.SocialClass.MIDDLE, "", 0.005],
		[Pop.SocialClass.SLAVE, "", 0.98]],
	BOUND: [[Pop.SocialClass.HIGH, "", 0.015], [Pop.SocialClass.MIDDLE, "", 0.005],
		[Pop.SocialClass.SLAVE, "", 0.98]],
}

## Whether this town's slaves are helots.
static func has_helots(s: Settlement) -> bool:
	return s.class_system in [SPARTAN, SERF, HELOT_LAND]

## The name of a class in this town.
static func class_name_of(s: Settlement, social_class: int) -> String:
	return SYSTEMS.get(s.class_system, SYSTEMS[USUAL]).classes[social_class]

## The name of one group: its order if it has one, else its class.
static func title_of(s: Settlement, p: Pop) -> String:
	return p.order if p.order != "" and s.class_system == SPARTAN else class_name_of(s, p.social_class)

## [[name, people, mood]] for every group of the town that has anyone in it,
## highest first.
static func rows(s: Settlement) -> Array:
	var found: Array = []
	for c in Pop.SocialClass.values():
		var by_name := {}  # name -> [people, mood weighted]
		for p in s.pops:
			if p.social_class == c:
				var name := title_of(s, p)
				var sum: Array = by_name.get(name, [0, 0.0])
				by_name[name] = [sum[0] + p.number, sum[1] + p.satisfaction * p.number]
		for name: String in by_name:
			if by_name[name][0] > 0:
				found.append([name, by_name[name][0], by_name[name][1] / by_name[name][0]])
	return found

## Who of this class (and order) fights as what.
static func troops(s: Settlement, social_class: int, order: String) -> Dictionary:
	if order == WarStory.NEODAMODEIS:
		return {"Heavy infantry": 1.0}
	if order == PERIOIKOI and s.class_system == SPARTAN:
		return PERIOIKOI_TROOPS
	return TROOPS.get(s.class_system, {}).get(social_class, Config.CLASS_TROOPS[social_class])

## Puts a system on a town, reshaping its people where the system has a shape.
## "slaves" is the culture of the bound people, if it isn't their masters', and
## "masters" that of the free, if it isn't the town's own.
static func set_system(s: Settlement, system: String, slaves := "", masters := "") -> void:
	s.class_system = system
	if not SHAPES.has(system):
		for p in s.pops:
			p.order = ""
			if slaves != "" and p.social_class == Pop.SocialClass.SLAVE:
				p.culture = slaves
		s.recount()
		return
	var people := s.population
	if people <= 0 or s.pops.is_empty():
		return
	var culture := masters if masters != "" else s.citizen_culture()
	var faith := s.religion
	var mood := s.satisfaction()
	var made: Array[Pop] = []
	var left := people
	var shape: Array = SHAPES[system]
	for n in shape.size():
		var part: Array = shape[n]
		var number: int = left if n == shape.size() - 1 else mini(int(people * part[2]), left)
		left -= number
		if number <= 0:
			continue
		var bound: bool = part[0] == Pop.SocialClass.SLAVE
		var p := Pop.new(part[0], slaves if bound and slaves != "" else culture, s.race, faith, number,
			25.0 if bound else mood + (12.0 if part[0] == Pop.SocialClass.HIGH else 5.0),
			"the perioikic towns" if part[1] == VISITORS else "")
		p.order = part[1]
		made.append(p)
	s.pops = made
	s.recount()
