class_name Toolbar
extends CanvasLayer
## The date and the buttons along the bottom of the screen.

## The running game.
var _game: TerrainGame
## The date.
var _date := Label.new()
## A message that fades after a few seconds.
var _note := Label.new()
## The speed buttons.
var _speeds: Array[Button] = []
## Seconds the message has left.
var _note_time := 0.0

## Builds the bar.
func setup(game: TerrainGame) -> void:
	_game = game
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.theme = UiTheme.theme()
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.offset_bottom = -8.0
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_color_override("font_outline_color", UiTheme.INK)
	_note.add_theme_font_size_override("font_size", 17)
	_note.add_theme_constant_override("outline_size", 6)
	column.add_child(_note)
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	UiTheme.heading(_date, 16)
	_date.custom_minimum_size.x = 230.0
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_date)
	var names := GameClock.NAMES
	for i in names.size():
		var button := _button(row, names[i], _game.clock.set_speed.bind(i))
		button.toggle_mode = true
		_speeds.append(button)
	row.add_child(VSeparator.new())
	_button(row, "Save... (F5 quick)", func() -> void: SaveWindows.save(_game))
	_button(row, "Load... (F9 quick)", func() -> void: SaveWindows.load_list(_game))
	_button(row, "Main menu (F10)", _game.open_menu)
	row.add_child(VSeparator.new())
	_button(row, "Map modes", func() -> void: MapModes.open(_game))
	_button(row, "Records", func() -> void: RecordsWindow.open(_game))
	_button(row, "Advisor (I)", _game.toggle_advisor)
	_button(row, "Log (F3)", LogConsole.toggle)
	row.add_child(VSeparator.new())
	_button(row, "Test FPS (P)", _game.run_performance_test)
	_button(row, "Test units (U)", _game.run_unit_test)
	_button(row, "Observe...", func() -> void: ObserverTest.ask(_game))

## Adds a button.
func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # so Space and the arrows still work
	button.pressed.connect(action)
	row.add_child(button)
	return button

## A short message above the buttons.
func say(text: String) -> void:
	_note.text = text
	_note_time = 4.0

## Updates the date, speed buttons and message.
func refresh(delta: float) -> void:
	var _p := Profiler.fn("Toolbar.refresh")
	_date.text = _game.clock.date_text()
	for i in _speeds.size():
		_speeds[i].set_pressed_no_signal(i == _game.clock.speed)
	if _note_time > 0.0:
		_note_time -= delta
		if _note_time <= 0.0:
			_note.text = ""
