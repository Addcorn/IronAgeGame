class_name Fleets
extends RefCounted
## Warships: yours and the pirates', and the towns' own guard ships. They sail
## the sea lanes, fight when they meet, blockade ports and rob merchants. Each
## fleet is {id, home (town number, -1 for pirates), ships, order ("station",
## "blockade", "hunt", "return"), target, path, from, until, at, loot, avoid}.

## Drachmae to build a ship, and to keep one a week.
const SHIP_PRICE := 30
## Drachmae a week to keep one ship.
const SHIP_UPKEEP := 0.5
## Ships built at a time, and the most your city may keep.
const BATCH := 5
## The most ships your city may keep.
const MOST := 60
## Kilometres a day under sail and oar.
const KM_PER_DAY := 50.0
## Fleets and merchants this near, in tiles (2 km), can be attacked.
const REACH := 40.0
## Days a shipyard takes over a batch.
const BUILD_DAYS := 14.0
## Days between an idle hunter's looks for prey.
const LOOK_EVERY := 1.0
## Pirate bands at sea at once.
const PIRATES := 3
## Days between new pirate bands.
const PIRATE_EVERY := 56.0

## Every fleet afloat.
var list: Array = []
## The running game.
var _game: TerrainGame
## Chance in battle and where pirates appear.
var _rng := RandomNumberGenerator.new()
## Ships still on the slips: {ready (day), ships}.
var building: Array = []
## Number for the next fleet.
var _next := 1
## When pirates next put out.
var _pirates_due := 28.0
## Town number -> the day it may next send out guard ships.
var _guarded := {}
## How much stronger a fleet is in the waters of its own harbour.
const HOME_WATERS := 1.5
## How many times stronger a fleet must be to lose nothing.
const NO_CONTEST := 4.0
## Days before two cities' fleets will meet again after a fight.
const REFIT_DAYS := 40.0
## Ships Athens builds again each year, and when she next does.
const ATHENS_REBUILD := 10
var _rebuild_due := 364.0  ## the day of her next rebuilding

## Remembers the game.
func setup(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "fleets"])

## The fleet with this number, or {}.
func find(id: int) -> Dictionary:
	for f: Dictionary in list:
		if int(f.id) == id:
			return f
	return {}

## Your city's fleets.
func mine() -> Array:
	if _game.family == null:
		return []
	var home := _game.settlements.find(_game.family.home)
	return list.filter(func(f: Dictionary) -> bool: return int(f.home) == home)

## Whose a fleet is, in words.
func owner_of(f: Dictionary) -> String:
	return "Pirates" if int(f.home) < 0 else _game.settlements[int(f.home)].title

## Water next to a town, in tiles, or (-1, -1).
func harbour_of(s: Settlement) -> Vector2:
	var cell: Vector2i = _game.sea_lanes.nearest_water(s.pos, 40)
	return Vector2(-1, -1) if cell.x < 0 else Vector2(_game.sea_lanes.tile_of(cell))

## Where a fleet is now, in tiles.
func position_of(f: Dictionary, day: float) -> Vector2:
	var _p := Profiler.fn("Fleets.position_of")
	var path: Array = f.path
	if path.size() < 2:
		return Vector2(f.at[0], f.at[1])
	var share := clampf((day - f.from) / maxf(f.until - f.from, 0.01), 0.0, 1.0)
	var along := share * (path.size() - 1)
	var i := mini(int(along), path.size() - 2)
	return Vector2(path[i][0], path[i][1]).lerp(Vector2(path[i + 1][0], path[i + 1][1]), along - i)

## Makes a fleet lying at a point.
func _new(home: int, ships: int, at: Vector2) -> Dictionary:
	var f := {"id": _next, "home": home, "ships": ships, "order": "station", "target": -1, "path": [],
		"from": 0.0, "until": 0.0, "at": [at.x, at.y], "loot": 0, "avoid": 0.0}
	_next += 1
	list.append(f)
	return f

