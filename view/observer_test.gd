class_name ObserverTest
extends GameTest
## Watches the world run at 4x for a chosen length of time without pausing,
## going through the map modes, and reports where the processing time went and
## what happened most. Esc stops it. The world really does move on.

const BATCH_MS := 150      ## a fast forward runs weeks this long, then shows the progress
## What the fast forward offers: [words, weeks].
const SPANS := [["2 months", 8], ["6 months", 26], ["1 year", 52], ["5 years", 260], ["10 years", 520],
	["50 years", 2600], ["100 years", 5200]]

var forward := false       ## run the weeks as fast as the PC can, instead of watching at 4x
var weeks := 52            ## how long to watch
var _start_week := 0       ## the week it began
var _start_day := 0.0      ## the same, in days
var _mode := 0             ## the mode showing
var _last := 0             ## time of the previous frame, microseconds
var _frames := PackedFloat32Array()   ## every frame's length, ms
var _by_mode := {}         ## mode name -> [frames, total ms, worst ms]
var _week_ms := PackedFloat32Array()  ## cost of each weekly update
var _seen_week_total := 0.0  ## weekly update time already counted
var _began := 0            ## when it began, milliseconds
var _results := {}         ## what goes in the report

## Asks how long to watch, then starts.
static func ask(game: TerrainGame) -> void:
	if game.testing or game.household == null:
		return
	var w := EventWindow.new("Observer run")
	w.kind = "observer"
	w.text("The game runs at 4x without pausing and goes through every map mode while performance is measured. The world really does move on, so save first if you want to come back to today. Esc stops it early.")
	for choice: Array in [["3 months", 13], ["1 year", 52], ["2 years", 104], ["5 years", 260]]:
		w.choice("%s (about %d minutes or more)" % [choice[0], ceili(choice[1] * Config.SECONDS_PER_WEEK / 4.0 / 60.0)],
			func() -> void: game.run_observer(choice[1]))
	w.choice("Not now", Callable())
	game.hud.popup(w)

## Asks how far to fast forward, then does it. For testing.
static func ask_forward(game: TerrainGame) -> void:
	if game.testing or game.household == null:
		return
	var w := EventWindow.new("Fast forward")
	w.kind = "observer"
	w.text("The weeks are run as fast as your PC can go, without drawing the map, and then a report is shown. The world really does move on: the game as it is now is kept first, as \"Before fast forward\" in the load window. Esc stops it early.")
	for span: Array in SPANS:
		w.choice(span[0], func() -> void: game.run_observer(span[1], true))
	w.choice("Not now", Callable())
	game.hud.popup(w)

## Takes over the screen and starts gathering.
func setup(game: TerrainGame) -> void:
	_title = "Fast forward" if forward else "Observer run"
	super.setup(game)
	_start_week = game.clock.week
	_start_day = game.clock.day()
	_began = Time.get_ticks_msec()
	_clear_windows()
	game.set_mode(0)
	if forward:
		game.finish_week()
		SaveGame.save(game, SaveGame.before_forward_path())
		game.set_process(false)
		game.clock.fast = 1.0  # tells the week to be done at once, and unseen
		say("starting")
	Profiler.start()

## Closes anything that has popped up, so nothing waits on the player.
func _clear_windows() -> void:
	for c in _game.hud._windows.get_children():
		c.close()
	_game.hud.page.close()
	_game.hud.screens.close()

## Runs weeks for a moment, then lets the screen show how far it has got.
func _run_ahead() -> void:
	var until := Time.get_ticks_msec() + BATCH_MS
	while _game.clock.week - _start_week < weeks and Time.get_ticks_msec() < until:
		var started := Time.get_ticks_usec()
		_game.run_week_unseen()
		_week_ms.append((Time.get_ticks_usec() - started) / 1000.0)
		_clear_windows()
	_game.catch_up_unseen()
	var done := _game.clock.week - _start_week
	var left := (Time.get_ticks_msec() - _began) / 1000.0 / maxi(done, 1) * (weeks - done)
	say("%s, week %d of %d, about %d s to go" % [_game.clock.date_text(), done, weeks, ceili(left)])
	_game.toolbar.refresh(0.0)
	if done >= weeks:
		finish(true)

