class_name Graph
extends Control
## A small line graph of one figure over the weeks. Point at it to read a value.

## Room left at the left for the scale.
const MARGIN := 56.0

## The values, oldest first.
var values := PackedFloat32Array()

## Makes a graph of some values.
static func of(p_values: PackedFloat32Array) -> Graph:
	var graph := Graph.new()
	graph.values = p_values
	graph.custom_minimum_size = Vector2(360, 140)
	graph.mouse_filter = Control.MOUSE_FILTER_STOP
	return graph

## The lowest and highest the scale runs to.
func _range() -> Vector2:
	var low := INF
	var high := -INF
	for v in values:
		low = minf(low, v)
		high = maxf(high, v)
	if high - low < 1.0:
		low -= 0.5
		high += 0.5
	return Vector2(low, high)

## Where the value at "i" is drawn.
func _point(i: int, bounds: Vector2) -> Vector2:
	var x := MARGIN + (size.x - MARGIN - 6.0) * i / maxf(values.size() - 1, 1.0)
	return Vector2(x, 8.0 + (size.y - 16.0) * (1.0 - (values[i] - bounds.x) / (bounds.y - bounds.x)))

## Draws the scale and the line.
func _draw() -> void:
	var font := get_theme_default_font()
	if values.size() < 2:
		draw_string(font, Vector2(8, size.y / 2.0), "Too few weeks to draw yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiTheme.FADED)
		return
	var bounds := _range()
	for share: float in [0.0, 0.5, 1.0]:
		var y := 8.0 + (size.y - 16.0) * share
		draw_line(Vector2(MARGIN, y), Vector2(size.x - 6.0, y), Color(UiTheme.FADED, 0.25), 1.0)
		draw_string(font, Vector2(2, y + 4.0), Settlement.commas(roundi(lerpf(bounds.y, bounds.x, share))),
			HORIZONTAL_ALIGNMENT_LEFT, MARGIN - 6.0, 12, UiTheme.FADED)
	var line := PackedVector2Array()
	for i in values.size():
		line.append(_point(i, bounds))
	draw_polyline(line, UiTheme.GOLD, 2.0, true)
	draw_circle(line[-1], 4.0, UiTheme.GOLD)

## The value under the pointer.
func _get_tooltip(point: Vector2) -> String:
	if values.size() < 2:
		return ""
	var share := clampf((point.x - MARGIN) / maxf(size.x - MARGIN - 6.0, 1.0), 0.0, 1.0)
	var i := roundi(share * (values.size() - 1))
	var ago := values.size() - 1 - i
	return "%s (%s)" % [Settlement.commas(roundi(values[i])), "now" if ago == 0 else "%d weeks ago" % ago]
