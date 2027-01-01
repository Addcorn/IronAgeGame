class_name Laws
extends RefCounted
## Laws a treaty can force on a city or its league: who serves, whether women
## are called up, the market tolls, arming helots and the league's rules. A law
## so imposed is locked for ten years. A change is "kind:value", or
## "league:number:rule:value".

const LOCKED_WEEKS := 520  ## how long a treaty holds a law in place

## Every change that could be forced on this city: [[words, change]].
static func changes(game: TerrainGame, s: Settlement) -> Array:
	var found: Array = []
	for i in Military.LAWS.size():
		if i != s.service_law:
			found.append("service:%d" % i)
	if "female" in Races.named(s.race).sexes:
		found.append("women:%d" % (0 if s.women_fight else 1))
	for toll in [0, Caravans.TOLLS.size() - 1]:
		if toll != s.toll:
			found.append("toll:%d" % toll)
	if s.class_system == ClassSystems.SPARTAN and s.helot_arms > 0:
		found.append("helots:0")
	for entry: Dictionary in game.leagues.entries_of(s):
		if entry.kind != "league" or int(entry.leader) != game.settlements.find(s):
			continue  # only its head can promise for a league
		for rule: String in Leagues.POLICIES:
			for pair: Array in Leagues.POLICIES[rule][1]:
				if entry.policy[rule] != pair[0]:
					found.append("league:%d:%s:%s" % [int(entry.id), rule, pair[0]])
	return found.map(func(change: String) -> Array:
		var kind := change.get_slice(":", 0)
		var full := change if kind == "league" else "%s:%d:%s" % [kind, game.settlements.find(s), change.get_slice(":", 1)]
		return [words(game, full), full])

## A change in words.
static func words(game: TerrainGame, change: String) -> String:
	var parts := change.split(":")
	if parts[0] == "league":
		var entry := _entry(game, int(parts[1]))
		return "%s, %s: %s" % [entry.get("name", "the league"), str(Leagues.POLICIES[parts[2]][0]).to_lower(),
			Leagues.policy_words(parts[2], parts[3])]
	var value := int(parts[2])
	match parts[0]:
		"service":
			return "service law: " + str(Military.LAWS[value])
		"women":
			return "women may be called up" if value == 1 else "women may not be called up"
		"toll":
			return "no market tolls" if value == 0 else "the heaviest market tolls"
	return "no helots are armed"

## The league with a number, or {}.
static func _entry(game: TerrainGame, id: int) -> Dictionary:
	for entry: Dictionary in game.leagues.list:
		if int(entry.id) == id:
			return entry
	return {}

## Puts a forced change into effect and locks it.
static func impose(game: TerrainGame, change: String) -> void:
	var parts := change.split(":")
	if parts[0] == "league":
		var entry := _entry(game, int(parts[1]))
		if entry.is_empty():
			return
		entry.policy[parts[2]] = parts[3]
		var held: Dictionary = entry.get("locked", {})
		held[parts[2]] = LOCKED_WEEKS
		entry["locked"] = held
		game.leagues.version += 1
		return
	var s: Settlement = game.settlements[int(parts[1])]
	var value := int(parts[2])
	match parts[0]:
		"service": s.service_law = value
		"women": s.women_fight = value == 1
		"toll": s.toll = value
		"helots": s.helot_arms = value
	var imposed: Dictionary = s.government.get("imposed", {})
	imposed[parts[0]] = LOCKED_WEEKS
	s.government["imposed"] = imposed

## Whether a treaty holds this law of a city in place.
static func locked(s: Settlement, kind: String) -> bool:
	return s.government.get("imposed", {}).has(kind)

## Weekly: the treaties run down.
static func week(game: TerrainGame) -> void:
	var holders: Array = game.leagues.list.map(func(e: Dictionary) -> Dictionary: return e.get("locked", {}))
	for s: Settlement in game.settlements:
		if s.government.has("imposed"):
			holders.append(s.government.imposed)
	for held: Dictionary in holders:
		for kind: String in held.keys():
			held[kind] = int(held[kind]) - 1
			if held[kind] <= 0:
				held.erase(kind)
