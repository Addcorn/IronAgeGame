class_name LandLanes
extends RefCounted
## The land on a coarse grid of 400 m cells, so armies can find a way round
## lakes and mountains. Built the first time an army needs it.

const CELL := 4  ## coarse cells per land cell

## Size of the coarse grid.
var size: Vector2i
## Path finder over the land cells.
var _astar := AStarGrid2D.new()

## Marks which cells are land and how costly each is.
func _init(overview: GridMap2D, terrains: Array[TerrainType]) -> void:
	size = overview.size / CELL
	_astar.region = Rect2i(Vector2i.ZERO, size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for y in size.y:
		for x in size.x:
			var wet := 0
			var effort := 0.0
			var road := false
			for dy in CELL:
				for dx in CELL:
					var id: int = overview.tiles[(y * CELL + dy) * overview.size.x + x * CELL + dx]
					if id == TerrainData.ROAD or id == TerrainData.BRIDGE:
						road = true
					if id <= TerrainData.SHALLOW_WATER or id == TerrainData.LAKE:
						wet += 1
					else:
						effort += terrains[id].move_cost
			var cell := Vector2i(x, y)
			if wet > CELL * CELL / 2 and not road:
				_astar.set_point_solid(cell)
			else:
				_astar.set_point_weight_scale(cell, 0.6 if road else maxf(effort / maxi(CELL * CELL - wet, 1), 0.6))

## The nearest passable cell to a tile.
func _cell(tile: Vector2) -> Vector2i:
	var c := Vector2i(tile) / (Config.DETAIL * CELL)
	c = c.clamp(Vector2i.ZERO, size - Vector2i.ONE)
	if not _astar.is_point_solid(c):
		return c
	for r in range(1, 12):  # the nearest dry cell
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q := c + Vector2i(dx, dy)
				if _astar.region.has_point(q) and not _astar.is_point_solid(q):
					return q
	return c

## Tile positions from one point to the other, or empty if no way by land.
func path(from: Vector2, to: Vector2) -> Array:
	var a := _cell(from)
	var b := _cell(to)
	var found: Array = [from]
	if a != b:
		var cells := _astar.get_id_path(a, b)
		if cells.is_empty():
			return []
		var half := Vector2.ONE * (Config.DETAIL * CELL / 2.0)
		for i in range(1, cells.size() - 1):
			found.append(Vector2(cells[i] * Config.DETAIL * CELL) + half)
	found.append(to)
	return found
