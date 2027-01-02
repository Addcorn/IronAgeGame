class_name Dispatches
extends RefCounted
## Heralds and envoys of war, on the road as long as any other messenger:
## declarations of war, calls to join one, and pleas for help when an army sets
## out. Each entry of "list" is {kind, from, to, about, path, sent, due, passes},
## where from, to and about are settlement numbers and passes lists the friendly
## towns the herald rides through: [town, day].

## A declaration has reached the player's city (entry as above).
signal warned(entry: Dictionary)
## The player's city has been called on by a friend.
signal called(entry: Dictionary)

## A herald passing within this many tiles of a town is seen there.
const PASSING := 80.0
## How likely each kind of friend is to answer a call.
const ANSWERS := {"league": 0.85, "full": 0.8, "defensive": 0.8, "ally": 0.7, "vassal": 0.75, "lord": 0.8}

## Messengers on the road.
var list: Array = []
## The world.
var _game: TerrainGame

## Starts with nobody on the road.
func _init(game: TerrainGame) -> void:
	_game = game

## A settlement's number.
func _index(s: Settlement) -> int:
	return _game.settlements.find(s)

## Sends a messenger. Returns the entry, or {} if one like it is already riding.
func send(kind: String, from: Settlement, to: Settlement, about: Settlement, day: float, more := {}) -> Dictionary:
	Profiler.count("Messenger: " + kind)
	if from == to or list.any(func(e: Dictionary) -> bool:
			return e.kind == kind and e.from == _index(from) and e.to == _index(to) and e.about == _index(about)):
		return {}
	var way := _game.household.travel(from, to)
	var days: float = way.days
	var path: Array = way.path
	if days < 0.0:  # no road or lane: the long way round
		days = Household._km(Vector2(from.pos), Vector2(to.pos)) * Config.ROAD_DETOUR * 2.0 / Config.RIDER_KM_PER_DAY
		path = [from.pos, to.pos]
	var entry := {"kind": kind, "from": _index(from), "to": _index(to), "about": _index(about),
		"path": path.map(func(p: Variant) -> Array: return [p.x, p.y]), "sent": day, "due": day + maxf(days, 0.25),
		"passes": []}
	entry.merge(more)
	list.append(entry)
	return entry

## Whether a declaration between two nations is still on the road.
func pending(a: Settlement, b: Settlement) -> bool:
	var x := _game.leagues.nation(a)
	var y := _game.leagues.nation(b)
	return list.any(func(e: Dictionary) -> bool:
		return e.kind == "declare" and e.from == _index(x) and e.to == _index(y))

## Why a town can't declare war on another, or "".
func declare_problem(attacker: Settlement, target: Settlement) -> String:
	var from := _game.leagues.nation(attacker)
	var to := _game.leagues.nation(target)
	if attacker.deme_of != null:
		return "%s is a deme: only %s can declare war." % [attacker.title, attacker.deme_of.title]
	if target.deme_of != null:
		return "It is a deme of %s: declare war there." % target.deme_of.title
	if from == to:
		return "They answer to the same city as you."
	if _game.leagues.hostile(from, to):
		return "You are at war already."
	if pending(from, to):
		return "The herald is still on the road."
	if _game.leagues.bound(from, to):
		return "You are sworn to the same league or pact: leave it first."
	if Alliances.allied(_game, from, to):
		return "You are allies: break the alliance first."
	return ""

## Sends a declaration of war from "attacker" to the capital of "target".
## Returns the days it will take, or -1 if none was sent.
func declare(attacker: Settlement, target: Settlement, day: float) -> float:
	var from := _game.leagues.nation(attacker)
	var to := _game.leagues.nation(target)
	if from == to or _game.leagues.hostile(from, to) or pending(from, to):
		return -1.0
	var entry := send("declare", attacker, to, attacker, day)
	if entry.is_empty():
		return -1.0
	entry.from = _index(from)
	_mark_passes(entry, to)
	_summon_attackers(from, to, day)
	_game.chronicle.add("war", "%s sends a herald to declare war on %s." % [from.title, to.title], to)
	if _game.family != null and from == _game.family.home:
		_game.war.news.emit("Your herald rides to %s with a declaration of war: %s on the road." % [
			to.title, Words.days(ceili(entry.due - day))], true)
	return entry.due - day

