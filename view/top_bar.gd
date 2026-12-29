class_name TopBar
extends PanelContainer
# Always along the top of the main map: your house, the screens, the totals.

const HEIGHT := 52.0
const SCREENS := ["Family", "City", "Holdings", "Finances", "Diplomacy", "Orders"]

signal screen_pressed(screen: int)

var house := Label.new()
var totals := Label.new()
var _buttons: Array[Button] = []

func _init() -> void:
	var style := UiTheme.box(UiTheme.WOOD, UiTheme.BRONZE, 0, 6.0, 6)
	style.border_width_bottom = 2
	style.set_corner_radius_all(0)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	add_child(row)
	# The two ends share the spare width, which keeps the buttons in the middle.
	for end: Label in [house, totals]:
		end.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end.clip_text = true
		end.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.heading(house, 18)
	totals.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(house)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	row.add_child(buttons)
	for i in SCREENS.size():
		var button := Button.new()
		button.text = SCREENS[i]
		button.custom_minimum_size.x = 96.0
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE  # so Space and the arrows still work
		button.pressed.connect(screen_pressed.emit.bind(i))
		buttons.add_child(button)
		_buttons.append(button)
	row.add_child(totals)

# Lights up the button of the open screen (-1 for none).
func mark(screen: int) -> void:
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == screen)