## Keeps time running, changes map modes and records each frame.
func _process(_delta: float) -> void:
	if forward:
		_run_ahead()
		return
	var now := Time.get_ticks_usec()
	if _last > 0:
		var ms := (now - _last) / 1000.0
		_frames.append(ms)
		var shown: String = MapRenderer.MODE_NAMES[_mode]
		var seen: Array = _by_mode.get(shown, [0, 0.0, 0.0])
		_by_mode[shown] = [seen[0] + 1, seen[1] + ms, maxf(seen[2], ms)]
		var total: float = Profiler.times.get("Whole weekly update", [0, 0.0, 0.0])[1]
		if total > _seen_week_total:
			_week_ms.append(total - _seen_week_total)
			_seen_week_total = total
	_last = now
	_clear_windows()
	if _game.clock.speed != GameClock.FOUR:
		_game.clock.set_speed(GameClock.FOUR)
	# every mode gets an equal share of the run, going round once a year watched
	var modes := MapRenderer.MODE_NAMES.size()
	var rounds := maxi(1, roundi(weeks / 52.0))
	var share := (_game.clock.day() - _start_day) / (weeks * 7.0)
	var wanted := int(share * rounds * modes) % modes
	if wanted != _mode:
		_mode = wanted
		var started := Time.get_ticks_usec()
		_game.set_mode(_mode)
		Profiler.lap("Switching map mode", started)
	var done := _game.clock.week - _start_week
	say("week %d of %d, %s" % [done, weeks, MapRenderer.MODE_NAMES[_mode]])
	if done >= weeks:
		finish(true)

## Stops gathering, writes the report and shows the graphs.
func finish(complete: bool) -> void:
	Profiler.on = false
	_game.clock.fast = 0.0
	_results = _gather(complete)
	var game := _game
	super.finish(complete)
	if forward:
		game.catch_up_unseen()
		game.set_process(true)
		game.paint_blocs(true)
	if forward and game.family != null:  # keep where it got to, to play from
		var kept := SaveGame.save(game, SaveGame.century_path())
		GameLog.write("TEST", "Game after %d weeks %s" % [game.clock.week - _start_week, "kept" if kept else "could not be kept"])
	game.clock.set_speed(0)
	ObserverTest.show_results(game, _results)

## Start of the report's file name.
func report_name() -> String:
	return "century_" if forward else "observer_"

## Everything measured, as plain data.
func _gather(complete: bool) -> Dictionary:
	var sorted := _frames.duplicate()
	sorted.sort()
	var n := maxi(sorted.size(), 1)
	var total := 0.0
	for ms in _frames:
		total += ms
	return {
		"complete": complete, "weeks": _game.clock.week - _start_week,
		"seconds": (Time.get_ticks_msec() - _began) / 1000.0,
		"frames": _frames.size(), "average_ms": total / n,
		"slow_ms": sorted[mini(int(n * 0.99), n - 1)] if not sorted.is_empty() else 0.0,
		"worst_ms": sorted[-1] if not sorted.is_empty() else 0.0,
		"times": Profiler.times.duplicate(true), "counts": Profiler.counts.duplicate(),
		"modes": _by_mode.duplicate(), "week_ms": Array(_week_ms),
		"functions": Profiler.funcs.duplicate(true),
	}

