class_name MapMenu
extends CanvasLayer
## The start screen: pick a map type, and optionally a seed to repeat a world.

## Emitted when a map type is picked.
signal chosen(index: int, world_seed: int)
## Emitted when a map file is picked.
signal chosen_file(path: String, world_seed: int)
## Emitted to load a saved game from this file.
signal continue_saved(file: String)
## Emitted to start the generation test.
signal run_generation_test

## The size picked last time, kept while the game is running.
static var side := Config.STANDARD_SIDE
## name, scale, roughly how many people a Standard world then starts with
const PEOPLE := [["Very few", 0.25, "110,000"], ["Few", 0.5, "330,000"], ["Standard", 1.0, "500,000"],
	["Many", 2.0, "1 million"], ["Crowded", 3.0, "1.5 million"]]

## Box for typing a seed.
var _seed := LineEdit.new()
## The map type buttons.
var _buttons := GridContainer.new()

## Builds the menu.
func _ready() -> void:
	var back := ColorRect.new()
	back.color = UiTheme.BACKDROP
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.theme = UiTheme.theme()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	centre.add_child(column)

	var title := Label.new()
	title.text = "Choose your world"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.heading(title, 36)
	column.add_child(title)

	if SaveGame.exists():
		var resume := Button.new()
		resume.text = "Continue saved game"
		resume.custom_minimum_size.y = 40.0
		var newest: Dictionary = SaveGame.all()[0]
		resume.tooltip_text = "%s: %s" % [newest.name, newest.about]
		resume.pressed.connect(continue_saved.emit.bind(newest.path))
		column.add_child(resume)
		var other := Button.new()
		other.text = "Load another game..."
		other.pressed.connect(_show_saves)
		column.add_child(other)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var label := Label.new()
	label.text = "World size"
	row.add_child(label)
	var sizes := OptionButton.new()
	for i in Config.WORLD_SIZES.size():
		var cells: int = Config.WORLD_SIZES[i][1]
		var km := cells * Config.DETAIL * Config.TILE_METRES / 1000.0
		sizes.add_item("%s - %d km across, %s km2" % [Config.WORLD_SIZES[i][0], roundi(km),
			Settlement.commas(roundi(km * km / 100.0) * 100)])
		if cells == side:
			sizes.select(i)
	sizes.item_selected.connect(func(i: int) -> void: side = Config.WORLD_SIZES[i][1])
	row.add_child(sizes)
	var note := Label.new()
	note.text = "(map files are always Standard)"
	row.add_child(note)

	var style_row := HBoxContainer.new()
	style_row.alignment = BoxContainer.ALIGNMENT_CENTER
	style_row.add_theme_constant_override("separation", 10)
	column.add_child(style_row)
	var style_label := Label.new()
	style_label.text = "World style"
	style_row.add_child(style_label)
	var styles := OptionButton.new()
	styles.add_item("Gameplay - varied country, plenty of good land")
	styles.add_item("Realism - one climate, more hills, scarcer metals")
	styles.select(1 if Settings.get_value("realism", false) else 0)
	styles.item_selected.connect(func(i: int) -> void: Settings.set_value("realism", i == 1))
	style_row.add_child(styles)

	var people_row := HBoxContainer.new()
	people_row.alignment = BoxContainer.ALIGNMENT_CENTER
	people_row.add_theme_constant_override("separation", 10)
	column.add_child(people_row)
	var people_label := Label.new()
	people_label.text = "Population"
	people_row.add_child(people_label)
	var people := OptionButton.new()
	for i in PEOPLE.size():
		people.add_item("%s - about %s people" % [PEOPLE[i][0], PEOPLE[i][2]])
		if is_equal_approx(PEOPLE[i][1], float(Settings.get_value("population", 1.0))):
			people.select(i)
	people.item_selected.connect(func(i: int) -> void: Settings.set_value("population", PEOPLE[i][1]))
	people_row.add_child(people)

	var hard_row := HBoxContainer.new()
	hard_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hard_row.add_theme_constant_override("separation", 10)
	column.add_child(hard_row)
	var hard_label := Label.new()
	hard_label.text = "Shortages"
	hard_row.add_child(hard_label)
	var hardness := OptionButton.new()
	for i in Hardship.NAMES.size():
		hardness.add_item("%s - %s" % [Hardship.NAMES[i], Hardship.ABOUT[i]])
	Hardship.severity = Settings.get_value("severity", 1)
	hardness.select(Hardship.severity)
	hardness.item_selected.connect(func(i: int) -> void:
		Hardship.severity = i
		Settings.set_value("severity", i))
	hard_row.add_child(hardness)

	_buttons.columns = 2
	_buttons.add_theme_constant_override("h_separation", 12)
	_buttons.add_theme_constant_override("v_separation", 10)
	column.add_child(_buttons)
	for i in MapTypes.LIST.size():
		var button := Button.new()
		button.text = "%s\n%s" % [MapTypes.LIST[i].name, MapTypes.LIST[i].about]
		button.custom_minimum_size = Vector2(470, 56)
		button.pressed.connect(_pick.bind(i))
		_buttons.add_child(button)

	# Maps made as files, from the maps folders.
	for path in CustomMap.files():
		var read := CustomMap.read(path)
		var button := Button.new()
		if read.error == "":
			button.text = "%s\n%s" % [read.data.name, read.data.get("about", "A map file")]
			button.pressed.connect(_pick_file.bind(path))
		else:
			button.text = "%s can't be loaded\n%s" % [path.get_file(), read.error]
			button.disabled = true
		button.custom_minimum_size = Vector2(470, 56)
		button.clip_text = true
		button.tooltip_text = button.text
		_buttons.add_child(button)

	_seed.placeholder_text = "Seed (leave blank for a new world)"
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Config.WORLD_SEED != 0:
		_seed.text = str(Config.WORLD_SEED)
	column.add_child(_seed)

	var test := Button.new()
	test.text = "Run generation test (every map at every size, over an hour)"
	test.pressed.connect(run_generation_test.emit)
	column.add_child(test)

## Opens the list of saves over the menu.
func _show_saves() -> void:
	var window := EventWindow.new("Load game")
	SaveWindows.fill_load(window, func(file: String) -> void: continue_saved.emit(file))
	add_child(window)
	window.reset_size()
	window.position = (get_viewport().get_visible_rect().size - window.size) / 2.0

## Passes on a map type choice.
func _pick(index: int) -> void:
	chosen.emit(index, _chosen_seed())

## Passes on a map file choice.
func _pick_file(path: String) -> void:
	chosen_file.emit(path, _chosen_seed())

## The typed seed, or a random one.
func _chosen_seed() -> int:
	var text := _seed.text.strip_edges()
	var world_seed := randi_range(1, 999999)
	if text.is_valid_int() and text.to_int() != 0:
		world_seed = text.to_int()
	elif not text.is_empty():
		world_seed = hash(text)  # words work as seeds too
	return world_seed
