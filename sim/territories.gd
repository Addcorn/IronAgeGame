class_name Territories
extends RefCounted
## The land divided into areas, and areas gathered into regions. Each area
## grows out from a chief town, and its border settles where the going is
## hardest (mountains, rivers, marsh) or where one people gives way to another.
## Borders are redrawn when the peoples change. Armies and events can ask which
## area or region a tile is in.

const CELL := 4              ## zone cells to one territory cell, so about 800 m
const SPACING_KM := 11.0     ## chief towns are at least this far apart
const SEED_TYPE := 3         ## the smallest place an area grows from
const CULTURE_COST := 14.0   ## extra cost of crossing from one people to another
const RIVER_COST := 5.0      ## extra cost of crossing a river
const AREAS_A_REGION := 5    ## about how many areas make a region
## Region colours, chosen to be told apart at a glance.
const COLOURS := [Color("d0493f"), Color("3f77c9"), Color("6fae3d"), Color("e0b23a"),
	Color("8a55b8"), Color("2fa8a0"), Color("d9772f"), Color("cfcabd")]
const PIXEL := 4              ## coarse cells to one pixel of the map picture
const CHECK_EVERY := 13      ## weeks between looking for changed peoples
const CULTURE_REACH := 14    ## territory cells a village's people are felt over

## The running game.
var _game: TerrainGame
## Grid size.
var width := 0
## Grid height.
var height := 0
## Territory cell -> area number, or -1 at sea.
var cells := PackedInt32Array()
## Area number -> {seed, name, towns, culture, people, region, km2, middle}.
var areas: Array = []
## Region number -> {seed, name, areas, culture, people, middle}.
var regions: Array = []
## Town numbers the areas grow from. Kept, so areas keep their names.
var seeds: Array = []
## Cost of crossing each cell, or -1 for sea. Surveyed once.
var _going := PackedFloat32Array()
## 1 where a river runs through a cell.
var _river := PackedByteArray()
## What the borders were last drawn from.
var _drawn_from := 0
## Town number (as text) -> its area's name, fixed once given.
var named := {}
## Town number (as text) -> the real region its area lies in. Empty outside the
## scenario, where regions are gathered by the lie of the land.
var of_region := {}
## The real regions and areas of the scenario's world: see data/regions.json.
const REAL := "res://data/regions.json"
## Area names that are descriptions of my own for play, not old names; debug
## mode marks them.
const COINED := ["Athens Plain", "Chalkidian Plain", "Eretrian Plain", "Melas Gulf", "Actium Shore",
	"Oiniadai Marsh", "Abdera Coast", "Propontis Coast", "Messenian Gulf", "Limyra Coast", "Cnidian Peninsula",
	"Xanthos Vale", "Helos Plain", "Argive Plain", "Sardian Plain", "Mid Crete", "Geloan Plain", "Leontine Plain",
	"Messanian Strait", "Sicel Uplands", "Cumaean Coast", "Capuan Plain"]
## How far, in degrees, a chief town may be from the spot that names its area.
const NAME_REACH := 0.35
## Counts redraws, so pictures know when they are out of date.
var drawings := 0

## The world the ground was surveyed in.
var _world: WorldGenerator
## The background task spreading new borders, or -1.
var _task := -1
## What that task was given, and what it hands back.
var _job := {}

## Surveys the ground. "old" hands on its survey if the world is the same one,
## so roads and moved rivers since don't shift borders on reloading.
func _init(game: TerrainGame, old: Territories = null) -> void:
	_game = game
	_world = game.world
	if old != null and old._world == _world:
		width = old.width
		height = old.height
		_going = old._going
		_river = old._river
	else:
		_survey()

# ---------- Asking ----------

## The area number at a map tile, or -1.
func area_at(tile: Vector2i) -> int:
	var c := tile / (Config.DETAIL * Influence.CELL * CELL)
	if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
		return -1
	return cells[c.y * width + c.x]

## The area a settlement stands in, or -1.
func area_of(s: Settlement) -> int:
	return area_at(s.pos)

## The region a settlement stands in, or -1.
func region_of(s: Settlement) -> int:
	var a := area_of(s)
	return -1 if a < 0 else int(areas[a].region)

