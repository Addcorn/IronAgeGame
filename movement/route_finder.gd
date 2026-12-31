class_name RouteFinder
extends RefCounted
## Works out merchants' routes, on a thread of its own so that a long search
## never holds up a frame. The thread is given its own sea and land maps, made
## from a copy of the world, and plain facts about each end of a journey; it
## never touches the game's objects. Ask with "ask", collect with "take", and
## call "stop" before letting go of it.

var _overview: GridMap2D            ## the thread's own copy of the world
var _terrains: Array[TerrainType]   ## what each kind of ground costs; only read
var _thread := Thread.new()         ## the thread doing the searching
var _lock := Mutex.new()            ## guards the three below
var _wake := Semaphore.new()        ## posted once for each job, and to stop
var _jobs: Array = []               ## [key, ends] still to be searched
var _done: Array = []               ## [key, way] not yet collected
var _quit := false                  ## told to stop

## The road or sea lane for merchants: {by, km, days, path}, or {} if there is
## none. "ends" is [from tile, from island, from coastal, to tile, to island,
## to coastal]. Carts follow the land; ships the sea.
static func work_out(lanes: SeaLanes, land: LandLanes, ends: Array) -> Dictionary:
	var travel := Household.between(lanes, ends[0], ends[1], ends[2], ends[3], ends[4], ends[5])
	if travel.days < 0.0:
		return {}
	var by := "ship" if travel.by == "ship" else "cart"
	var path: Array = travel.path.map(func(p: Variant) -> Array: return [p.x, p.y])
	if by == "cart":
		var road := War.way_over(land, lanes, Vector2(ends[0]), Vector2(ends[3]))
		path = [] if road.is_empty() else road.path.map(func(p: Vector2) -> Array: return [p.x, p.y])
	if path.size() < 2:
		return {}
	var km := 0.0
	for i in path.size() - 1:
		km += Household._km(Vector2(path[i][0], path[i][1]), Vector2(path[i + 1][0], path[i + 1][1]))
	var days: float = km / Config.BOAT_KM_PER_DAY + Config.HARBOUR_DAYS if by == "ship" else km / Config.CART_KM_PER_DAY
	return {"by": by, "km": km, "days": maxf(days, 0.25), "path": path}

## Copies the world and starts the thread.
func start(overview: GridMap2D, terrains: Array[TerrainType]) -> void:
	_overview = GridMap2D.new(Vector2i.ZERO)
	_overview.size = overview.size
	_overview.tiles = overview.tiles.duplicate()
	_terrains = terrains
	_thread.start(_search, Thread.PRIORITY_LOW)

## Puts a journey in the queue.
func ask(key: String, ends: Array) -> void:
	_lock.lock()
	_jobs.append([key, ends])
	_lock.unlock()
	_wake.post()

## The routes found since last asked: [[key, way], ...].
func take() -> Array:
	_lock.lock()
	var found := _done
	_done = []
	_lock.unlock()
	return found

## Ends the thread, leaving whatever is still queued, and waits for it.
func stop() -> void:
	if not _thread.is_started():
		return
	_lock.lock()
	_quit = true
	_lock.unlock()
	_wake.post()
	_thread.wait_to_finish()

## Whether the thread has been told to stop.
func _stopping() -> bool:
	_lock.lock()
	var told := _quit
	_lock.unlock()
	return told

## The thread: makes its maps, then takes jobs one at a time until stopped.
func _search() -> void:
	var lanes := SeaLanes.new(_overview)
	if _stopping():
		return
	var land := LandLanes.new(_overview, _terrains)
	while true:
		_wake.wait()
		_lock.lock()
		var job: Array = [] if _quit or _jobs.is_empty() else _jobs.pop_front()
		var told := _quit
		_lock.unlock()
		if told:
			return
		if job.is_empty():
			continue
		var way := work_out(lanes, land, job[1])
		_lock.lock()
		_done.append([job[0], way])
		_lock.unlock()
