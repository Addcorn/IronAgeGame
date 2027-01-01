class_name Works
extends RefCounted
## What people build across the land during play: new roads between places that
## are tied together, and colonies planted at empty spots far from home.

const ROAD_PRICE := 2          ## drachmae a kilometre of road
const ROAD_DAYS := 2.0         ## days a kilometre takes to lay
const ROAD_EVERY := 8          ## weeks between roads the other towns lay
const HAS_ROAD := 0.4          ## share of a way still unpaved that counts as done
const COLONY_PRICE := 100      ## drachmae to fit out a colony
const COLONISTS := 300         ## people it takes
const COLONY_FAR_KM := 15.0    ## no nearer the mother city than this
const MOTHER_LEAST := 3000     ## people a city needs before it can spare any
const COLONY_EVERY := 104      ## weeks between colonies the other cities send

## The running game.
var _game: TerrainGame
## Roads laid since the world was made, each a list of [x, y] tiles.
var roads: Array = []
## Roads and colonies under way: {kind, from, to, due}.
var pending: Array = []

## Remembers the game.
func _init(game: TerrainGame) -> void:
	_game = game

# ---------- Roads ----------

## The way by land between two towns, as [x, y] tiles, or [].
func way(a: Settlement, b: Settlement) -> Array:
	if a.island != b.island or a == b:
		return []
	var found: Dictionary = _game.war.route(Vector2(a.pos), Vector2(b.pos))
	return [] if found.is_empty() else found.path

## Every tile along a way, one step at a time.
static func _tiles(path: Array) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for n in path.size() - 1:
		var from := Vector2(path[n][0], path[n][1])
		var to := Vector2(path[n + 1][0], path[n + 1][1])
		var steps := maxi(int(maxf(absf(to.x - from.x), absf(to.y - from.y))), 1)
		for i in steps + 1:
			var p := Vector2i(from.lerp(to, float(i) / steps))
			if found.is_empty() or found[-1] != p:
				found.append(p)
	return found

## Share of a way that has neither road nor street.
func unpaved(path: Array) -> float:
	var bare := 0
	var tiles := _tiles(path)
	for p in tiles:
		if _game.map.get_terrain(p) not in [TerrainData.ROAD, TerrainData.BRIDGE, TerrainData.BUILDING]:
			bare += 1
	return float(bare) / maxi(tiles.size(), 1)

## Length of a way in kilometres.
static func km(path: Array) -> float:
	var total := 0.0
	for n in path.size() - 1:
		total += Household._km(Vector2(path[n][0], path[n][1]), Vector2(path[n + 1][0], path[n + 1][1]))
	return total

## Puts a road on the ground along a way.
func lay(path: Array) -> void:
	var w := Config.COARSE_SIZE.x
	var cells := PackedInt32Array()
	for p in _tiles(path):
		var ground: int = _game.map.get_terrain(p)
		if ground in [TerrainData.BUILDING, TerrainData.ROAD, TerrainData.BRIDGE, TerrainData.DEEP_WATER,
				TerrainData.SHALLOW_WATER, TerrainData.LAKE]:
			continue
		var made := TerrainData.BRIDGE if ground == TerrainData.RIVER else TerrainData.ROAD
		_game.map.set_terrain(p, made)
		var cell := p / Config.DETAIL
		var i := cell.y * w + cell.x
		if _game.overview.tiles[i] != TerrainData.BUILDING:
			_game.overview.tiles[i] = made
			if cells.is_empty() or cells[-1] != i:
				cells.append(i)
	roads.append(path)
	_game.renderer.built(cells)
	_game.influence.pave(cells)  # carts go further on it
	_game.walls.forget()  # a road through a wall opens a gate

## Why your city can't build a road to a town, or "".
func road_problem(to: Settlement) -> String:
	var home := _game.family.home
	if not _game.household.commands_city():
		return "Only the city's leader or general may order it."
	if pending.any(func(p: Dictionary) -> bool: return p.kind == "road" and int(p.to) == _game.settlements.find(to)):
		return "It is already being built."
	var path := way(home, to)
	if path.is_empty():
		return "No way leads there by land."
	if unpaved(path) < HAS_ROAD:
		return "A road already runs there."
	if _game.household.treasury < ceili(km(path) * ROAD_PRICE):
		return "It costs %d drachmae." % ceili(km(path) * ROAD_PRICE)
	return ""

## Pays for a road from your city and sets the gangs to work.
func build_road(to: Settlement) -> bool:
	if road_problem(to) != "":
		return false
	var path := way(_game.family.home, to)
	_game.household._spend(-ceili(km(path) * ROAD_PRICE), "a road to %s" % to.title)
	pending.append({"kind": "road", "to": _game.settlements.find(to), "path": path,
		"due": _game.clock.day() + km(path) * ROAD_DAYS})
	_game.household.note("Work begins on a road to %s." % to.title, true, "city")
	return true

