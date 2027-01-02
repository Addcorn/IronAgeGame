class_name Growth
extends RefCounted
## Built-up areas spread as their people multiply. When a large town or city
## builds up against a smaller place, that place becomes part of it.
##
## A swallowed place stays in the game's list, so that nothing that refers to
## towns by number is upset, but it is marked "gone" and takes no further part.

const MIN_TYPE := 2          ## hamlets and outposts don't spread
const ABSORB_TYPE := 4       ## large towns and cities swallow their neighbours
const MOST_AT_ONCE := 12000  ## hectares one place can add in a season
const LEAST := 4             ## not worth laying out fewer than this
const EMPTY_SHARE := 0.85    ## streets are abandoned once need falls below this share
const LEAST_KEPT := 0.3      ## share of its first size a place never shrinks below

## Call once the world has its people: how crowded each place starts out.
static func baseline(game: TerrainGame) -> void:
	for s: Settlement in game.settlements:
		s.born = s.cells.size()
		s.born_people = s.population

## How many hectares of streets this place's people need.
static func wanted(s: Settlement) -> int:
	if s.born == 0 or s.born_people == 0:
		return s.cells.size()
	return roundi(float(s.population) * s.born / s.born_people + s.slack)

## Spreads every place that has outgrown its streets. Returns those swallowed.
static func spread(game: TerrainGame) -> Array:
	var _p := Profiler.fn("Growth.spread")
	var due: Array = game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and s.type >= MIN_TYPE and wanted(s) >= s.cells.size() + LEAST)
	if due.is_empty():
		return []
	due.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	var busy := _busy(game)
	var taken: Array = []
	var built := PackedInt32Array()
	for s: Settlement in due:
		if not s.gone:
			_grow(game, s, busy, taken, built)
	if built.is_empty() and taken.is_empty():
		return []
	game.renderer.built(built)
	game.hud.towns_changed()
	game.walls_changed()
	if not taken.is_empty():
		game.economy.market.find_neighbours()
		if game.chronicle != null:
			game.chronicle.baseline()
		for pair: Array in taken:
			var text := "%s has grown round %s, which is now part of it." % [pair[0].title, pair[1].title]
			GameLog.write("NEWS", text)
			if game.chronicle != null:
				game.chronicle.add("city", text, pair[0])
	game.mark_zones_dirty()
	return taken

## Pulls in the edges of every place that has lost too many people to fill its
## streets: the outermost fall into ruin and go back to fields.
static func shrink(game: TerrainGame) -> void:
	var _p := Profiler.fn("Growth.shrink")
	var razed := PackedInt32Array()
	for s: Settlement in game.settlements:
		if s.gone or s.type < MIN_TYPE:
			continue
		var need := maxi(wanted(s), ceili(s.born * LEAST_KEPT))
		if need >= s.cells.size() * EMPTY_SHARE or s.cells.size() - need < LEAST:
			continue
		var keep := PackedInt32Array()
		var spare := s.cells.size() - need
		for n in range(s.cells.size() - 1, -1, -1):  # the last built lie outermost
			var i := s.cells[n]
			if spare > 0:  # walls stay standing round empty ground
				spare -= 1
				s.ruined.append(i)
				game.manager.release(i)
				_raze(game, i)
				razed.append(i)
			else:
				keep.append(i)
		keep.reverse()
		s.cells = keep
	if not razed.is_empty():
		game.renderer.built(razed)
		game.hud.towns_changed()

## Turns a built hectare back into fields.
static func _raze(game: TerrainGame, i: int) -> void:
	var w := Config.COARSE_SIZE.x
	var corner := Vector2i(i % w, i / w) * Config.DETAIL
	for dy in Config.DETAIL:
		for dx in Config.DETAIL:
			if game.map.get_terrain(corner + Vector2i(dx, dy)) == TerrainData.BUILDING:
				game.map.set_terrain(corner + Vector2i(dx, dy), TerrainData.FARMLAND)
	if game.overview.tiles[i] == TerrainData.BUILDING:
		game.overview.tiles[i] = TerrainData.FARMLAND

