class_name PerfMonitor
extends Node
## While you play, notes the frame rate every few seconds and any stutters.

const EVERY := 10.0     ## seconds between summaries
## A frame longer than this counts as a stutter.
const STUTTER_MS := 50.0
## Parts of a frame quicker than this are left out of a stutter line.
const PART_MS := 2.0

## The running game.
var _game: TerrainGame
## Time of the previous frame.
var _last := 0
## Frame times since the last report.
var _frames := PackedFloat32Array()
## Seconds covered by them.
var _span := 0.0
var _times := {}        ## what was timed -> [count, total ms, worst ms]
## What was timed since the last frame -> milliseconds, to explain a stutter.
var _parts := {}
## When a stutter was last logged.
var _last_stutter := -10000

## Remembers the game.
func setup(game: TerrainGame) -> void:
	_game = game

## Adds to the running figures for something that happens often.
func add_time(what: String, ms: float) -> void:
	var t: Array = _times.get(what, [0, 0.0, 0.0])
	_times[what] = [t[0] + 1, t[1] + ms, maxf(t[2], ms)]
	_parts[what] = _parts.get(what, 0.0) + ms

## Times a piece of work that began at "started" and returns the time now.
func lap(what: String, started: int) -> int:
	var now := Time.get_ticks_usec()
	add_time(what, (now - started) / 1000.0)
	return now

## The slowest things timed this frame, for a stutter line.
func _blame() -> String:
	var names := _parts.keys().filter(func(k: String) -> bool: return _parts[k] >= PART_MS)
	names.sort_custom(func(a: String, b: String) -> bool: return _parts[a] > _parts[b])
	if names.is_empty():
		return "nothing timed was slow"
	return ", ".join(PackedStringArray(names.slice(0, 4).map(
		func(k: String) -> String: return "%s %.0f ms" % [k, _parts[k]])))

## How busy the world is, to go with the memory figures.
func _world_counts() -> String:
	if _game.household == null:
		return "no family yet"
	return "week %d, %d armies, %d fleets, %d merchants, %d nodes" % [_game.clock.week, _game.war.armies.size(),
		_game.fleets.list.size(), _game.caravans.list.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]

## What the player is looking at, to go with the numbers.
func context() -> String:
	var parts := PackedStringArray()
	parts.append("zoom %.2f" % _game._camera.zoom.x)
	parts.append(MapRenderer.MODE_NAMES[_game.renderer.mode])
	parts.append(GameClock.NAMES[_game.clock.speed].to_lower())
	if _game.hud.world_map.visible:
		parts.append("world map open")
	if _game.hud.screens.current >= 0:
		parts.append("a full screen page open")
	if _game.journey != null:
		parts.append("unit moving")
	if not DisplayServer.window_is_focused():
		parts.append("window not focused")
	return ", ".join(parts)

## Records each frame and reports now and then.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var first := _last == 0
	_last = now
	# Not while choosing a family, or during the performance test.
	if not _game.is_processing() or _game.testing:
		_last = 0
		_parts.clear()
		return
	if first:  # nothing to measure from yet
		return
	_frames.append(ms)
	_span += ms / 1000.0
	if ms > STUTTER_MS and Time.get_ticks_msec() - _last_stutter > 1000:
		_last_stutter = Time.get_ticks_msec()
		GameLog.write("STUTTER", "%d ms frame: %s (%s%s, week %d)" % [roundi(ms), _blame(), context(),
			", zones reworking" if _game.zones_reworking() else "", _game.clock.week])
	_parts.clear()
	if _span >= EVERY:
		GameLog.write("FPS", "%s (%s)" % [summary(_frames), context()])
		GameLog.write("MEMORY", "game %d MB, video %d MB, %d draw calls" % [
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		GameLog.write("WORLD", _world_counts())
		for what in _times:
			var t: Array = _times[what]
			GameLog.write("TIME", "%s: %d times, average %.1f ms, worst %.1f ms" % [what, t[0], t[1] / t[0], t[2]])
		_times.clear()
		_frames.clear()
		_span = 0.0

## Average, median, the slowest 1 in 100 and the worst of some frame times.
static func figures(frames: PackedFloat32Array) -> Dictionary:
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for ms in sorted:
		total += ms
	var slow := maxi(sorted.size() / 100, 1)
	var slow_total := 0.0
	for i in range(sorted.size() - slow, sorted.size()):
		slow_total += sorted[i]
	return {"fps": sorted.size() * 1000.0 / total, "median": sorted[sorted.size() / 2],
		"slow": slow_total / slow, "worst": sorted[sorted.size() - 1]}

## Frame figures in words.
static func summary(frames: PackedFloat32Array) -> String:
	var f := figures(frames)
	return "average %d fps, median %.1f ms, slowest 1%% %.1f ms, worst %.1f ms" % [
		roundi(f.fps), f.median, f.slow, f.worst]
