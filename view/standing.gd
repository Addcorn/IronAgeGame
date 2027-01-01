class_name Standing
extends RefCounted
## How honour, the gods' favour and overreach are shown, and the window for
## finding a justification.

## The three scores of a city, house, person or league, line by line.
static func lines(game: TerrainGame, who: Variant) -> Array:
	var repute := game.repute
	var found: Array = [
		"%s: %s of 10" % [Scenario.made_up("Honour"), String.num(repute.honour(who), 2)],
		"%s: %d" % [Scenario.made_up("Favour of the gods"), roundi(repute.favour(who))],
		"%s: %d of 100, %s" % [Scenario.made_up("Overreach"), roundi(repute.overreach(who)),
			Repute.overreach_words(repute.overreach(who))]]
	var gods := repute.gods(who)
	for god: String in gods:
		if gods[god] >= 0.5:
			found.append(["   %s: %d" % [god, roundi(gods[god])], {"faith": god}])
	return found

## What lowers honour, and when each deed stops mattering.
static func costs() -> Array:
	var found: Array = ["A deed costs honour only while yours is at its level or above, and never takes it more than one below."]
	for id: String in Repute.DEEDS:
		var deed: Array = Repute.DEEDS[id]
		found.append("%s: -%s (level %d)" % [deed[0], String.num(deed[2], 2), deed[1]])
	return found

## What raises honour.
static func gains() -> Array:
	return Repute.GOOD.values().map(func(g: Array) -> String: return "%s: +%s" % [g[0], String.num(g[1], 2)])

## How far each grade of justification goes.
static func grades() -> Array:
	return ["Bare: your allies accept it. It saves no honour.",
		"Weak: allies accept it; neutrals and enemies a little. Saves a quarter of the honour.",
		"Strong: nearly everyone accepts it. Saves nine tenths of the honour.",
		"Each covers one kind of deed against one target, once, within two years."]

## What raises the gods' favour and what loses it.
static func gods_help() -> Array:
	return ["A gift to a temple, from its page.", "Raising a temple in your city, from your city's actions.",
		"Sponsoring or keeping a festival.", "Plundering a temple or razing a city loses it.",
		"An earthquake, eclipse, plague or dark oracle lets you refuse or delay a call to war."]

## The grounds your city holds, in words.
static func held(game: TerrainGame) -> Array:
	var repute := game.repute
	var home := game.settlements.find(game.family.home)
	var found: Array = []
	for g: Dictionary in repute.grounds:
		if int(g.holder) == home:
			var against := "" if g.target == "any" else " against " + repute.target_words(g.target)
			found.append("%s%s: %s, from %s (%d weeks)" % [Repute.DEEDS[g.deed][0], against, g.strength, g.source,
				int(g.until) - game.clock.week])
	return found if not found.is_empty() else ["None."]

## The window for looking for grounds: choose the deed, the target and the way.
static func seek(game: TerrainGame, said := "", deed := "raid", target := "") -> EventWindow:
	var repute := game.repute
	var home := game.family.home
	var w := EventWindow.new("Seek a justification", "council")
	w.kind = "justify"
	var targets: Array = []
	if deed == "proscribe":
		for data: Array in home.government.get("rulers", []):
			var ruler := Person.from_data(data)
			targets.append([ruler.name, "n" + ruler.name])
	else:
		var towns := game.towns().filter(func(s: Settlement) -> bool:
			return s != home and s.type >= Config.TOWN_TYPE)
		towns.sort_custom(func(a: Settlement, b: Settlement) -> bool:
			return a.pos.distance_squared_to(home.pos) < b.pos.distance_squared_to(home.pos))
		for s: Settlement in towns.slice(0, 30):
			targets.append([s.title, repute.key(s)])
	var chosen := 0
	for i in targets.size():
		if targets[i][1] == target:
			chosen = i
	var aim: String = targets[chosen][1] if not targets.is_empty() else ""
	if said != "":
		w.text(said)
	var ids: Array = Repute.DEEDS.keys().filter(func(id: String) -> bool: return id not in ["leave", "refuse", "pursue"])
	var again := func(new_deed: String, new_target: String, words: String) -> void:
		w.close()
		seek(game, words, new_deed, new_target)
	w.option("For", ids.map(func(id: String) -> Array: return [Repute.DEEDS[id][0], id]), ids.find(deed),
		func(i: int) -> void: again.call_deferred(ids[i], "", ""))
	w.option("Against", targets, chosen, func(i: int) -> void: again.call_deferred(deed, targets[i][1], ""))
	var now := repute.grounds_for(home, deed, aim)
	w.text("You hold %s grounds for this." % (now if now != "" else "no"))
	for way: Array in [["oracle", "Consult an oracle (%d drachmae): the gods' favour helps" % Repute.ORACLE_PRICE],
			["decree", "Ask the council for a decree (%d drachmae): your standing helps" % Repute.DECREE_PRICE],
			["forge", "Forge a pretext (%d drachmae): may be found out" % Repute.FORGE_PRICE]]:
		w.choice(way[1], func() -> void: again.call_deferred(deed, aim, repute.seek(way[0], deed, aim)),
			repute.seek_problem(way[0]) if aim != "" else "There is no one to name.", true)
	w.choice("Close", Callable())
	return game.hud.popup(w)
