class_name Family
extends RefCounted
## A household: the two heads and their own children. Wider kin can come later.

var name: String      ## "Kleonidai", "Cornelii"
## Culture the family belongs to.
var culture: String
## Race the family belongs to.
var race := "Human"
var standing: String  ## what the house is known for (description only, for now)
## The city they live in.
var home: Settlement
var head: Person      ## who leads the house
var partner: Person   ## their husband or wife, or null
var children: Array[Person] = []  ## the younger generation, eldest first
var elders: Array[Person] = []    ## widowed parents and the like
var opinion := 0.0    ## what they think of the player's house, -100 to 100
var allied := false   ## joined to it by marriage

## The family's name as shown, for example "The Kleonidai".
func title() -> String:
	return "The " + name

## Everyone alive in the family: the heads, then the children.
func members() -> Array[Person]:
	var all: Array[Person] = [head]
	if partner != null:
		all.append(partner)
	all.append_array(children)
	for child in children:
		if child.spouse != null:
			all.append(child.spouse)
	all.append_array(elders)
	return all

## The family as plain data for saving.
func to_data(places: Array[Settlement]) -> Dictionary:
	return {
		"name": name, "culture": culture, "race": race, "standing": standing, "home": places.find(home),
		"head": head.to_data(), "partner": partner.to_data() if partner != null else null,
		"children": children.map(func(c: Person) -> Array: return c.to_data()),
		"elders": elders.map(func(c: Person) -> Array: return c.to_data()),
		"opinion": opinion, "allied": allied,
	}

## Rebuilds a family from saved data.
static func from_data(data: Dictionary, places: Array[Settlement]) -> Family:
	var family := Family.new()
	family.name = data.name
	family.culture = data.culture
	family.race = data.get("race", "Human")
	family.standing = data.standing
	family.home = places[int(data.home)]
	family.head = Person.from_data(data.head)
	var spouse_of_head: Variant = data.get("partner", data.get("wife"))
	if spouse_of_head != null:
		family.partner = Person.from_data(spouse_of_head)
	for child in data.children:
		family.children.append(Person.from_data(child))
	for elder in data.get("elders", []):
		family.elders.append(Person.from_data(elder))
	family.opinion = data.get("opinion", 0.0)
	family.allied = data.get("allied", false)
	return family
