class_name Religion
extends RefCounted
## The religions of the world, in three levels:
##   tradition -> branch -> cult, e.g. Hellenic -> Olympian -> Athena Polias
## A settlement stores only the cult name, so every cult name must be unique.

## Every tradition, its branches and their cults.
const TREE := {
	"Hellenic": {
		"Olympian": ["Zeus Olympios", "Athena Polias", "Apollo Delphinios", "Poseidon Soter",
			"Artemis Agrotera", "Hephaistos"],
		"Mystery cults": ["Eleusinian Mysteries", "Orphic Rites", "Dionysian Rites"],
		"Chthonic": ["Hades Plouton", "Hekate"],
		"Hero cults": ["Herakles", "Asklepios"],
	},
	"Local Greek": {
		"Recorded cults": ["Hera", "Demeter and Kore", "Aphrodite", "Hermes", "Pan", "Ares", "Nemesis", "Helios", "The Great Gods", "Heroes"],
	},
	"Foreign": {
		"Recorded cults": ["Great Mother", "Bendis", "Ammon", "Carian Zeus", "Lycian Gods", "Persian Gods", "Baal and Astarte", "Sicel Gods", "Italic Gods", "Uni"],
	},
	"Roman": {
		"Capitoline": ["Jupiter Optimus Maximus", "Juno Regina", "Minerva"],
		"Martial": ["Mars Gradivus", "Bellona", "Quirinus"],
		"Rustic": ["Ceres", "Faunus", "Silvanus"],
		"Household": ["Vesta", "Lares and Penates"],
	},
}

## Names of every cult.
static func all_cults() -> PackedStringArray:
	var cults := PackedStringArray()
	for tradition in TREE:
		for branch in TREE[tradition]:
			cults.append_array(PackedStringArray(TREE[tradition][branch]))
	return cults

## The cults a made-up world is peopled with. The rest are only met where the
## record puts them, in the scenario.
static func sandbox_cults() -> PackedStringArray:
	var cults := PackedStringArray()
	for tradition in ["Hellenic", "Roman"]:
		for branch in TREE[tradition]:
			cults.append_array(PackedStringArray(TREE[tradition][branch]))
	return cults

## [tradition, branch, cult], or an empty array if there is no such cult.
static func path_of(cult: String) -> Array[String]:
	for tradition in TREE:
		for branch in TREE[tradition]:
			if cult in TREE[tradition][branch]:
				return [tradition, branch, cult]
	return []

## True if the cult is, or sits under, the given tradition or branch.
static func belongs_to(cult: String, group: String) -> bool:
	return group in path_of(cult)

