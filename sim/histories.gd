class_name Histories
extends RefCounted
## The written history of the scenario: what the city and family screens say,
## each nation's opening words and goals, and the goals shown for your city and
## house. The writing is in data/history; other towns are described from the
## record in data/religion/places.json. Objectives breaks the goals
## into steps and checks them off.

const CITIES := "res://data/history/cities.json"   ## city -> account
const HOUSES := "res://data/history/houses.json"   ## house -> [account, unsure]
const NATIONS := "res://data/history/nations.json" ## nation -> towns, text, goals
## What a house hopes for, by what it is known for.
const STANDING_GOALS := {
	"Orators and magistrates": "Win high office and keep it",
	"Keepers of a priesthood": "Keep your sacred rights and the god's favour",
	"Wealthy merchants": "Grow the family fortune through trade",
	"Great landowners": "Add to your estates and keep them safe",
	"Soldiers and captains": "Win a name in war",
	"Breeders of horses and cattle": "Build up your herds",
}

static var _files := {}  ## path -> its parsed contents

## One of the history files, read once.
static func _read(path: String) -> Dictionary:
	if not _files.has(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_files[path] = parsed if parsed is Dictionary else {}
	return _files[path]

## Every nation with words of its own.
static func nations() -> Dictionary:
	return _read(NATIONS)

## A dagger for the unsure, when debugging.
static func _mark(text: String, unsure: bool) -> String:
	text = text.trim_suffix(" †")
	return text + " †" if unsure and Scenario.debug else text

## A historian's account of a city: paragraphs, or nothing for one unknown.
static func city(title: String) -> PackedStringArray:
	var plain := title.trim_suffix(" †")
	var out := PackedStringArray()
	var written: String = _read(CITIES).get(plain, "")
	var record := Lore.place(plain)
	var unsure: bool = record.get("certain", "Solid") != "Solid"
	if written != "":
		out.append(_mark(written, written.ends_with("†")))
	else:
		var facts := PackedStringArray()
		for pair: Array in [["origin", "Origins"], ["known", "Known for"], ["government", "Rule"], ["cult", "Chief god"]]:
			var value: String = record.get(pair[0], "")
			if value != "" and not value.contains("Not known"):
				facts.append("%s: %s." % [pair[1], value.trim_suffix(".")])
		if not facts.is_empty():
			out.append(_mark("\n".join(facts), unsure))
	var war: String = record.get("war", "")
	if war != "" and not war.contains("your map") and not war.contains("I read"):
		out.append(_mark("In the war, as history tells it: %s." % war.trim_suffix("."), unsure))
	return out

## The account of a real house, or "" for an invented one.
static func house(name: String) -> String:
	var row: Array = _read(HOUSES).get(name, [])
	return "" if row.is_empty() else _mark(row[0], row[1])

## The nation a town belongs to, as {name, text, goals}. Demes and perioikic
## towns share their city's; others without words of their own go by their side.
static func nation(town: Settlement) -> Dictionary:
	var centre := town.overlord if town.overlord != null else town
	var all := nations()
	for place: Settlement in [town, centre]:
		for name: String in all:
			if place.title.trim_suffix(" †") in all[name].towns:
				return {"name": name, "text": all[name].text, "goals": all[name].goals}
	match Scenario.side_of(centre.title):
		"D":
			return {"name": centre.title, "text": "You pay your tribute to Athens and live under her protection, willing or not.",
				"goals": ["Keep your walls and farms safe", "Pay the tribute, or find a way out of it", "Prosper under Athens' peace"]}
		"A":
			return {"name": centre.title, "text": "You are Athens' friend by treaty, and her enemies know it.",
				"goals": ["Hold your city", "Keep faith with Athens", "Settle your own quarrels"]}
		"P":
			return {"name": centre.title, "text": "You follow Sparta's league, and answer when it calls.",
				"goals": ["Hold your city", "Answer the league's call", "Guard your coast and fields"]}
	return {"name": centre.title, "text": "No league owns you yet. Both may come asking.",
		"goals": ["Keep your freedom", "Profit from the quarrels of others", "Choose your friends with care"]}

## What your house hopes for at present.
static func family_goals(family: Family) -> PackedStringArray:
	var out := PackedStringArray()
	if STANDING_GOALS.has(family.standing):
		out.append(STANDING_GOALS[family.standing])
	if family.children.any(func(c: Person) -> bool: return c.spouse == null):
		out.append("Marry your children well")
	else:
		out.append("Secure the next generation")
	out.append("Make your house the first in %s" % family.home.title)
	if Scenario.active():
		out.append("Come through the war with your family alive and your fortune whole")
	return out

## Dot points for showing goals.
static func dots(goals: Array) -> String:
	return "\n".join(PackedStringArray(goals.map(func(g: String) -> String: return "  •  " + g)))
