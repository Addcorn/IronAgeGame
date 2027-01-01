class_name Alliances
extends RefCounted
## Alliances between cities, and who sends soldiers when a town is attacked.
## A town's allies are kept in settlement.government.allies as settlement
## numbers, on both sides.

## Most alliances one town will hold.
const MOST := 3
## Share of its fighting men a town sends to help another.
const CONTINGENT := 0.25
## Fewest men worth sending.
const FEWEST := 10
## Chance, each time an AI town thinks, that it looks for a new ally.
const SEEK_CHANCE := 0.03
## Regard lost by an ally you turn on.
const BETRAYAL := 30.0

## The towns allied with this one.
static func of(game: TerrainGame, s: Settlement) -> Array[Settlement]:
	var _p := Profiler.fn("Alliances.of")
	var found: Array[Settlement] = []
	for i: Variant in s.government.get("allies", []):
		var other: Settlement = game.settlements[int(i)]
		if not other.gone:
			found.append(other)
	return found

## Whether two towns are allies.
static func allied(game: TerrainGame, a: Settlement, b: Settlement) -> bool:
	if not b.gone:  # asked very often, so no list is built
		for i: Variant in a.government.get("allies", []):
			if game.settlements[int(i)] == b:
				return true
	return game.leagues != null and game.leagues.bound(a, b)

## Writes a town's list of allies.
static func _store(game: TerrainGame, s: Settlement, list: Array[Settlement]) -> void:
	s.government["allies"] = list.map(func(o: Settlement) -> int: return game.settlements.find(o))

## Binds two towns together.
static func join(game: TerrainGame, a: Settlement, b: Settlement) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var list := of(game, pair[0])
		if pair[1] not in list:
			list.append(pair[1])
			_store(game, pair[0], list)
	game.opinions.change(a, b, 10.0)
	game.opinions.change(b, a, 10.0)
	_record(game, "%s and %s are now allies." % [a.title, b.title], a, b)

## Ends an alliance.
static func leave(game: TerrainGame, a: Settlement, b: Settlement) -> void:
	if b not in of(game, a):  # a league is left by its own rules
		return
	for pair: Array in [[a, b], [b, a]]:
		var list := of(game, pair[0])
		list.erase(pair[1])
		_store(game, pair[0], list)
	_record(game, "The alliance between %s and %s is over." % [a.title, b.title], a, b)

## Puts a change of alliance in the log, and tells you if it is your city's.
static func _record(game: TerrainGame, text: String, a: Settlement, b: Settlement) -> void:
	game.chronicle.add("diplomacy", text, a)
	if game.family != null and (a == game.family.home or b == game.family.home):
		game.war.news.emit(text, true)

# ---------- Your city's envoys ----------

## Why your city can't offer this town an alliance, or "".
static func problem(game: TerrainGame, to: Settlement) -> String:
	var home := game.family.home
	if not game.household.commands_city():
		return "Only the city's leader or general can offer an alliance."
	if to.type < Config.TOWN_TYPE or to.government.is_empty():
		return "Only towns and cities make alliances."
	if to.deme_of != null:
		return "A deme has no dealings of its own: speak to %s." % to.deme_of.title
	if home.deme_of != null:
		return "Your city is a deme of %s, which makes its alliances." % home.deme_of.title
	if to.suzerain == home or to.overlord == home or home.suzerain == to:
		return "You are already bound together."
	if allied(game, home, to):
		return "You are already allies."
	var forbidden := game.leagues.tie_problem(home, to)
	if forbidden != "":
		return forbidden
	if of(game, home).size() >= MOST:
		return "Your city has as many allies as it can keep."
	if home.government.get("envoys", {}).has(str(game.settlements.find(to))):
		return "Your envoy is still on the road."
	return ""

## The chance a town accepts your city's offer.
static func chance(game: TerrainGame, to: Settlement) -> float:
	if Cheats.yes_man:
		return 1.0
	var home := game.family.home
	if not Diplomacy.will_trade(home, to) or of(game, to).size() >= MOST or game.leagues.tie_problem(home, to) != "":
		return 0.0
	var odds: float = 0.2 + float(to.government.get("regard", 0.0)) / 80.0 + game.household.favour / 300.0 \
		+ game.opinions.of(to, home) / 200.0
	if game.war.available(home) > game.war.available(to) * 0.8:
		odds += 0.15  # a friend worth having
	return clampf(odds, 0.0, 0.95)

## Sends an envoy; the answer takes the ride there and back.
static func offer(game: TerrainGame, to: Settlement, day: float) -> float:
	var _p := Profiler.fn("Alliances.offer")
	if problem(game, to) != "":
		return -1.0
	var home := game.family.home
	var days := Household._km(Vector2(home.pos), Vector2(to.pos)) * Config.ROAD_DETOUR / Config.RIDER_KM_PER_DAY * 2.0
	var envoys: Dictionary = home.government.get("envoys", {})
	envoys[str(game.settlements.find(to))] = day + days
	home.government["envoys"] = envoys
	return days

