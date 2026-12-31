class_name ScenarioHouses
extends RefCounted
## The families and rulers of the Peloponnesian War, as far as they are known.
## A name ending in ? was made up to fill a gap (it is shown with a dagger when
## debugging), and ages are estimates.
##
## A house is [name, standing, head, age, partner, partner's age, children];
## a child is [name, age, "f" or "m"].

## Great houses by city. Cities with fewer than five are topped up with invented ones.
const HOUSES := {
	"Athens": [
		["Bouzygai", "Orators and magistrates", "Perikles", 64, "Aspasia", 39,
			[["Xanthippos", 27, "m"], ["Paralos", 25, "m"]]],
		["Kerykes", "Keepers of a priesthood", "Hipponikos", 50, "Kleite?", 40,
			[["Kallias", 19, "m"], ["Hipparete", 17, "f"]]],
		["Nikeratidai", "Wealthy merchants", "Nikias", 39, "Theodote?", 28,
			[["Nikeratos", 5, "m"]]],
		["Philaidai", "Great landowners", "Lakedaimonios", 45, "Isodike?", 36,
			[["Kimon?", 16, "m"]]],
		["Alkmaionidai", "Great landowners", "Euryptolemos", 40, "Melite?", 31,
			[["Kallisto?", 14, "f"]]]],
	"Sparta": [
		["Eurypontidai", "Soldiers and captains", "Archidamos", 57, "Lampito", 46,
			[["Agis", 28, "m"], ["Agesilaos", 13, "m"], ["Kyniska", 11, "f"]]],
		["Agiadai", "Soldiers and captains", "Kleomenes", 44, "Gorgis?", 34,
			[["Pausanias", 15, "m"]]],
		["Tellidai", "Soldiers and captains", "Tellis", 55, "Argileonis", 50,
			[["Brasidas", 30, "m"]]],
		["Talthybiadai", "Keepers of a priesthood", "Sperthias", 52, "Timandra?", 41,
			[["Aneristos", 20, "m"]]],
		["Aigeidai", "Great landowners", "Sthenelaidas", 48, "Kleora?", 37,
			[["Alkamenes", 22, "m"]]]],
	"Corinth": [
		["Adeimantidai", "Soldiers and captains", "Adeimantos", 55, "Xenodike?", 44,
			[["Aristeus", 30, "m"]]],
		["Oligaithidai", "Great landowners", "Xenophon", 45, "Ptoiodora?", 35,
			[["Thessalos?", 19, "m"]]]],
	"Thebes": [
		["Leontiadai", "Orators and magistrates", "Leontiades", 52, "Theano?", 41,
			[["Eurymachos", 27, "m"]]],
		["Aioladai", "Great landowners", "Pagondas", 58, "Damatria?", 45,
			[["Agasikles?", 24, "m"]]]],
	"Argos": [
		["Temenidai", "Great landowners", "Pythodoros?", 46, "Telesilla?", 36,
			[["Aischines?", 18, "m"]]]],
	"Corcyra": [
		["Peithiadai", "Wealthy merchants", "Peithias", 42, "Nikareta?", 33,
			[["Meidon?", 12, "m"]]]],
	"Mytilene": [
		["Penthilidai", "Orators and magistrates", "Doxandros", 50, "Lysandra?", 40,
			[["Timophane?", 16, "f"]]]],
	"Larissa": [
		["Aleuadai", "Breeders of horses and cattle", "Polymedes", 45, "Dyseris?", 34,
			[["Aristonous", 20, "m"]]]],
	"Pharsalus": [
		["Daochidai", "Breeders of horses and cattle", "Menon", 40, "Archedike?", 30,
			[["Thoukydides?", 10, "m"]]]],
}

