class_name Voyage
extends RefCounted
# Plans a trip that goes by boat: walk to the shore, sail, walk from the shore.
# Routes are lists of tiles in travelling order.

static func plan(game: TerrainGame, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var lanes := game.sea_lanes
	var route: Array[Vector2i] = []
	var afloat := game.is_sea(from)
	var to_sea := game.is_sea(to)
	var start := lanes.nearest_water(from)
	var finish := lanes.nearest_water(to)
	if start.x < 0 or finish.x < 0:
		return route
	var cells := lanes.route(start, finish)
	if cells.is_empty():
		return route
	var board := from if afloat else _shore(game, start, from)
	var land := to if to_sea else _shore(game, finish, to)
	if board.x < 0 or land.x < 0:
		return route
	if not afloat:
		route = game.pathfinder.find_path(from, board)
		if route.is_empty():
			return route  # no way down to the coast
		route.pop_front()  # the tile we're already on
	var last := board
	for cell in cells:
		var next := lanes.tile_of(cell)
		_line(route, last, next)
		last = next
	_line(route, last, land)
	if not to_sea:
		var ashore := game.pathfinder.find_path(land, to)
		if ashore.is_empty():
			return [] as Array[Vector2i]
		ashore.pop_front()
		route.append_array(ashore)
	return route

# The land tile nearest a sea cell, on the same island as "near".
static func _shore(game: TerrainGame, cell: Vector2i, near: Vector2i) -> Vector2i:
	var centre := game.sea_lanes.tile_of(cell)
	var island := game.island_at(near)
	for r in 80:
		for k in range(-r, r + 1):
			for p: Vector2i in [centre + Vector2i(k, -r), centre + Vector2i(k, r),
					centre + Vector2i(-r, k), centre + Vector2i(r, k)]:
				if game.map.has_cell(p) and not game.is_sea(p) and game.terrains[game.map.get_terrain(p)].passable \
						and (island == 0 or game.island_at(p) == island):
					return p
	return Vector2i(-1, -1)

static func _line(route: Array[Vector2i], from: Vector2i, to: Vector2i) -> void:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for k in range(1, steps + 1):
		route.append(Vector2i(Vector2(from).lerp(Vector2(to), float(k) / steps).round()))