## Brings back the answers of envoys who are due.
static func envoys_due(game: TerrainGame, day: float) -> void:
	if game.family == null:
		return
	var home := game.family.home
	var envoys: Dictionary = home.government.get("envoys", {})
	for key: String in envoys.keys():
		if day < float(envoys[key]):
			continue
		envoys.erase(key)
		var to: Settlement = game.settlements[int(key)]
		if to.gone:
			continue
		if game.war._rng.randf() < chance(game, to):
			join(game, home, to)
		else:
			game.war.news.emit("%s turns your envoy away: no alliance." % to.title, true)

# ---------- War ----------

## Calls a town's friends to its defence when an army sets out against it.
static func rally(game: TerrainGame, target: Settlement, attacker: Settlement, day: float) -> void:
	var _p := Profiler.fn("Alliances.rally")
	var friends := {}  # settlement -> [chance it comes, how it is tied]
	for s in of(game, target):
		friends[s] = [0.8, "ally"]
	for s: Settlement in game.settlements:
		if not s.gone and s.suzerain == target:
			friends[s] = [clampf(s.loyalty / 100.0 + 0.3, 0.1, 0.95), "vassal"]
	if target.suzerain != null:
		friends[target.suzerain] = [0.8, "lord"]
	_league_friends(game, target, friends)
	for friend: Settlement in friends:
		if friend == attacker or friend == target or friend.gone or friend.suzerain == attacker \
				or attacker.suzerain == friend or allied(game, friend, attacker):
			continue
		game.dispatches.send("help", target, friend, attacker, day, {"tie": friends[friend][1]})

const NEAR_KM := 100.0  ## an ally this close is worth stopping the clock for

## Whether a plea to your city should stop the clock: you owe it as lord or
## vassal, or the trouble is close to home. Otherwise a flag says so.
static func must_answer(home: Settlement, target: Settlement, tie: String) -> bool:
	return tie != "ally" or Household._km(Vector2(home.pos), Vector2(target.pos)) <= NEAR_KM

## A plea for help arrives: "friend" decides whether to march to "target".
static func answer(game: TerrainGame, friend: Settlement, target: Settlement, attacker: Settlement,
		tie: String, day: float) -> void:
	var _p := Profiler.fn("Alliances.answer")
	if not game.war.threatened(game.settlements.find(target)):
		return  # the danger has passed
	if game.family != null and friend == game.family.home:  # your men march only on your word
		var words := "%s is marching on %s, your %s. Raise an army if you mean to help." % [
			attacker.title, target.title, {"ally": "ally", "vassal": "lord", "lord": "vassal"}[tie]]
		game.household.note(words, true, "war", must_answer(friend, target, tie))
		return
	var odds: float = 0.8 if tie != "vassal" else clampf(friend.loyalty / 100.0 + 0.3, 0.1, 0.95)
	if game.war._rng.randf() >= odds + game.opinions.of(friend, target) / 200.0 \
			and not (Cheats.yes_man and game.family != null and target == game.family.home):
		if tie == "ally":
			if game.family != null and target == game.family.home:
				game.war.mentioned.emit("%s will not come to your aid." % friend.title)
			if game.war._rng.randf() < 0.5:
				leave(game, target, friend)
		return
	game.war.relieve(friend, target, day)
	game.repute.good(friend, "aid")

## Adds the nearest few members of a town's leagues and pacts to those called.
static func _league_friends(game: TerrainGame, target: Settlement, friends: Dictionary) -> void:
	for entry: Dictionary in game.leagues.entries_of(target):
		var near := game.leagues.members(entry).filter(func(s: Settlement) -> bool:
			return s != target and not friends.has(s) \
				and Household._km(Vector2(s.pos), Vector2(target.pos)) <= Leagues.HELP_KM)
		near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
			return a.pos.distance_squared_to(target.pos) < b.pos.distance_squared_to(target.pos))
		for s: Settlement in near.slice(0, Leagues.MOST_HELPERS):
			friends[s] = [0.8 if entry.kind != "league" else 0.6, "ally"]

## Occasionally an AI town seeks a friend among its neighbours.
static func seek(game: TerrainGame, s: Settlement, neighbours: Array, rng: RandomNumberGenerator) -> void:
	if of(game, s).size() >= MOST - 1 or rng.randf() >= SEEK_CHANCE:
		return
	var home: Settlement = game.family.home if game.family != null else null
	var willing := neighbours.filter(func(o: Settlement) -> bool:
		return o != home and CityAI.thinks(o) and Diplomacy.will_trade(s, o) and game.leagues.tie_problem(s, o) == "" and of(game, o).size() < MOST - 1 \
			and int(s.government.get("grudge", -1)) != game.settlements.find(o) \
			and game.opinions.of(s, o) > -15.0 and game.opinions.of(o, s) > -15.0)
	if willing.is_empty():
		return
	# The better they think of one, the likelier it is chosen.
	var weights := willing.map(func(o: Settlement) -> float: return maxf(game.opinions.of(s, o) + 20.0, 1.0))
	var roll := rng.randf() * float(weights.reduce(func(sum: float, w: float) -> float: return sum + w, 0.0))
	for i in willing.size():
		roll -= weights[i]
		if roll <= 0.0:
			join(game, s, willing[i])
			return