## Sails towards a point. False if no water leads there.
func sail(f: Dictionary, goal: Vector2, day: float) -> bool:
	var lanes: SeaLanes = _game.sea_lanes
	var here := position_of(f, day)
	var from := lanes.nearest_water(Vector2i(here))
	var to := lanes.nearest_water(Vector2i(goal))
	if from.x < 0 or to.x < 0:
		return false
	var cells := lanes.route(from, to)
	if cells.is_empty():
		return false
	var path: Array = [[here.x, here.y]]
	var km := 0.0
	for cell in cells:
		var tile := Vector2(lanes.tile_of(cell))
		km += Household._km(Vector2(path[-1][0], path[-1][1]), tile)
		path.append([tile.x, tile.y])
	f.at = [here.x, here.y]
	f.path = path
	f.from = day
	f.until = day + maxf(km / KM_PER_DAY, 0.1)
	return true

## Where a city keeps its ships: itself if it has a harbour, or else a town of
## its own that does (as Sparta used Gytheion). Null if neither.
func port_of(s: Settlement) -> Settlement:
	if s.harbour:
		return s
	var best: Settlement = null
	for o: Settlement in _game.settlements:
		if not o.gone and o.harbour and (o.overlord == s or o.deme_of == s) \
				and (best == null or o.population > best.population):
			best = o
	return best

## Why your city can't build more ships, or "".
func build_problem() -> String:
	var home := _game.family.home
	if not _game.household.commands_city():
		return "Only the city's leader or general may build ships."
	if port_of(home) == null:
		return "Your city has no harbour."
	if home.government.has("no_fleet"):
		return "The treaty forbids it."
	var have := 0
	for f: Dictionary in mine():
		have += int(f.ships)
	for order_: Dictionary in building:
		have += int(order_.ships)
	if have + BATCH > MOST:
		return "Your city can keep no more than %d ships." % MOST
	if _game.household.treasury < BATCH * SHIP_PRICE:
		return "You can't afford it."
	return ""

## Orders ships for your city, ready in BUILD_DAYS. True if the work was begun.
func build(day: float) -> bool:
	if build_problem() != "" or harbour_of(port_of(_game.family.home)).x < 0.0:
		return false
	_game.household._spend(-BATCH * SHIP_PRICE, "%d new ships" % BATCH)
	building.append({"ready": day + BUILD_DAYS, "ships": BATCH})
	_game.household.note("The shipwrights lay down %d warships. They will be ready in %s." % [BATCH, Words.days(int(BUILD_DAYS))],
		true, "war")
	return true

## Finished ships leave the slips and join the fleet lying at home.
func _launch(day: float) -> void:
	for work: Dictionary in building.duplicate():
		if day < work.ready or _game.family == null:
			continue
		var home := _game.family.home
		var port := port_of(home)
		var at := Vector2(-1, -1) if port == null else harbour_of(port)
		if at.x < 0.0:
			continue
		building.erase(work)
		var fleet := {}
		for f: Dictionary in mine():
			if position_of(f, day).distance_to(at) <= REACH:
				fleet = f
				break
		if fleet.is_empty():
			fleet = _new(_game.settlements.find(home), int(work.ships), at)
		else:
			fleet.ships += int(work.ships)
		_game.household.note("%d new warships are launched at %s." % [int(work.ships), port.title], true, "war")

## Orders a fleet: "blockade" a town, "hunt" pirates, or "return".
func order(f: Dictionary, what: String, day: float, target := -1) -> bool:
	if f.is_empty():
		return false
	var goal := Vector2(-1, -1)
	match what:
		"blockade": goal = harbour_of(_game.settlements[target])
		"return":
			var port := port_of(_game.settlements[int(f.home)])
			goal = harbour_of(port if port != null else _game.settlements[int(f.home)])
		"hunt": goal = position_of(f, day)
	if goal.x < 0.0 or (what != "hunt" and not sail(f, goal, day)):
		return false
	f.order = what
	f.target = target
	return true

## Whether an enemy fleet lies off this town.
func blockaded(s: Settlement, day: float) -> bool:
	var _p := Profiler.fn("Fleets.blockaded")
	var index := _game.settlements.find(s)
	return list.any(func(f: Dictionary) -> bool:
		return f.order == "blockade" and int(f.target) == index and day >= f.until)

## Whether two fleets will fight.
func _hostile(a: Dictionary, b: Dictionary) -> bool:
	if int(a.home) == int(b.home):
		return false
	if int(a.home) < 0 or int(b.home) < 0:
		return true
	if _game.leagues.hostile(_game.settlements[int(a.home)], _game.settlements[int(b.home)]):
		return true
	return (a.order == "blockade" and int(a.target) == int(b.home)) or (b.order == "blockade" and int(b.target) == int(a.home))