## Places something is under way at, which can't be swallowed just yet.
static func _busy(game: TerrainGame) -> Dictionary:
	var numbers := {}
	if game.war != null:
		for army: Dictionary in game.war.armies:
			_numbers(army, numbers)
		for summons: Dictionary in game.war.calls:
			_numbers(summons, numbers)
	if game.household != null:
		for order: Dictionary in game.household.orders:
			_numbers(order, numbers)
	var busy := {}
	for n: int in numbers:
		if n >= 0 and n < game.settlements.size():
			busy[game.settlements[n]] = true
	if game.family != null:
		busy[game.family.home] = true  # your own city is never swallowed
	return busy

## Every town number mentioned anywhere in an army, summons or errand.
static func _numbers(from: Variant, into: Dictionary) -> void:
	if from is Array:
		for item: Variant in from:
			_numbers(item, into)
	elif from is Dictionary:
		for key: Variant in from:
			var value: Variant = from[key]
			if key in ["home", "target", "town", "to"] and (value is int or value is float):
				into[int(value)] = true
			else:
				_numbers(value, into)

## Adds the easiest, most central ground next to the streets, one hectare at a time.
static func _grow(game: TerrainGame, s: Settlement, busy: Dictionary, taken: Array, built: PackedInt32Array) -> void:
	var w := Config.COARSE_SIZE.x
	var centre := s.pos / Config.DETAIL
	var queue: Array = []  # [score, cell], cheapest first
	var seen := {}
	for i in s.cells:
		seen[i] = true
	var walls := {}  # ground inside its walls is filled before any outside
	for i in s.walled:
		walls[i] = true
	for i in s.cells:
		_look(game, s, i, centre, seen, queue, walls)
	var goal := mini(wanted(s), s.cells.size() + MOST_AT_ONCE)
	while s.cells.size() < goal and not queue.is_empty():
		var i: int = _pop(queue)
		var other: Settlement = game.manager.at(Vector2i(i % w, i / w) * Config.DETAIL)
		if other == s:
			continue
		if other != null:
			if s.type >= ABSORB_TYPE and other.type < s.type and not other.listed and not busy.has(other):
				_absorb(game, s, other)
				taken.append([s, other])
				for cell in other.cells:
					seen[cell] = true
				for cell in other.cells:
					_look(game, s, cell, centre, seen, queue, walls)
				goal = mini(maxi(wanted(s), s.cells.size()), goal + other.cells.size())
			continue
		s.cells.append(i)
		game.manager.claim(i, s)
		paint(game, i)
		built.append(i)
		_look(game, s, i, centre, seen, queue, walls)
	s.radius = maxi(s.radius, roundi(sqrt(s.cells.size() / PI) * Config.DETAIL))

## Queues the buildable neighbours of a cell.
static func _look(game: TerrainGame, s: Settlement, i: int, centre: Vector2i, seen: Dictionary, queue: Array,
		walls: Dictionary) -> void:
	var w := Config.COARSE_SIZE.x
	var x := i % w
	var y := i / w
	var partner := Walls.long_wall_partner(s, game.settlements)
	for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var p := Vector2i(x, y) + offset
		if not game.overview.has_cell(p) or Walls.over_halfway(Vector2(s.pos), partner, Vector2(p * Config.DETAIL)):
			continue
		var n := p.y * w + p.x
		if seen.has(n):
			continue
		var effort := 1.0
		var owner: Settlement = game.manager.at(p * Config.DETAIL)
		if owner == null:
			var ground: int = game.overview.tiles[n]
			if ground == TerrainData.ROAD:
				effort = 0.35  # houses string out along roads
			elif ground == TerrainData.RIVER or ground == TerrainData.BRIDGE:
				effort = 4.0
			elif ground != TerrainData.FARMLAND:
				effort = Townscape.ground_effort(ground, s.type)
				if effort < 0.0:
					continue
		elif owner == s:
			continue
		seen[n] = true
		var wobble := 1.0 + float(absi(hash(n)) % 100) / 250.0
		var score := (Vector2(p - centre).length() + 1.0) * effort * wobble
		if not walls.is_empty() and not walls.has(n):
			score += 100000.0  # beyond the wall only once inside is full
		_push(queue, score, n)

