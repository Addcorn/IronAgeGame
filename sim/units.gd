class_name Units
extends RefCounted
## What each kind of soldier is good at. Attack is used when pressing an enemy,
## defence when holding against one, assault when going over a wall, and nerve
## is how long they stand before breaking. 1.0 is an ordinary trained man.
## The figures are a judgement made for play, not taken from any source.

## kind -> [attack, defence, assault, nerve]
const STATS := {
	"Skirmishers": [0.8, 0.7, 0.8, 0.85],
	"Light infantry": [0.9, 0.85, 1.0, 0.9],
	"Medium infantry": [1.05, 1.05, 1.05, 1.0],
	"Heavy infantry": [1.2, 1.35, 1.15, 1.2],
	"Light cavalry": [1.15, 0.85, 0.4, 1.0],
	"Heavy cavalry": [1.5, 1.0, 0.4, 1.15],
	"Light retainers": [0.9, 0.85, 1.0, 0.9],
	"Medium retainers": [1.05, 1.05, 1.05, 1.0],
	"Heavy retainers": [1.2, 1.35, 1.15, 1.2],
}
const ORDINARY := [1.0, 1.0, 1.0, 1.0]  ## levies and anyone not listed

## A house's retainers by weight: drachmae to arm a man, and to keep him a week.
const RETAINERS := {"Light retainers": [1, 0.07], "Medium retainers": [2, 0.1], "Heavy retainers": [4, 0.17]}

## kind -> the kinds it does well against.
const BEATS := {
	"Skirmishers": ["Heavy infantry", "Heavy retainers"],
	"Light cavalry": ["Skirmishers"],
	"Heavy cavalry": ["Skirmishers", "Light infantry", "Light retainers"],
	"Medium infantry": ["Light cavalry"],
	"Heavy infantry": ["Light cavalry", "Heavy cavalry", "Medium infantry"],
}
const EDGE := 0.25  ## the most extra a perfect match of kinds is worth
const HUNGRY := 0.75  ## how well a starving army fights

## One stat of a kind: "attack", "defence", "assault", "nerve" or "field"
## (attack and defence together, as in a battle in the open).
static func stat(kind: String, what: String) -> float:
	var row: Array = STATS.get(kind, ORDINARY)
	if what == "field":
		return (row[0] + row[1]) / 2.0
	return row[["attack", "defence", "assault", "nerve"].find(what)]

## The average of a stat over an army's kinds (kind -> number).
static func factor(kinds: Dictionary, what: String) -> float:
	var total := 0.0
	var sum := 0.0
	for kind: String in kinds:
		total += float(kinds[kind])
		sum += float(kinds[kind]) * stat(kind, what)
	return sum / total if total > 0.0 else 1.0

## How well one army's kinds are matched against another's: 1.0 or a little more.
static func matchup(mine: Dictionary, theirs: Dictionary) -> float:
	var me := 0.0
	var them := 0.0
	for kind: String in mine:
		me += float(mine[kind])
	for kind: String in theirs:
		them += float(theirs[kind])
	if me <= 0.0 or them <= 0.0:
		return 1.0
	var good := 0.0
	for kind: String in mine:
		for prey: String in BEATS.get(kind, []):
			good += float(mine[kind]) / me * float(theirs.get(prey, 0)) / them
	return 1.0 + EDGE * minf(good, 1.0)

## How the bread in an army's train affects its fighting.
static func hunger(army: Dictionary) -> float:
	return lerpf(HUNGRY, 1.0, clampf(Supply.stock(army) / Supply.SHORT_DAYS, 0.0, 1.0))

## An army's morale, 0 to 1: its spirit in a battle, else how well it is fed.
static func morale(war: War, army: Dictionary) -> float:
	var fed := clampf(Supply.stock(army) / Supply.SHORT_DAYS, 0.0, 1.0)
	var spirit := 1.0
	var field: Dictionary = army.get("field", {})
	var side := 0
	if field.is_empty() and army.has("foe"):
		field = war.find(int(army.foe)).get("field", {})
		side = 1
	if not field.is_empty():
		spirit = clampf(field.spirit[side], 0.0, 1.0)
	return spirit * lerpf(0.5, 1.0, fed)

## A kind's figures in words, for hovering over it.
static func words(kind: String) -> String:
	var lines := PackedStringArray([kind,
		"Attack %d%%   Defence %d%%" % [roundi(stat(kind, "attack") * 100), roundi(stat(kind, "defence") * 100)],
		"Storming walls %d%%   Nerve %d%%" % [roundi(stat(kind, "assault") * 100), roundi(stat(kind, "nerve") * 100)]])
	if BEATS.has(kind):
		lines.append("Does well against: %s" % ", ".join(PackedStringArray(BEATS[kind])).to_lower())
	return "\n".join(lines)
