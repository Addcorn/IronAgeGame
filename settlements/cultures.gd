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
	"Achaean Helot": ["Hellenes", "Achaeans", "Laconic", "The bound people of the Eurotas valley, who work Spartan land."],
	"Messenian Helot": ["Hellenes", "Messenians", "Laconic", "The bound people of Messenia, who work Spartan land. They have not forgotten their freedom."],
	"Dorian Helot": ["Hellenes", "Dorians", "Laconic", "Spartans or perioikoi stripped of their standing and sent into slavery. Very rare."],
	"Messenian": ["Hellenes", "Messenians", "Messenian", "Free Messenians: exiles settled by Athens at Naupactus, and others who keep the name."],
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
	"Tarentine": ["Hellenes", "Dorians", "Laconic", "The people of Taras, Sparta's one great colony, and her neighbours."],
	"Sicel": ["Sicels", "Sicels", "Sicel", "The native people of inland Sicily."],
	"Italic": ["Italics", "Oscans", "Italic", "The hill peoples of southern Italy, who speak Oscan and its kin."],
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
## What a culture is called at the end of its line, where that isn't its key.
const LEAF := {"Achaean Helot": "Helot", "Messenian Helot": "Helot", "Dorian Helot": "Helot"}

## A warning or note shown on a culture's page. Marked in debug mode: these are
## contested or our own (see "Things to double check" in TODO.md).
const NOTES := {
	"Achaean Helot": "Pre-Doric Greeks. Ancient writers held that they descend from the Achaeans who lived in Laconia before the Dorians came. Some modern historians doubt it.",
	"Messenian Helot": "Pre-Doric Greeks, as this game tells it. By this age the Messenians spoke a Doric dialect, and later writers called them Dorians.",
	"Messenian": "Pre-Doric Greeks, as this game tells it. By this age the Messenians spoke a Doric dialect, and later writers called them Dorians.",
	"Dorian Helot": "A category of this game's own. Spartans who lost their standing are recorded as \"inferiors\", not as helots.",
}