## Puts buildings on one hectare. The same hectare always comes out the same.
static func paint(game: TerrainGame, i: int) -> void:
	var w := Config.COARSE_SIZE.x
	var corner := Vector2i(i % w, i / w) * Config.DETAIL
	var under: int = game.overview.tiles[i]
	var wet := Townscape.DRAINED.has(under) or under == TerrainData.SHALLOW_WATER
	for dy in Config.DETAIL:
		for dx in Config.DETAIL:
			var p := corner + Vector2i(dx, dy)
			var ground := game.map.get_terrain(p)
			if wet and (Townscape.DRAINED.has(ground) or ground == TerrainData.SHALLOW_WATER
					or ground == TerrainData.DEEP_WATER):
				ground = TerrainData.GRASSLAND  # drained, or filled in
				game.map.set_terrain(p, ground)
			if (ground in SettlementBuilder.BUILDABLE or ground == TerrainData.FARMLAND) \
					and absi(hash(Vector3i(p.x, p.y, game.world_seed))) % 100 < 55:
				game.map.set_terrain(p, TerrainData.BUILDING)
	var here := game.overview.tiles[i]
	if here != TerrainData.ROAD and here != TerrainData.BRIDGE and here != TerrainData.RIVER:
		game.overview.tiles[i] = TerrainData.BUILDING

## Everything the smaller place had becomes the larger one's.
static func _absorb(game: TerrainGame, big: Settlement, small: Settlement) -> void:
	game.economy.market.flush()  # no half-finished week while places merge
	var people := small.population
	big.slack += small.cells.size() - (float(people) * big.born / big.born_people if big.born_people > 0 else 0.0)
	for p: Pop in small.pops.duplicate():
		game.manager.add_pop(big, p)
	small.pops.clear()
	small.recount()
	for i in small.cells:
		game.manager.claim(i, big)
	big.cells.append_array(small.cells)
	big.food += small.food
	big.construction_materials += small.construction_materials
	big.luxury_goods += small.luxury_goods
	big.farmland_hectares += small.farmland_hectares
	big.warehouses += small.warehouses
	big.granaries = mini(big.granaries + small.granaries, Config.GRANARIES_MOST)
	big.market_hall = big.market_hall or small.market_hall
	for kind: String in small.farm_animals:
		big.farm_animals[kind] += small.farm_animals[kind]
		small.farm_animals[kind] = 0
	for name: String in small.goods:
		big.goods[name] = big.goods.get(name, 0.0) + small.goods[name]
	for name: String in small.buildings:
		big.buildings[name] = big.buildings.get(name, 0) + small.buildings[name]
	small.food = 0.0
	small.construction_materials = 0
	small.luxury_goods = 0
	small.farmland_hectares = 0
	small.warehouses = 0
	small.granaries = 0
	small.market_hall = false
	small.goods = {}
	small.buildings = {}
	big.walled.append_array(small.walled)  # its wall stands on
	big.harbour = big.harbour or small.harbour
	small.walled = PackedInt32Array()
	small.harbour = false
	small.government.erase("allies")
	small.gone = true
	small.absorbed_by = big
	_cut_ties(game, big, small)

