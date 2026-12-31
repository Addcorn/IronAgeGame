class_name Cultures
extends RefCounted
## The family tree of peoples: family -> group -> branch -> culture. A person is
## of one culture (say Athenian), which sits in a branch (Attic) of a group
## (Ionians) of a family (Hellenes). Kinship between two cultures is how much
## of that line they share.

## culture -> [family, group, branch, a few words about it]
const TREE := {
	"Athenian": ["Hellenes", "Ionians", "Attic", "Athens and Attica. Proud to have sprung from their own soil; their democracy and fleet lead the Ionians."],
	"Euboean": ["Hellenes", "Ionians", "Euboic", "Chalcis, Eretria and the long island beside Attica: early traders and founders of colonies."],
	"Cycladic": ["Hellenes", "Ionians", "Cycladic", "The islanders round holy Delos, most of them paying tribute to Athens."],
	"Ionian": ["Hellenes", "Ionians", "East Ionic", "The old cities of the Asian shore, such as Miletus and Ephesus, and the islands off it."],
	"Spartan": ["Hellenes", "Dorians", "Laconic", "The Lakedaimonians: Spartiates and their free neighbours. Sparing of words, schooled for war."],
	"Laconian": ["Hellenes", "Dorians", "Laconic", "The countryfolk of the Eurotas valley, most of them helots bound to Spartan land."],
	"Messenian": ["Hellenes", "Dorians", "Messenian", "Conquered by Sparta long ago and worked as helots. They have not forgotten."],
	"Argive": ["Hellenes", "Dorians", "Argolic", "Argos and the peninsula beside it. Old rivals of Sparta."],
	"Corinthian": ["Hellenes", "Dorians", "Corinthian", "Corinth and her colonies: rich from two seas."],
	"Megarian": ["Hellenes", "Dorians", "Megarian", "The narrow land between Athens and Corinth, and its colonies as far as Byzantium."],
	"Cretan": ["Hellenes", "Dorians", "Cretan", "The many quarrelling cities of Crete, known for their archers and old laws."],
	"Rhodian": ["Hellenes", "Dorians", "Eastern Dorian", "Rhodes, Cos, Cnidus and their neighbours in the south-east."],
	"Island Dorian": ["Hellenes", "Dorians", "Island Dorian", "Melos, Thera and the southern isles, settled from Laconia."],
	"Boeotian": ["Hellenes", "Aeolians", "Boeotian", "Thebes and the plain around her: farmers and stubborn infantry."],
	"Thessalian": ["Hellenes", "Aeolians", "Thessalian", "Lords of the great northern plain, rich in horses."],
	"Lesbian": ["Hellenes", "Aeolians", "Asian Aeolic", "Lesbos and the shore facing it, the land of Sappho."],
	"Arcadian": ["Hellenes", "Arcadians", "Arcadocypriot", "Mountain people of the middle Peloponnese with a very old way of speaking."],
	"Achaean": ["Hellenes", "Achaeans", "Achaean", "The northern coast of the Peloponnese, slow to take sides."],
	"Elean": ["Hellenes", "Northwestern Greeks", "Elean", "Elis, keeper of the games at Olympia."],
	"Phocian": ["Hellenes", "Northwestern Greeks", "Phocian", "The people round Parnassus and Delphi."],
	"Locrian": ["Hellenes", "Northwestern Greeks", "Locrian", "Two small lands on either side of Phocis."],
	"Aetolian": ["Hellenes", "Northwestern Greeks", "Aetolian", "Hill tribes who fight light and live in open villages."],
	"Acarnanian": ["Hellenes", "Northwestern Greeks", "Acarnanian", "Westerners and famous slingers, friendly to Athens."],
	"Macedonian": ["Hellenes", "Northern Greeks", "Macedonian", "A kingdom the southern cities only half count as Greek; it changes sides readily."],
	"Epirote": ["Hellenes", "Northern Greeks", "Epirote", "Tribes and kings of the north-west, keepers of the oracle at Dodona."],
	"Carian": ["Anatolians", "Luwic peoples", "Carian", "South-western Asia, much mixed with the Greek cities; widely hired as soldiers."],
	"Lycian": ["Anatolians", "Luwic peoples", "Lycian", "A mountain land with its own script and tombs cut in the rock."],
	"Lydian": ["Anatolians", "Lydians", "Lydian", "The old kingdom of Croesus, first to strike coins, now ruled from Persia."],
	"Mysian": ["Anatolians", "Mysians", "Mysian", "Hill people of the north-west, hard for any satrap to govern."],
	"Phrygian": ["Anatolians", "Phrygians", "Phrygian", "The inland plateau, the land of King Midas."],
	"Persian": ["Iranians", "Persians", "Persian", "Masters of the Great King's empire; here they are governors, landowners and their households."],
	"Thracian": ["Thracians", "Thracians", "Thracian", "Many tribes north of the Aegean, famous light troops."],
	"Illyrian": ["Illyrians", "Illyrians", "Illyrian", "Tribes of the Adriatic mountains."],
	"Hellenic": ["Hellenes", "Hellenes", "Hellenes", "Greeks of no particular line."],
	"Roman": ["Italics", "Latins", "Roman", "The city on the Tiber and her people."],
	"Etruscan": ["Tyrrhenians", "Etruscans", "Etruscan", "The old cities north of Rome."],
	"Phoenician": ["Semites", "Phoenicians", "Phoenician", "Sailors and traders of the eastern shore."],
	"Egyptian": ["Egyptians", "Egyptians", "Egyptian", "The people of the Nile."],
	"Celtic": ["Celts", "Celts", "Celtic", "Peoples of the west and north."],
	"Germanic": ["Germans", "Germans", "Germanic", "Forest peoples of the far north."],
	"Nuragic": ["Islanders", "Sardinians", "Nuragic", "The old people of Sardinia."],
	"Corsican": ["Islanders", "Corsicans", "Corsican", "The old people of Corsica."],
}
## A few words about each family and group that has more than one branch.
const ABOUT := {
	"Hellenes": "Everyone who speaks Greek and shares the gods and games of the Greeks.",
	"Ionians": "Attica, Euboea, most islands and the Asian coast. Traditionally seafarers, leaning to Athens.",
	"Dorians": "The Peloponnese, Crete and the southern isles. Traditionally leaning to Sparta.",
	"Aeolians": "Boeotia, Thessaly and Lesbos. Split between the two sides.",
	"Northwestern Greeks": "Close cousins of the Dorians in speech, fighting on both sides along the Gulf of Corinth.",
	"Northern Greeks": "Viewed by southern Greeks as half-barbarian frontier kingdoms.",
	"Anatolians": "The native peoples of Asia Minor, mostly subjects of the Persian king.",
	"Luwic peoples": "Carians and Lycians, whose tongues descend from Luwian.",
}
## The hue of each family or Greek group on the culture map.
const HUES := {"Ionians": 0.6, "Dorians": 0.0, "Aeolians": 0.11, "Northwestern Greeks": 0.38,
	"Arcadians": 0.78, "Achaeans": 0.9, "Northern Greeks": 0.5, "Anatolians": 0.16, "Iranians": 0.83,
	"Thracians": 0.28, "Illyrians": 0.45}

