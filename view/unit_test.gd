class_name UnitTest
extends GameTest
## Sends more and more units between settlements and measures what it costs.
## It runs in three parts:
##   1. Waves of 1 to 100 units, set off one by one from all over the world,
##      each planning its own route (and a new one when it arrives).
##   2. 20 units given orders in the same instant.
##   3. Crowds of 500 and 2000 units following routes already planned, to see
##      what moving and drawing cost on their own.
## The player's own unit is left alone and time stays paused. Esc stops it.

## Units in each wave.
const WAVES := [1, 5, 10, 25, 50, 100]
## Sizes of the big crowds.
const CROWDS := [500, 2000]
## Units ordered off at the same moment.
const BURST := 20
const HOLD := 8.0          ## seconds measured once a wave is all out
## Camera zoom for the close view.
const CLOSE_ZOOM := 0.5
const SHORT_KM := 20.0     ## some trips are short, so units arrive and set off again

## One test unit.
class Walker:
	## Tile it is on.
	var pos: Vector2i
	## Settlement it started from.
	var home: Settlement
	## The trip it is walking.
	var journey: Journey
	## When its trip was ordered, until it sets off.
	var asked := 0
	## Straight-line length of the trip in km.
	var km := 0.0
	## Seconds counted towards its next step.
	var timer := 0.0
	## Set while it is on a boat.
	var afloat := false

## Random numbers for the trips.
var _rng := RandomNumberGenerator.new()
## Every test unit.
var _units: Array[Walker] = []
var _waiting: Array[Walker] = []  ## wanting a trip; one is ordered each frame
## Layer the units are drawn on.
var _layer := Node2D.new()
## Places units mostly start from.
var _towns: Array[Settlement] = []
## Which part of the test is running.
var _phase := 0
var _phases: Array = []      ## [name, kind, number of units]
## Seconds spent on it.
var _clock := 0.0
## Seconds waited since everything was done.
var _hold := 0.0
## Time until the next unit sets off.
var _next_spawn := 0.0
## Time of the previous frame.
var _last := 0
## Frame times gathered.
var _frames := PackedFloat32Array()
var _quiet := PackedFloat32Array()  ## frames in which no route was planned
## Time spent moving units.
var _move_ms := 0.0
## Frames that time covers.
var _move_count := 0
var _routes := PackedFloat32Array() ## main thread time of each order this phase
var _waits := PackedFloat32Array()  ## order to setting off, this phase
var _all_routes: Array = []         ## [km, wait ms, went by sea]
## When the burst was ordered.
var _burst_start := 0
var _burst_wait := 0.0             ## until all ordered at once were moving
## Set when a trip was planned this frame.
var _planned_this_frame := false
## Trips with no route.
var _failed := 0
## Trips finished.
var _arrived := 0
## Result rows.
var _rows := PackedStringArray()
## Time taken to order the burst.
var _burst_ms := 0.0

## Sets up the parts of the test.
func setup(game: TerrainGame) -> void:
	_title = "Unit test"
	super.setup(game)
	game.clock.set_speed(0)
	game.hud.world_map.visible = false
	game.set_mode(0)
	_rng.seed = 1  # the same trips every time on the same world
	_towns = StartChooser.eligible(game.settlements)
	_layer.z_index = 3
	_layer.draw.connect(_draw_units)
	game.add_child(_layer)
	for n in WAVES:
		_phases.append(["1 unit" if n == 1 else "%d units" % n, "wave", n])
	_phases.append(["%d ordered at once" % BURST, "burst", BURST])
	for n in CROWDS:
		_phases.append(["%d units, routes copied" % n, "crowd", n])
	_start_phase()

## Starts the next part.
func _start_phase() -> void:
	var phase: Array = _phases[_phase]
	_clock = 0.0
	_hold = 0.0
	_next_spawn = 0.0
	_last = 0
	_frames.clear()
	_quiet.clear()
	_routes.clear()
	_waits.clear()
	_move_ms = 0.0
	_move_count = 0
	_failed = 0
	_arrived = 0
	say("%s (part %d of %d)" % [phase[0], _phase + 1, _phases.size()])

