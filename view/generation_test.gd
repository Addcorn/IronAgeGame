class_name GenerationTest
extends CanvasLayer
## Builds every map type at every size, a couple of times each, and notes how
## each world turned out and how well it ran. Pictures and a table go in a
## folder under logs. Started from the start screen; Esc stops it.
##
## The scene is reloaded for each world, as choosing a new one would, so what
## carries over is kept in "run".

## World seeds each map is built with.
const SEEDS := [1001, 2002]
## Zoom levels measured: name and zoom.
const VIEWS := [["close", 1.0], ["far", 0.05]]
const SETTLE := 0.6    ## seconds ignored before measuring a view
## Seconds of frames measured at each.
const MEASURE := 1.5
const WEEKS := 12      ## played through to see that nothing goes wrong

static var run := {}   ## empty unless a test is going

## The world being tested.
var _game: TerrainGame
## Progress text.
var _label := Label.new()
## Which view is being measured.
var _step := 0
## Seconds spent on this view.
var _clock := 0.0
## Time of the previous frame.
var _last := 0
## Frame times gathered.
var _frames := PackedFloat32Array()
## Frame rate figures by view.
var _fps := {}
## Which way the camera is panning.
var _direction := 1.0

## Whether a generation test is running.
static func active() -> bool:
	return not run.is_empty()

## Every case: [map type, or a map file's path; world size; seed; realism].
## The first pass is in the gameplay style, the second in the realism style.
static func begin(tree: SceneTree) -> void:
	var cases := []
	for seed_value: int in SEEDS:  # one whole pass at a time
		for type in MapTypes.LIST.size():
			for size in Config.WORLD_SIZES:
				cases.append([type, size[1], seed_value, seed_value == SEEDS[1]])
	for path in CustomMap.files():
		cases.append([path, Config.STANDARD_SIDE, SEEDS[0], false])
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var folder := GameLog.folder().path_join("generation_" + stamp)
	DirAccess.make_dir_recursive_absolute(folder)
	run = {"cases": cases, "at": 0, "folder": folder, "vsync": DisplayServer.window_get_vsync_mode()}
	_write("case\tmap\tsize\tseed\tstyle\tload_s\tfps_close\tworst_close_ms\tfps_far\tworst_far_ms\tworst_week_ms\tzones_ms\tmemory_mb\tland\tmountain\thills\tforest\topen\tfarmed\tdesert\tcold\twet\triver\tlake\tsettlements\tislands\tpeople\thungry\ttypes\tmissing")
	GameLog.write("TEST", "Generation test started: %d worlds, results in %s" % [cases.size(), folder])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	tree.reload_current_scene()

## Adds a line to the report.
static func _write(line: String) -> void:
	var path: String = run.folder.path_join("report.tsv")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(line)

## The world the next scene should build.
static func current() -> Array:
	return run.cases[run.at]

## Ends the test and returns to the start screen.
static func stop(tree: SceneTree, why: String) -> void:
	DisplayServer.window_set_vsync_mode(run.vsync)
	GameLog.write("TEST", "Generation test %s after %d of %d worlds: %s" % [why, run.at, run.cases.size(), run.folder])
	run = {}
	tree.reload_current_scene()

## Sets up the progress text.
func _ready() -> void:
	layer = 10
	_label.theme = UiTheme.theme()
	_label.add_theme_color_override("font_outline_color", UiTheme.INK)
	_label.add_theme_constant_override("outline_size", 8)
	_label.add_theme_font_size_override("font_size", 22)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = TopBar.HEIGHT + 12.0
	set_process(false)

## Called once the world is ready.
func measure(game: TerrainGame) -> void:
	_game = game
	_label.text = "Generation test: world %d of %d\nPlease don't touch anything (Esc stops it)" % [run.at + 1, run.cases.size()]
	game.testing = true
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	game.hud.panel.hide()
	_step = -1
	_next_view()
	set_process(true)

## Esc stops the test.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		stop(get_tree(), "stopped")

