class_name MapMenu
extends CanvasLayer
# The start screen: pick a map type, and optionally a seed to repeat a world.

signal chosen(index: int, world_seed: int)
signal continue_saved

var _seed := LineEdit.new()
var _buttons := GridContainer.new()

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
		resume.pressed.connect(continue_saved.emit)
		column.add_child(resume)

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

	_seed.placeholder_text = "Seed (leave blank for a new world)"
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Config.WORLD_SEED != 0:
		_seed.text = str(Config.WORLD_SEED)
	column.add_child(_seed)

func _pick(index: int) -> void:
	var text := _seed.text.strip_edges()
	var world_seed := randi_range(1, 999999)
	if text.is_valid_int() and text.to_int() != 0:
		world_seed = text.to_int()
	elif not text.is_empty():
		world_seed = hash(text)  # words work as seeds too
	chosen.emit(index, world_seed)