## A short history of each culture as it stands in 431 BC: [words, unsure].
## "unsure" ones are marked in debug mode and listed in TODO.md. Made-up worlds
## are to be given histories of their own later.
const HISTORY := {
	"Tarentine": ["Founded from Sparta about 706. A crushing defeat by her Italian neighbours in 473 brought in a democracy.", false],
	"Sicel": ["Pushed inland by Greek settlers. Their leader Ducetius tried to unite them and failed about 450.", false],
	"Italic": ["Samnites and their kin, coming down from the hills; they took Capua in the 420s.", true],
	"Athenian": ["Led the Greeks against Persia at sea, then turned the alliance that followed into an empire. Under Perikles the city is at its height.", false],
	"Euboean": ["Chalcis and Eretria sent out some of the first western colonies. The island revolted from Athens in 446 and was brought back by force.", false],
	"Cycladic": ["Islanders drawn into the Delian League, whose treasury sat on Delos until it was moved to Athens in 454.", false],
	"Ionian": ["Home of the first Greek philosophers. Their revolt against Persia failed in 494; since the Persian defeat most pay tribute to Athens.", false],
	"Spartan": ["Conquered Laconia and Messenia and built a society of full-time soldiers on helot labour. Head of the Peloponnesian League.", false],
	"Achaean Helot": ["Held to the land of Laconia for centuries. They serve in war as light troops and attendants, and some are freed for service.", false],
	"Messenian Helot": ["Conquered in the Messenian Wars. After the great earthquake of the 460s they rose and held out on Mount Ithome for years.", false],
	"Dorian Helot": ["No record of such a people as a group. Kept for the rare Spartan or perioikos reduced to slavery.", true],
	"Messenian": ["When the rising on Ithome ended, Athens settled the survivors at Naupactus, where they are among her keenest friends.", false],
	"Argive": ["Once the great power of the Peloponnese. Beaten badly by Sparta about 494, Argos now holds a peace with her and waits.", false],
	"Corinthian": ["Early rich from trade and founder of Syracuse and Corcyra. Her quarrel with Corcyra helped bring on the war.", false],
	"Megarian": ["Founders of Byzantium and Chalcedon. An Athenian decree shutting Megara out of her empire's markets was a grievance behind the war.", false],
	"Cretan": ["Many independent cities with old, strict institutions that the Greeks compared with Sparta's. Gortyn had its laws carved in stone.", false],
	"Rhodian": ["The three cities of Rhodes, with Cos and Cnidus, form an old Dorian circle of the south-east, now mostly inside the Athenian empire.", false],
	"Island Dorian": ["Melos and Thera looked back to Spartan founders. Melos stayed out of the Athenian alliance.", true],
	"Boeotian": ["Thebes leads a league of Boeotian towns. Athens held the land for a decade until beaten at Coronea in 447.", false],
	"Thessalian": ["Great families rule wide estates worked by bound serfs, the penestai. Famous for horsemen; loosely allied with Athens.", false],
	"Lesbian": ["The home of Sappho and Alcaeus. Mytilene still has her own fleet as a free ally of Athens.", false],
	"Arcadian": ["Believed themselves the oldest people of the Peloponnese. Tegea and Mantinea are rivals; many Arcadians hire out as soldiers.", false],
	"Achaean": ["A league of small towns on the Gulf of Corinth, named for the Achaeans of old. Mostly neutral as the war begins.", false],
	"Elean": ["Keepers of the Olympic games and of the truce that goes with them. An ally of Sparta, though not always an easy one.", false],
	"Phocian": ["Long at odds with their neighbours over control of Delphi.", false],
	"Locrian": ["Split into two lands by Phocis. Little is written of them beyond their wars and alliances.", true],
	"Aetolian": ["Thucydides describes them as living in unwalled villages and fighting light, and feared in their own hills.", false],
	"Acarnanian": ["A league of western towns, allied with Athens through quarrels with Corinth's colonies.", false],
	"Macedonian": ["A kingdom ruled by the Argead house, now under Perdiccas, who shifts between Athens and her enemies.", false],
	"Epirote": ["Tribes such as the Molossians and Thesprotians, some with kings. Guardians of the oracle of Dodona.", false],
	"Carian": ["An old Anatolian people with their own language. Halicarnassus, the city of Herodotus, was Carian and Greek together.", false],
	"Lycian": ["Held their mountains with their own dynasts under loose Persian rule, and built tombs still cut into the cliffs.", false],
	"Lydian": ["Their kingdom under Croesus fell to Cyrus about 546. Sardis is now the seat of a Persian satrap.", false],
	"Mysian": ["Hill people of north-western Anatolia, known to the Greeks mostly as unruly neighbours. Their own history is very poorly recorded.", true],
	"Phrygian": ["Their kingdom at Gordium was great in the eighth century and broken by the Cimmerians. Many Greek slaves were Phrygians.", false],
	"Persian": ["Under Cyrus, Cambyses and Darius they built the largest empire yet seen. Xerxes' invasion of Greece failed in 480 to 479.", false],
	"Thracian": ["Many tribes; the Odrysian kingdom under Sitalces has lately made itself great and is courted by Athens.", false],
	"Illyrian": ["Tribes and chiefs of the Adriatic uplands, known to the Greeks mainly through raids and trade.", true],
	"Hellenic": ["Greeks whose city or line the game does not name.", true],
	"Roman": ["A republic of patricians and plebeians in central Italy, still a local power. It lately wrote down its first laws, the Twelve Tables.", false],
	"Etruscan": ["A league of rich cities between the Arno and Tiber, past the height of their power since a sea defeat off Cumae in 474.", false],
	"Phoenician": ["Seafarers of Tyre, Sidon and their colonies, Carthage the greatest. They gave the Greeks the alphabet.", false],
	"Egyptian": ["Under Persian rule since 525. A great revolt with Athenian help was crushed in the 450s.", false],
	"Celtic": ["A broad name for many peoples of western and central Europe who left little writing of their own.", true],
	"Germanic": ["Peoples of the far north. No writer of this age names them; the name is a later one used for convenience.", true],
	"Nuragic": ["Builders of Sardinia's stone towers. That way of life had largely faded by this age, with Carthage pressing on the coasts.", true],
	"Corsican": ["Islanders of the mountains, little recorded; Greeks, Etruscans and Carthaginians contested their coasts.", true],
}
## A few words about each family and group that has more than one branch.
const ABOUT := {
	"Hellenes": "Everyone who speaks Greek and shares the gods and games of the Greeks.",
	"Ionians": "Attica, Euboea, most islands and the Asian coast. Traditionally seafarers, leaning to Athens.",
	"Achaeans": "Greeks of the line that held the Peloponnese before the Dorians.",
	"Messenians": "The people of the rich south-western Peloponnese, conquered by Sparta.",
	"Laconic": "Of the land Sparta rules.",
	"Dorians": "The Peloponnese, Crete and the southern isles. Traditionally leaning to Sparta.",
	"Aeolians": "Boeotia, Thessaly and Lesbos. Split between the two sides.",
	"Northwestern Greeks": "Close cousins of the Dorians in speech, fighting on both sides along the Gulf of Corinth.",
	"Northern Greeks": "Viewed by southern Greeks as half-barbarian frontier kingdoms.",
	"Anatolians": "The native peoples of Asia Minor, mostly subjects of the Persian king.",
	"Luwic peoples": "Carians and Lycians, whose tongues descend from Luwian.",
}
## The hue of each family or Greek group on the culture map.
const HUES := {"Ionians": 0.6, "Dorians": 0.0, "Aeolians": 0.11, "Northwestern Greeks": 0.38,
	"Arcadians": 0.78, "Achaeans": 0.9, "Messenians": 0.7, "Northern Greeks": 0.5, "Anatolians": 0.16, "Iranians": 0.83,
	"Thracians": 0.28, "Illyrians": 0.45}

## Greek cultures given to the city states of made-up worlds, commonest first.
const SANDBOX := ["Athenian", "Ionian", "Corinthian", "Boeotian", "Argive", "Arcadian", "Thessalian",
	"Euboean", "Megarian", "Achaean", "Cycladic", "Aetolian"]

## The line from family down to the culture itself, without repeats.
static func line(culture: String) -> Array:
	var found: Array = []
	if TREE.has(culture):
		for step: String in [TREE[culture][0], TREE[culture][1], TREE[culture][2], LEAF.get(culture, culture)]:
			if not step in found:
				found.append(step)
	else:
		found.append(culture)
	return found

## A culture's history for its page, or "" where none is written: made-up
## worlds wait for histories of their own.
static func history(culture: String) -> String:
	if not Scenario.active() or not HISTORY.has(culture):
		return ""
	return HISTORY[culture][0] + (Scenario.MADE_UP if Scenario.debug and HISTORY[culture][1] else "")

## The note for a culture's page, or "".
static func note(culture: String) -> String:
	if not NOTES.has(culture):
		return ""
	return NOTES[culture] + (Scenario.MADE_UP if Scenario.debug else "")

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
