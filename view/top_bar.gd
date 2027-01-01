class_name TopBar
extends PanelContainer
## Always along the top of the main map: your house, the screens, the totals.

## Height in pixels.
const HEIGHT := 52.0
## Names of the screen buttons.
const SCREENS := ["Family", "City", "Holdings", "Finances", "Diplomacy", "Orders", "Standing", "Town"]
## What each screen is for.
const SCREEN_TIPS := [
	"Your house: who is in it, who follows as head, and the other houses of the city.",
	"Your city: its people, mood, stores and government.",
	"Offices your family holds or can stand for, and candidacies under way.",
	"What your house earns and spends, line by line.",
	"Your city's allies, leagues, vassals and wars.",
	"Send orders: build, buy, give gifts, hold feasts, seek marriages.",
	"Honour, the gods' favour and overreach compared, with justifications and boons.",
	"Your city's districts, its institutions and who is their patron.",
]

## Emitted when a screen button is pressed.
signal screen_pressed(screen: int)

## Your house's name.
var house := Label.new()
## Drachmae.
var _purse := Label.new()
var _change := Label.new()     ## last week's gain or loss
## Population.
var _people := Label.new()
## The screen buttons.
var _buttons: Array[Button] = []

## Builds the bar.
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
	var totals := HBoxContainer.new()
	totals.alignment = BoxContainer.ALIGNMENT_END
	totals.clip_contents = true
	totals.add_theme_constant_override("separation", 6)
	for end: Control in [house, totals]:
		end.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	house.clip_text = true
	house.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.heading(house, 18)
	for label: Label in [_purse, _change, _people]:
		totals.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_STOP  # so it can say why
	row.add_child(house)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	row.add_child(buttons)
	for i in SCREENS.size():
		var button := Button.new()
		button.text = SCREENS[i]
		button.tooltip_text = SCREEN_TIPS[i]
		button.custom_minimum_size.x = 96.0
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE  # so Space and the arrows still work
		button.pressed.connect(screen_pressed.emit.bind(i))
		buttons.add_child(button)
		_buttons.append(button)
	row.add_child(totals)

## Says why the money and the people stand as they do, on pointing at them.
func explain(money: String, people: String) -> void:
	_purse.tooltip_text = money
	_change.tooltip_text = money
	_people.tooltip_text = people

## The money and last week's change to it, then the people if there is room.
func show_totals(purse: String, change: int, people: String) -> void:
	_purse.text = purse
	_change.visible = purse != ""
	_change.text = "(%+d)" % change if change != 0 else "(0)"
	_change.modulate = Color("8fe07f") if change > 0 else (Color("ff7b6b") if change < 0 else Color.WHITE)
	_people.text = "    " + people
	var font := _purse.get_theme_font("font")
	var size_px := _purse.get_theme_font_size("font_size")
	var needed := font.get_string_size(_purse.text + _change.text + _people.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + 12.0
	var buttons := _buttons.size() * 102.0
	_people.visible = purse == "" or needed <= (size.x - buttons - 28.0) / 2.0

## Lights up the button of the open screen (-1 for none).
func mark(screen: int) -> void:
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == screen)