## Times frames, spawns and moves units.
func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	if _last != 0:  # this frame's time includes the work done in the last one
		_frames.append(ms)
		if not _planned_this_frame:
			_quiet.append(ms)
	_last = now
	_planned_this_frame = false
	var phase: Array = _phases[_phase]
	var all_out := false
	match phase[1]:
		"wave":
			all_out = _spawn_slowly(phase[2], delta)
		"burst":
			if _clock == 0.0:
				_order_at_once()
			all_out = true
		"crowd":
			_fill_crowd(phase[2])
			all_out = true
	_clock += delta
	if phase[1] == "crowd":
		for unit in _waiting:
			_borrow_route(unit)
		_waiting.clear()
	elif not _waiting.is_empty():
		_plan(_waiting.pop_front())

	var started := Time.get_ticks_usec()
	_move(delta)
	if _burst_start != 0 and _burst_wait == 0.0 \
			and _units.slice(0, BURST).all(func(w: Walker) -> bool: return w.asked == 0):
		_burst_wait = (Time.get_ticks_usec() - _burst_start) / 1000.0
	_move_ms += (Time.get_ticks_usec() - started) / 1000.0
	_move_count += 1
	_aim_camera()
	_layer.queue_redraw()

	if all_out:
		_hold += delta
		if _hold >= HOLD:
			_record()
			_phase += 1
			if _phase >= _phases.size():
				finish(true)
			else:
				_start_phase()

## Sets units off one at a time, at uneven moments. True when all are out.
func _spawn_slowly(wanted: int, delta: float) -> bool:
	if _units.size() >= wanted:
		return _waiting.is_empty()
	_next_spawn -= delta
	if _next_spawn <= 0.0:
		_next_spawn = _rng.randf_range(0.05, 0.3)
		var unit := _new_unit()
		_units.append(unit)
		_waiting.append(unit)
	return false

## Makes a unit at a random place.
func _new_unit() -> Walker:
	var unit := Walker.new()
	# Half start in towns and cities, half anywhere, villages included.
	var from: Array[Settlement] = _towns if _rng.randf() < 0.5 else _game.settlements
	unit.home = from[_rng.randi() % from.size()]
	unit.pos = unit.home.pos
	return unit

## Somewhere to go: usually any town, sometimes a place close by.
func _destination(unit: Walker) -> Settlement:
	if _rng.randf() < 0.4:
		var near := _game.settlements.filter(func(s: Settlement) -> bool:
			var km := Vector2(s.pos - unit.pos).length() * Config.TILE_METRES / 1000.0
			return km > 1.0 and km < SHORT_KM)
		if not near.is_empty():
			return near[_rng.randi() % near.size()]
	return _towns[_rng.randi() % _towns.size()]

## Orders a unit's next trip, timing what that costs the game.
func _plan(unit: Walker) -> void:
	var target := _destination(unit)
	var started := Time.get_ticks_usec()
	unit.journey = _game.router.journey(unit.pos, target.pos)
	_routes.append((Time.get_ticks_usec() - started) / 1000.0)
	unit.asked = started
	unit.km = Vector2(target.pos - unit.pos).length() * Config.TILE_METRES / 1000.0
	_planned_this_frame = true
	if unit.journey.done() and not unit.journey.failed:
		_waiting.append(unit)  # it was already there

## Keeps a unit's steps topped up, and notes when it sets off or can't.
func _follow(unit: Walker) -> void:
	_game.router.feed(unit.journey)
	if unit.journey.failed:
		_failed += 1
		unit.journey = null
		unit.asked = 0
		unit.pos = unit.home.pos  # try again from where it began
		_waiting.append(unit)
	elif unit.asked != 0 and not unit.journey.steps.is_empty():
		var wait := (Time.get_ticks_usec() - unit.asked) / 1000.0
		unit.asked = 0
		_waits.append(wait)
		var steps := unit.journey.steps
		var by_sea := unit.journey.stages.any(func(s: Journey.Stage) -> bool: return not s.sea.is_empty()) \
			or _game.is_sea(steps.front())
		_all_routes.append([unit.km, wait, by_sea])

## Gives a unit a copy of another's route.
func _borrow_route(unit: Walker) -> void:
	unit.journey = Journey.new()
	unit.asked = 0
	for attempt in 20:
		var other: Walker = _units[_rng.randi() % _units.size()]
		if other != unit and other.journey != null and other.journey.steps.size() > 50:
			var steps := other.journey.steps
			unit.journey.steps = steps.slice(0, _rng.randi_range(50, steps.size()))
			unit.pos = unit.journey.steps.back()
			return

## Every unit is given a new destination in the same frame.
func _order_at_once() -> void:
	var started := Time.get_ticks_usec()
	_burst_start = started
	for i in BURST:
		var unit: Walker = _units[i]
		_waiting.erase(unit)
		_plan(unit)
	_burst_ms = (Time.get_ticks_usec() - started) / 1000.0

## Adds units until there are enough.
func _fill_crowd(wanted: int) -> void:
	_waiting.clear()
	while _units.size() < wanted:
		var unit := _new_unit()
		unit.timer = _rng.randf() * Config.STEP_TIME
		_borrow_route(unit)
		_units.append(unit)

