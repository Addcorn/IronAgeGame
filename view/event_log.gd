class_name EventLog
extends PanelContainer
## Bottom right: a small tab that opens into the world's news when pointed at.

## Size when closed.
const SMALL := Vector2(280, 0)
## Size when opened.
const BIG := Vector2(470, 460)
const MOST := 80  ## lines listed

## Kinds of event filtered out.
var hidden_kinds: Array = []
## Whether to show building and city news from everywhere.
var whole_world := false
## Whether the log is open.
var expanded := false
## The running game.
var _game: TerrainGame
## Heading.
var _title := Label.new()
## Newest entry, shown when closed.
var _latest := Label.new()
## Filters and list, shown when open.
var _full := VBoxContainer.new()
## The entries.
var _lines := VBoxContainer.new()
## Chronicle change count last drawn.
var _seen := -1

## Builds the log.
func setup(game: TerrainGame) -> void:
	_game = game
	custom_minimum_size = SMALL
	var column := VBoxContainer.new()
	add_child(column)
	_title.text = "Event log"
	UiTheme.heading(_title, 16)
	column.add_child(_title)
	_latest.clip_text = true
	_latest.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_latest.add_theme_font_size_override("font_size", 13)
	column.add_child(_latest)

	_full.visible = false
	_full.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_full)
	var filters := HFlowContainer.new()
	for kind: String in Chronicle.KINDS:
		var button := _toggle(Chronicle.KINDS[kind], true)
		button.toggled.connect(func(on: bool) -> void:
			if on:
				hidden_kinds.erase(kind)
			else:
				hidden_kinds.append(kind)
			fill())
		filters.add_child(button)
	var world := _toggle("Building elsewhere", false)
	world.tooltip_text = "Also show building and city news from outside your city's zone."
	world.toggled.connect(func(on: bool) -> void:
		whole_world = on
		fill())
	filters.add_child(world)
	_full.add_child(filters)
	_full.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lines)
	_full.add_child(scroll)

## A filter button.
func _toggle(text: String, on: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_pressed = on
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 12)
	return button

## Called every frame: opens under the mouse and keeps to its corner.
func refresh() -> void:
	var mouse := get_viewport().get_mouse_position()
	var over := get_global_rect().grow(6.0).has_point(mouse)
	if over != expanded:
		expand(over)
	if _game.chronicle != null and _game.chronicle.changes != _seen:
		_seen = _game.chronicle.changes
		fill()
	var room := get_viewport_rect().size
	position = room - size - Vector2(8, 68)

## Opens or closes the log.
func expand(on: bool) -> void:
	expanded = on
	_full.visible = on
	_latest.visible = not on
	custom_minimum_size = BIG if on else SMALL
	if on:
		fill()
	reset_size()

## Refills the entries.
func fill() -> void:
	if _game.chronicle == null:
		return
	var list := _game.chronicle.shown(hidden_kinds, whole_world)
	_latest.text = "Nothing yet." if list.is_empty() else list[0].text
	if not expanded:
		return
	for child in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	if list.is_empty():
		_lines.add_child(_line("Nothing to show."))
	for entry: Dictionary in list.slice(0, MOST):
		var week := int(float(entry.day) / 7.0)  # dated as the clock shows it
		var line := _line("Y%d %s %d: %s" % [week / 52 + 1, GameClock.SEASONS[week % 52 / 13],
			week % 52 % 13 + 1, entry.text])
		var place := int(entry.place)
		if place >= 0:  # click for the page, Ctrl+click for a quick view
			var s: Settlement = _game.settlements[place]
			line.set_meta("subject", s)
			line.pressed.connect(func() -> void:
				if Hud._ctrl_held():
					_game.hud.quick_view(s)
				else:
					_game.hud.show_page(s))
		_lines.add_child(line)

## One clickable entry.
func _line(text: String) -> Button:
	var line := Button.new()
	line.flat = true
	line.text = text
	line.alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = BIG.x - 50.0
	line.focus_mode = Control.FOCUS_NONE
	line.add_theme_font_size_override("font_size", 13)
	return line