## Whether a city's fleet lies in the waters of its own harbour.
func _at_home(f: Dictionary, day: float) -> bool:
	if int(f.home) < 0:
		return false
	var home: Settlement = _game.settlements[int(f.home)]
	var port := port_of(home)
	return port != null and position_of(f, day).distance_to(harbour_of(port)) <= REACH

## Athens lays down new hulls each year while she and Piraeus are her own.
func _rebuild() -> void:
	if not Scenario.active() or Scenario.fantasy:
		return
	var athens := SeaWar._named(_game, "Athens")
	var port := SeaWar._named(_game, "Piraeus")
	if athens == null or port == null or athens.holder != null or port.holder != null or port.blockaded \
			or athens.government.has("no_fleet"):
		return
	var short := SeaWar.ATHENS_SHIPS - SeaWar.ships(_game, "Athens")
	if short > 0:
		SeaWar.add_ships(_game, "Athens", mini(short, ATHENS_REBUILD),
			"Piraeus" if SeaWar.ships(_game, "Athens") == 0 else "")

## What each ship of a fleet counts for, by how good its city's crews are.
func _crews(f: Dictionary) -> float:
	return Tiers.navy_worth(_game.settlements[int(f.home)] if int(f.home) >= 0 else null)

## One fight between two fleets.
func battle(a: Dictionary, b: Dictionary, day: float) -> void:
	var _p := Profiler.fn("Fleets.battle")
	var strong_a: float = a.ships * (HOME_WATERS if _at_home(a, day) else 1.0)
	var strong_b: float = b.ships * (HOME_WATERS if _at_home(b, day) else 1.0)
	var out: Dictionary = _game.war._battle(strong_a * _crews(a), strong_b * _crews(b))
	var won := a if out.won else b
	var lost := b if out.won else a
	var sunk_a := mini(ceili(a.ships * out.attacker_lost * 1.5), int(a.ships))
	var sunk_b := mini(ceili(b.ships * out.defender_lost * 1.5), int(b.ships))
	if strong_a >= strong_b * NO_CONTEST:
		sunk_a = 0  # a few raiders sink nothing of a fleet
	elif strong_b >= strong_a * NO_CONTEST:
		sunk_b = 0
	var report := {"kind": "sea", "title": "Battle at sea", "day": day, "ids": [-1],
		"mine": int(a.home) >= 0 and a in mine() or int(b.home) >= 0 and b in mine(), "sides": [], "names": [],
		"lines": ["The ships of %s have the better of it." % owner_of(won)], "loot": {"coin": 0.0, "food": 0.0, "goods": {}}}
	for pair: Array in [[a, sunk_a], [b, sunk_b]]:
		Battles.side(report, "Ships of %s" % owner_of(pair[0]), int(pair[0].ships), {"ships": pair[1]})
		pair[0].ships -= pair[1]
		pair[0].avoid = day + (REFIT_DAYS if int(a.home) >= 0 and int(b.home) >= 0 else 5.0)
	won.loot += lost.loot
	report.loot.coin = float(lost.loot)
	lost.loot = 0
	if lost.ships > 0 and int(lost.home) >= 0:
		order(lost, "return", day)
	list = list.filter(func(f: Dictionary) -> bool: return f.ships > 0)
	_game.war.reported.emit(report)

