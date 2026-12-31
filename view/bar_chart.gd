class_name BarChart
extends Control
## Horizontal bars with their names and figures, largest first.

const ROW := 22.0     ## height of one bar's row
const LABELS := 270.0 ## room for the names
const FIGURES := 110.0 ## room for the figures

## [[name, value]].
var rows: Array = []
## How a figure is written, such as "%.0f ms".
var written := "%.0f"

## Makes a chart.
static func of(p_rows: Array, p_written: String) -> BarChart:
	var chart := BarChart.new()
	chart.rows = p_rows
	chart.written = p_written
	chart.custom_minimum_size = Vector2(640, ROW * p_rows.size() + 6.0)
	return chart

## Draws each row.
func _draw() -> void:
	var font := get_theme_default_font()
	var most := 0.000001
	for row: Array in rows:
		most = maxf(most, row[1])
	for i in rows.size():
		var y := ROW * i + 3.0
		var width: float = (size.x - LABELS - FIGURES) * rows[i][1] / most
		draw_string(font, Vector2(2, y + 14.0), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, LABELS - 8.0, 13, Color("e8dcc0"))
		draw_rect(Rect2(LABELS, y + 3.0, maxf(width, 1.0), ROW - 8.0), UiTheme.GOLD)
		draw_string(font, Vector2(LABELS + width + 6.0, y + 14.0), written % rows[i][1],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiTheme.FADED)