## Nobody can go on answering to, or plotting against, a place that has gone.
static func _cut_ties(game: TerrainGame, big: Settlement, small: Settlement) -> void:
	var number := game.settlements.find(small)
	small.suzerain = null
	small.overlord = null
	small.holder = null
	small.parent = null
	for s: Settlement in game.settlements:
		if s.gone:
			continue
		if s.suzerain == small:
			s.suzerain = null
		if s.overlord == small:
			s.overlord = null
		if s.holder == small:
			s.holder = null if s == big else big
		if s.parent == small:
			s.parent = null if s == big else big
		if (s.parent == null and s.status != Settlement.Status.CITY_STATE and s.status != Settlement.Status.INDEPENDENT) \
				or (s.holder == null and s.is_occupied()):
			s.status = Settlement.Status.CITY_STATE if s.type >= Config.CITY_STATE_TYPE else Settlement.Status.INDEPENDENT
			s.parent = null
			s.holder = null
		if s.government.get("allies", []).any(func(i: Variant) -> bool: return int(i) == number):
			s.government["allies"] = s.government.allies.filter(func(i: Variant) -> bool: return int(i) != number)
		if int(s.government.get("grudge", -1)) == number:
			s.government.erase("grudge")
		if int(s.government.get("aim", {}).get("target", -1)) == number:
			s.government.erase("aim")

# ---------- Saving ----------

## A settlement's growth, as plain data for the save file.
static func save(game: TerrainGame, s: Settlement) -> Dictionary:
	return {"grown": Array(s.cells.slice(s.born)), "slack": s.slack,
		"gone": game.settlements.find(s.absorbed_by) if s.gone else -1,
		"walled": Array(s.walled), "harbour": s.harbour, "defences": s.defences, "armoury": s.armoury, "ruined": Array(s.ruined),
		"cells": Array(s.cells) if not s.ruined.is_empty() else []}

## Puts saved growth back onto the world, repainting the new streets.
static func restore(game: TerrainGame, places: Array) -> void:
	var first := {}  # hectares already built when the world was made
	for s: Settlement in game.settlements:
		s.cells = s.cells.slice(0, s.born)
		for i in s.cells:
			first[i] = true
	var built := PackedInt32Array()
	for n in places.size():
		var s: Settlement = game.settlements[n]
		var d: Dictionary = places[n]
		var into := int(d.get("gone", -1))  # older saves have no growth
		s.gone = into >= 0
		s.absorbed_by = game.settlements[into] if s.gone else null
		s.slack = d.get("slack", 0.0)
		if d.has("walled"):  # older saves keep the new world's walls
			s.walled = PackedInt32Array(d.walled.map(func(c: Variant) -> int: return int(c)))
			s.harbour = d.harbour
		for cell: Variant in d.get("grown", []):
			var i := int(cell)
			s.cells.append(i)
			if not first.has(i):
				paint(game, i)
				built.append(i)
		s.defences = d.get("defences", s.defences)
		s.armoury = d.get("armoury", 0.0)
		s.ruined = PackedInt32Array(d.get("ruined", []).map(func(c: Variant) -> int: return int(c)))
		if not d.get("cells", []).is_empty():  # it has shrunk, so take the list as saved
			s.cells = PackedInt32Array(d.cells.map(func(c: Variant) -> int: return int(c)))
			for i in s.cells:
				if not first.has(i) and game.overview.tiles[i] != TerrainData.BUILDING:
					paint(game, i)
					built.append(i)
			for i in s.ruined:
				if i not in s.cells:
					_raze(game, i)
					built.append(i)
	game.manager.reclaim()
	game.renderer.built(built)
	game.hud.towns_changed()
	game.walls_changed()
	game.economy.market.find_neighbours()
	game.mark_zones_dirty()

## Adds a cell to a priority queue kept as a binary heap.
static func _push(heap: Array, score: float, cell: int) -> void:
	heap.append([score, cell])
	var i := heap.size() - 1
	while i > 0 and heap[(i - 1) / 2][0] > score:
		heap[i] = heap[(i - 1) / 2]
		i = (i - 1) / 2
	heap[i] = [score, cell]

## Takes the lowest-scoring cell off the priority queue.
static func _pop(heap: Array) -> int:
	var top: int = heap[0][1]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	var i := 0
	while i * 2 + 1 < heap.size():
		var child := i * 2 + 1
		if child + 1 < heap.size() and heap[child + 1][0] < heap[child][0]:
			child += 1
		if heap[child][0] >= last[0]:
			break
		heap[i] = heap[child]
		i = child
	heap[i] = last
	return top
