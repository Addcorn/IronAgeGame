class_name Toolbar
extends CanvasLayer
## The date and the buttons along the bottom of the screen.

## Weeks "advance a month" runs.
const MONTH := 4

## The running game.
var _game: TerrainGame
## The date.
var _date := Label.new()
## A message that fades after a few seconds.
var _note := Label.new()
## The speed buttons.
var _speeds: Array[Button] = []
## "Advance a week", or a month while Ctrl is held.
var _advance: Button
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
		button.tooltip_text = "Stop the clock. Space pauses and resumes." if i == 0 \
			else "Run time at %s. Orders and armies only move while it runs." % names[i]
		button.toggle_mode = true
		_speeds.append(button)
	_advance = _button(row, "Advance a week", func() -> void:
		_game.clock.advance_weeks(MONTH if Input.is_key_pressed(KEY_CTRL) else 1))
	_advance.custom_minimum_size.x = 160.0  # so the bar doesn't shift with Ctrl
	_advance.tooltip_text = "Run one week, then pause. Ctrl+click runs a month."
	_menu(row, "Run until...", "Run time at 8x until what you pick happens.", RunUntil.KINDS.keys().map(
		func(k: String) -> Array: return [RunUntil.KINDS[k], func() -> void: _game.run_until.start(k)]))
	row.add_child(VSeparator.new())
	_button(row, "Save (F5)", func() -> void: SaveWindows.save(_game)).tooltip_text = "Save under a name. F5 saves straight to the quick slot."
	_button(row, "Load (F9)", func() -> void: SaveWindows.load_list(_game)).tooltip_text = "Choose a save to load. F9 loads the quick slot."
	_button(row, "Menu (F10)", _game.open_menu).tooltip_text = "Leave for the main menu. Save first."
	row.add_child(VSeparator.new())
	_button(row, "Map modes", func() -> void: MapModes.open(_game)).tooltip_text = "Colour the map by height, climate, culture, control, supply and more."
	_button(row, "Build (B)", func() -> void: QuickBuild.open(_game)).tooltip_text = "Quick build: pick a building, then click cities to order it."
	_button(row, "Records", func() -> void: RecordsWindow.open(_game)).tooltip_text = "Graphs of your money, city, food, mood and vassals, and why they changed."
	_button(row, "Find", func() -> void: FindWindow.open(_game)).tooltip_text = "Find a town, family or person. Ctrl+F. H goes home."
	_button(row, "Steward", func() -> void: StandingOrders.open(_game)).tooltip_text = "Standing orders your steward carries out without asking."
	_menu(row, "More", "Advisor, help, the log and testing tools.", [
		["Advisor (I)", _game.toggle_advisor], ["Help (F1)", func() -> void: Tutorial.open(_game)],
		["Log (F3)", LogConsole.toggle], ["Fast forward...", func() -> void: ObserverTest.ask_forward(_game)],
		["Observe...", func() -> void: ObserverTest.ask(_game)],
		["Test FPS (P)", _game.run_performance_test], ["Test units (U)", _game.run_unit_test]])

## Adds a button that opens a list. "entries" are [words, what to do].
func _menu(row: HBoxContainer, text: String, tip: String, entries: Array) -> void:
	var button := MenuButton.new()
	button.text = text
	button.flat = false
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tip
	for entry: Array in entries:
		button.get_popup().add_item(entry[0])
	button.get_popup().index_pressed.connect(func(i: int) -> void: entries[i][1].call())
	row.add_child(button)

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

## What is coming for your city: holy days, omens and candidacies.
func _ahead() -> String:
	var house := _game.household
	if house == null or _game.family == null:
		return ""
	var lines := PackedStringArray()
	var feast := Lore.next_festival(_game.family.home.title, _game.clock.week)
	if not feast.is_empty():
		var weeks := int(feast.weeks)
		lines.append("%s: %s." % [str(feast.get("name", "Your festival")),
			"this week" if weeks == 0 else "in %d weeks" % weeks])
	var sign := _game.omens.held()
	if sign != "":
		lines.append("An omen stands: %s. It can excuse refusing a call to war." % sign)
	var forbidden := _game.omens.forbidden(_game.family.home)
	if forbidden != "":
		lines.append(forbidden)
	for bid: Dictionary in house.campaigns:
		lines.append("%s stands for office: answer in %s." % [bid.person,
			Words.days(maxi(ceili(bid.day - _game.clock.day()), 0))])
	lines.append("Space pauses and resumes the clock.")
	return "\n".join(lines)

## Updates the date, speed buttons and message.
func refresh(delta: float) -> void:
	var _p := Profiler.fn("Toolbar.refresh")
	_date.text = _game.clock.date_text()
	_date.mouse_filter = Control.MOUSE_FILTER_STOP
	_date.tooltip_text = _ahead()
	for i in _speeds.size():
		_speeds[i].set_pressed_no_signal(i == _game.clock.speed)
	_advance.text = "Advance a month" if Input.is_key_pressed(KEY_CTRL) else "Advance a week"
	if _note_time > 0.0:
		_note_time -= delta
		if _note_time <= 0.0:
			_note.text = ""