## cult -> [whose, about, great festival, usual offering]
const INFO := {
	"Zeus Olympios": ["King of the gods, sky and oaths", "Lord of Olympus, who upholds law, guests and sworn words. Cities call on him when they make treaties.", "Olympia, every fourth year", "Oxen"],
	"Athena Polias": ["Guardian of the city", "Athena as protector of the citadel, giver of the olive and patron of weaving and good counsel.", "Panathenaia, in high summer", "A woven robe and cattle"],
	"Apollo Delphinios": ["Sailors, colonists and young citizens", "Apollo who goes with ships and blesses new colonies and the coming of age of the young.", "Delphinia, at the opening of the sailing season", "Goats"],
	"Poseidon Soter": ["Safety at sea", "The sea god as saviour, thanked by those who came through storm or sea fight.", "Games on the headlands", "Bulls, and small ships of bronze"],
	"Artemis Agrotera": ["The wild, the hunt and the eve of battle", "Huntress of the hills, to whom armies vow goats before they fight.", "Thanksgiving for victory, in autumn", "Goats"],
	"Hephaistos": ["Smiths and craftsmen", "The lame smith of the gods, honoured wherever bronze and iron are worked.", "Chalkeia, the smiths' feast", "Tools and the first work of the forge"],
	"Eleusinian Mysteries": ["Demeter and Persephone", "Secret rites of grain, loss and return that promise the initiate a better lot after death.", "The Great Mysteries, in early autumn", "A piglet"],
	"Orphic Rites": ["Orpheus and the purified soul", "Wandering priests and holy books teaching purity, so the soul may escape the round of births.", "No fixed feast: rites of cleansing", "Bloodless offerings: cakes and honey"],
	"Dionysian Rites": ["Dionysos, wine and release", "Revels of wine, song and theatre that set ordinary order aside for a time.", "Great Dionysia, in spring", "A goat and new wine"],
	"Hades Plouton": ["The dead and the wealth under the earth", "The unseen lord, addressed with averted eyes, who holds both the dead and the riches of the ground.", "Offerings at the close of winter", "Black rams"],
	"Hekate": ["Crossroads, thresholds and night", "A goddess of the ways between, honoured at doors and where three roads meet.", "Suppers left at the new moon", "Food set out at crossroads"],
	"Herakles": ["Strength and labour", "The hero who became a god, patron of athletes, soldiers and anyone facing a hard task.", "Herakleia, with games", "Sheep and shared feasts"],
	"Asklepios": ["Healing", "The physician hero. The sick sleep in his sanctuary hoping to be visited in dreams.", "Epidauria", "A cockerel, and models of the healed limb"],
	"Jupiter Optimus Maximus": ["Best and greatest, father of the state", "Chief god of Rome, before whom magistrates take office and generals lay their triumphs.", "Ludi Romani, in September", "White oxen"],
	"Juno Regina": ["Queen of the gods, marriage and childbirth", "Protectress of married women and of the community she is invited to dwell among.", "Matronalia, in March", "White cows"],
	"Minerva": ["Wisdom and crafts", "Patron of artisans, teachers and healers.", "Quinquatrus, the craftsmen's holiday", "Cakes and the work of one's hands"],
	"Mars Gradivus": ["War and the marching army", "Mars who goes forth, whose priests dance with sacred shields as the campaigning season opens.", "The March rites of the Salii", "A horse, a ram and a bull"],
	"Bellona": ["The fury of war", "War goddess before whose temple war is formally declared.", "Early June", "A spear cast into enemy ground"],
	"Quirinus": ["The assembled citizens", "The peaceful side of Mars, god of the people gathered as one body.", "Quirinalia, in February", "Grain and cattle"],
	"Ceres": ["Grain and the common people", "Goddess of the harvest, held dear by farmers and the plebs.", "Cerealia, in April", "A sow, spelt and salt"],
	"Faunus": ["Flocks and wild places", "Horned spirit of the pastures who keeps wolves from the herds.", "Faunalia, and the February running", "Kids and milk"],
	"Silvanus": ["Woods and boundaries", "Watcher over clearings, orchards and field edges.", "Offerings at harvest", "Grapes, grain and pork"],
	"Vesta": ["Hearth and the sacred fire", "Her fire must never go out, for the safety of the whole community hangs on it.", "Vestalia, in June", "Salted meal cakes"],
	"Lares and Penates": ["The household and its stores", "Guardian spirits of the home, the pantry and the neighbourhood crossroads.", "Compitalia, at midwinter", "Garlands, incense and a share of each meal"],
	"Hera": ["Queen of the gods, marriage and cities", "Wife of Zeus, guardian of marriage and of the cities that claim her.", "The Heraia", "A cow"],
	"Demeter and Kore": ["Grain and the life after death", "The mother and daughter of the grain, honoured by farmers and initiates.", "Thesmophoria, in autumn", "Pigs"],
	"Aphrodite": ["Love and calm seas", "Goddess of love, of harmony among magistrates and of safe voyages.", "Aphrodisia, in summer", "A goat or doves"],
	"Hermes": ["Travellers, heralds and herds", "The messenger, who watches over roads, trade and flocks.", "Hermaia, with games", "A goat or ram"],
	"Pan": ["Flocks and sudden panic", "Goat-legged god of the hills, who can turn an army to flight.", "Rites in his caves", "A goat"],
	"Ares": ["The fury of war", "The war god, honoured by few cities as their first.", "Before campaigns", "A dog or ram"],
	"Nemesis": ["Due punishment", "She who pays back pride and wrongdoing.", "Nemesia", "A sheep"],
	"Helios": ["The sun", "The sun, who sees every oath.", "Halieia, with games", "A white horse"],
	"The Great Gods": ["Mysteries and safety at sea", "Secret gods whose initiates are safe in storms.", "The Mysteries, in summer", "A ram"],
	"Heroes": ["The local dead", "A dead founder or champion who still guards the place.", "His yearly rites", "A black ram"],
	"Great Mother": ["Mother of the gods", "The mountain mother of Anatolia, called Cybele.", "Spring rites", "A bull"],
	"Bendis": ["Thracian huntress", "A goddess of the Thracians, with torch races on horseback.", "Bendideia, in early summer", "A sheep"],
	"Ammon": ["Libyan oracle god", "The ram-horned god of Siwa, matched with Zeus.", "Consulted at need", "A ram"],
	"Carian Zeus": ["The Carians' own god", "Zeus of the Carian groves, with a double axe.", "At his sanctuaries", "A bull"],
	"Lycian Gods": ["Gods of Lycia", "The storm god and the mother of the Lycians.", "At their springs", "A ram"],
	"Persian Gods": ["Fire and sky", "The gods of the Persians, served by magi at open altars.", "Fire rites", "A horse"],
	"Baal and Astarte": ["Phoenician gods", "The lord and lady of the Phoenician towns.", "Temple rites", "A ram"],
	"Sicel Gods": ["Native gods of Sicily", "The twin Palikoi and other gods of the Sicels.", "At their pools", "A sheep"],
	"Italic Gods": ["Native gods of Italy", "Gods of the Italian peoples, of groves, war and springs.", "Rustic rites", "A pig"],
	"Uni": ["Etruscan queen of the gods", "Great goddess of the Etruscans, matched with Astarte and Hera.", "Temple rites", "A cow"],
}

