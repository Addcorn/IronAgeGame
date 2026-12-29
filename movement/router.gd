class_name Router
extends RefCounted
## Finds the way the way people do: from place to place. Each settlement is
## linked to its neighbours, a long trip is first a chain of settlements, and
## only the leg just ahead is worked out tile by tile. Legs are remembered, so
## the next traveller between the same two places (either way) gets them free.
## Planning happens on other threads, so the game doesn't stop for it.

const LINKS := 8          ## neighbours each settlement is linked to
const SHORT := 240        ## tiles: closer than this, walk straight there
const SPACING := 200      ## tiles at least between the places a trip goes by
const CORNER := 120       ## tiles each side of a join that are planned afresh
const AHEAD := 200        ## plan the next leg when fewer steps than this remain
## Extra tiles searched round a leg, widened each time no path is found.
const LEG_MARGINS := [96, 200, 600]
## Extra tiles searched when smoothing a corner.
const CORNER_MARGINS := [24]
const REMEMBERED := 5000  ## paths kept before the oldest are forgotten

## One stretch of path being worked out on another thread.
class Job:
	## Worker thread task number, or -1 if not started.
	var task := -1
	## Tile to start from.
	var from: Vector2i
	## Tile to reach.
	var to: Vector2i
	## Search margins to try in turn.
	var margins: Array
	## The path found.
	var result: Array[Vector2i] = []

var planned := 0          ## paths worked out
var reused := 0           ## times a remembered one served instead

## The running game.
var _game: TerrainGame
## The settlements used as landmarks.
var _places: Array[Settlement]
var _links: Array = []    ## for each place, the places it leads to
var _blocked := {}        ## links that turned out to have no way through
var _detour := {}         ## link -> how much longer its leg is than it looks
var _paths := {}          ## Vector4i(from, to) -> tiles, both ends included
var _jobs := {}           ## Vector4i -> Job, waiting or running
## Legs waiting to be planned.
var _queue: Array[Vector4i] = []
## Legs being planned now.
var _running: Array[Vector4i] = []
## How many legs may be planned at once.
var _workers := maxi(OS.get_processor_count() - 2, 1)

## Links every settlement to its neighbours.
func _init(game: TerrainGame) -> void:
	_game = game
	_places = game.settlements
	_build_links()

# ---------- Trips ----------

## Starts a trip between two tiles.
func journey(from: Vector2i, to: Vector2i) -> Journey:
	var trip := Journey.new()
	trip.target = to
	trip.end = from
	if from == to:
		return trip
	var ground := _game.map.get_terrain(to)
	if not _game.is_sea(to) and not _game.terrains[ground].passable:
		trip.failed = true
		return trip
	var here := _game.island_at(from)
	var there := _game.island_at(to)
	if _game.is_sea(from) or ground == TerrainData.DEEP_WATER or (here > 0 and there > 0 and here != there):
		_go_by_sea(trip, from, to)
	else:
		trip.stages = walk(from, to)
	feed(trip)
	return trip

## Adds planned steps to a trip that is running short of them.
func feed(trip: Journey) -> void:
	while not trip.failed and not trip.stages.is_empty() and trip.steps.size() < AHEAD:
		var stage := trip.stages[0]
		if not stage.sea.is_empty():
			_append(trip, stage.sea)
			trip.stages.pop_front()
			continue
		var leg = _path(stage.from, stage.to, LEG_MARGINS)
		if leg == null:
			return  # still being worked out
		if leg.is_empty():
			_give_up_on(trip, stage)
			continue
		if not _join(trip, leg):
			return
		trip.stages.pop_front()

## Forgets every remembered path. Needed if roads, bridges or borders change.
func forget() -> void:
	_paths.clear()
	_blocked.clear()
	_detour.clear()

# ---------- The stages of a trip ----------

## Walking, as a list of legs from place to place.
func walk(from: Vector2i, to: Vector2i) -> Array[Journey.Stage]:
	var points: Array[Vector2i] = [from]
	if _manhattan(from, to) > SHORT:
		var first := _gate(from, to)
		var last := _gate(to, from)
		if first >= 0 and last >= 0 and first != last:
			for i in _chain(first, last):
				if _manhattan(points.back(), _places[i].pos) > SPACING and _manhattan(_places[i].pos, to) > SPACING:
					points.append(_places[i].pos)
	if points.back() != to:
		points.append(to)
	var stages: Array[Journey.Stage] = []
	for i in points.size() - 1:
		stages.append(Journey.Stage.new(points[i], points[i + 1], to))
	return stages

