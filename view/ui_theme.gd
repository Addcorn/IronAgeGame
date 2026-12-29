class_name UiTheme
extends RefCounted
## The look of every panel and button: dark wood, bronze edges, parchment text.

## Near-black, for outlines.
const INK := Color("17110c")
## Panel background.
const WOOD := Color(0.13, 0.10, 0.07, 0.94)
## Panel edges.
const BRONZE := Color("8a6d38")
## Headings.
const GOLD := Color("e0bd6c")
## Ordinary text.
const PARCHMENT := Color("eee2c4")
## Less important text.
const FADED := Color("a99b7d")
## Full-screen background.
const BACKDROP := Color("1b1510")

## The theme, once built.
static var _theme: Theme
## The font, once built.
static var _font: Font

## A book face where the computer has one (Palatino or Georgia on Windows).
static func font() -> Font:
	if _font == null:
		var serif := SystemFont.new()
		serif.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Palatino",
			"Georgia", "DejaVu Serif", "serif"])
		serif.multichannel_signed_distance_field = false
		serif.fallbacks = [ThemeDB.fallback_font]
		_font = serif
	return _font

## A panel or button style.
static func box(fill: Color, edge: Color, border := 1, pad := 8.0, shadow := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(pad)
	style.shadow_size = shadow
	style.shadow_color = Color(0, 0, 0, 0.45)
	return style

## A heading in gold.
static func heading(label: Label, size: int) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", GOLD)

## The theme every control uses.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 15
	t.set_stylebox("panel", "PanelContainer", box(WOOD, BRONZE, 2, 10.0, 8))
	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	for state in [["normal", "2c2217", BRONZE], ["hover", "43331f", GOLD],
			["pressed", "e0bd6c", GOLD], ["disabled", "221c15", BRONZE]]:
		var style := box(Color(state[1]), state[2], 1, 5.0)
		style.content_margin_left = 12.0
		style.content_margin_right = 12.0
		t.set_stylebox(state[0], "Button", style)
	t.set_stylebox("hover_pressed", "Button", t.get_stylebox("pressed", "Button"))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PARCHMENT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_stylebox("normal", "LineEdit", box(INK, BRONZE, 1, 8.0))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), GOLD, 1, 8.0))
	t.set_color("font_color", "LineEdit", PARCHMENT)
	t.set_color("font_placeholder_color", "LineEdit", FADED)
	t.set_stylebox("background", "ProgressBar", box(INK, BRONZE, 1, 0.0))
	t.set_stylebox("fill", "ProgressBar", box(BRONZE, GOLD, 1, 0.0))
	t.set_color("font_color", "ProgressBar", PARCHMENT)
	var line := StyleBoxLine.new()
	line.color = BRONZE
	t.set_stylebox("separator", "HSeparator", line)
	var upright := line.duplicate() as StyleBoxLine
	upright.vertical = true
	t.set_stylebox("separator", "VSeparator", upright)
	t.set_stylebox("scroll", "VScrollBar", box(INK, INK, 0, 3.0))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", box(BRONZE, GOLD, 0, 3.0))
	# Menus: the right-click list and drop-downs.
	var sheet := box(WOOD, BRONZE, 2, 6.0, 6)
	sheet.bg_color.a = 1.0
	t.set_stylebox("panel", "PopupMenu", sheet)
	t.set_stylebox("hover", "PopupMenu", box(Color("43331f"), GOLD, 1, 4.0))
	t.set_stylebox("separator", "PopupMenu", line)
	t.set_stylebox("labeled_separator_left", "PopupMenu", line)
	t.set_stylebox("labeled_separator_right", "PopupMenu", line)
	t.set_color("font_color", "PopupMenu", PARCHMENT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_disabled_color", "PopupMenu", FADED)
	t.set_color("font_separator_color", "PopupMenu", GOLD)
	t.set_constant("v_separation", "PopupMenu", 8)
	_theme = t
	return t