## The settlements standing in an area, largest first.
func towns_of(area: int) -> Array:
	return areas[area].towns

# ---------- Drawing the borders ----------

## Works out what each cell is like to cross.
func _survey() -> void:
	var zones := _game.influence
	var efforts := zones.ground_efforts()
	width = ceili(float(zones.width) / CELL)
	height = ceili(float(zones.height) / CELL)
	_going.resize(width * height)
	_river.resize(width * height)
	var w := Config.COARSE_SIZE.x
	var tiles := _game.overview.tiles
	for y in height:
		for x in width:
			var total := 0.0
			var dry := 0
			for dy in CELL:
				for dx in CELL:
					var zx := x * CELL + dx
					var zy := y * CELL + dy
					if zx < zones.width and zy < zones.height and efforts[zy * zones.width + zx] >= 0.0:
						total += efforts[zy * zones.width + zx]
						dry += 1
			var river := 0
			var side := CELL * Influence.CELL
			for n in side:  # a line each way finds any river crossing the cell
				for at: Vector2i in [Vector2i(n, side / 2), Vector2i(side / 2, n)]:
					var p := Vector2i(x, y) * side + at
					if p.x < w and p.y < Config.COARSE_SIZE.y and tiles[p.y * w + p.x] == TerrainData.RIVER:
						river = 1
			var c := y * width + x
			_going[c] = total / dry if dry > 0 else -1.0
			_river[c] = river
	for s: Settlement in _game.settlements:  # people stand on land, however narrow
		var c := _cell_of(s)
		if _going[c] < 0.0:
			_going[c] = 1.0

## The territory cell a settlement stands on.
func _cell_of(s: Settlement) -> int:
	var c := (s.pos / (Config.DETAIL * Influence.CELL * CELL)).clamp(Vector2i.ZERO, Vector2i(width - 1, height - 1))
	return c.y * width + c.x

## Everything the borders depend on, boiled down to one number.
func _state() -> int:
	var parts := []
	for s: Settlement in _game.settlements:
		if not s.gone and s.type >= Config.VILLAGE_TYPE:
			parts.append(s.main_culture())
	return hash(parts)

## The people living around each cell, as a number for each culture.
func _peoples() -> PackedInt32Array:
	var kinds := {}
	var culture := PackedInt32Array()
	var best := PackedFloat32Array()
	culture.resize(width * height)
	culture.fill(-1)
	best.resize(width * height)
	best.fill(INF)
	for s: Settlement in _game.settlements:
		if s.gone or s.type < Config.VILLAGE_TYPE:
			continue
		var kind: int = kinds.get_or_add(s.main_culture(), kinds.size())
		var reach := CULTURE_REACH + s.type * 3
		var at := _cell_of(s)
		var cx := at % width
		var cy := at / width
		for y in range(maxi(cy - reach, 0), mini(cy + reach + 1, height)):
			for x in range(maxi(cx - reach, 0), mini(cx + reach + 1, width)):
				var i := y * width + x
				var gap := Vector2(x - cx, y - cy).length() / reach
				if gap <= 1.0 and gap < best[i]:
					best[i] = gap
					culture[i] = kind
	return culture

## Chooses the chief towns: large ones first, well spread.
func _choose_seeds() -> void:
	if Scenario.active():
		_real_seeds()
		return
	var towns := _game.towns().filter(func(s: Settlement) -> bool: return s.type >= SEED_TYPE)
	towns.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	var chosen: Array[Settlement] = []
	for s: Settlement in towns:
		if chosen.all(func(o: Settlement) -> bool:
				return o.island != s.island or Household._km(Vector2(o.pos), Vector2(s.pos)) >= SPACING_KM):
			chosen.append(s)
			seeds.append(_game.settlements.find(s))

## Every named spot of data/regions.json as {name, region, tile}, or [].
func _spots() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REAL))
	var data: Dictionary = CustomMap.read(Scenario.info().get("map", "")).data
	if not parsed is Array or data.is_empty():
		return []
	var found := []
	for region: Dictionary in parsed:
		for area: Array in region.areas:
			var at := CustomMap.to_cell(data, [area[1], area[2]], Config.COARSE_SIZE)
			found.append({"name": area[0], "region": region.region,
				"tile": at * Config.DETAIL,
				"reach": NAME_REACH * 111.0 * CustomMap.cells_per_km(data, Config.COARSE_SIZE) * Config.DETAIL})
	return found

