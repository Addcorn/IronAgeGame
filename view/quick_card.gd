class_name QuickCard
extends PanelContainer
## A small card beside the mouse: the quick view shown by Ctrl+click on a name.

## Card heading.
var _title := Label.new()
## Card text.
var _body := Label.new()
## Button that opens the full page.
var _open := Button.new()
## What the card is about.
var _subject: Variant
## Opens the full page for a subject.
var _on_open: Callable
var _instead := Callable()  ## for things without a page

## Builds the card.
func setup(on_open: Callable) -> void:
	_on_open = on_open
	var back := UiTheme.box(UiTheme.WOOD, UiTheme.BRONZE, 2, 6.0, 6)
	back.bg_color.a = 1.0
	back.set_content_margin_all(12.0)
	add_theme_stylebox_override("panel", back)
	var column := VBoxContainer.new()
	add_child(column)
	var top := HBoxContainer.new()
	UiTheme.heading(_title, 20)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var shut := Button.new()
	shut.text = "X"
	shut.focus_mode = Control.FOCUS_NONE
	shut.pressed.connect(hide)
	top.add_child(shut)
	column.add_child(top)
	column.add_child(HSeparator.new())
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 340.0
	column.add_child(_body)
	_open.text = "Open full page"
	_open.focus_mode = Control.FOCUS_NONE
	_open.pressed.connect(func() -> void:
		hide()
		if _instead.is_valid():
			_instead.call()
		else:
			_on_open.call(_subject))
	column.add_child(_open)
	hide()

## Shows the card beside the mouse.
func open(subject: Variant, title: String, lines: PackedStringArray, button := "Open full page",
		instead := Callable()) -> void:
	_subject = subject
	_instead = instead
	_open.text = button
	_title.text = Ours.mark(title, subject)
	_body.text = "\n".join(lines)
	show()
	reset_size()
	var room := get_viewport_rect().size
	position = (get_viewport().get_mouse_position() + Vector2(16, 8)).clamp(
		Vector2(8, TopBar.HEIGHT + 8.0), (room - get_combined_minimum_size() - Vector2(8, 72)).max(Vector2(8, 8)))