## Rulers by city: [form of government, [name, house, age] ...].
const RULERS := {
	"Athens": ["Democracy", ["Perikles", "Bouzygai", 64], ["Phormion", "Asopiadai", 50], ["Hagnon", "Nikiou", 45]],
	"Sparta": ["Monarchy", ["Archidamos", "Eurypontidai", 57]],
	"Corinth": ["Aristocratic council", ["Adeimantos", "Adeimantidai", 55], ["Aristeus", "Adeimantidai", 30],
		["Xenophon", "Oligaithidai", 45], ["Kallikrates", "Kalliou", 48], ["Timanor", "Timanthous", 50],
		["Sakadas?", "Bakchiadai", 52]],
	"Thebes": ["Aristocratic council", ["Leontiades", "Leontiadai", 52], ["Pagondas", "Aioladai", 58],
		["Arianthides", "Lysimachidai", 44], ["Pythangelos", "Phyleidai", 40], ["Diemporos", "Onetoridai", 46],
		["Skirphondas?", "Kleonymidai", 41]],
	"Argos": ["Democracy", ["Nikostratos?", "Temenidai", 48], ["Laphilos?", "Heraklidai", 44], ["Thrasyllos", "Perseidai", 35]],
	"Corcyra": ["Democracy", ["Peithias", "Peithiadai", 42], ["Mikiades", "Mikiou", 45], ["Aisimides", "Aisimou", 40]],
	"Pella": ["Monarchy", ["Perdikkas", "Argeadai", 40]],
	"Aegae": ["Monarchy", ["Philippos", "Argeadai", 38]],
	"Sardis": ["Despotism", ["Pissouthnes", "Achaimenidai", 50]],
	"Dascylium": ["Despotism", ["Pharnakes", "Pharnakidai", 48]],
	"Mytilene": ["Aristocratic council", ["Doxandros", "Penthilidai", 50], ["Timophanes", "Penthilidai", 45],
		["Dexandros?", "Kleanaktidai", 40], ["Saliadas?", "Archeanaktidai", 52], ["Hermaiondas?", "Penthilidai", 38],
		["Lakon?", "Kleanaktidai", 43]],
}

## A name as it is shown: invented ones lose their ? and may gain a dagger.
static func shown(name: String) -> String:
	return Scenario.made_up(name.trim_suffix("?")) if name.ends_with("?") else name

## Puts the known houses of a city in place of the first of its invented ones.
## Every invented family is marked.
static func apply_houses(city: Settlement, families: Array[Family]) -> void:
	var known: Array = HOUSES.get(city.title, [])
	for n in families.size():
		var family := families[n]
		if n >= known.size():
			family.name = Scenario.made_up(family.name)
			for person in family.members():
				person.name = Scenario.made_up(person.name)
			for child in family.children:
				child.parents = [family.head.name, family.partner.name]
			continue
		var row: Array = known[n]
		var looks_from := family.members()
		family.name = row[0]
		family.standing = row[1]
		family.head = _person(row[2], false, row[3], family.race, looks_from[0])
		family.partner = _person(row[4], true, row[5], family.race, looks_from[1])
		family.children.clear()
		for child: Array in row[6]:
			var born := _person(child[0], child[2] == "f", child[1], family.race, null)
			born.parents = [family.head.name, family.partner.name]
			Looks.inherit(born, [family.head, family.partner])
			family.children.append(born)

## Someone from the lists, keeping the looks of the invented person they replace.
static func _person(name: String, female: bool, age: int, race: String, like: Person) -> Person:
	var person := Person.new(shown(name), female, Config.START_WEEK - age * 52 - absi(hash(name)) % 52)
	person.race = race
	person.give_traits(absi(hash(name)), Config.START_WEEK)
	if like != null:
		person.look = like.look
	return person

## Gives the known states their real governments and rulers, and marks the rest.
static func apply_rulers(settlements: Array[Settlement]) -> void:
	for s in settlements:
		if s.government.is_empty():
			continue
		var rulers := []
		if RULERS.has(s.title):
			var row: Array = RULERS[s.title]
			if s.government.form != row[0]:  # the council must match the rule
				s.government.form = row[0]
				var rng := RandomNumberGenerator.new()
				rng.seed = hash(s.title)
				s.government.senate = Government._senate(s, row[0], rng)
			for n in range(1, row.size()):
				var entry: Array = row[n]
				var person := _person(entry[0], false, entry[2], s.race, null)
				person.parents = [shown(entry[1])]
				rulers.append(person.to_data())
			s.government.rulers = rulers
		elif Scenario.debug:  # people are held as data: the name comes first
			for data: Array in s.government.rulers:
				data[0] = Scenario.made_up(data[0])
		if Scenario.debug and not s.government.senate.is_empty():
			for voice: Array in s.government.senate.voices:
				voice[1][0] = Scenario.made_up(voice[1][0])