## Now and then a town paves the way to one it is bound to.
func _others_build(week_number: int) -> void:
	if week_number % ROAD_EVERY != 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_game.world_seed, week_number, "road"])
	var bound := _game.towns().filter(func(s: Settlement) -> bool:
		return s.suzerain != null and s.type >= 3 and (_game.family == null or s.suzerain != _game.family.home))
	for attempt in mini(bound.size(), 4):
		var s: Settlement = bound[rng.randi() % bound.size()]
		var path := way(s.suzerain, s)
		if not path.is_empty() and km(path) < 60.0 and unpaved(path) >= HAS_ROAD:
			lay(path)
			if _game.chronicle != null:
				_game.chronicle.add("city", "A new road joins %s and %s." % [s.suzerain.title, s.title], s)
			return

# ---------- Colonies ----------

## Why a colony can't be sent from "from" to "site", or "".
func colony_problem(from: Settlement, site: Settlement) -> String:
	if site.gone or site.type > 1 or site.overlord != null or site.suzerain != null:
		return "Only an unclaimed hamlet or outpost will do."
	if Household._km(Vector2(from.pos), Vector2(site.pos)) < COLONY_FAR_KM:
		return "It is too near home to be a colony."
	if from.population < MOTHER_LEAST:
		return "The city has too few people to spare any."
	var index := _game.settlements.find(site)
	if pending.any(func(p: Dictionary) -> bool: return p.kind == "colony" and int(p.to) == index):
		return "Settlers are already bound for it."
	return ""

## Sends settlers out. "paid" takes the price from your house.
func send_colony(from: Settlement, site: Settlement, paid := false) -> bool:
	if colony_problem(from, site) != "" or (paid and _game.household.treasury < COLONY_PRICE):
		return false
	if paid:
		_game.household._spend(-COLONY_PRICE, "a colony at %s" % site.title)
	var days := Household._km(Vector2(from.pos), Vector2(site.pos)) / Config.BOAT_KM_PER_DAY + 14.0
	pending.append({"kind": "colony", "from": _game.settlements.find(from), "to": _game.settlements.find(site),
		"due": _game.clock.day() + days})
	return true

## The settlers arrive and the place becomes a colony of its mother city.
func _found(from: Settlement, site: Settlement) -> void:
	if site.gone or from.gone:
		return
	var people := Conquest.take_free(_game, from, COLONISTS)
	Conquest.settle(_game, site, people, from.title, Pop.SocialClass.LOW)
	var bread := minf(from.food * 0.1, site.food_need() * 20.0)
	from.food -= bread
	site.food += bread
	site.type = maxi(site.type, 2)
	site.status = Settlement.Status.COLONY
	site.parent = from
	site.suzerain = from
	site.vassal_since = _game.clock.week
	site.loyalty = 80.0
	_game.manager.changed.emit(site)
	_game.mark_zones_dirty()
	var text := "Settlers from %s have founded a colony at %s." % [from.title, site.title]
	if _game.chronicle != null:
		_game.chronicle.add("city", text, site)
	if _game.family != null and from == _game.family.home:
		_game.household.note(text, true, "city")

## Finishes what is due. Call each frame the clock moves.
func advance(day: float) -> void:
	var _p := Profiler.fn("Works.advance")
	for work: Dictionary in pending.duplicate():
		if day < work.due:
			continue
		pending.erase(work)
		var to: Settlement = _game.settlements[int(work.to)]
		if work.kind == "road":
			lay(work.path)
			_game.household.note("The road to %s is finished." % to.title, true, "city")
		else:
			_found(_game.settlements[int(work.from)], to)

## Every couple of years a crowded city, not yours, plants a colony.
func _others_settle(week_number: int) -> void:
	if week_number % COLONY_EVERY != COLONY_EVERY / 2:
		return
	var mothers := _game.towns().filter(func(s: Settlement) -> bool:
		return s.type >= 4 and s.coastal and s.population >= MOTHER_LEAST \
			and (_game.family == null or s != _game.family.home))
	mothers.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	for from: Settlement in mothers.slice(0, 5):
		var sites := _game.towns().filter(func(s: Settlement) -> bool:
			return s.coastal and Household._km(Vector2(from.pos), Vector2(s.pos)) < 80.0 and colony_problem(from, s) == "")
		if not sites.is_empty():
			sites.sort_custom(func(a: Settlement, b: Settlement) -> bool:
				return a.pos.distance_squared_to(from.pos) < b.pos.distance_squared_to(from.pos))
			send_colony(from, sites[0])
			return

## Call once a week.
func week(week_number: int) -> void:
	var _p := Profiler.fn("Works.week")
	_others_build(week_number)
	_others_settle(week_number)

## As plain data for saving.
func to_data() -> Dictionary:
	return {"roads": roads, "pending": pending}

## Restores what was saved, laying the roads again.
func from_data(data: Dictionary) -> void:
	pending = data.get("pending", [])
	roads = []
	for path: Array in data.get("roads", []):
		lay(path)