## Greek cultures given to the city states of made-up worlds, commonest first.
const SANDBOX := ["Athenian", "Ionian", "Corinthian", "Boeotian", "Argive", "Arcadian", "Thessalian",
	"Euboean", "Megarian", "Achaean", "Cycladic", "Aetolian"]

## The line from family down to the culture itself, without repeats.
static func line(culture: String) -> Array:
	var found: Array = []
	if TREE.has(culture):
		for step: String in [TREE[culture][0], TREE[culture][1], TREE[culture][2], culture]:
			if not step in found:
				found.append(step)
	else:
		found.append(culture)
	return found

## The group (Ionians, Dorians ...) a culture belongs to.
static func group(culture: String) -> String:
	return TREE[culture][1] if TREE.has(culture) else culture

## The group used to colour the map: all Anatolians share a colour family.
static func _hue_key(culture: String) -> String:
	if not TREE.has(culture):
		return culture
	return TREE[culture][1] if TREE[culture][0] == "Hellenes" else TREE[culture][0]

## The colour of a culture on the map: hue by group, shade by culture.
static func colour(culture: String) -> Color:
	var shade := absi(hash(culture)) % 5
	return Color.from_hsv(HUES.get(_hue_key(culture), 0.7), 0.45 + shade * 0.11, 0.95 - ((shade * 2) % 5) * 0.09)

## 3 the same culture, 2 the same group, 1 the same family, 0 strangers. Plain
## "Hellenic" counts as the group of any Greek.
static func kinship(a: String, b: String) -> int:
	if a == b:
		return 3
	if not (TREE.has(a) and TREE.has(b)) or TREE[a][0] != TREE[b][0]:
		return 0
	return 2 if TREE[a][1] == TREE[b][1] or a == "Hellenic" or b == "Hellenic" else 1