## Fills in a trip that needs a boat.
func _go_by_sea(trip: Journey, from: Vector2i, to: Vector2i) -> void:
	var crossing := Voyage.plan(_game, from, to)
	if crossing.is_empty():
		trip.failed = true
		return
	trip.stages.clear()
	if crossing.board != from:
		trip.stages.append_array(walk(from, crossing.board))
	var boat := Journey.Stage.new(crossing.board, crossing.land, crossing.land)
	boat.sea = crossing.tiles
	if not boat.sea.is_empty():
		trip.stages.append(boat)
	if crossing.land != to:
		trip.stages.append_array(walk(crossing.land, to))

## A leg had no way through: try another chain, or the sea, or admit defeat.
func _give_up_on(trip: Journey, stage: Journey.Stage) -> void:
	var a := _place_at(stage.from)
	var b := _place_at(stage.to)
	var rest: Array[Journey.Stage] = []  # the stretches after this one
	for s in trip.stages:
		if s.goal != stage.goal:
			rest.append(s)
	if a >= 0 and b >= 0 and b in _links[a]:
		_blocked[_link(a, b)] = true
		trip.stages = walk(stage.from, stage.goal)
		trip.stages.append_array(rest)
	elif stage.from != trip.end or stage.to != stage.goal:
		var direct := Journey.Stage.new(trip.end, stage.goal, stage.goal)
		trip.stages = [direct]
		trip.stages.append_array(rest)
	elif _game.is_sea(trip.target) and rest.is_empty():
		_go_by_sea(trip, trip.end, trip.target)
	else:
		trip.failed = true
		trip.stages.clear()

## Adds a leg to the steps, replanning round the join so travellers pass by a
## town instead of going in and out again. False if that is still being planned.
func _join(trip: Journey, leg: Array[Vector2i]) -> bool:
	var stage := trip.stages[0]
	var after := mini(CORNER, leg.size() - 1)
	if after > 1 and leg[0] == trip.end and trip.steps.size() > 1:
		# The same tile every time this is tried, or each step the traveller
		# took while waiting would start another search.
		if stage.corner.x < 0:
			stage.corner = trip.steps[mini(CORNER, trip.steps.size()) - 1]
		var at := trip.steps.find(stage.corner)
		if at > 0:  # not walked past yet
			var corner = _path(stage.corner, leg[after], CORNER_MARGINS)
			if corner == null:
				return false
			var old: Array[Vector2i] = trip.steps.slice(0, at)
			old.reverse()
			old.append_array(leg.slice(1, after + 1))
			if not corner.is_empty() and _effort(corner.slice(1)) < _effort(old):
				trip.steps = trip.steps.slice(at)
				var onward: Array[Vector2i] = corner.slice(1)
				onward.append_array(leg.slice(after + 1))
				_append(trip, onward)
				trip.end = leg.back()
				return true
	_append(trip, leg.slice(1))
	return true

## Adds planned tiles to the end of a trip.
func _append(trip: Journey, tiles: Array[Vector2i]) -> void:
	if tiles.is_empty():
		return
	var ahead := tiles.duplicate()
	ahead.reverse()
	ahead.append_array(trip.steps)
	trip.steps = ahead
	trip.end = tiles.back()

## Total movement cost of a path.
func _effort(tiles: Array[Vector2i]) -> float:
	var total := 0.0
	for p in tiles:
		total += _game.terrains[_game.map.get_terrain(p)].move_cost
	return total

# ---------- The network of places ----------

## Builds the network of links between settlements.
func _build_links() -> void:
	var count := _places.size()
	for i in count:
		_links.append([])
	var group := range(count)  # which places are already connected
	var by_island := {}
	for i in count:
		if not by_island.has(_places[i].island):
			by_island[_places[i].island] = []
		by_island[_places[i].island].append(i)
	for island: Array in by_island.values():
		for i: int in island:
			var near := island.duplicate()
			near.erase(i)
			near.sort_custom(func(a: int, b: int) -> bool:
				return _apart(i, a) < _apart(i, b))
			for j: int in near.slice(0, LINKS):
				_connect(i, j, group)
		# Join any clusters left on their own, by their closest pair.
		while true:
			var best := Vector2i(-1, -1)
			var shortest := INF
			var main := _root(group, island[0])
			for i: int in island:
				if _root(group, i) != main:
					continue
				for j: int in island:
					if _root(group, j) != main and _apart(i, j) < shortest:
						shortest = _apart(i, j)
						best = Vector2i(i, j)
			if best.x < 0:
				break
			_connect(best.x, best.y, group)

