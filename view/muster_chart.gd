class_name MusterChart
extends Control
## Bar charts for the military tab: how the whole city divides, then the units
## the fighting men serve in, with each unit's readiness beside it.

## Chart width in pixels.
const WIDTH := 760.0
## Colours of the parts of a bar.
const PARTS := ["3987e5", "d95926", "199e70", "c98500"]
## Colour of the unit bars.
const BAR_COLOUR := Color("3987e5")
## Height of a row.
const ROW := 34.0
## Width of the unit names.
const NAME_WIDTH := 150.0
## Longest bar.
const BAR_WIDTH := 320.0
## Where the readiness column starts.
const READY_X := 620.0

## The figures being charted.
var _muster: Dictionary
var _hits: Array = []  ## [rectangle, what to say when pointed at]

## Makes a chart of a city's muster.
static func make(muster: Dictionary) -> MusterChart:
	var chart := MusterChart.new()
	chart._muster = muster
	chart.custom_minimum_size = Vector2(WIDTH, 170.0 + ROW * (Config.TROOPS.size() + 1))
	return chart

## Writes a piece of text.
func _write(at: Vector2, text: String, colour := UiTheme.PARCHMENT, size_of := 15) -> void:
	draw_string(UiTheme.font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of, colour)

## Draws the chart.
func _draw() -> void:
	_hits.clear()
	var m := _muster
	var people: int = m.citizens + m.outsiders
	_write(Vector2(0, 18), "The whole city: %s people" % Settlement.commas(people), UiTheme.GOLD, 19)
	var counts := [m.fighting, m.young + m.old + m.unfit, m.women, m.outsiders]
	var mixed: bool = m.women_fighting > 0
	var labels := ["Fighting men and women" if mixed else "Fighting men",
		"Too young, old or unfit" if mixed else "Men too young, old or unfit",
		"Citizen women", "Not citizens"]
	var x := 0.0
	for n in counts.size():
		var wide: float = WIDTH * counts[n] / maxi(people, 1)
		var box := Rect2(x, 30, maxf(wide - 2.0, 0.0), 30)  # a small gap between parts
		draw_rect(box, Color(PARTS[n]))
		_hits.append([box, _share(labels[n], counts[n], people)])
		x += wide
	for n in PARTS.size():  # the key, two to a row
		var at := Vector2((n % 2) * 380.0, 82.0 + (n / 2) * 24.0)
		draw_rect(Rect2(at - Vector2(0, 11), Vector2(12, 12)), Color(PARTS[n]))
		_write(at + Vector2(20, 0), _share(labels[n], counts[n], people))

	var top := 150.0
	_write(Vector2(0, top), "Units", UiTheme.GOLD, 19)
	_write(Vector2(READY_X, top), "Readiness", UiTheme.GOLD, 19)
	var most := 1
	for troop: String in Config.TROOPS:
		most = maxi(most, m.units[troop])
	var y := top + 14.0
	for troop: String in Config.TROOPS:
		var number: int = m.units[troop]
		_write(Vector2(0, y + 19), troop)
		var wide := BAR_WIDTH * number / most
		if number > 0:
			draw_rect(Rect2(NAME_WIDTH, y + 5, maxf(wide, 2.0), 20), BAR_COLOUR)
		_write(Vector2(NAME_WIDTH + wide + 8, y + 20), Settlement.commas(number))
		if number > 0:
			var loaded: float = m.readiness[troop]
			draw_rect(Rect2(READY_X, y + 9, 90, 12), Color(1, 1, 1, 0.14))
			draw_rect(Rect2(READY_X, y + 9, 90 * loaded, 12), UiTheme.GOLD)
			_write(Vector2(READY_X + 98, y + 20), "%d%%" % roundi(loaded * 100.0))
		else:
			_write(Vector2(READY_X, y + 20), "none", UiTheme.FADED)
		_hits.append([Rect2(0, y, WIDTH, ROW), _share(troop, number, m.fighting, "of those who fight")])
		y += ROW

## Tooltip text for a share of a whole.
static func _share(label: String, number: int, of: int, what := "") -> String:
	return "%s: %s (%d%%%s)" % [label, Settlement.commas(number), roundi(100.0 * number / maxi(of, 1)),
		"" if what == "" else " " + what]

## The tooltip for whatever is under the mouse.
func _get_tooltip(at: Vector2) -> String:
	for hit: Array in _hits:
		if hit[0].has_point(at):
			return hit[1]
	return ""