## Notes which friends of the target the herald rides past, and when.
func _mark_passes(entry: Dictionary, target: Settlement) -> void:
	var total := 0.0
	var path: Array = entry.path
	for i in path.size() - 1:
		total += _point(path[i]).distance_to(_point(path[i + 1]))
	for s in friends_of(target):
		var travelled := 0.0
		for i in path.size() - 1:
			var a := _point(path[i])
			var b := _point(path[i + 1])
			var near := Geometry2D.get_closest_point_to_segment(Vector2(s.pos), a, b)
			if near.distance_to(Vector2(s.pos)) <= PASSING:
				var share := (travelled + a.distance_to(near)) / maxf(total, 1.0)
				entry.passes.append([_index(s), lerpf(entry.sent, entry.due, share)])
				break
			travelled += a.distance_to(b)

## A saved path point.
static func _point(pair: Array) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))

## Where a messenger is on a given day, in tiles.
static func position_of(entry: Dictionary, day: float) -> Vector2:
	var _p := Profiler.fn("Dispatches.position_of")
	var path: Array = entry.path
	var total := 0.0
	for i in path.size() - 1:
		total += _point(path[i]).distance_to(_point(path[i + 1]))
	var left := total * clampf((day - entry.sent) / maxf(entry.due - entry.sent, 0.01), 0.0, 1.0)
	for i in path.size() - 1:
		var a := _point(path[i])
		var b := _point(path[i + 1])
		if left <= a.distance_to(b):
			return a.move_toward(b, left)
		left -= a.distance_to(b)
	return _point(path.back())

## Every town tied to a nation: fellow members, allies, vassals and lord.
func friends_of(s: Settlement) -> Array[Settlement]:
	var found: Array[Settlement] = []
	var ties := _ties(s)
	for friend: Settlement in ties:
		found.append(friend)
	return found

## Friend -> how it is tied to a nation.
func _ties(s: Settlement) -> Dictionary:
	var ties := {}
	for entry: Dictionary in _game.leagues.entries_of(s):
		for member in _game.leagues.members(entry):
			ties[member] = entry.kind
	for ally in Alliances.of(_game, s):
		ties[ally] = "ally"
	for vassal in _game.diplomacy.vassals_of(s):
		ties[vassal] = "vassal"
	if s.suzerain != null:
		ties[s.suzerain] = "lord"
	ties.erase(s)
	return ties

## The attacker's followers are summoned, as its league's rules allow.
func _summon_attackers(from: Settlement, to: Settlement, day: float) -> void:
	for vassal in _game.diplomacy.vassals_of(from):
		send("join", from, vassal, to, day, {"side": "attackers", "tie": "vassal"})
	for entry: Dictionary in _game.leagues.entries_of(from):
		if entry.kind == "defensive" or (entry.kind == "league" and _game.leagues.town(entry.leader) != from):
			continue  # no one is bound to follow these into an attack
		var odds: float = ANSWERS[entry.kind]
		if entry.kind == "league":
			match entry.policy.wars:
				"bound":
					odds = 0.97
				"choice":
					odds = 0.45
				"vote":
					var count := _game.leagues.vote(entry, from, _game.war._rng)
					if count[0] <= count[1]:
						_game.chronicle.add("war", "The %s votes against war with %s: %s marches alone." % [
							entry.name, to.title, from.title], from)
						continue
					odds = 0.9
		for member in _game.leagues.members(entry):
			if member != from and member != to:
				send("join", from, member, to, day, {"side": "attackers", "tie": entry.kind, "odds": odds})

## A town under attack sends to all its friends to join the war.
func call_allies(town: Settlement, enemy: Settlement, day: float) -> int:
	var sent := 0
	var ties := _ties(_game.leagues.nation(town))
	var foe := _game.leagues.nation(enemy)
	for friend: Settlement in ties:
		if friend == foe or _game.leagues.hostile(friend, foe):
			continue
		if not send("join", town, friend, foe, day, {"side": "defenders", "tie": ties[friend]}).is_empty():
			sent += 1
	return sent

## Delivers whatever has arrived.
func advance(day: float) -> void:
	var _p := Profiler.fn("Dispatches.advance")
	for entry: Dictionary in list.duplicate():
		if entry.kind == "declare":
			_passing(entry, day)
		if day < entry.due:
			continue
		list.erase(entry)
		var to: Settlement = _game.settlements[entry.to]
		var from: Settlement = _game.settlements[entry.from]
		var about: Settlement = _game.settlements[entry.about]
		if to.gone or from.gone or about.gone:
			continue
		match entry.kind:
			"declare":
				_delivered(entry, from, to, day)
			"join":
				_asked(entry, from, to, about, day)
			"help":
				Alliances.answer(_game, to, from, about, entry.tie, day)