## The chief town of each real area: the largest place that stands nearer to
## its spot than to any other.
func _real_seeds() -> void:
	var spots := _spots()
	var best := {}  # spot number -> town number
	for n in _game.settlements.size():
		var town := _game.settlements[n]
		if town.gone or town.type < 1:
			continue
		var near := _nearest_spot(spots, Vector2(town.pos))
		if near < 0 or Vector2(town.pos).distance_to(spots[near].tile) > spots[near].reach:
			continue
		if not best.has(near) or _game.settlements[best[near]].population < town.population:
			best[near] = n
	for spot: int in best:
		seeds.append(best[spot])
		var title: String = spots[spot].name
		named[str(best[spot])] = title + " †" if Scenario.debug and title in COINED else title
		of_region[str(best[spot])] = spots[spot].region

## The number of the spot nearest a tile, or -1 with none.
func _nearest_spot(spots: Array, at: Vector2) -> int:
	var near := -1
	for i in spots.size():
		if near < 0 or at.distance_squared_to(spots[i].tile) < at.distance_squared_to(spots[near].tile):
			near = i
	return near

## Names an island area the spots did not reach after its own chief town, in the
## region of the nearest spot.
func _name_stray(seed_town: int) -> void:
	var key := str(seed_town)
	if not Scenario.active() or of_region.has(key):
		return
	var chief: Settlement = _game.settlements[seed_town]
	var spots := _spots()
	var near := _nearest_spot(spots, Vector2(chief.pos))
	if near >= 0:
		named[key] = chief.title
		of_region[key] = spots[near].region

## Spreads outward from the starting cells, cheapest first. "owner" is filled in.
func _grow(starts: Array, owner: PackedInt32Array, culture: PackedInt32Array) -> void:
	var cost := PackedFloat32Array()
	cost.resize(width * height)
	cost.fill(INF)
	var heap: Array[Vector2] = []  # (cost, cell)
	for start: Array in starts:
		cost[start[0]] = 0.0
		owner[start[0]] = start[1]
		_push(heap, Vector2(0.0, start[0]))
	while not heap.is_empty():
		var top := _pop(heap)
		var i := int(top.y)
		if top.x > cost[i] + 0.001:
			continue
		var x := i % width
		for j: int in [i - width, i + width, i - 1 if x > 0 else -1, i + 1 if x < width - 1 else -1]:
			if j < 0 or j >= cost.size() or _going[j] < 0.0:
				continue
			var step := _going[j]
			if _river[j] == 1 and _river[i] == 0:
				step += RIVER_COST
			if culture[i] >= 0 and culture[j] >= 0 and culture[i] != culture[j]:
				step += CULTURE_COST
			if cost[i] + step < cost[j]:
				cost[j] = cost[i] + step
				owner[j] = owner[i]
				_push(heap, Vector2(cost[j], j))

## Adds to a heap kept cheapest first.
static func _push(heap: Array[Vector2], item: Vector2) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var up := (i - 1) / 2
		if heap[up].x <= item.x:
			break
		heap[i] = heap[up]
		i = up
	heap[i] = item

## Takes the cheapest from a heap.
static func _pop(heap: Array[Vector2]) -> Vector2:
	var top := heap[0]
	var last: Vector2 = heap.pop_back()
	var size := heap.size()
	if size > 0:
		var i := 0
		while i * 2 + 1 < size:
			var child := i * 2 + 1
			if child + 1 < size and heap[child + 1].x < heap[child].x:
				child += 1
			if heap[child].x >= last.x:
				break
			heap[i] = heap[child]
			i = child
		heap[i] = last
	return top

## Draws every border afresh, all at once. Used when starting and loading.
func redraw() -> void:
	var _p := Profiler.fn("Territories.redraw")
	_drop_job()
	var began := Time.get_ticks_usec()
	var job := _prepare()
	_spread(job)
	_apply(job)
	_report("drawn in", Time.get_ticks_usec() - began)

