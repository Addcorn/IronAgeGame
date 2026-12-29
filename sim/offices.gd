class_name Offices
extends RefCounted
## The posts a member of your house can stand for in the home city: what they
## are, who may hold them, who decides, and how likely the answer is yes.

## Name of the priesthood office.
const PRIEST := "High priest"
## Name of the council or senate seat.
const SEAT := "Council seat"
## Name of the office of ruler.
const HEAD := "Head of the city"

## office -> {stipend a week, cost to stand, starting chance, traits that help or hurt, about}
const INFO := {
	"High priest": {"stipend": 8, "cost": 60, "base": 0.35, "traits": {"Pious": 0.15, "Sceptical": -0.15},
		"about": "Leads the rites of the city's god. Your gifts count for half as much again."},
	"Treasurer": {"stipend": 12, "cost": 60, "base": 0.35, "traits": {"Honest": 0.1, "Greedy": -0.05},
		"about": "Keeps the city's accounts. The best paid of the civic posts."},
	"Master of works": {"stipend": 8, "cost": 50, "base": 0.4, "traits": {"Diligent": 0.1, "Lazy": -0.1},
		"about": "Oversees building. Your workshops cost half."},
	"Magistrate": {"stipend": 8, "cost": 50, "base": 0.4, "traits": {"Intelligent": 0.1, "Honest": 0.05, "Dull": -0.1},
		"about": "Judges disputes. Rivals find it harder to speak against you."},
	"Strategos": {"stipend": 8, "cost": 80, "base": 0.3, "traits": {"Brave": 0.12, "Cowardly": -0.15},
		"about": "Commands the muster. It will matter once armies march."},
	"Council seat": {"stipend": 6, "cost": 100, "base": 0.25, "traits": {"Intelligent": 0.08, "Proud": -0.04},
		"about": "A voice where the city's business is decided. Raises your standing."},
	"Head of the city": {"stipend": 30, "cost": 250, "base": 0.1, "traits": {"Ambitious": 0.08, "Content": -0.08},
		"about": "Rules the city."},
}

## Every post that exists in this city.
static func open_in(city: Settlement) -> Array[String]:
	var found: Array[String] = []
	if Religion.priesthood(city.religion) != "":
		found.append(PRIEST)
	found.append_array(["Treasurer", "Master of works", "Magistrate", "Strategos"])
	var form: String = city.government.form
	if form in ["Aristocratic council", "Council of elders"] or not city.government.senate.is_empty():
		found.append(SEAT)
	if form not in ["Aristocratic council", "Council of elders"]:
		found.append(HEAD)
	return found

## An office's full title in this city.
static func title(office: String, city: Settlement, female: bool) -> String:
	if office == PRIEST:
		return "%s of %s" % ["High priestess" if female else "High priest", city.religion]
	var form: String = city.government.form
	if office == SEAT:
		if form == "Council of elders":
			return "Seat among the elders"
		if form == "Aristocratic council":
			return "Seat on the ruling council"
		return "Seat on the " + city.government.senate.name
	if office == HEAD:
		match form:
			"Monarchy": return "Queen" if female else "King"
			"Despotism": return "Despot"
			"Democracy": return "Archon"
		return form
	return office

## Whether this is a grab for power and not a candidacy.
static func is_claim(office: String, city: Settlement) -> bool:
	return office == HEAD and city.government.form in ["Monarchy", "Despotism"]

## "vote", "council" or "ruler", by the government.
static func decided_by(city: Settlement) -> String:
	var form: String = city.government.form
	if form in ["Democracy", "Mayor", "Village head"]:
		return "vote"
	return "council" if form in ["Aristocratic council", "Council of elders"] else "ruler"

## Says who decides an office, in words.
static func decider_text(office: String, city: Settlement) -> String:
	if is_claim(office, city):
		return "No one grants this. It is taken."
	match decided_by(city):
		"vote": return "The citizens vote."
		"council": return "The council chooses."
	return "The ruler appoints." if city.government.form != "Governor" else "The governor appoints."

## Drachmae it costs to stand or make the claim.
static func cost(office: String, city: Settlement) -> int:
	return 500 if is_claim(office, city) else INFO[office].cost

## Why this person may not stand, or "".
static func bar(office: String, city: Settlement, person: Person, week: int, favour: float) -> String:
	if person.age(week) < Races.named(person.race).adult_age:
		return "%s is not yet grown." % person.name
	if office == PRIEST:
		var rule := Religion.priesthood(city.religion)
		if rule == "women" and not person.female:
			return "Only women may serve %s." % city.religion
		if rule == "men" and person.female:
			return "Only men may serve %s." % city.religion
	if office == "Strategos" and person.female and not city.women_fight:
		return "Women do not bear arms in %s." % city.title
	if is_claim(office, city):
		var needed := 60 if city.government.form == "Monarchy" else 50
		if favour < needed:
			return "You need %d favour in the city to try it." % needed
	return ""
