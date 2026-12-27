class_name Religion
extends RefCounted
# The religions of the world, in three levels:
#   tradition -> branch -> cult, e.g. Hellenic -> Olympian -> Athena Polias
# A settlement stores only the cult name, so every cult name must be unique.

const TREE := {
	"Hellenic": {
		"Olympian": ["Zeus Olympios", "Athena Polias", "Apollo Delphinios", "Poseidon Soter",
			"Artemis Agrotera", "Hephaistos"],
		"Mystery cults": ["Eleusinian Mysteries", "Orphic Rites", "Dionysian Rites"],
		"Chthonic": ["Hades Plouton", "Hekate"],
		"Hero cults": ["Herakles", "Asklepios"],
	},
	"Roman": {
		"Capitoline": ["Jupiter Optimus Maximus", "Juno Regina", "Minerva"],
		"Martial": ["Mars Gradivus", "Bellona", "Quirinus"],
		"Rustic": ["Ceres", "Faunus", "Silvanus"],
		"Household": ["Vesta", "Lares and Penates"],
	},
}

static func all_cults() -> PackedStringArray:
	var cults := PackedStringArray()
	for tradition in TREE:
		for branch in TREE[tradition]:
			cults.append_array(PackedStringArray(TREE[tradition][branch]))
	return cults

# [tradition, branch, cult], or an empty array if there is no such cult.
static func path_of(cult: String) -> Array[String]:
	for tradition in TREE:
		for branch in TREE[tradition]:
			if cult in TREE[tradition][branch]:
				return [tradition, branch, cult]
	return []

# True if the cult is, or sits under, the given tradition or branch.
static func belongs_to(cult: String, group: String) -> bool:
	return group in path_of(cult)
