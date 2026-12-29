class_name GameTest
extends CanvasLayer
## What the built-in tests share: taking over the screen, turning V-Sync off,
## putting everything back afterwards and starting a report file.

## The running game.
var _game: TerrainGame
## Progress text.
var _label := Label.new()
## Name of the test.
var _title := ""
## Settings to put back afterwards.
var _before := {}
## Set if the game window lost focus, which spoils timings.
var _lost_focus := false

## Takes over the screen for a test.
func setup(game: TerrainGame) -> void:
	_game = game
	layer = 10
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
	game.journey = null
	game.hud.screens.close()
	game.hud.panel.hide()
	GameLog.write("TEST", _title + " started")

## Shows what the test is doing.
func say(what: String) -> void:
	_label.text = "%s: %s\nPlease don't touch anything (Esc stops it)" % [_title, what]

## Esc stops the test; other keys are swallowed.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish(false)
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()

## Notes if the window loses focus.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_lost_focus = true

## Each test writes its own report here.
func write_report(_file: FileAccess) -> void:
	pass

## Start of the report's file name.
func report_name() -> String:
	return "test_"

## Puts everything back and writes the report.
func finish(complete: bool) -> void:
	set_process(false)
	_game.clock.set_speed(_before.speed)
	_game.hud.world_map.visible = _before.map
	_game.set_mode(_before.mode)
	_game._camera.zoom = _before.zoom
	_game.move_camera(_before.position)
	DisplayServer.window_set_vsync_mode(_before.vsync)
	Engine.max_fps = _before.max_fps
	var file_path := GameLog.new_file(report_name())
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file != null:
		for line in GameLog.system_lines():
			file.store_line(line)
		file.store_line("World: %s, %d x %d tiles, %d settlements, weeks %d to %d" % [_game.hud.world_name,
			Config.MAP_SIZE.x, Config.MAP_SIZE.y, _game.settlements.size(), _before.week, _game.clock.week])
		file.store_line("V-Sync was off during the test.")
		if _lost_focus:
			file.store_line("Note: the window lost focus at some point, so some figures may be low.")
		if not complete:
			file.store_line("The test was stopped early.")
		file.store_line("")
		write_report(file)
	GameLog.write("TEST", "%s %s: %s" % [_title, "finished" if complete else "stopped", file_path])
	_game.testing = false
	_game.set_process_input(true)
	_game.set_process_unhandled_input(true)
	_game.toolbar.say("Test %s. Report saved in the logs folder: %s" % [
		"finished" if complete else "stopped", file_path.get_file()])
	queue_free()
