class_name Tactics
extends RefCounted
## How a battle in the open is fought beyond the count of heads: the plan for
## each wing, the ground, weariness, the season and the commander. Each is a
## number near 1.0, kept by name so a report can say why a side won. All the
## figures are the game's own.

## What a wing may be told, and what it means.
const ORDERS := {
	"hold": "Stand fast: loses fewer men and keeps its nerve longer.",
	"press": "Drive at them: hits harder and loses more.",
	"feign": "Give way and turn on them: strong against a wing that presses, weak against one that does not.",
	"outflank": "Get round their end: strong with horse or greater numbers, weak without.",
}
const WINGS := ["left", "centre", "right"]
const FACING := {"left": "right", "centre": "centre", "right": "left"}  ## who meets whom
const RESERVE := 0.15       ## share of each wing kept back
const COMMIT_AT := 0.75     ## spirit at which the reserve goes in
const COMMIT_LIFT := 0.12   ## spirit it brings with it
const PASS_ROOM := 2000.0   ## men who can fight at once in a mountain pass
const TIRED := 0.2          ## strength an exhausted army loses
const TIRING := 0.03        ## weariness gained a day on the march
const RESTING := 0.08       ## weariness lost a day halted
## Traits of a commander: phase -> {trait: gain}.
const TRAITS := {
	"skirmish": {"Patient": 0.06, "Intelligent": 0.05, "Reckless": -0.05},
	"clash": {"Brave": 0.08, "Wrathful": 0.06, "Reckless": 0.06, "Cowardly": -0.08, "Dull": -0.05},
}
const HORSE := ["Light cavalry", "Heavy cavalry"]
const LIGHT := ["Skirmishers", "Light infantry", "Light retainers"]

## The plan set for an army, filling in any part not chosen.
static func plan_of(army: Dictionary) -> Dictionary:
	var plan: Dictionary = army.get("formation", {})
	return {"left": plan.get("left", "hold"), "centre": plan.get("centre", "hold"),
		"right": plan.get("right", "hold"), "reserve": plan.get("reserve", false)}

## The plan in one line.
static func plan_words(plan: Dictionary) -> String:
	return "left %s, centre %s, right %s%s" % [plan.left, plan.centre, plan.right,
		", with a reserve" if plan.reserve else ""]

## A plan a commander left to himself would make against that enemy.
static func choose(war: War, army: Dictionary, foe: Dictionary) -> Dictionary:
	if army.has("formation"):
		return plan_of(army)
	var ratio := war.fighting(army) / maxf(war.fighting(foe), 1.0)
	var plan := {"left": "hold", "centre": "hold", "right": "hold", "reserve": army.men >= 500}
	if ratio >= 1.15:
		plan.centre = "press"
		var wing := "outflank" if Battles.mounted(army) >= 0.08 or ratio >= 1.5 else "press"
		plan.left = wing
		plan.right = wing
	elif ratio < 0.9 and war._rng.randf() < 0.4:
		plan["left" if war._rng.randf() < 0.5 else "right"] = "feign"
	return plan

## How the men divide: wing -> {kind: men}. Horse go to the ends; most of the
## heavy foot stand in the middle.
static func wings(kinds: Dictionary) -> Dictionary:
	var found := {"left": {}, "centre": {}, "right": {}}
	for kind: String in kinds:
		var men := float(kinds[kind])
		var middle := 0.0 if kind in HORSE else (0.3 if kind in LIGHT else 0.6)
		found.centre[kind] = men * middle
		found.left[kind] = men * (1.0 - middle) / 2.0
		found.right[kind] = men * (1.0 - middle) / 2.0
	return found

## Men in a wing.
static func _count(wing: Dictionary) -> float:
	var total := 0.0
	for kind: String in wing:
		total += wing[kind]
	return total

## Share of a set of kinds that is of those listed.
static func _share(kinds: Dictionary, of: Array) -> float:
	var total := _count(kinds)
	var some := 0.0
	for kind: String in of:
		some += kinds.get(kind, 0.0)
	return some / total if total > 0.0 else 0.0

## What one wing's order is worth against the wing facing it.
static func order_worth(order: String, mine: Dictionary, theirs: Dictionary, facing: String, cunning: float) -> float:
	match order:
		"press": return 1.12
		"feign": return (1.35 if facing == "press" else 0.88) + cunning
		"outflank":
			var can := _share(mine, HORSE) > 0.4 or _count(mine) > _count(theirs) * 1.3
			return (1.25 if can else 0.88) + cunning
	return 1.0

## The orders of a whole line: {worth, losses, nerve, wings: {wing: ratio}}.
static func line(kinds: Dictionary, plan: Dictionary, foe_kinds: Dictionary, foe_plan: Dictionary,
		traits: Array) -> Dictionary:
	var cunning := 0.1 if "Intelligent" in traits or "Deceitful" in traits else 0.0
	var mine := wings(kinds)
	var theirs := wings(foe_kinds)
	var men := 0.0
	var worth := 0.0
	var losses := 0.0
	var nerve := 0.0
	var ratios := {}
	for wing: String in WINGS:
		var order: String = plan[wing]
		if wing == "centre" and order == "outflank":
			order = "hold"  # there is no way round from the middle
		var across: String = FACING[wing]
		var count := _count(mine[wing])
		var value := order_worth(order, mine[wing], theirs[across], foe_plan[across], cunning)
		men += count
		worth += count * value
		losses += count * (0.85 if order == "hold" else (1.12 if order == "press" else 1.0))
		nerve += count * (1.15 if order == "hold" else 1.0)
		ratios[wing] = count * value / maxf(_count(theirs[across]), 1.0)
	men = maxf(men, 1.0)
	return {"worth": worth / men, "losses": losses / men, "nerve": nerve / men, "wings": ratios}