## Moves every fleet on, lets pirates and raiders work, and fights their fights.
func advance(day: float) -> void:
	var _p := Profiler.fn("Fleets.advance")
	if day >= _pirates_due:
		_pirates_due = day + PIRATE_EVERY
		_spawn_pirates(day)
	_launch(day)
	if day >= _rebuild_due:
		_rebuild_due = day + 364.0
		_rebuild()
	for f: Dictionary in list.duplicate():
		if day >= f.until and f.path.size() > 1:
			f.at = f.path[-1].duplicate()
			f.path = []
			if f.order == "return":
				f.order = "station"
				if int(f.home) >= 0 and _game.family != null and _game.settlements[int(f.home)] == _game.family.home:
					_game.household._spend(int(f.loot), "prizes from the sea")
					f.loot = 0
		# Searching the sea for a course is slow, so look only now and then.
		if f.path.is_empty() and (f.order == "hunt" or int(f.home) < 0) and day >= f.get("look", 0.0):
			f["look"] = day + LOOK_EVERY
			_prowl(f, day)
		if int(f.home) < 0 or f.order == "blockade":
			_rob(f, day)
	_guards(day)
	for a: Dictionary in list.duplicate():
		for b: Dictionary in list.duplicate():
			if a.ships > 0 and b.ships > 0 and a.id < b.id and a.avoid <= day and b.avoid <= day and _hostile(a, b) \
					and position_of(a, day).distance_to(position_of(b, day)) <= REACH:
				battle(a, b, day)
	for s: Settlement in _game.settlements:
		s.blockaded = false
	for f: Dictionary in list:
		if f.order == "blockade" and day >= f.until:
			_game.settlements[int(f.target)].blockaded = true

## A great port that is not yours sends out ships against a blockade.
func _guards(day: float) -> void:
	var _p := Profiler.fn("Fleets._guards")
	for f: Dictionary in list.duplicate():
		var index := int(f.target)
		if f.order != "blockade" or day < f.until or day < _guarded.get(index, 0.0):
			continue
		var town: Settlement = _game.settlements[index]
		_guarded[index] = day + 90.0
		if town.type < 4 or not town.harbour or (_game.family != null and town == _game.family.home):
			continue
		var at := position_of(f, day)
		_new(index, _rng.randi_range(4, 6 + town.type * 3), at)

## Pirates put out from some lonely stretch of coast.
func _spawn_pirates(day: float) -> void:
	var _p := Profiler.fn("Fleets._spawn_pirates")
	if list.filter(func(f: Dictionary) -> bool: return int(f.home) < 0).size() >= PIRATES or _game.caravans == null:
		return
	var ships: Array = _game.caravans.list.filter(func(c: Dictionary) -> bool: return c.by == "ship")
	if ships.is_empty():
		return
	var at: Vector2 = _game.caravans.position_of(ships[_rng.randi() % ships.size()], day)
	_new(-1, _rng.randi_range(3, 9), at)

## A hunter or pirate with nothing to do makes for its next prey.
func _prowl(f: Dictionary, day: float) -> void:
	var _p := Profiler.fn("Fleets._prowl")
	var here := position_of(f, day)
	var goals: Array = []
	if int(f.home) < 0:
		for c: Dictionary in _game.caravans.list:
			if c.by == "ship":
				goals.append(_game.caravans.position_of(c, day))
	else:
		for other: Dictionary in list:
			if int(other.home) < 0:
				goals.append(position_of(other, day))
	goals.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(here) < b.distance_squared_to(here))
	for goal: Vector2 in goals.slice(0, 3):
		if here.distance_to(goal) > REACH * 0.5 and sail(f, goal, day):
			return

## Takes what merchant ships within reach are carrying.
func _rob(f: Dictionary, day: float) -> void:
	if _game.caravans == null:
		return
	var here := position_of(f, day)
	for c: Dictionary in _game.caravans.list.duplicate():
		if c.by != "ship" or _game.caravans.position_of(c, day).distance_to(here) > REACH:
			continue
		if f.order == "blockade" and int(c.to) != int(f.target) and int(c.home) != int(f.target):
			continue
		var taken := int(c.get("coin", 0.0)) + int(_game.caravans.cargo_value(c) * 0.5) + 5
		f.loot += taken
		_game.caravans.list.erase(c)

## What your city's ships cost to keep each week.
func upkeep() -> int:
	var total := 0
	for f: Dictionary in mine():
		total += ceili(maxi(int(f.ships) - int(f.get("free", 0)), 0) * SHIP_UPKEEP)
	return total

## Fleets as plain data for saving.
func to_data() -> Dictionary:
	return {"next": _next, "list": list, "due": _pirates_due, "building": building, "rebuild": _rebuild_due}

## Restores them.
func from_data(data: Dictionary) -> void:
	_next = int(data.get("next", 1))
	list = data.get("list", [])
	_pirates_due = data.get("due", _pirates_due)
	_rebuild_due = data.get("rebuild", _rebuild_due)
	building = data.get("building", [])
