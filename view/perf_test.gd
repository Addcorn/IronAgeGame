class_name PerfTest
extends GameTest
## Takes the camera through a fixed set of views, measures the frame rate in
## each and saves a report to the logs folder. About a minute. Esc stops it.

const SETTLE := 1.5    ## seconds ignored at the start of each step
## Seconds measured at each step.
const MEASURE := 4.5

var _steps: Array = []          ## [name, zoom, what happens]
## The step being run.
var _step := -1
## Seconds spent on it.
var _clock := 0.0
## Time of the previous frame.
var _last := 0
## Frame times gathered.
var _frames := PackedFloat32Array()
## Result rows.
var _rows := PackedStringArray()
## How long each map mode took to switch to.
var _switches := PackedStringArray()
## Which way the camera is panning.
var _direction := 1.0
## How many map modes have been shown.
var _modes_shown := 0

## What the camera does during a step.
enum { STILL, SCROLL, ZOOM, WORLD_MAP, MODES, TIME, TIME_ZONES }
## Order the map modes are tried in.
const MODE_ORDER := [1, 2, 3, 4, 6, 7, 5, 0]

## Sets up the list of steps.
func setup(game: TerrainGame) -> void:
	_title = "Performance test"
	super.setup(game)
	_steps = [
		["Close up, still", 1.0, STILL],
		["Close up, scrolling", 1.0, SCROLL],
		["Furthest tile view, still", Config.TILE_ZOOM, STILL],
		["Furthest tile view, scrolling", Config.TILE_ZOOM, SCROLL],
		["Zoomed-out picture, scrolling", 0.05, SCROLL],
		["Zooming in and out", 0.5, ZOOM],
		["World map", 0.5, WORLD_MAP],
		["Switching map modes", 0.1, MODES],
		["Time at 4x, close up", 1.0, TIME],
		["Time at 4x, zones map", 0.1, TIME_ZONES],
	]
	_next()

## Moves to the next step.
func _next() -> void:
	_step += 1
	if _step >= _steps.size():
		finish(true)
		return
	var step: Array = _steps[_step]
	say("%d of %d, %s" % [_step + 1, _steps.size(), step[0]])
	_clock = 0.0
	_last = 0
	_frames.clear()
	_direction = 1.0
	_modes_shown = 0
	_game.clock.set_speed(GameClock.SPEEDS.size() - 1 if step[2] in [TIME, TIME_ZONES] else 0)
	_game.hud.world_map.visible = step[2] == WORLD_MAP
	_game.set_mode(5 if step[2] == TIME_ZONES else 0)
	_game._camera.zoom = Vector2(step[1], step[1])
	var home := _game.family.home.pos if _game.family != null else _game.unit.pos
	_game.focus_camera(home)

## Moves the camera and times frames.
func _process(delta: float) -> void:
	if _step < 0 or _step >= _steps.size():
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var first := _last == 0
	_last = now
	var step: Array = _steps[_step]
	_clock += delta if first else ms / 1000.0
	var measured := _clock - SETTLE
	if measured > 0.0 and not first:
		_frames.append(ms)
	match step[2]:
		SCROLL:
			var at := _game._camera.position
			_game.move_camera(at + Vector2(_direction * Config.PAN_SPEED * delta / _game._camera.zoom.x, 0.0))
			if is_equal_approx(_game._camera.position.x, at.x):
				_direction = -_direction  # reached the edge of the map
		ZOOM:
			var z := 0.4 * pow(4.0, sin(_clock * 1.6))  # between 0.1 and 1.6
			_game._camera.zoom = Vector2(z, z)
			_game.move_camera(_game._camera.position)
		MODES:
			# One at a time, so a long pause can't make it skip any.
			var due := int(maxf(measured, 0.0) / MEASURE * MODE_ORDER.size())
			if measured > 0.0 and _modes_shown < MODE_ORDER.size() and due >= _modes_shown:
				var mode: int = MODE_ORDER[_modes_shown]
				_modes_shown += 1
				var started := Time.get_ticks_usec()
				_game.set_mode(mode)
				_switches.append("%s %.0f ms" % [MapRenderer.MODE_NAMES[mode], (Time.get_ticks_usec() - started) / 1000.0])
	var waiting: bool = step[2] == MODES and _modes_shown < MODE_ORDER.size()
	if measured >= MEASURE and not waiting and not _frames.is_empty():
		var f := PerfMonitor.figures(_frames)
		var row := "%-32s %6d %9.1f %9.1f %9.1f %9d" % [step[0], roundi(f.fps), f.median, f.slow, f.worst,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
		_rows.append(row)
		GameLog.write("TEST", row)
		_next()

## Start of the report's file name.
func report_name() -> String:
	return "performance_"

## Writes the results.
func write_report(file: FileAccess) -> void:
	file.store_line("%-32s %6s %9s %9s %9s %9s" % ["View", "fps", "median ms", "slow 1%", "worst ms", "draws"])
	for row in _rows:
		file.store_line(row)
	file.store_line("")
	file.store_line("Time taken to switch map mode: " + ", ".join(_switches))
	file.store_line(_thread_check())
	file.store_line("Video memory in use: %d MB, game memory: %d MB" % [
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576])

## Does sharing GDScript work between cores actually help on this PC? It decides
## whether more of the loading is worth splitting up.
func _thread_check() -> String:
	var noise := FastNoiseLite.new()
	var work := func(first: int, end: int) -> float:
		var total := 0.0
		for y in range(first, end):
			for x in 1000:
				total += noise.get_noise_2d(x, y)
		return total
	var started := Time.get_ticks_usec()
	work.call(0, 1000)
	var one := (Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	Parallel.rows(1000, work)
	var shared := (Time.get_ticks_usec() - started) / 1000.0
	return "Thread check: a test job took %.0f ms on one core and %.0f ms shared between cores" % [one, shared]