## Moves on to the next view.
func _next_view() -> void:
	_step += 1
	_clock = 0.0
	_last = 0
	_frames.clear()
	if _step < VIEWS.size():
		var z: float = VIEWS[_step][1]
		_game._camera.zoom = Vector2(z, z)
		_game.focus_camera(_game.settlements[0].pos if not _game.settlements.is_empty() else Config.MAP_SIZE / 2)

## Pans, times frames and moves through the views.
func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var first := _last == 0
	_last = now
	if first:
		return
	_clock += ms / 1000.0
	if _clock > SETTLE:
		_frames.append(ms)
	var at := _game._camera.position
	_game.move_camera(at + Vector2(_direction * Config.PAN_SPEED * delta / _game._camera.zoom.x, 0.0))
	if is_equal_approx(_game._camera.position.x, at.x):
		_direction = -_direction
	if _clock >= SETTLE + MEASURE and not _frames.is_empty():
		_fps[VIEWS[_step][0]] = PerfMonitor.figures(_frames)
		_next_view()
		if _step >= VIEWS.size():
			set_process(false)
			_finish_case()

## Records one world's results and starts the next.
func _finish_case() -> void:
	var case: Array = current()
	var worst_week := 0.0
	for n in WEEKS:
		var started := Time.get_ticks_usec()
		_game.clock.step()
		worst_week = maxf(worst_week, (Time.get_ticks_usec() - started) / 1000.0)
	var started := Time.get_ticks_usec()
	_game._recalculate_zones_now()
	var zones_ms := (Time.get_ticks_usec() - started) / 1000.0
	var f := MapReport.figures(_game)
	var entry_name: String = MapTypes.LIST[case[0]].name if case[0] is int else (case[0] as String).get_file().get_basename()
	var stem := "%s_%d_%d" % [entry_name.to_lower().replace(" ", "_"), case[1], case[2]]
	_save_pictures(stem)
	var fps_close: Dictionary = _fps.close
	var fps_far: Dictionary = _fps.far
	_write("\t".join(PackedStringArray([stem, entry_name, str(case[1]), str(case[2]), Config.style_name(),
		"%.1f" % _game.load_seconds,
		str(roundi(fps_close.fps)), "%.1f" % fps_close.worst, str(roundi(fps_far.fps)), "%.1f" % fps_far.worst,
		"%.1f" % worst_week, "%.0f" % zones_ms,
		str(int(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576),
		"%.1f" % f.land, "%.1f" % f.mountain, "%.1f" % f.hills, "%.1f" % f.forest, "%.1f" % f.open,
		"%.1f" % f.farmed, "%.1f" % f.desert, "%.1f" % f.cold, "%.1f" % f.wet, "%.1f" % f.river,
		"%.1f" % f.lake, str(f.settlements), str(f.islands), str(f.people), str(f.hungry),
		",".join(Array(f.types).map(str)), ",".join(f.missing)])))
	GameLog.write("TEST", "%s: loaded in %.1f s, %d fps close, %d fps far, %d settlements" % [
		stem, _game.load_seconds, roundi(fps_close.fps), roundi(fps_far.fps), f.settlements])
	run.at += 1
	if run.at >= run.cases.size():
		stop(get_tree(), "finished")
	else:
		get_tree().reload_current_scene()

## The whole world with its towns, and the zones map.
func _save_pictures(stem: String) -> void:
	var picture: Image = _game.renderer.land_picture().duplicate()
	for s in _game.settlements:
		var r := 1 + s.type
		var cell := s.pos / Config.DETAIL
		picture.fill_rect(Rect2i(cell - Vector2i(r + 1, r + 1), Vector2i(r + 1, r + 1) * 2), Color.BLACK)
		picture.fill_rect(Rect2i(cell - Vector2i(r, r), Vector2i(r, r) * 2), Color(Config.SETTLEMENT_TYPES[s.type][6]))
	var side := mini(picture.get_width(), 800)
	picture.resize(side, side, Image.INTERPOLATE_BILINEAR)
	picture.save_png(run.folder.path_join(stem + ".png"))
