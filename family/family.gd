class_name Family
extends RefCounted
# A household: the two heads and their own children. Wider kin can come later.

var name: String      # "Kleonidai", "Cornelii"
var culture: String
var standing: String  # what the house is known for (description only, for now)
var home: Settlement
var head: Person      # male head
var wife: Person      # female head
var children: Array[Person] = []  # eldest first

func title() -> String:
	return "The " + name

func members() -> Array[Person]:
	var all: Array[Person] = [head, wife]
	all.append_array(children)
	return all

func to_data(places: Array[Settlement]) -> Dictionary:
	return {
		"name": name, "culture": culture, "standing": standing, "home": places.find(home),
		"head": head.to_data(), "wife": wife.to_data(),
		"children": children.map(func(c: Person) -> Array: return c.to_data()),
	}

static func from_data(data: Dictionary, places: Array[Settlement]) -> Family:
	var family := Family.new()
	family.name = data.name
	family.culture = data.culture
	family.standing = data.standing
	family.home = places[int(data.home)]
	family.head = Person.from_data(data.head)
	family.wife = Person.from_data(data.wife)
	for child in data.children:
		family.children.append(Person.from_data(child))
	return family