## Steps every unit along.
func _move(delta: float) -> void:
	for unit in _units:
		if unit.journey == null:
			continue
		_follow(unit)
		if unit.journey == null or unit.journey.steps.is_empty():
			continue
		unit.timer += delta
		if unit.timer < Config.STEP_TIME:
			continue
		unit.timer = 0.0
		var steps := unit.journey.steps
		var next: Vector2i = steps.pop_back()
		# Boats cover more ground with each step, as the player's does.
		for i in Config.SEA_TILES_PER_STEP - 1:
			if _game.is_sea(next) and not steps.is_empty() and _game.is_sea(steps.back()):
				next = steps.pop_back()
		unit.pos = next
		unit.afloat = _game.is_sea(next)
		if unit.journey.done():
			unit.journey = null
			_arrived += 1
			_waiting.append(unit)

## Close to the first unit for the first half of the measuring, then the whole
## world with every unit on it.
func _aim_camera() -> void:
	if _hold < HOLD / 2.0:
		_game._camera.zoom = Vector2(CLOSE_ZOOM, CLOSE_ZOOM)
		if not _units.is_empty():
			_game.focus_camera(_units[0].pos)
	else:
		var view := _layer.get_viewport_rect().size
		# Further out than the mouse wheel goes, so the whole map is on screen.
		var fit := view.y / (Config.MAP_SIZE.y * Config.TILE)
		_game._camera.zoom = Vector2(fit, fit)
		_game._camera.position = Vector2(Config.MAP_SIZE * Config.TILE) / 2.0

## Draws the units.
func _draw_units() -> void:
	var zoom := _game._camera.zoom.x
	var view := _layer.get_viewport_rect().size / zoom
	var screen := Rect2(_game._camera.get_screen_center_position() - view / 2.0, view).grow(Config.TILE)
	var side := maxf(Config.TILE * 0.6, 6.0 / zoom)  # never smaller than 6 pixels
	var dot := Vector2(side, side)
	for unit in _units:
		var at := _game.map_to_local(unit.pos)
		if screen.has_point(at):
			_layer.draw_rect(Rect2(at - dot / 2.0, dot), Color.CYAN if unit.afloat else Color.YELLOW)

## Records the part's figures.
func _record() -> void:
	if _frames.is_empty():
		return
	var all := PerfMonitor.figures(_frames)
	var quiet := PerfMonitor.figures(_quiet) if not _quiet.is_empty() else all
	var total := 0.0
	var worst := 0.0
	for ms in _routes:
		total += ms
		worst = maxf(worst, ms)
	var waited := 0.0
	var longest := 0.0
	for ms in _waits:
		waited += ms
		longest = maxf(longest, ms)
	var row := "%-28s %6d %9.1f %9.1f %7.2f %7d %9.1f %9.1f %9.0f %9.0f %8d %6d" % [_phases[_phase][0],
		roundi(quiet.fps), quiet.slow, all.worst, _move_ms / _move_count, _routes.size(),
		total / maxi(_routes.size(), 1), worst, waited / maxi(_waits.size(), 1), longest, _arrived, _failed]
	_rows.append(row)
	GameLog.write("TEST", row)

## Clears up after the test.
func finish(complete: bool) -> void:
	_layer.queue_free()
	super.finish(complete)

## Start of the report's file name.
func report_name() -> String:
	return "units_"

## Writes the results.
func write_report(file: FileAccess) -> void:
	file.store_line("fps and slow 1%: frames in which no trip was ordered. worst ms: all frames.")
	file.store_line("move ms: time each frame spent moving units. order: time the game is held up by one order.")
	file.store_line("wait: time from an order until the unit sets off.")
	file.store_line("")
	file.store_line("%-28s %6s %9s %9s %7s %7s %9s %9s %9s %9s %8s %6s" % ["Stage", "fps", "slow 1%",
		"worst ms", "move ms", "orders", "order avg", "order max", "wait avg", "wait max", "arrived", "failed"])
	for row in _rows:
		file.store_line(row)
	file.store_line("")
	if _burst_ms > 0.0:
		file.store_line("Ordering %d units at once froze the game for %.2f s; all were moving after %.2f s." % [
			BURST, _burst_ms / 1000.0, _burst_wait / 1000.0])
	for group: Array in [["short (under 20 km)", 0, 20], ["medium (20 to 60 km)", 20, 60],
			["long (over 60 km)", 60, 100000]]:
		var found := _all_routes.filter(func(r: Array) -> bool: return r[0] >= group[1] and r[0] < group[2])
		if found.is_empty():
			continue
		var total := 0.0
		var worst := 0.0
		for r in found:
			total += r[1]
			worst = maxf(worst, r[1])
		file.store_line("Trips %s: %d, average wait %.0f ms, worst %.0f ms" % [group[0], found.size(),
			total / found.size(), worst])
	file.store_line("Trips going partly by boat: %d" % _all_routes.filter(func(r: Array) -> bool: return r[2]).size())
	file.store_line("Paths worked out: %d; times a remembered one was used again: %d" % [
		_game.router.planned, _game.router.reused])