## Takes from the game everything the spreading needs, so that it can run
## without touching anything the game is changing.
func _prepare() -> Dictionary:
	if seeds.is_empty():
		_choose_seeds()
	var starts := []
	for n in seeds.size():
		starts.append([_cell_of(_game.settlements[int(seeds[n])]), n])
	# The largest town or village in each cell, largest first: any of them
	# may turn out to be on an island no chief town can walk to.
	var by_cell := {}
	for n in _game.settlements.size():
		var s := _game.settlements[n]
		if not s.gone and s.type >= 1:
			var c := _cell_of(s)
			if not by_cell.has(c) or _game.settlements[by_cell[c]].population < s.population:
				by_cell[c] = n
	var found: Array = by_cell.keys()
	found.sort_custom(func(a: int, b: int) -> bool:
		return _game.settlements[by_cell[a]].population > _game.settlements[by_cell[b]].population)
	return {"state": _state(), "culture": _peoples(), "starts": starts,
		"islands": found.map(func(c: int) -> Array: return [c, by_cell[c]]),
		"tiles": _game.overview.tiles}

## Spreads the borders and measures each area. Safe to run on another thread:
## it reads only the surveyed ground and what "job" holds.
func _spread(job: Dictionary) -> void:
	var owner := PackedInt32Array()
	owner.resize(width * height)
	owner.fill(-1)
	var culture: PackedInt32Array = job.culture
	_grow(job.starts, owner, culture)
	_claim_islands(job, owner)
	job.cells = owner
	job.measures = _measure(owner, job.starts.size() + job.added.size(), job.tiles)

## Puts finished borders in place, then names the areas and gathers regions.
func _apply(job: Dictionary) -> void:
	seeds.append_array(job.added)
	for n: int in job.added:
		_name_stray(n)
	cells = job.cells
	_describe_areas(job.measures)
	_gather_regions()
	_drawn_from = job.state
	drawings += 1

## Logs a finished redraw and how long the game had to stop for it.
func _report(how: String, usec: int) -> void:
	GameLog.write("TIME", "%d areas in %d regions %s %.0f ms" % [
		areas.size(), regions.size(), how, usec / 1000.0])

## Puts in place borders spread in the background, once they are ready.
## Call every frame. Returns true on the frame the borders change.
func poll() -> bool:
	var _p := Profiler.fn("Territories.poll")
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return false
	settle()
	return true

## Waits for any borders being spread in the background and puts them in place.
func settle() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var began := Time.get_ticks_usec()
	_apply(_job)
	_job = {}
	_report("put in place in", Time.get_ticks_usec() - began)

## Throws away any borders being spread in the background.
func _drop_job() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_job = {}

## Never leaves a background task behind.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)

## Land no chief town can walk to: an island with a town of its own gets an
## area, and a bare one joins whichever area is nearest over the water.
func _claim_islands(job: Dictionary, owner: PackedInt32Array) -> void:
	var culture: PackedInt32Array = job.culture
	var added := []
	for entry: Array in job.islands:
		var c: int = entry[0]
		if owner[c] >= 0 or _going[c] < 0.0:
			continue
		added.append(entry[1])
		_grow([[c, job.starts.size() + added.size() - 1]], owner, culture)
	job.added = added
	# Whatever is left takes after its neighbours, spreading over the sea.
	var queue: Array[int] = []
	var near := owner.duplicate()
	for i in near.size():
		if near[i] >= 0:
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % width
		for j: int in [i - width, i + width, i - 1 if x > 0 else -1, i + 1 if x < width - 1 else -1]:
			if j >= 0 and j < near.size() and near[j] < 0:
				near[j] = near[i]
				queue.append(j)
				if _going[j] >= 0.0:
					owner[j] = near[i]

