# Only searches the area around the trip, so there's no huge grid to build.
class_name Pathfinder
extends RefCounted

var map: GridMap2D
var terrains: Array[TerrainType]

func _init(p_map: GridMap2D, p_terrains: Array[TerrainType]) -> void:
	map = p_map
	terrains = p_terrains

func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	for margin in [80, 600]:  # try a wider detour if the first fails
		var region := Rect2i(from, Vector2i.ONE).expand(to).grow(margin)
		region = region.intersection(Rect2i(Vector2i.ZERO, map.size))
		var astar := AStarGrid2D.new()
		astar.region = region
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.update()
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				var terrain := terrains[map.tiles[y * map.size.x + x]]
				if not terrain.passable:
					astar.set_point_solid(Vector2i(x, y))
				elif terrain.move_cost != 1.0:
					astar.set_point_weight_scale(Vector2i(x, y), terrain.move_cost)
		route = astar.get_id_path(from, to)
		if not route.is_empty():
			break
	return route
