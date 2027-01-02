class_name SupplyView
extends RefCounted
## Draws the Supply lines map mode over the plain map: a line from each army to
## whatever feeds it, by land solid and by sea dashed, red where it is cut.

const FED := Color("3fd46a")     ## a line that holds
const SHORT := Color("f0b429")   ## holding, or not, with little bread left
const CUT := Color("e5484d")     ## a line that is cut
const FOE := Color("9b6bd6")     ## what cuts lines
const REDRAW_MS := 250           ## how often lines are redrawn while time runs
const STEP_PIXELS := 6.0         ## points of a line closer than this on screen are skipped

## Draws every line of your armies and of those fighting beside you.
static func draw(game: TerrainGame, on: CanvasItem) -> void:
	var war := game.war
	var day := game.clock.day()
	var zoom := game.get_viewport().get_camera_2d().zoom.x
	var width := 4.0 / zoom
	var font := ThemeDB.fallback_font
	for army: Dictionary in war.armies:
		var home := war.town(army.home)
		if not war.is_mine(army) and not war.welcome(game.family.home, home):
			continue
		var here := war.position_of(army, day)
		var at := game.map_to_local(Vector2i(here))
		var supply: Dictionary = army.get("supply", {})
		var cut: bool = int(supply.get("from", army.home)) < 0
		var colour := CUT if cut else (SHORT if Supply.stock(army) < Supply.SHORT_DAYS else FED)
		for leg: Array in [[supply.get("path", []), false], [supply.get("sea", []), true]]:
			var path: Array = _thin(leg[0], STEP_PIXELS / zoom / Config.TILE)
			for i in path.size() - 1:
				var a := game.map_to_local(Vector2i(path[i]))
				var b := game.map_to_local(Vector2i(path[i + 1]))
				if leg[1] or cut:
					on.draw_dashed_line(a, b, colour, width, width * 3.0)
				else:
					on.draw_line(a, b, colour, width)
		on.draw_circle(at, width * 2.0, colour)
		on.draw_string(font, at + Vector2(width * 3.0, -width * 2.0), "%s: %d days" % [home.title, int(Supply.stock(army))],
			HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 / zoom), Color.WHITE)
		if cut and war.is_mine(army):
			for bar: Dictionary in Supply.blockers(war, army, day):
				if bar.why != supply.why:
					continue  # only what stands in this line's way
				var spot := game.map_to_local(Vector2i(bar.at))
				var radius := maxf(Supply.BLOCK_KM * 1000.0 / Config.TILE_METRES * Config.TILE, width * 4.0)
				on.draw_arc(spot, radius, 0.0, TAU, 32, FOE, width)

## A way has hundreds of points, each a separate stroke to draw. Keeps those far
## enough apart to be seen, and both ends.
static func _thin(path: Array, apart: float) -> Array:
	if path.size() < 3:
		return path
	var found: Array = [path[0]]
	for i in range(1, path.size() - 1):
		if Vector2(path[i]).distance_to(Vector2(found[-1])) >= apart:
			found.append(path[i])
	found.append(path[-1])
	return found