## Friendly towns the herald rides through learn what he carries.
func _passing(entry: Dictionary, day: float) -> void:
	for pass_by: Array in entry.passes.duplicate():
		if day < pass_by[1]:
			continue
		entry.passes.erase(pass_by)
		var town: Settlement = _game.settlements[int(pass_by[0])]
		var text := "%s hears from a passing herald: %s is declaring war on %s." % [town.title,
			_game.settlements[entry.from].title, _game.settlements[entry.to].title]
		if _game.family != null and town == _game.family.home:
			_game.household.stop(text, "war")
			_game.war.news.emit(text, true)
		else:
			GameLog.write("WAR", text)

## The declaration reaches the capital: the war is on.
func _delivered(_entry: Dictionary, from: Settlement, to: Settlement, day: float) -> void:
	if _game.leagues.hostile(from, to):
		return
	var war := _game.war
	war.truces.erase(Peace.key(_index(from), _index(to)))
	_game.leagues.open_war([from], [to], day)
	_game.opinions.change(to, from, -30.0)
	_game.chronicle.add("war", "%s is at war with %s." % [from.title, to.title], to)
	if _game.family != null and to == _game.family.home:
		warned.emit({"from": _index(from), "to": _index(to)})
		return
	if _game.family != null and from == _game.family.home:
		war.news.emit("Your declaration has reached %s. You are at war." % to.title, true)
	call_allies(to, from, day)

## A call to join a war arrives.
func _asked(entry: Dictionary, from: Settlement, to: Settlement, foe: Settlement, day: float) -> void:
	if _game.leagues.hostile(to, foe) or _game.leagues.hostile(to, from):
		return
	if _war_of(from, foe).is_empty():
		if entry.side != "attackers" or not pending(from, foe):
			return  # peace has been made meanwhile
		entry.due = day + 1.0  # the declaration has yet to arrive: wait for it
		list.append(entry)
		return
	if _game.family != null and to == _game.family.home:
		called.emit(entry)
		return
	var odds: float = entry.get("odds", ANSWERS[entry.tie])
	if Cheats.yes_man or _game.war._rng.randf() < odds + _game.opinions.of(to, from) / 200.0:
		join(entry, day)
		return
	_game.opinions.change(from, to, -15.0)
	if _game.family != null and from == _game.family.home:
		_game.war.mentioned.emit("%s will not join your war against %s." % [to.title, foe.title])
	if _game.war._rng.randf() < 0.5:
		Alliances.leave(_game, from, to)

## The war in which "a" and "b" face each other, or {}.
func _war_of(a: Settlement, b: Settlement) -> Dictionary:
	var x := _index(_game.leagues.nation(a))
	var y := _index(_game.leagues.nation(b))
	for war: Dictionary in _game.leagues.wars:
		if (x in war.attackers and y in war.defenders) or (y in war.attackers and x in war.defenders):
			return war
	return {}

## The called town says yes: it takes its side, and marches to a friend's defence.
func join(entry: Dictionary, day: float) -> void:
	var from: Settlement = _game.settlements[entry.from]
	var to: Settlement = _game.settlements[entry.to]
	var foe: Settlement = _game.settlements[entry.about]
	var war := _war_of(from, foe)
	if war.is_empty():
		return
	var side := "attackers" if _index(_game.leagues.nation(from)) in war.attackers else "defenders"
	_game.leagues.enlist(war, side, to)
	_game.chronicle.add("war", "%s joins %s against %s." % [to.title, from.title, foe.title], to)
	if _game.family != null and from == _game.family.home:
		_game.war.mentioned.emit("%s joins your war against %s." % [to.title, foe.title])
	if side == "defenders" and to != (_game.family.home if _game.family != null else null) \
			and Household._km(Vector2(to.pos), Vector2(from.pos)) <= Leagues.HELP_KM:
		_game.war.relieve(to, from, day)

## Everything to be saved.
func to_data() -> Array:
	return list

## Restores messengers on the road; JSON gives numbers back as fractions.
func from_data(data: Array) -> void:
	list = data
	for entry: Dictionary in list:
		for key: String in ["from", "to", "about"]:
			entry[key] = int(entry[key])
