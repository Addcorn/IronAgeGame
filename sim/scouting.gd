class_name Scouting
extends RefCounted
## Fog of war. Foreign armies and fleets are seen only near your city, its
## vassals and allies, your armies, forts and ships. A town's strength is known
## only if it is one of those or in sight, or your scouts have been lately.

const SIGHT_KM := 15.0   ## how far off a force is noticed
const FRESH_DAYS := 90.0 ## how long a scout's report stays good
const COST := 5          ## drachmae to send scouts

## The running game.
var _game: TerrainGame
## Whether there is any fog at all.
var on: bool = Settings.get_value("fog", true)
## Town number (as text) -> {day, men}: what scouts last found there.
var intel := {}
## Scouts on the road: {town, due}.
var out: Array = []

var _friend_points: Array[Vector2] = []  ## kept by _friendly_points
var _friend_stamp := []                  ## when they were worked out

## Remembers the game.
func _init(game: TerrainGame) -> void:
	_game = game

## Places whose people keep watch for you.
func _friend(s: Settlement) -> bool:
	var home := _game.family.home
	return s == home or s.suzerain == home or s.overlord == home or home.suzerain == s \
		or Alliances.allied(_game, home, s)

## Where your own town and your friends' stand. Looking through every place for
## friends is slow, so the answer is kept for up to half a second.
func _friendly_points() -> Array[Vector2]:
	var _p := Profiler.fn("Scouting._friendly_points")
	var home := _game.family.home
	# Not by game day: at speed that changes nearly every frame.
	var stamp := [home, _game.settlements.size(), _game.leagues.version, int(Time.get_ticks_msec() / 500.0)]
	if stamp != _friend_stamp:
		_friend_stamp = stamp
		_friend_points = [Vector2(home.pos)]
		for s: Settlement in _game.settlements:
			if not s.gone and s != home and _friend(s):
				_friend_points.append(Vector2(s.pos))
	return _friend_points

## Every point you can see from, in tiles.
func watchers() -> Array[Vector2]:
	var _p := Profiler.fn("Scouting.watchers")
	var found: Array[Vector2] = []
	found.append_array(_friendly_points())
	var day := _game.clock.day()
	for army: Dictionary in _game.war.armies:
		if _game.war.is_mine(army):
			found.append(_game.war.position_of(army, day))
	for f: Dictionary in _game.war.forts:
		if f.built:
			found.append(Vector2(_game.war.fort_tile(f)))
	for f: Dictionary in _game.fleets.mine():
		found.append(_game.fleets.position_of(f, day))
	return found

## Whether something at this point would be noticed. "from" saves working out
## the watchers afresh when many points are asked about at once.
func sees(tile: Vector2, from: Array[Vector2] = []) -> bool:
	if not on or _game.family == null:
		return true
	var reach := SIGHT_KM * 1000.0 / Config.TILE_METRES
	for point in (from if not from.is_empty() else watchers()):
		if point.distance_to(tile) <= reach:
			return true
	var centre := _game.influence.centre_at(Vector2i(tile), _game.settlements)
	return centre != null and _friend(centre)

## Whether you can see an army.
func army_seen(army: Dictionary, from: Array[Vector2] = []) -> bool:
	var _p := Profiler.fn("Scouting.army_seen")
	return _game.war.is_mine(army) or sees(_game.war.position_of(army, _game.clock.day()), from)

## Whether a town's strength is known to you.
func knows(s: Settlement) -> bool:
	if not on or _game.family == null or _friend(s) or sees(Vector2(s.pos)):
		return true
	return report(s).size() > 0

## A scout's report on a town that is still fresh, or {}.
func report(s: Settlement) -> Dictionary:
	var found: Dictionary = intel.get(str(_game.settlements.find(s)), {})
	return found if not found.is_empty() and _game.clock.day() - found.day <= FRESH_DAYS else {}

## Men who would stand to defend a town, as far as you know, or -1.
func defenders(s: Settlement) -> int:
	if not knows(s):
		return -1
	var found := report(s)
	if not found.is_empty() and not sees(Vector2(s.pos)) and not _friend(s):
		return int(found.men)  # as it was when they looked
	return int(_game.war.available(s) * War.DEFENDERS)

## Why scouts can't be sent to a town, or "".
func problem(s: Settlement) -> String:
	var index := _game.settlements.find(s)
	if out.any(func(o: Dictionary) -> bool: return int(o.town) == index):
		return "Your scouts are already on their way."
	if _game.household.treasury < COST:
		return "You can't afford it."
	return ""

## Sends scouts. Returns the days until they are back, or -1.
func send(s: Settlement) -> float:
	if problem(s) != "":
		return -1.0
	var km := Household._km(Vector2(_game.family.home.pos), Vector2(s.pos))
	var days := km * Config.ROAD_DETOUR / Config.RIDER_KM_PER_DAY * 2.0 + 1.0
	_game.household._spend(-COST, "scouts to %s" % s.title)
	out.append({"town": _game.settlements.find(s), "due": _game.clock.day() + days})
	return days

## Brings back the reports of scouts who are due.
func advance(day: float) -> void:
	var _p := Profiler.fn("Scouting.advance")
	for scout: Dictionary in out.duplicate():
		if day < scout.due:
			continue
		out.erase(scout)
		var s: Settlement = _game.settlements[int(scout.town)]
		var men := int(_game.war.available(s) * War.DEFENDERS)
		intel[str(int(scout.town))] = {"day": day, "men": men}
		_game.household.note("Your scouts return from %s: about %s men would defend it%s." % [s.title,
			Settlement.commas(men), ", behind walls" if not s.walled.is_empty() else ""], true, "war")

## As plain data for saving.
func to_data() -> Dictionary:
	return {"intel": intel, "out": out}

## Restores what was saved.
func from_data(data: Dictionary) -> void:
	intel = data.get("intel", {})
	out = data.get("out", [])
