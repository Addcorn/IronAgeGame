class_name SeaLanes
extends RefCounted
## The open sea on a coarse grid of 400 m cells, for boats and sea trade.

const CELL := 4  ## coarse cells per sea cell
const PORT_REACH := 8  ## sea cells a settlement may be from its harbour

## Size of the coarse grid.
var size: Vector2i
## Path finder over the sea cells.
var _astar := AStarGrid2D.new()
## 1 for each cell that is open water.
var _wet := PackedByteArray()
## [harbour cell, harbour cell] -> cells sailed between them.
var _lengths := {}
var _partners := {}  ## zone centre -> [[other centre, km], ...]
var _port_cells := {}  ## settlement -> its harbour, or (-1, -1)

## Marks which cells are sea.
func _init(overview: GridMap2D) -> void:
	size = overview.size / CELL
	_wet.resize(size.x * size.y)
	_astar.region = Rect2i(Vector2i.ZERO, size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for y in size.y:
		for x in size.x:
			var water := 0
			for dy in CELL:
				for dx in CELL:
					if overview.tiles[(y * CELL + dy) * overview.size.x + x * CELL + dx] <= TerrainData.SHALLOW_WATER:
						water += 1
			if water >= CELL * CELL / 2:
				_wet[y * size.x + x] = 1
			else:
				_astar.set_point_solid(Vector2i(x, y))

## The grid cell containing a tile.
func cell_of(tile: Vector2i) -> Vector2i:
	return (tile / (Config.DETAIL * CELL)).clamp(Vector2i.ZERO, size - Vector2i.ONE)

## The tile at the middle of a grid cell.
func tile_of(cell: Vector2i) -> Vector2i:
	return cell * Config.DETAIL * CELL + Vector2i.ONE * (Config.DETAIL * CELL / 2)

## The sea cell closest to a tile, searching outwards in rings.
func nearest_water(tile: Vector2i, reach := 400) -> Vector2i:
	var c := cell_of(tile)
	for r in reach + 1:
		var best := Vector2i(-1, -1)
		for k in range(-r, r + 1):
			for q: Vector2i in [c + Vector2i(k, -r), c + Vector2i(k, r), c + Vector2i(-r, k), c + Vector2i(r, k)]:
				if q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y and _wet[q.y * size.x + q.x]:
					if best.x < 0 or Vector2(q - c).length_squared() < Vector2(best - c).length_squared():
						best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## Sea cells from one to the other, or empty if there is no way by water.
func route(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	return _astar.get_id_path(from, to)

## Zone centre -> harbour cell, for every zone with a member on the coast.
func ports_of(groups: Dictionary) -> Dictionary:
	var ports := {}
	for centre: Settlement in groups:
		for s: Settlement in groups[centre]:
			if not _port_cells.has(s):
				_port_cells[s] = nearest_water(s.pos, PORT_REACH)
			if _port_cells[s].x >= 0:
				ports[centre] = _port_cells[s]
				break
	return ports

## The closest ports that can be sailed to, worked out once and remembered.
func partners(centre: Settlement, ports: Dictionary) -> Array:
	if not _partners.has(centre):
		var others := ports.keys()
		others.erase(centre)
		others.sort_custom(func(a: Settlement, b: Settlement) -> bool:
			return Vector2(a.pos - centre.pos).length_squared() < Vector2(b.pos - centre.pos).length_squared())
		var found := []
		var abroad := 0
		var home := 0
		for other: Settlement in others:
			var same := other.island == centre.island
			if (same and home >= 2) or (not same and abroad >= 4):
				continue
			var cells := _length(ports[centre], ports[other])
			if cells == 0:
				continue
			var km := cells * CELL * Config.DETAIL * Config.TILE_METRES / 1000.0
			found.append([other, km])
			if same:
				home += 1
			else:
				abroad += 1
			if home >= 2 and abroad >= 4:
				break
		_partners[centre] = found
	return _partners[centre].filter(func(p: Array) -> bool: return ports.has(p[0]))

## The length in cells of the way between two harbours (0 if there is none).
## Coasts never move, so each is searched for only once; searching again every
## time the zones changed froze the game.
func _length(from: Vector2i, to: Vector2i) -> int:
	var key := [from, to]
	if not _lengths.has(key):
		_lengths[key] = route(from, to).size()
	return _lengths[key]

## Zones change over time, so partners are chosen afresh after that.
func forget_partners() -> void:
	_partners.clear()
