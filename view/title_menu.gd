class_name TitleMenu
extends CanvasLayer
## The first screen: a sandbox world or a scenario, and the debug option.

## Emitted when a sandbox game is wanted.
signal sandbox
## Emitted to start the scenario now set in Scenario, with this seed.
signal scenario(world_seed: int)
## Emitted to load a saved game from this file.
signal continue_saved(file: String)

## The sizes a scenario can be played at: index into Config.WORLD_SIZES, and a word on it.
const SCENARIO_SIZES := [[2, "quickest"], [3, "recommended"], [4, "most room between cities, slowest"]]

## Everything on the page showing.
var _column := VBoxContainer.new()
## Which of SCENARIO_SIZES is picked.
var _size := 1

## Builds the background and the first page.
func _ready() -> void:
	var back := ColorRect.new()
	back.color = UiTheme.BACKDROP
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.theme = UiTheme.theme()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column.add_theme_constant_override("separation", 14)
	_column.custom_minimum_size.x = 620.0
	centre.add_child(_column)
	Scenario.debug = Settings.get_value("debug", false)
	show_start()

## Empties the page and gives it a heading.
func _page(heading: String) -> void:
	for old in _column.get_children():
		_column.remove_child(old)
		old.queue_free()
	var title := Label.new()
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.heading(title, 36)
	_column.add_child(title)

## A wide button.
func _button(text: String, run: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 52.0
	button.pressed.connect(run)
	_column.add_child(button)
	return button

## A labelled row holding one control.
func _row(text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 130.0
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_column.add_child(row)

## A drop-down of choices that calls picked with the index chosen.
func _choose(text: String, items: Array, chosen: int, picked: Callable) -> void:
	var list := OptionButton.new()
	for item: String in items:
		list.add_item(item)
	list.select(chosen)
	list.item_selected.connect(picked)
	_row(text, list)

## Sandbox or scenario.
func show_start() -> void:
	_page("How will you play?")
	if SaveGame.exists():
		var newest: Dictionary = SaveGame.all()[0]
		_button("Continue saved game", continue_saved.emit.bind(newest.path)).tooltip_text = \
			"%s: %s" % [newest.name, newest.about]
		_button("Load another game...", _show_saves)
	_button("Sandbox\nMake a new world, or pick a map, and shape your house's story", func() -> void:
		Scenario.id = ""
		sandbox.emit())
	_button("Scenario\nStep into a moment of history", show_scenarios)
	var debug := CheckBox.new()
	debug.text = "Debug mode: mark whatever the game has made up with a †"
	debug.button_pressed = Scenario.debug
	debug.toggled.connect(func(on: bool) -> void:
		Scenario.debug = on
		Settings.set_value("debug", on))
	_column.add_child(debug)
	var testing := CheckBox.new()
	testing.text = "Test mode: saves kept apart, no autosave, full log"
	testing.button_pressed = PlayLog.test_mode
	testing.toggled.connect(PlayLog.set_test_mode)
	_column.add_child(testing)

## The list of scenarios and how to play them.
func show_scenarios() -> void:
	_page("Choose a scenario")
	for entry: Dictionary in Scenario.LIST:
		var button := _button("%s\n%s" % [entry.name, entry.about], func() -> void: pass)
		button.toggle_mode = true
		button.button_pressed = true  # there is only the one so far
	var sizes := []
	for entry: Array in SCENARIO_SIZES:
		var cells: int = Config.WORLD_SIZES[entry[0]][1]
		sizes.append("%s - Greece %d km across, %s" % [Config.WORLD_SIZES[entry[0]][0],
			roundi(cells * Config.DETAIL * Config.TILE_METRES / 1000.0), entry[1]])
	_choose("Map", ["Greece - Greece, the Aegean and western Asia Minor",
		"Full - Sicily and southern Italy too (about a quarter more map, slower)"],
		1 if Scenario.full else 0, func(i: int) -> void: Scenario.full = i == 1)
	_choose("Start", ["434 BC - two and a half years before the war", "431 BC - the war begins"],
		0 if Scenario.early else 1, func(i: int) -> void: Scenario.early = i == 0)
	_choose("World size", sizes, _size, func(i: int) -> void: _size = i)
	var sprawl := CheckBox.new()
	sprawl.text = "Sprawled cities (off: compact, as they were)"
	sprawl.button_pressed = Scenario.fantasy
	var touched := [false]  # until ticked by hand, it follows the peoples chosen
	sprawl.toggled.connect(func(_on: bool) -> void: touched[0] = true)
	_choose("Peoples", ["Historical - everyone is human",
		"Fantasy - centaurs, minotaurs, tritons and goblins hold their own lands"],
		1 if Scenario.fantasy else 0, func(i: int) -> void:
			Scenario.fantasy = i == 1
			if not touched[0]:
				sprawl.set_pressed_no_signal(Scenario.fantasy))
	_row("City sprawl", sprawl)
	_choose("World style", ["Gameplay - plenty of good land", "Realism - more hills, scarcer metals"],
		1 if Settings.get_value("realism", false) else 0,
		func(i: int) -> void: Settings.set_value("realism", i == 1))
	var shortages := []
	for i in Hardship.NAMES.size():
		shortages.append("%s - %s" % [Hardship.NAMES[i], Hardship.ABOUT[i]])
	Hardship.severity = Settings.get_value("severity", 1)
	_choose("Shortages", shortages, Hardship.severity, func(i: int) -> void:
		Hardship.severity = i
		Settings.set_value("severity", i))
	_button("Begin", func() -> void:
		Scenario.id = Scenario.LIST[0].id
		Config.scenario_sprawl = sprawl.button_pressed
		MapMenu.side = Config.WORLD_SIZES[SCENARIO_SIZES[_size][0]][1]
		scenario.emit(randi_range(1, 999999)))
	_button("Back", show_start)

## Opens the list of saves over the menu.
func _show_saves() -> void:
	var window := EventWindow.new("Load game")
	SaveWindows.fill_load(window, func(file: String) -> void: continue_saved.emit(file))
	add_child(window)
	window.reset_size()
	window.position = (get_viewport().get_visible_rect().size - window.size) / 2.0