## What lies under a battle: {name, defender, river}.
static func ground(game: TerrainGame, at: Vector2) -> Dictionary:
	var tile := Vector2i(at)
	var found := {"name": "open ground", "river": false}
	if not game.map.has_cell(tile):
		return found
	var t := game.map.get_terrain(tile)
	if t in [TerrainData.HILLS, TerrainData.WOODED_HILLS]:
		found.name = "hills"
	elif t in [TerrainData.ROCK, TerrainData.SNOW_PEAK]:
		found.name = "a mountain pass"
	elif t in [TerrainData.DENSE_FOREST, TerrainData.RAINFOREST, TerrainData.TAIGA]:
		found.name = "woodland"
	elif t in [TerrainData.SWAMP, TerrainData.BOG_WATER]:
		found.name = "marsh"
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var near := tile + Vector2i(dx, dy)
			if game.map.has_cell(near) and game.map.get_terrain(near) == TerrainData.RIVER:
				found.river = true
	return found

## What the ground does for one side. "defending" is 1 if it stood to meet the
## other, -1 if it came at a standing enemy, 0 if both were on the move.
static func ground_worth(kinds: Dictionary, men: float, land: Dictionary, defending: int) -> float:
	var horse := _share(kinds, HORSE)
	var worth := 1.0
	match land.name:
		"hills":
			worth = 1.0 - 0.3 * horse
			if defending > 0:
				worth *= 1.2
		"a mountain pass":
			worth = minf(men, PASS_ROOM + maxf(men - PASS_ROOM, 0.0) * 0.25) / maxf(men, 1.0) * (1.0 - 0.5 * horse)
		"woodland": worth = 1.0 - 0.3 * horse + 0.2 * _share(kinds, ["Skirmishers"])
		"marsh": worth = 1.0 - 0.4 * horse - 0.2 * _share(kinds, ["Heavy infantry", "Heavy retainers"])
		_: worth = 1.0 + 0.15 * horse
	if land.river and defending < 0:
		worth *= 0.85
	return worth

## A commander's traits: his own, looked up by name.
static func traits_of(game: TerrainGame, name: String) -> Array:
	if name == "":
		return []
	for house: Family in game.families:
		for person: Person in house.members():
			if person.name == name:
				return person.traits
	for s: Settlement in game.settlements:
		for data: Array in s.government.get("rulers", []):
			if data.has(name):
				return Person.from_data(data).traits
	return []

## What his traits are worth in this part of the battle.
static func commander_worth(traits: Array, phase: String) -> float:
	var worth := 1.0
	for t: String in TRAITS.get(phase, {}):
		if t in traits:
			worth += TRAITS[phase][t]
	return worth

## Everything that makes up a side's strength in one phase, by name.
static func factors(war: War, army: Dictionary, foe: Dictionary, plans: Array, land: Dictionary,
		defending: int, phase: String, traits: Array) -> Dictionary:
	var kinds: Dictionary = army.get("kinds", {})
	var foe_kinds: Dictionary = foe.get("kinds", {})
	var order := line(kinds, plans[0], foe_kinds, plans[1], traits)
	var skirmish := 1.0
	if phase == "skirmish":  # the light troops open it; heavy foot wait
		var light := _share(kinds, ["Skirmishers"])
		var heavy := _share(kinds, ["Heavy infantry", "Heavy retainers"])
		skirmish = 1.0 + light - 0.35 * heavy
	var winter := war._game.clock.season() == "Winter"
	return {"Numbers": float(army.men), "Better troops": army.edge * Units.factor(kinds, "field"),
		"Matched their weak kinds": Units.matchup(kinds, foe_kinds) * skirmish,
		"Ground": ground_worth(kinds, army.men, land, defending),
		"Battle plan": order.worth, "Fresher": 1.0 - TIRED * army.get("fatigue", 0.0),
		"Better fed": Units.hunger(army), "Commander": commander_worth(traits, phase),
		"Season": 0.9 if winter and defending < 0 else 1.0,
		"Nerve of the unbeaten": war.fighting(army) / maxf(army.men * army.edge * Units.factor(kinds, "field") * Units.hunger(army), 1.0)}

## The factors multiplied together.
static func product(parts: Dictionary) -> float:
	var found := 1.0
	for name: String in parts:
		found *= parts[name]
	return found

## Why the winner won, from both sides' factors.
static func why(winner: Dictionary, loser: Dictionary) -> String:
	var gains: Array = []
	for name: String in winner:
		var ratio: float = winner[name] / maxf(loser.get(name, 1.0), 0.01)
		if ratio >= 1.05:
			gains.append([ratio, name.to_lower()])
	if gains.is_empty():
		return "Why: there was little between them, and fortune decided it."
	gains.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return "Why: %s." % ", ".join(PackedStringArray(gains.slice(0, 3).map(func(g: Array) -> String:
		return "%s (%+d%%)" % [g[1], roundi((g[0] - 1.0) * 100)])))

## Armies tire on the road and recover when halted. Winter tires them faster.
static func weary(army: Dictionary, day: float, winter: bool) -> void:
	var days := day - float(army.get("rested_to", day))
	army.rested_to = day
	if days <= 0.0:
		return
	var moving: bool = army.phase in ["march", "return", "raid"]
	var change := days * (TIRING * (1.5 if winter else 1.0) if moving else -RESTING)
	army.fatigue = clampf(army.get("fatigue", 0.0) + change, 0.0, 1.0)
