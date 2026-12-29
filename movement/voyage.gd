class_name Voyage
extends RefCounted
## Plans the boat's part of a trip: where to board, the tiles sailed, and where
## to step ashore. Router plans the walking at each end.

## {board, tiles, land}, or empty if there is no way by water.
static func plan(game: TerrainGame, from: Vector2i, to: Vector2i) -> Dictionary:
	var lanes := game.sea_lanes
	var afloat := game.is_sea(from)
	var to_sea := game.is_sea(to)
	var start := lanes.nearest_water(from)
	var finish := lanes.nearest_water(to)
	if start.x < 0 or finish.x < 0:
		return {}
	var cells := lanes.route(start, finish)
	if cells.is_empty():
		return {}
	var board := from if afloat else _shore(game, start, from)
	var land := to if to_sea else _shore(game, finish, to)
	if board.x < 0 or land.x < 0:
		return {}
	var tiles: Array[Vector2i] = []
	var last := board
	for cell in cells:
		var next := lanes.tile_of(cell)
		_line(tiles, last, next)
		last = next
	_line(tiles, last, land)
	return {"board": board, "tiles": tiles, "land": land}

## The land tile nearest a sea cell, on the same island as "near".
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

## Adds a straight run of tiles to a route.
static func _line(route: Array[Vector2i], from: Vector2i, to: Vector2i) -> void:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for k in range(1, steps + 1):
		route.append(Vector2i(Vector2(from).lerp(Vector2(to), float(k) / steps).round()))
