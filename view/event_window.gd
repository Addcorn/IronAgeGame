class_name EventWindow
extends PanelContainer
## The small movable window used for confirmations, army orders and (later)
## events. Drag it by its title. Build one, then add to it at any time:
##   var w := EventWindow.new("A title", "war")
##   w.text("Something has happened.")
##   w.choice("Do this", func() -> void: ...)
##   w.choice("Not now", Callable())        # just closes
##   game.hud.popup(w)
## "picture" is a word for the placeholder drawing, or a Settlement, Person or
## Family. clear() empties the window so it can be filled afresh.

## Emitted when the window closes.
signal closed

## Window width in pixels.
const WIDTH := 360.0
const BOTTOM_ROOM := 70.0  ## kept clear for the toolbar
const MOST_HEIGHT := 620.0  ## beyond this, or on a small screen, the contents scroll

var kind := ""  ## only one window of a kind is open at a time
var key := ""   ## what this one is about
var passive := false  ## only information: never counts as answering an event
## The frame it was shown in, or for a window opened by another's choice, the
## frame that one was: so a follow-up belongs to the same event.
var opened := -1
## "opened" of the window whose choice is being acted on, or -1.
static var answering := -1
## Heading.
var _title := Label.new()
## Holds the picture.
var _picture := VBoxContainer.new()
## Scrolls long windows.
var _scroll := ScrollContainer.new()
## Text and controls.
var _body := VBoxContainer.new()
## Choice buttons.
var _choices := VBoxContainer.new()
## True while being dragged by the title.
var _dragging := false

## Builds an empty window.
func _init(title := "", picture: Variant = null) -> void:
	theme = UiTheme.theme()
	kind = title
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)

	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(_drag)
	_title.text = title
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiTheme.heading(_title, 19)
	bar.add_child(_title)
	var cross := Button.new()
	cross.text = "X"
	cross.focus_mode = Control.FOCUS_NONE
	cross.pressed.connect(close)
	bar.add_child(cross)
	column.add_child(bar)
	column.add_child(HSeparator.new())

	column.add_child(_picture)
	set_picture(picture)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_body.minimum_size_changed.connect(_fit)
	_scroll.add_child(_body)
	column.add_child(_scroll)
	_choices.minimum_size_changed.connect(_fit)
	column.add_child(_choices)

## Sets or removes the picture.
func set_picture(picture: Variant) -> void:
	for child in _picture.get_children():
		child.queue_free()
	if picture == null:
		return
	var art: PlaceholderArt
	if picture is Settlement:
		art = PlaceholderArt.make(PlaceholderArt.Kind.CITY, picture)
	elif picture is Person:
		art = PlaceholderArt.make(PlaceholderArt.Kind.PERSON, picture)
		art.small = true
	elif picture is Family:
		art = PlaceholderArt.make(PlaceholderArt.Kind.CREST, picture)
	else:
		art = PlaceholderArt.make(PlaceholderArt.Kind.EVENT, str(picture))
	art.custom_minimum_size = Vector2(WIDTH - 20.0, 120)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_picture.add_child(art)

## Removes the text, controls and choices.
func clear() -> void:
	for box in [_body, _choices]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	reset_size.call_deferred()

## Adds a paragraph.
func text(words: String) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH - 40.0
	_body.add_child(label)
	return label

## Adds any control to the body.
func add(control: Control) -> Control:
	_body.add_child(control)
	return control

## A labelled drop-down. options are [text, value]; returns the OptionButton.
func option(label: String, options: Array, chosen: int, picked: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size.x = 96.0
	row.add_child(name_label)
	var list := OptionButton.new()
	list.focus_mode = Control.FOCUS_NONE
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.clip_text = true
	for entry: Array in options:
		list.add_item(entry[0])
	if not options.is_empty():
		list.select(clampi(chosen, 0, options.size() - 1))
	list.item_selected.connect(picked)
	row.add_child(list)
	_body.add_child(row)
	return list

## A button. An empty "run" just closes the window; "stay" keeps it open after.
func choice(words: String, run: Callable, why := "", stay := false) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = why != ""
	button.tooltip_text = why
	button.pressed.connect(func() -> void:
		answering = opened
		if not stay:
			close()
		if run.is_valid():
			run.call()
		answering = -1)
	_choices.add_child(button)
	return button

## Adds a control below the choices.
func add_footer(control: Control) -> void:
	_choices.add_child(control)

## Closes and frees the window.
func close() -> void:
	if is_queued_for_deletion():
		return
	hide()
	closed.emit()
	queue_free()

## Sizes the window once it is on screen.
func _ready() -> void:
	_fit()

## Keeps the contents as tall as they need, up to a limit.
func _fit() -> void:
	var most := MOST_HEIGHT
	if is_inside_tree():  # leave room for the picture, the buttons and both bars
		var other := _picture.get_combined_minimum_size().y + _choices.get_combined_minimum_size().y + 230.0
		most = clampf(get_viewport_rect().size.y - other, 90.0, MOST_HEIGHT)
	_scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y, most)
	_settle.call_deferred()

## Shrinks to its contents and pulls a window that hangs off the bottom back up.
func _settle() -> void:
	reset_size()
	if is_inside_tree():
		position.y = clampf(position.y, 0.0, maxf(get_viewport_rect().size.y - size.y - BOTTOM_ROOM, 0.0))

## Moves the window as its title is dragged.
func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			move_to_front()
	elif event is InputEventMouseMotion and _dragging:
		var room := get_viewport_rect().size - Vector2(80, 40)
		position = (position + event.relative).clamp(Vector2(80.0 - size.x, 0), room)