## The functions that took longest and were called most. "Own" leaves out time
## spent in other functions listed here, so it shows where the work is done.
func write_functions(file: FileAccess, functions: Dictionary) -> void:
	for table: Array in [["Functions by their own time", func(f: Array) -> float: return f[3]],
			["Functions called most often", func(f: Array) -> float: return f[0]]]:
		file.store_line(table[0])
		file.store_line("%-38s %9s %10s %10s %9s %9s" % ["Function", "calls", "own ms", "total ms", "mean ms", "worst ms"])
		for row: Array in Profiler.top(functions, 40, table[1]):
			var f: Array = functions[row[0]]
			file.store_line("%-38s %9d %10.0f %10.0f %9.3f %9.1f" % [
				row[0], f[0], f[3] / 1000.0, f[1] / 1000.0, f[1] / 1000.0 / maxi(f[0], 1), f[2] / 1000.0])
		file.store_line("")

## Writes the report a person can read, and a copy of the raw figures.
func write_report(file: FileAccess) -> void:
	var r := _results
	file.store_line("%d weeks watched in %.0f s. %d frames, average %.1f ms, slowest 1%% %.1f ms, worst %.0f ms." % [
		r.weeks, r.seconds, r.frames, r.average_ms, r.slow_ms, r.worst_ms])
	file.store_line("")
	file.store_line("Where the time went (parts can contain other parts)")
	file.store_line("%-34s %9s %10s %9s %9s" % ["Part", "runs", "total ms", "mean ms", "worst ms"])
	for row: Array in Profiler.top(r.times, 60, func(t: Array) -> float: return t[1]):
		var t: Array = r.times[row[0]]
		file.store_line("%-34s %9d %10.0f %9.2f %9.1f" % [row[0], t[0], t[1], t[1] / maxi(t[0], 1), t[2]])
	file.store_line("")
	write_functions(file, r.functions)
	file.store_line("What happened most")
	for row: Array in Profiler.top(r.counts, 40, func(c: int) -> int: return c):
		file.store_line("%-44s %8d" % [row[0], row[1]])
	file.store_line("")
	file.store_line("Frames in each map mode")
	for shown: String in r.modes:
		var m: Array = r.modes[shown]
		file.store_line("%-28s %7d frames  mean %6.1f ms  worst %7.0f ms" % [shown, m[0], m[1] / maxi(m[0], 1), m[2]])
	var raw := FileAccess.open(GameLog.new_file("observer_data_"), FileAccess.WRITE)
	if raw != null:
		raw.store_string(JSON.stringify(r, "\t"))

## The graphs, in a window.
static func show_results(game: TerrainGame, r: Dictionary) -> EventWindow:
	var w := EventWindow.new("Observer run: results")
	w.kind = "observer_results"
	w.text("%d weeks in %.0f s. Frames: average %.1f ms, slowest 1%% %.1f ms, worst %.0f ms. The full report is in the logs folder." % [
		r.weeks, r.seconds, r.average_ms, r.slow_ms, r.worst_ms])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 460)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var head := func(text: String) -> void:
		var label := Label.new()
		label.text = text
		UiTheme.heading(label, 18)
		column.add_child(label)
	head.call("Where the time went, total ms")
	var parts: Dictionary = r.times.duplicate()
	parts.erase("Whole weekly update")
	column.add_child(BarChart.of(Profiler.top(parts, 14, func(t: Array) -> float: return t[1]), "%.0f ms"))
	head.call("Longest single run, ms (what causes stutters)")
	column.add_child(BarChart.of(Profiler.top(parts, 10, func(t: Array) -> float: return t[2]), "%.0f ms"))
	head.call("Functions by their own time, total ms")
	column.add_child(BarChart.of(Profiler.top(r.functions, 14, func(f: Array) -> float: return f[3] / 1000.0), "%.0f ms"))
	head.call("Functions called most often")
	column.add_child(BarChart.of(Profiler.top(r.functions, 12, func(f: Array) -> float: return float(f[0])), "%.0f"))
	head.call("What happened most")
	column.add_child(BarChart.of(Profiler.top(r.counts, 16, func(c: int) -> float: return float(c)), "%.0f"))
	head.call("Cost of each weekly update, ms")
	column.add_child(Graph.of(PackedFloat32Array(r.week_ms)))
	w.add(scroll)
	w.choice("Close", Callable())
	return game.hud.popup(w)
