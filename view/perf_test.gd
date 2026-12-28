class_name PerfTest
extends CanvasLayer
# Takes the camera through a fixed set of views, measures the frame rate in
# each and saves a report to the logs folder. About a minute. Esc stops it.

const SETTLE := 1.5    # seconds ignored at the start of each step
const MEASURE := 4.5

var _game: TerrainGame
var _label := Label.new()
var _steps: Array = []          # [name, zoom, what happens]
var _step := -1
var _clock := 0.0
var _last := 0
var _frames := PackedFloat32Array()
var _rows := PackedStringArray()
var _switches := PackedStringArray()
var _direction := 1.0
var _before := {}
var _lost_focus := false

enum { STILL, SCROLL, ZOOM, WORLD_MAP, MODES, TIME, TIME_ZONES }
const MODE_ORDER := [1, 2, 3, 4, 6, 5, 0]

func setup(game: TerrainGame) -> void:
	_game = game
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var block := Control.new()  # no clicking while it runs
	add_child(block)
	block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.theme = UiTheme.theme()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_outline_color", UiTheme.INK)
	_label.add_theme_constant_override("outline_size", 8)
	_label.add_theme_font_size_override("font_size", 22)
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = TopBar.HEIGHT + 12.0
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
	_before = {
		"position": game._camera.position, "zoom": game._camera.zoom, "mode": game.renderer.mode,
		"speed": game.clock.speed, "week": game.clock.week, "map": game.hud.world_map.visible,
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps,
	}
	# Without V-Sync the figures show what the PC can do, not the screen's limit.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game.testing = true
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	game.path.clear()
	game.hud.screens.close()
	game.hud.panel.hide()
	GameLog.write("TEST", "Performance test started")
	_next()

func _next() -> void:
	_step += 1
	if _step >= _steps.size():
		_finish(true)
		return
	var step: Array = _steps[_step]
	_label.text = "Performance test %d of %d: %s\nPlease don't touch anything (Esc stops it)" % [
		_step + 1, _steps.size(), step[0]]
	_clock = 0.0
	_last = 0
	_frames.clear()
	_direction = 1.0
	_game.clock.set_speed(3 if step[2] in [TIME, TIME_ZONES] else 0)
	_game.hud.world_map.visible = step[2] == WORLD_MAP
	_game.set_mode(5 if step[2] == TIME_ZONES else 0)
	_game._camera.zoom = Vector2(step[1], step[1])
	var home := _game.family.home.pos if _game.family != null else _game.unit.pos
	_game.focus_camera(home)

func _process(delta: float) -> void:
	if _step < 0 or _step >= _steps.size():
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var first := _last == 0
	_last = now
	if not DisplayServer.window_is_focused():
		_lost_focus = true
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
			var mode: int = MODE_ORDER[clampi(int(maxf(measured, 0.0) / MEASURE * MODE_ORDER.size()), 0, MODE_ORDER.size() - 1)]
			if measured > 0.0 and mode != _game.renderer.mode:
				var started := Time.get_ticks_usec()
				_game.set_mode(mode)
				_switches.append("%s %.0f ms" % [MapRenderer.MODE_NAMES[mode], (Time.get_ticks_usec() - started) / 1000.0])
	if measured >= MEASURE and not _frames.is_empty():
		var f := PerfMonitor.figures(_frames)
		var row := "%-32s %6d %9.1f %9.1f %9.1f %9d" % [step[0], roundi(f.fps), f.median, f.slow, f.worst,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
		_rows.append(row)
		GameLog.write("TEST", row)
		_next()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish(false)
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()

# Puts everything back and writes the report.
func _finish(complete: bool) -> void:
	_step = _steps.size()
	_game.clock.set_speed(_before.speed)
	_game.hud.world_map.visible = _before.map
	_game.set_mode(_before.mode)
	_game._camera.zoom = _before.zoom
	_game.move_camera(_before.position)
	DisplayServer.window_set_vsync_mode(_before.vsync)
	Engine.max_fps = _before.max_fps
	var file_path := GameLog.new_file("performance_")
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file != null:
		for line in GameLog.system_lines():
			file.store_line(line)
		file.store_line("World: %s, %d x %d tiles, %d settlements, weeks %d to %d" % [_game.hud.world_name,
			Config.MAP_SIZE.x, Config.MAP_SIZE.y, _game.settlements.size(), _before.week, _game.clock.week])
		file.store_line("V-Sync was off during the test.")
		if _lost_focus:
			file.store_line("WARNING: the window lost focus, so some figures may be low.")
		if not complete:
			file.store_line("The test was stopped early.")
		file.store_line("")
		file.store_line("%-32s %6s %9s %9s %9s %9s" % ["View", "fps", "median ms", "slow 1%", "worst ms", "draws"])
		for row in _rows:
			file.store_line(row)
		file.store_line("")
		file.store_line("Time taken to switch map mode: " + ", ".join(_switches))
		file.store_line("Video memory in use: %d MB, game memory: %d MB" % [
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576])
	GameLog.write("TEST", "Performance test %s: %s" % ["finished" if complete else "stopped", file_path])
	_game.testing = false
	_game.set_process_input(true)
	_game.set_process_unhandled_input(true)
	_game.toolbar.say("Test %s. Report saved in the logs folder: %s" % [
		"finished" if complete else "stopped", file_path.get_file()])
	queue_free()
