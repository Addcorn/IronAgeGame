class_name Lore
extends RefCounted
## What the research workbook in reference/ records about the Greek world, read
## from data/religion/: each town's god and sanctuaries, its festivals and
## customs, and the Greek groups. tools/make_sheet_data.py writes the files.
##
## It only applies to the scenario. Anything the workbook does not rate "Solid"
## is marked with a dagger in debug mode.

const FOLDER := "res://data/religion/"  ## where the files are

## Words in a "When" that give a week of the year, the first that matches.
## Week 0 is the start of spring, mid March.
const WHEN := [["January", 43], ["February", 48], ["March", 0], ["April", 5], ["May", 9], ["June", 13],
	["July", 17], ["August", 22], ["September", 26], ["October", 30], ["November", 35], ["December", 39],
	["Early spring", 1], ["Late spring", 10], ["spring", 6], ["Early summer", 14], ["Midsummer", 18],
	["High summer", 18], ["Late summer", 23], ["summer", 19], ["Early autumn", 27], ["autumn", 32],
	["Midwinter", 40], ["Late winter", 48], ["winter", 44]]
## Words that make a custom something a town does on a date, not a standing habit.
const DATED := ["Yearly", "Every", "One day a year", "Each autumn", "16 days", "One month", "spring", "Spring",
	"summer", "Summer", "autumn", "Autumn", "winter", "Winter", "January", "February", "March", "April",
	"May", "June", "July", "August", "September", "October", "November", "December"]
## Which workbook "Greek groups" rows describe each culture.
const GROUPS_OF := {
	"Athenian": ["Attic (Athenians and settlers)", "Ionians"], "Ionian": ["Ionians"],
	"Euboean": ["Ionians"], "Cycladic": ["Ionians"], "Spartan": ["Spartiates", "Dorians"],
	"Laconian": ["Perioikoi", "Dorians"], "Perioikoi": ["Perioikoi"], "Helot": ["Helots"],
	"Achaean Helot": ["Helots"], "Messenian Helot": ["Helots"], "Messenian": ["Messenians in exile"],
	"Argive": ["Dorians"], "Corinthian": ["Dorians"], "Megarian": ["Dorians"], "Rhodian": ["Dorians"],
	"Cretan": ["Dorians", "Eteocretans"], "Island Dorian": ["Dorians"], "Tarentine": ["Italiots (Greeks of Italy)", "Dorians"],
	"Achaean": ["Achaeans (Peloponnesian)", "Achaeans of Italy"], "Boeotian": ["Boeotians"],
	"Lesbian": ["Aeolians of Asia and Lesbos"], "Thessalian": ["Thessalians", "Penestai"],
	"Arcadian": ["Arcadians"], "Elean": ["Eleans"], "Phocian": ["Phocians"],
	"Locrian": ["Locrians (Opuntian and Ozolian)", "Locrians of Italy"], "Aetolian": ["Aetolians"],
	"Acarnanian": ["Acarnanians and Amphilochians"], "Epirote": ["Epirotes (Molossians, Chaonians, Thesprotians)"],
	"Macedonian": ["Macedonians"],
}

static var _read := {}  ## file name -> its contents
static var _dated := {}  ## town -> its dated customs

## The contents of one data file, or an empty value if it is missing.
static func _file(name: String, empty: Variant) -> Variant:
	if not _read.has(name):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + name + ".json"))
		_read[name] = parsed if typeof(parsed) == typeof(empty) else empty
	return _read[name]

## What is recorded about a town, or {}.
static func place(town: String) -> Dictionary:
	return _file("places", {}).get(town, {}) if Scenario.active() else {}

## Marks a line with a dagger in debug mode unless the workbook is sure of it.
static func marked(line: String, entry: Dictionary) -> String:
	return Scenario.made_up(line) if entry.get("certain", "") != "Solid" else line

## Every custom recorded for a town and the sanctuaries around it.
static func customs(town: String) -> Array:
	var entry := place(town)
	if entry.is_empty():
		return []
	var names := {}
	for part: Dictionary in [entry] + entry.get("near", []):
		for name: String in part.get("festivals_at", []):
			names[name] = true
	return _file("festivals", []).filter(func(f: Dictionary) -> bool: return names.has(f.get("place", "")))

## The week of the year a custom falls in. "guessed" is true where the workbook
## names no season and the game had to choose one.
static func week_of(custom: Dictionary) -> Dictionary:
	var when: String = custom.get("when", "")
	for pair: Array in WHEN:
		if when.contains(pair[0]):
			return {"week": pair[1], "guessed": false}
	return {"week": absi(hash(custom.get("name", ""))) % 52, "guessed": true}

## How many years pass between one holding of a custom and the next.
static func years_apart(when: String) -> int:
	for pair: Array in [["fourth", 4], ["eighth", 8], ["ninth", 9], ["second", 2], ["few years", 5]]:
		if when.contains(pair[0]):
			return pair[1]
	return 1

## The festivals and rites a town holds on a date, each with "week", "every" and
## "guessed" added.
static func dated(town: String) -> Array:
	if not Scenario.active():
		return []
	if not _dated.has(town):
		var found := []
		for custom: Dictionary in customs(town):
			var when: String = custom.get("when", "")
			if custom.get("type", "") not in ["Festival", "Rite"] or when.begins_with("History") \
					or not DATED.any(func(word: String) -> bool: return when.contains(word)):
				continue
			var entry := custom.duplicate()
			entry.merge(week_of(custom))
			entry["every"] = years_apart(when)
			found.append(entry)
		_dated[town] = found
	return _dated[town]

## The next dated festival of a town from this week, as {"name", "weeks"}, or {}.
static func next_festival(town: String, week_number: int) -> Dictionary:
	var best := {}
	for f: Dictionary in dated(town):
		var wait := posmod(int(f.week) - week_number, 52)
		if best.is_empty() or wait < best.weeks:
			best = {"name": f.name, "weeks": wait}
	return best

## The workbook's rows about the Greek groups a culture belongs to.
static func groups(culture: String) -> Array:
	var wanted: Array = GROUPS_OF.get(culture, [])
	return _file("groups", []).filter(func(g: Dictionary) -> bool: return g.name in wanted)

## Shrines of foreign gods recorded at a town.
static func foreign_temples(town: String) -> Array:
	if not Scenario.active():
		return []
	return _file("foreign_temples", []).filter(func(t: Dictionary) -> bool:
		return t.get("place", "").contains(town))

## Gives each recorded town the god it held above the others, and its people
## with it. A town the workbook is unsure of keeps what it had.
static func faiths(settlements: Array[Settlement]) -> void:
	if not Scenario.active():
		return
	var told := settlements.filter(func(s: Settlement) -> bool: return Religion.INFO.has(place(s.title).get("cult", "")))
	for s in settlements:
		var from: Settlement = null
		if s in told:
			from = s
		else:
			for o: Settlement in told:
				if from == null or s.pos.distance_squared_to(o.pos) < s.pos.distance_squared_to(from.pos):
					from = o
		if from == null:
			continue
		var cult: String = place(from.title).cult
		var old := s.religion
		s.religion = cult
		for p in s.pops:
			if p.origin == "" and (p.religion == old or p.social_class != Pop.SocialClass.SLAVE):
				p.religion = cult
