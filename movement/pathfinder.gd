## Only searches the area around the trip, so there's no huge grid to build.

class_name Pathfinder
extends RefCounted

## The full-detail map.
var map: GridMap2D
## Terrain kinds, for movement costs.
var terrains: Array[TerrainType]
var _costs := PackedFloat32Array()  ## by terrain id; 0 means no way through

## Remembers the map and each terrain's cost.
func _init(p_map: GridMap2D, p_terrains: Array[TerrainType]) -> void:
	map = p_map
	terrains = p_terrains
	for terrain in terrains:
		_costs.append(terrain.move_cost if terrain.passable else 0.0)

## "margins" are how far past the trip to look, tried in turn. Safe to call from
## another thread: it only reads the map.
func find_path(from: Vector2i, to: Vector2i, margins: Array = [80, 600]) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	for margin in margins:  # try a wider detour if the first fails
		var region := Rect2i(from, Vector2i.ONE).expand(to).grow(margin)
		region = region.intersection(Rect2i(Vector2i.ZERO, map.size))
		var astar := AStarGrid2D.new()
		astar.region = region
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.update()
		# Plain lookups: threads sharing the TerrainType objects slow each other.
		var tiles := map.tiles
		var costs := _costs
		var width := map.size.x
		for y in range(region.position.y, region.end.y):
			var row := y * width
			for x in range(region.position.x, region.end.x):
				var cost := costs[tiles[row + x]]
				if cost != 1.0:
					if cost == 0.0:
						astar.set_point_solid(Vector2i(x, y))
					else:
						astar.set_point_weight_scale(Vector2i(x, y), cost)
		route = astar.get_id_path(from, to)
		if not route.is_empty():
			break
	return route