## Each area's size, middle and kinds of ground.
func _measure(owner: PackedInt32Array, count: int, tiles: PackedByteArray) -> Array:
	var out := []
	var w := Config.COARSE_SIZE.x
	var side := CELL * Influence.CELL
	var hectares := pow(side * Config.DETAIL * Config.TILE_METRES / 1000.0, 2)
	for n in count:
		out.append({"km2": 0.0, "middle": Vector2.ZERO, "ground": {}, "cells": 0})
	for i in owner.size():
		var a := owner[i]
		if a < 0:
			continue
		var area: Dictionary = out[a]
		var p := Vector2i(i % width, i / width) * side + Vector2i(side, side) / 2
		area.km2 += hectares
		area.cells += 1
		area.middle += Vector2(p * Config.DETAIL)
		var tile: int = tiles[mini(p.y, Config.COARSE_SIZE.y - 1) * w + mini(p.x, w - 1)]
		area.ground[tile] = int(area.ground.get(tile, 0)) + 1
	return out

## Names each area and counts who lives there.
func _describe_areas(measures: Array) -> void:
	areas = []
	for n in seeds.size():
		var area: Dictionary = measures[n]
		area.merge({"seed": int(seeds[n]), "towns": [], "people": 0, "cultures": {}, "region": -1})
		areas.append(area)
	recount()
	for area: Dictionary in areas:
		area.middle /= maxi(area.cells, 1)
		area.culture = _largest(area.cultures)
		var chief: Settlement = _game.settlements[area.seed]
		area.name = named.get_or_add(str(area.seed), "%s %s" % [chief.title, _lie_of(area, chief)])

## Counts who lives where now. Borders are left alone.
func recount() -> void:
	var _p := Profiler.fn("Territories.recount")
	for entry: Dictionary in areas + regions:
		entry.towns = []
		entry.people = 0
		entry.cultures = {}
	for s: Settlement in _game.settlements:
		var a := -1 if s.gone else area_of(s)
		if a < 0:
			continue
		var culture := s.main_culture()
		var into := [areas[a]]
		if areas[a].region >= 0:
			into.append(regions[areas[a].region])
		for entry: Dictionary in into:
			entry.towns.append(s)
			entry.people += s.population
			entry.cultures[culture] = int(entry.cultures.get(culture, 0)) + s.population
	for entry: Dictionary in areas + regions:
		entry.towns.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
		entry.culture = _largest(entry.cultures)

## The word for an area's kind of country.
func _lie_of(area: Dictionary, chief: Settlement) -> String:
	var count := func(kinds: Array) -> float:
		var total := 0
		for kind: int in kinds:
			total += int(area.ground.get(kind, 0))
		return float(total) / maxi(area.cells, 1)
	if count.call([TerrainData.HILLS, TerrainData.ROCK, TerrainData.SNOW_PEAK, TerrainData.WOODED_HILLS,
			TerrainData.MOUNTAIN_PASTURE, TerrainData.CLIFF]) > 0.3:
		return "Hills"
	if count.call([TerrainData.DENSE_FOREST, TerrainData.TAIGA, TerrainData.RAINFOREST]) > 0.35:
		return "Woods"
	if count.call([TerrainData.SWAMP, TerrainData.BOG_WATER, TerrainData.SALT_MARSH]) > 0.15:
		return "Fens"
	if count.call([TerrainData.DESERT]) > 0.3:
		return "Waste"
	if chief.coastal:
		return "Coast"
	return "Plain" if count.call([TerrainData.PLAINS, TerrainData.GRASSLAND, TerrainData.FARMLAND]) > 0.5 else "Country"

## The key holding the largest number, or "".
static func _largest(totals: Dictionary) -> String:
	var best := ""
	for key: String in totals:
		if best == "" or totals[key] > totals[best]:
			best = key
	return best

## How hard the border is between each pair of areas that touch.
func _borders() -> Dictionary:
	var sums := {}  # Vector2i(a, b) -> [total, count]
	for i in cells.size():
		var a := cells[i]
		if a < 0:
			continue
		for j: int in [i + width, i + 1 if i % width < width - 1 else -1]:
			if j < 0 or j >= cells.size() or cells[j] < 0 or cells[j] == a:
				continue
			var key := Vector2i(mini(a, cells[j]), maxi(a, cells[j]))
			var sum: Array = sums.get_or_add(key, [0.0, 0])
			sum[0] += _going[i] + _going[j] + (RIVER_COST if _river[i] + _river[j] > 0 else 0.0)
			sum[1] += 1
	var out := {}
	for key: Vector2i in sums:
		var hard: float = sums[key][0] / sums[key][1]
		if areas[key.x].culture != areas[key.y].culture:
			hard += CULTURE_COST
		out[key] = hard
	return out

