class_name VersionLabel
extends CanvasLayer
## The version number, small and faint in the bottom right of every screen.

## Puts the version label on screen.
func _init() -> void:
	layer = 100  # above menus and pages
	var label := Label.new()
	label.text = "v" + Version.NUMBER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	label.add_theme_constant_override("outline_size", 3)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -6.0
	label.offset_bottom = -1.0