## Links two places and notes that they are now connected.
func _connect(i: int, j: int, group: Array) -> void:
	if j not in _links[i]:
		_links[i].append(j)
		_links[j].append(i)
	group[_root(group, i)] = _root(group, j)

## The representative of the connected group a place is in.
func _root(group: Array, i: int) -> int:
	while group[i] != i:
		group[i] = group[group[i]]
		i = group[i]
	return i

## Straight-line distance between two places.
func _apart(a: int, b: int) -> float:
	return Vector2(_places[a].pos - _places[b].pos).length()

## Distance counted along the grid.
func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

## A key for the link between two places, the same either way round.
func _link(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))

## Number of the settlement founded on this tile, or -1.
func _place_at(tile: Vector2i) -> int:
	for i in _places.size():
		if _places[i].pos == tile:
			return i
	return -1

## The place to join the network at: near "from", and on the way to "towards".
func _gate(from: Vector2i, towards: Vector2i) -> int:
	var island := _game.island_at(from)
	var near: Array = []  # [distance, place]
	for i in _places.size():
		if island == 0 or _places[i].island == island:
			near.append([Vector2(_places[i].pos - from).length(), i])
	near.sort()
	var best := -1
	var shortest := INF
	for entry: Array in near.slice(0, 4):
		var length: float = entry[0] + Vector2(towards - _places[entry[1]].pos).length()
		if length < shortest:
			shortest = length
			best = entry[1]
	return best

## The shortest run of places from one to another (A*), or empty.
func _chain(first: int, last: int) -> Array[int]:
	var came := {first: -1}
	var cost := {first: 0.0}
	var open := {first: _apart(first, last)}
	while not open.is_empty():
		var at := -1
		var lowest := INF
		for i: int in open:
			if open[i] < lowest:
				lowest = open[i]
				at = i
		if at == last:
			var chain: Array[int] = []
			while at >= 0:
				chain.append(at)
				at = came[at]
			chain.reverse()
			return chain
		open.erase(at)
		for next: int in _links[at]:
			var link := _link(at, next)
			if _blocked.has(link):
				continue
			var total: float = cost[at] + _apart(at, next) * _detour.get(link, 1.0)
			if total < cost.get(next, INF):
				cost[next] = total
				came[next] = at
				open[next] = total + _apart(next, last)
	return [] as Array[int]

# ---------- Remembered paths, planned on other threads ----------

## The tiles from one point to another: an Array (empty if there is no way),
## or null while it is being worked out.
func _path(from: Vector2i, to: Vector2i, margins: Array) -> Variant:
	var backwards := to < from
	var key := Vector4i(to.x, to.y, from.x, from.y) if backwards else Vector4i(from.x, from.y, to.x, to.y)
	if _paths.has(key):
		reused += 1
		var found: Array[Vector2i] = _paths[key]
		if backwards:
			found = found.duplicate()
			found.reverse()
		return found
	if not _jobs.has(key):
		var job := Job.new()
		job.from = Vector2i(key.x, key.y)
		job.to = Vector2i(key.z, key.w)
		job.margins = margins
		_jobs[key] = job
		_queue.append(key)
		_start_jobs()
	return null

## Starts queued legs while there are free workers.
func _start_jobs() -> void:
	while _running.size() < _workers and not _queue.is_empty():
		var key: Vector4i = _queue.pop_front()
		var job: Job = _jobs[key]
		var finder := _game.pathfinder
		job.task = WorkerThreadPool.add_task(func() -> void:
			job.result = finder.find_path(job.from, job.to, job.margins))
		_running.append(key)

## Call every frame: collects finished paths and starts waiting ones.
func update() -> void:
	for i in range(_running.size() - 1, -1, -1):
		var key := _running[i]
		var job: Job = _jobs[key]
		if not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		planned += 1
		_paths[key] = job.result
		var a := _place_at(job.from)
		var b := _place_at(job.to)
		if a >= 0 and b >= 0 and not job.result.is_empty():
			_detour[_link(a, b)] = maxf(float(job.result.size()) / maxi(_manhattan(job.from, job.to), 1), 1.0)
		_jobs.erase(key)
		_running.remove_at(i)
	while _paths.size() > REMEMBERED:
		_paths.erase(_paths.keys()[0])
	_start_jobs()

## Waits for any threads still planning. Call before leaving the game.
func finish() -> void:
	for key in _running:
		WorkerThreadPool.wait_for_task_completion(_jobs[key].task)
	_running.clear()
	_queue.clear()
	_jobs.clear()