## Joins areas into regions across the easiest borders between like peoples.
func _gather_regions() -> void:
	if not of_region.is_empty():
		_real_regions()
		return
	var links := {}  # area -> [[neighbour, hardness]]
	var borders := _borders()
	for key: Vector2i in borders:
		links.get_or_add(key.x, []).append([key.y, borders[key]])
		links.get_or_add(key.y, []).append([key.x, borders[key]])
	var order := range(areas.size())
	order.sort_custom(func(a: int, b: int) -> bool: return areas[a].people > areas[b].people)
	var wanted := maxi(ceili(float(areas.size()) / AREAS_A_REGION), 1)
	# The most peopled area first, then whichever lies farthest from those chosen.
	var starts: Array[int] = []
	if not order.is_empty():
		starts.append(order[0])
	while starts.size() < wanted:
		var best := -1
		var far := 0.0
		for a: int in order:
			var gap := INF
			for o in starts:
				gap = minf(gap, Household._km(areas[o].middle, areas[a].middle))
			if gap > far:
				far = gap
				best = a
		if best < 0:
			break
		starts.append(best)
	var cost := {}
	var owner := {}
	regions = []
	var queue := {}  # area -> cost so far; small enough to scan
	for a in starts:
		_found_region(a, owner)
		cost[a] = 0.0
		queue[a] = 0.0
	while owner.size() < areas.size() or not queue.is_empty():
		if queue.is_empty():  # cut off from every region: it starts its own
			for a: int in order:
				if not owner.has(a):
					_found_region(a, owner)
					cost[a] = 0.0
					queue[a] = 0.0
					break
		var best := -1
		for a: int in queue:
			if best < 0 or queue[a] < queue[best]:
				best = a
		queue.erase(best)
		for link: Array in links.get(best, []):
			# Distance counts, so regions stay compact; hard borders count for more.
			var next: float = cost[best] + Household._km(areas[best].middle, areas[link[0]].middle) * (1.0 + link[1] / 8.0)
			if next < cost.get(link[0], INF):
				cost[link[0]] = next
				owner[link[0]] = owner[best]
				queue[link[0]] = next
	for a in areas.size():
		var region: Dictionary = regions[owner[a]]
		areas[a].region = owner[a]
		region.areas.append(a)
		region.km2 += areas[a].km2
		region.middle += areas[a].middle * areas[a].km2
	for region: Dictionary in regions:
		region.middle /= maxf(region.km2, 0.001)
	recount()

## Gathers areas into the real regions they lie in.
func _real_regions() -> void:
	regions = []
	var numbers := {}
	for a in areas.size():
		var title: String = of_region.get(str(areas[a].seed), areas[a].name)
		if not numbers.has(title):
			numbers[title] = regions.size()
			regions.append({"seed": areas[a].seed, "name": title, "areas": [], "towns": [], "people": 0,
				"km2": 0.0, "cultures": {}, "middle": Vector2.ZERO, "culture": ""})
		var region: Dictionary = regions[numbers[title]]
		areas[a].region = numbers[title]
		region.areas.append(a)
		region.km2 += areas[a].km2
		region.middle += areas[a].middle * areas[a].km2
	for region: Dictionary in regions:
		region.middle /= maxf(region.km2, 0.001)
	recount()

## Starts a region at one area, named after its chief town.
func _found_region(area: int, owner: Dictionary) -> void:
	owner[area] = regions.size()
	var chief: Settlement = _game.settlements[areas[area].seed]
	regions.append({"seed": areas[area].seed, "name": "Region of " + chief.title, "areas": [],
		"towns": [], "people": 0, "km2": 0.0, "cultures": {}, "middle": Vector2.ZERO, "culture": ""})

# ---------- The week, and saving ----------

## Call once a week: now and then the borders follow the peoples. The new
## borders are spread in the background; poll() puts them in place.
func week(week_number: int) -> void:
	var _p := Profiler.fn("Territories.week")
	if week_number % CHECK_EVERY != 0:
		return
	settle()  # in case nothing has polled since the last time
	if _state() != _drawn_from:
		_job = _prepare()
		_task = WorkerThreadPool.add_task(_spread.bind(_job), false, "Region borders")

