class_name TownStyle
extends RefCounted
## How a people builds: the colours and shapes the town map uses. The layout
## knows nothing of this, so the art can be changed here alone. These styles are
## broad strokes of our own (see TODO.md, "Things to double check").

## style -> name, house wall, roof colours, roof shape, temple form, wall stone,
## open ground. Roofs: "gable", "flat", "thatch" (round huts), "dome".
## Temples: "ionic", "doric", "court" (walled and flat), "pylon", "hut", "tuscan".
const STYLES := {
	"attic": {"name": "Attic and Ionian", "wall": "e4d4b4", "roofs": ["ba5838", "aa5038", "c66844"],
		"roof": "gable", "temple": "ionic", "stone": "d9ceb4", "ground": "c7ac7e"},
	"dorian": {"name": "Dorian", "wall": "c9a978", "roofs": ["8e4632", "7d3f2e", "98513a"],
		"roof": "gable", "temple": "doric", "stone": "b8a585", "ground": "bd9f70"},
	"highland": {"name": "Hill country Greek", "wall": "b3a58e", "roofs": ["9a5a3c", "85604a", "a4643e"],
		"roof": "gable", "temple": "doric", "stone": "a49a88", "ground": "b49c72"},
	"northern": {"name": "Northern timber", "wall": "8a6a46", "roofs": ["a88a52", "93764a", "b59a5e"],
		"roof": "thatch", "temple": "hut", "stone": "7c6444", "ground": "a99468"},
	"anatolian": {"name": "Anatolian", "wall": "c99a6a", "roofs": ["b58a5c", "a87c50", "c29768"],
		"roof": "flat", "temple": "court", "stone": "b59a70", "ground": "c4a677"},
	"persian": {"name": "Persian", "wall": "dcc08a", "roofs": ["c9a868", "bd9a5a", "d2b478"],
		"roof": "flat", "temple": "court", "stone": "d6bc86", "ground": "cdb17c"},
	"egyptian": {"name": "Egyptian", "wall": "e0c690", "roofs": ["d0b070", "c4a262", "d8bc80"],
		"roof": "flat", "temple": "pylon", "stone": "d9bd82", "ground": "d2b680"},
	"phoenician": {"name": "Phoenician", "wall": "efe8d8", "roofs": ["e2d8c2", "d6cab0", "7a4a7a"],
		"roof": "dome", "temple": "court", "stone": "cfc3a6", "ground": "c9ae80"},
	"italic": {"name": "Italian", "wall": "d8b88c", "roofs": ["c4622f", "b2552a", "d07038"],
		"roof": "gable", "temple": "tuscan", "stone": "b7a283", "ground": "bfa273"},
	"village": {"name": "Round houses", "wall": "9a8a6c", "roofs": ["8d7442", "7d673c", "9c834c"],
		"roof": "thatch", "temple": "hut", "stone": "8c8270", "ground": "a6966e"},
}
## culture group or family -> style; anything else builds like Athens.
const OF := {
	"Ionians": "attic", "Dorians": "dorian", "Aeolians": "highland", "Arcadians": "highland",
	"Achaeans": "highland", "Messenians": "highland", "Northwestern Greeks": "highland",
	"Northern Greeks": "northern", "Thracians": "northern", "Illyrians": "northern",
	"Anatolians": "anatolian", "Iranians": "persian", "Egyptians": "egyptian", "Semites": "phoenician",
	"Italics": "italic", "Tyrrhenians": "italic", "Celts": "village", "Germans": "village", "Islanders": "village",
}
## race -> entries that override the style, for when the peoples build their own way.
const RACES := {}
## cult of a foreign or far-off god -> the culture that builds its temples.
const CULT_HOMES := {
	"Great Mother": "Phrygian", "Bendis": "Thracian", "Ammon": "Egyptian", "Carian Zeus": "Carian",
	"Lycian Gods": "Lycian", "Persian Gods": "Persian", "Baal and Astarte": "Phoenician",
	"Sicel Gods": "Sicel", "Italic Gods": "Italic", "Uni": "Etruscan",
}
## word in the record's description of a shrine's people -> style.
const PEOPLE_WORDS := {"Thracian": "northern", "Phrygian": "anatolian", "Anatolian": "anatolian",
	"Lydian": "anatolian", "Carian": "anatolian", "Lycian": "anatolian", "Persian": "persian",
	"Egyptian": "egyptian", "Phoenician": "phoenician", "Etruscan": "italic", "Roman": "italic",
	"Latin": "italic", "Oscan": "italic", "Samnite": "italic", "Sicel": "village"}

## The style's key for a culture.
static func key_of(culture: String) -> String:
	var line: Array = Cultures.TREE.get(culture, [])
	if line.is_empty():
		return "attic"
	if line[0] == "Sicels":
		return "village"
	return OF.get(line[1], OF.get(line[0], "attic"))

## A style by key, with any changes a race makes to it.
static func of(key: String, race := "Human") -> Dictionary:
	var style: Dictionary = STYLES[key].duplicate()
	style.merge(RACES.get(race, {}), true)
	style.key = key
	return style

## The style a cult's temple takes in a city of the given style: its own
## people's if it is a foreign or far-off god, else the city's.
static func temple_key(cult: String, city_key: String) -> String:
	if CULT_HOMES.has(cult):
		return key_of(CULT_HOMES[cult])
	if Religion.belongs_to(cult, "Roman"):
		return "italic"
	return city_key
