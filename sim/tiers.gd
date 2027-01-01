class_name Tiers
extends RefCounted
## How good each part of a town's army and navy is, from 1 (levy) to 5 (elite),
## and the fear that goes before Spartans who have not yet lost a battle.
## The numbers are a judgement made for play, not taken from any source.

const NAMES := ["Levy", "Militia", "Trained", "Veteran", "Elite"]  ## tiers 1 to 5
const WORTH := [0.8, 0.9, 1.0, 1.12, 1.25]  ## what a man (or ship) of each tier counts for
const NAVY := "Navy"          ## the part that is not one of Config.TROOPS
const UNBEATEN := 1.2         ## how much better Spartans fight while never beaten
const RETAINERS := 3          ## the tier of a house's own men
const LEVIES := 2             ## men with no kind of their own

## Tiers by town: skirmishers, light, medium and heavy infantry, light and
## heavy cavalry, navy.
const CITIES := {
	"Sparta": [2, 2, 4, 5, 2, 2, 2],
	"Athens": [3, 3, 3, 3, 3, 2, 5],
	"Thebes": [2, 3, 4, 4, 4, 3, 1],
	"Corinth": [2, 2, 3, 3, 2, 2, 4],
	"Corcyra": [2, 2, 3, 3, 2, 2, 4],
	"Argos": [2, 3, 3, 3, 2, 2, 2],
	"Syracuse": [3, 3, 3, 3, 4, 3, 4],
	"Larissa": [2, 3, 3, 2, 5, 4, 1],
	"Pharsalus": [2, 3, 3, 2, 5, 4, 1],
	"Rhodes": [5, 3, 2, 2, 2, 2, 4],
	"Mytilene": [2, 3, 3, 3, 2, 2, 4],
	"Chios": [2, 3, 3, 3, 2, 2, 4],
	"Samos": [2, 3, 3, 3, 2, 2, 4],
	"Pella": [2, 3, 2, 2, 4, 4, 1],
}
## Tiers by people, for towns not listed above.
const PEOPLES := {
	"Persian": [4, 3, 2, 2, 4, 4, 3],
	"Thracian": [4, 5, 2, 2, 3, 2, 1],
	"Illyrian": [3, 4, 3, 2, 2, 1, 2],
}
const ORDINARY := [3, 3, 3, 3, 3, 3, 3]  ## everyone else

## The tier of one part ("Heavy infantry", "Navy", ...) of a town's forces.
## In the sandbox, where towns have no history, each draws its own from 2 to 4.
static func of(s: Settlement, troop: String) -> int:
	if troop.ends_with("etainers"):
		return RETAINERS
	var at := Config.TROOPS.size() if troop == NAVY else Config.TROOPS.find(troop)
	if at < 0:
		return LEVIES
	if not Scenario.active():
		return 2 + absi(hash(s.title + troop)) % 3
	var title := s.title.trim_suffix(Scenario.MADE_UP)
	if CITIES.has(title):
		return CITIES[title][at]
	return PEOPLES.get(s.citizen_culture(), ORDINARY)[at]

## What the men of these kinds (kind -> number) from a town count for, on average.
static func worth(s: Settlement, kinds: Dictionary) -> float:
	var total := 0.0
	var sum := 0.0
	for kind: String in kinds:
		total += float(kinds[kind])
		sum += float(kinds[kind]) * WORTH[of(s, kind) - 1]
	return sum / total if total > 0.0 else 1.0

## What each of a town's ships counts for. Pirates (null) are a poor crew.
static func navy_worth(s: Settlement) -> float:
	return WORTH[(of(s, NAVY) if s != null else LEVIES) - 1]

## The bonus a town's own men fight with: Spartans who have never been beaten.
static func nerve(s: Settlement) -> float:
	return UNBEATEN if unbeaten(s) else 1.0

## Whether this is a Spartan town that has not yet lost a battle.
static func unbeaten(s: Settlement) -> bool:
	return s.class_system == ClassSystems.SPARTAN and not s.government.get("beaten", false)

## A tier in words, such as "5 (Elite)".
static func words(tier: int) -> String:
	return "%d (%s)" % [tier, NAMES[tier - 1]]