## Who may be chosen as a cult's high priest: "any", "women", "men", or "" where
## there is no office to stand for.
const PRIESTHOOD := {
	"Zeus Olympios": "men", "Athena Polias": "women", "Apollo Delphinios": "men", "Poseidon Soter": "men",
	"Artemis Agrotera": "women", "Hephaistos": "men",
	"Eleusinian Mysteries": "",  # the priesthood passes down in certain families
	"Orphic Rites": "",          # wandering priests, with no public office
	"Dionysian Rites": "any", "Hades Plouton": "any", "Hekate": "any", "Herakles": "men", "Asklepios": "any",
	"Jupiter Optimus Maximus": "men", "Juno Regina": "women", "Minerva": "any",
	"Mars Gradivus": "men", "Bellona": "any", "Quirinus": "men",
	"Ceres": "women", "Faunus": "men", "Silvanus": "men",
	"Vesta": "women",
	"Lares and Penates": "",     # kept by each household for itself,
	"Hera": "women", "Demeter and Kore": "women", "Aphrodite": "any", "Hermes": "men", "Pan": "men", "Ares": "men", "Nemesis": "any", "Helios": "men", "The Great Gods": "men", "Heroes": "any",
	"Great Mother": "", "Bendis": "", "Ammon": "", "Carian Zeus": "", "Lycian Gods": "", "Persian Gods": "", "Baal and Astarte": "", "Sicel Gods": "", "Italic Gods": "", "Uni": "",
}

## Who may serve as priest of a cult.
static func priesthood(cult: String) -> String:
	return PRIESTHOOD.get(cult, "any")

## The holy places of a settlement, worked out from who worships there now:
## the official cult first, then any other with enough followers.
static func temples(city: Settlement) -> Array[Dictionary]:
	var followers := city.breakdown("religion")
	var cults := followers.keys()
	cults.sort_custom(func(a: String, b: String) -> bool: return followers[a] > followers[b])
	cults.erase(city.religion)
	cults.push_front(city.religion)
	var built: Array = city.government.get("temples", [])
	for cult: String in built:
		if cult not in cults:
			cults.append(cult)
	var found: Array[Dictionary] = []
	for cult: String in cults:
		var people: int = followers.get(cult, 0)
		if people < 100 and cult != city.religion and cult not in built:
			continue
		var rank := "Great temple" if people >= 20000 else ("Temple" if people >= 4000 else
			("Shrine" if people >= 500 else "Altar"))
		if cult in built and rank in ["Shrine", "Altar"]:
			rank = "Temple"  # raised by a great house, whatever the flock
		var name := "%s of %s" % [rank, cult]
		if cult.ends_with("Mysteries") or cult.ends_with("Rites"):
			name = "%s of the %s" % [rank, cult]
		found.append({"name": name, "cult": cult, "rank": rank, "followers": people,
			"priests": maxi(people / 1500, 1), "official": cult == city.religion})
	return found