## As plain data for saving.
func to_data() -> Dictionary:
	return {"seeds": seeds, "named": named, "regions": of_region}

## Restores what was saved.
func from_data(data: Dictionary) -> void:
	seeds = data.get("seeds", []).map(func(n: Variant) -> int: return int(n))
	named = data.get("named", {})
	of_region = data.get("regions", {})
	redraw()

# ---------- The map picture ----------

## The map of regions and areas over a dim picture of the land.
func paint(land: Image) -> Image:
	var _p := Profiler.fn("Territories.paint")
	var size := Config.COARSE_SIZE
	var half := size / PIXEL
	var side := CELL * Influence.CELL
	var wobble := FastNoiseLite.new()  # so borders don't run in straight steps
	wobble.frequency = 0.06
	var colours := PackedColorArray()
	for a in areas.size():
		var r: int = areas[a].region
		var shade: float = [0.0, 0.16, -0.14, 0.08, -0.07, 0.24, -0.2][a % 7]
		var c: Color = COLOURS[r % COLOURS.size()]
		colours.append(c.lightened(shade) if shade > 0.0 else c.darkened(-shade))
	# Both passes go row by row across the processor's cores.
	var parts := Parallel.rows(half.y, func(first: int, end: int) -> PackedByteArray:
		var found := PackedInt32Array()
		found.resize((end - first) * half.x)
		for y in range(first, end):
			for x in half.x:
				var p := Vector2(x * PIXEL, y * PIXEL)
				var q := p + Vector2(wobble.get_noise_2dv(p), wobble.get_noise_2dv(p + Vector2(977, 331))) * side
				var c := Vector2i(q / side).clamp(Vector2i.ZERO, Vector2i(width - 1, height - 1))
				var here := cells[c.y * width + c.x]
				found[(y - first) * half.x + x] = here if here >= 0 \
					else cells[mini(y * PIXEL / side, height - 1) * width + mini(x * PIXEL / side, width - 1)]
		return found.to_byte_array())
	var joined := PackedByteArray()
	for part: PackedByteArray in parts:
		joined.append_array(part)
	var small := joined.to_int32_array()  # area under each pixel
	var base := land.duplicate() as Image
	base.resize(half.x, half.y, Image.INTERPOLATE_NEAREST)
	base.convert(Image.FORMAT_RGB8)
	var under := base.get_data()
	var tiles := _game.overview.tiles
	parts = Parallel.rows(half.y, func(first: int, end: int) -> PackedByteArray:
		var data := under.slice(first * half.x * 3, end * half.x * 3)
		for y in range(first, end):
			for x in half.x:
				var a := small[y * half.x + x]
				if a < 0 or tiles[y * PIXEL * size.x + x * PIXEL] <= TerrainData.SHALLOW_WATER:
					continue
				# 2: a region's border, thick and dark. 1: an area's, thin.
				var edge := 0
				for step: Array in [[1, 0], [0, 1], [-1, 0], [0, -1]]:
					var nx: int = x + step[0]
					var ny: int = y + step[1]
					if nx < 0 or ny < 0 or nx >= half.x or ny >= half.y:
						continue
					var b := small[ny * half.x + nx]
					if b < 0 or b == a:
						continue
					if areas[a].region != areas[b].region:
						edge = 2
					elif edge == 0 and step[0] + step[1] == 1:
						edge = 1
				var i := (y - first) * half.x + x
				var c := colours[a]
				if edge == 2:
					c = Color(0.08, 0.05, 0.03)
				elif edge == 1:
					c = c.darkened(0.45)
				else:
					c = Color8(data[i * 3], data[i * 3 + 1], data[i * 3 + 2]).lerp(c, 0.68)
				data[i * 3] = c.r8
				data[i * 3 + 1] = c.g8
				data[i * 3 + 2] = c.b8
		return data)
	var bytes := PackedByteArray()
	for part: PackedByteArray in parts:
		bytes.append_array(part)
	return Image.create_from_data(half.x, half.y, false, Image.FORMAT_RGB8, bytes)
