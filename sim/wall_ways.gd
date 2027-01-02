class_name WallWays
extends RefCounted
## Keeps marching armies outside city walls. A path that would cross a wall is
## led round it, and one that ends inside a closed town stops at the wall.

## Cells of room searched round a wall for a way past it, tried in turn.
const MARGINS := [8, 30, 80]
## Water an army can't walk round a wall through.
const WATER := [TerrainData.DEEP_WATER, TerrainData.SHALLOW_WATER, TerrainData.LAKE]

## The wall map last measured, and the box round each town's cells in it.
static var _measured := {}
static var _boxes := {}  ## town number -> the box round its walled cells
static var _held := {}   ## town number -> its walled cells
## Map row -> where its water starts and stops, read as rows are first wanted
## and thrown away with the wall map (which also changes with a new world).
static var _water := {}

## Coarse cell number -> number of the settlement whose wall holds it.
static func cells_of(settlements: Array[Settlement]) -> Dictionary:
	var found := {}
	for t in settlements.size():
		if not settlements[t].gone:
			for i in settlements[t].walled:
				found[i] = t
	return found

## The number of the town whose wall this tile position is inside, or -1.
static func town_at(walls: Dictionary, tile: Vector2) -> int:
	var c := Vector2i(tile) / Config.DETAIL
	return walls.get(c.y * Config.COARSE_SIZE.x + c.x, -1)

## The box round one town's walled cells. All are measured together, once for
## each wall map, rather than searching every cell for every detour.
static func _box_of(walls: Dictionary, town: int) -> Rect2i:
	if not is_same(walls, _measured):
		_measured = walls
		_boxes = {}
		_held = {}
		_water = {}
		var w := Config.COARSE_SIZE.x
		for i: int in walls:
			var cell := Rect2i(i % w, i / w, 1, 1)
			_boxes[walls[i]] = cell if not _boxes.has(walls[i]) else (_boxes[walls[i]] as Rect2i).merge(cell)
			if not _held.has(walls[i]):
				_held[walls[i]] = []
			_held[walls[i]].append(cell.position)
	return _boxes.get(town, Rect2i())

## The runs of water along one row of the map: [start, end, start, end...].
static func _water_row(overview: GridMap2D, y: int) -> PackedInt32Array:
	var found: Variant = _water.get(y)
	if found == null:
		var runs := PackedInt32Array()
		var w := Config.COARSE_SIZE.x
		var wet := false
		for x in w:
			if (overview.tiles[y * w + x] in WATER) != wet:
				wet = not wet
				runs.append(x)
		if wet:
			runs.append(w)
		_water[y] = runs
		return runs
	return found

## Marks water and closed walls as no way through. Whole runs and only the
## walled cells are visited: asking every cell in turn stalled the game.
static func _block(grid: AStarGrid2D, overview: GridMap2D, open: Callable,
		known: Dictionary) -> void:
	var area := grid.region
	for y in range(area.position.y, area.end.y):
		var runs := _water_row(overview, y)
		for k in range(0, runs.size(), 2):
			var from := maxi(runs[k], area.position.x)
			var to := mini(runs[k + 1], area.end.x)
			if to > from:
				grid.fill_solid_region(Rect2i(from, y, to - from, 1))
	for t: int in _held:
		if not (_boxes[t] as Rect2i).intersects(area):
			continue
		for cell: Vector2i in _held[t]:
			if area.has_point(cell):
				if _let_in(t, open, known):
					break
				grid.set_point_solid(cell)

## Whether a town's gates are open, remembering what has been asked before.
static func _let_in(t: int, open: Callable, known: Dictionary) -> bool:
	if not known.has(t):
		known[t] = open.call(t)
	return known[t]

## A path of tile positions that stays out of every wall except those of the
## towns "open" says yes to (it is given a town's number), and any the path
## already starts inside.
static func keep_out(overview: GridMap2D, walls: Dictionary, path: Array, open: Callable) -> Array:
	if walls.is_empty() or path.size() < 2:
		return path
	var known := {town_at(walls, path[0]): true}  # town number -> let in or not
	var points := _dense(path)
	for attempt in 24:
		var first := -1
		var town := -1
		for i in points.size():
			town = town_at(walls, points[i])
			if town >= 0 and not _let_in(town, open, known):
				first = i
				break
		if first < 0:
			break
		var last := first
		for i in range(points.size() - 1, first, -1):
			if town_at(walls, points[i]) == town:
				last = i
				break
		if last == points.size() - 1:  # where it was going is shut: stop at the wall
			points = points.slice(0, maxi(first, 1))
			break
		var round_it := _round(overview, walls, points[first - 1], points[last + 1], town, open, known)
		if round_it.is_empty():
			known[town] = true  # no way past at all; better than stranding them
			continue
		points = points.slice(0, first) + round_it + points.slice(last + 1)
	if points.size() < 2:
		points.append(points[0])
	return _straightened(points)

## The path as points no more than a tile apart.
static func _dense(path: Array) -> Array:
	var found: Array = [path[0]]
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var steps := maxi(ceili(a.distance_to(b)), 1)
		for k in range(1, steps + 1):
			found.append(a.lerp(b, float(k) / steps))
	return found

## Drops the points in the middle of straight runs.
static func _straightened(points: Array) -> Array:
	var found: Array = [points[0]]
	for i in range(1, points.size() - 1):
		var before: Vector2 = found.back()
		var here: Vector2 = points[i]
		var after: Vector2 = points[i + 1]
		if absf((here - before).normalized().cross((after - here).normalized())) > 0.001:
			found.append(here)
	found.append(points.back())
	return found

## The way round one town's wall between two tile positions just outside it.
static func _round(overview: GridMap2D, walls: Dictionary, from: Vector2, to: Vector2, town: int,
		open: Callable, known: Dictionary) -> Array:
	var a := Vector2i(from) / Config.DETAIL
	var b := Vector2i(to) / Config.DETAIL
	var box := Rect2i(a, Vector2i.ONE).merge(Rect2i(b, Vector2i.ONE))
	var held := _box_of(walls, town)
	if held.has_area():
		box = box.merge(held)
	for margin: int in MARGINS:
		var grid := AStarGrid2D.new()
		grid.region = box.grow(margin).intersection(Rect2i(Vector2i.ZERO, Config.COARSE_SIZE))
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		_block(grid, overview, open, known)
		grid.set_point_solid(a, false)
		grid.set_point_solid(b, false)
		var cells := grid.get_id_path(a, b)
		if not cells.is_empty():
			var found: Array = []
			for cell in cells:
				found.append(Vector2(cell * Config.DETAIL) + Vector2.ONE * (Config.DETAIL / 2.0))
			found.append(to)
			return found
	return []
