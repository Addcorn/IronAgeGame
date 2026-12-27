# Places settlements by water (outposts by mountains), then joins them by road.
class_name SettlementBuilder
extends RefCounted

const BUILDABLE := [TerrainData.BEACH, TerrainData.DESERT, TerrainData.SAVANNA, TerrainData.RAINFOREST, TerrainData.PLAINS, TerrainData.GRASSLAND,
	TerrainData.DENSE_FOREST, TerrainData.TUNDRA, TerrainData.TAIGA, TerrainData.HILLS]
var map: GridMap2D
var rng: RandomNumberGenerator
var list: Array[Settlement] = []
var _names := {}
var roads: Array = []        # each road as a list of coarse cells
var under: Dictionary = {}   # terrain hidden beneath a coarse road

func _init(p_map: GridMap2D, p_rng: RandomNumberGenerator) -> void:
	map = p_map
	rng = p_rng

func build() -> Array[Settlement]:
	var land := _largest_landmass()
	var waterside: Array[Vector2i] = []
	var foothills: Array[Vector2i] = []
	for attempt in 400000:
		if waterside.size() >= 6000 and foothills.size() >= 1500:
			break
		var i: int = land[rng.randi_range(0, land.size() - 1)]
		if map.tiles[i] not in BUILDABLE:
			continue
		var p := Vector2i(i % map.size.x, i / map.size.x)
		if waterside.size() < 6000 and _near(p, 6, [TerrainData.DEEP_WATER, TerrainData.SHALLOW_WATER, TerrainData.RIVER, TerrainData.LAKE]):
			waterside.append(p)
		if foothills.size() < 1500 and _near(p, 4, [TerrainData.ROCK, TerrainData.SNOW_PEAK]):
			foothills.append(p)

	var total := 0
	# Biggest first, so smaller places can gather around them.
	for type in range(Config.SETTLEMENT_TYPES.size() - 1, -1, -1):
		var info: Array = Config.SETTLEMENT_TYPES[type]
		for n in info[1]:
			var population := rng.randi_range(info[2], info[3])
			if total + population >= Config.POPULATION_CAP:
				continue
			var square_km: float = float(population) / Config.DENSITY[type]
			var metres := sqrt(square_km / PI) * 1000.0
			var radius := maxi(roundi(metres / Config.TILE_METRES), Config.SETTLEMENT_TYPES[type][4])
			var spot := _pick(foothills if type == 0 else waterside, type, radius)
			if spot.x < 0:
				continue
			var s := Settlement.new()
			s.type = type
			s.pos = spot
			s.population = population
			s.radius = radius
			s.title = _make_name()
			list.append(s)
			total += population
	_build_roads()
	return list

# Every land tile of the biggest landmass (rivers can be bridged).
func _largest_landmass() -> PackedInt32Array:
	var w := map.size.x
	var seen := PackedByteArray()
	seen.resize(map.tiles.size())
	var best := PackedInt32Array()
	var offsets := PackedInt32Array([-1, 1, -w, w])
	for start in map.tiles.size():
		if seen[start] or not _is_land(map.tiles[start]):
			continue
		var found := PackedInt32Array([start])
		seen[start] = 1
		var head := 0
		while head < found.size():
			var i := found[head]
			head += 1
			for o in offsets:
				var n := i + o
				if n < 0 or n >= map.tiles.size() or (absi(o) == 1 and n / w != i / w):
					continue
				if not seen[n] and _is_land(map.tiles[n]):
					seen[n] = 1
					found.append(n)
		if found.size() > best.size():
			best = found
	return best

func _is_land(id: int) -> bool:
	return id > TerrainData.SHALLOW_WATER and id != TerrainData.LAKE and id != TerrainData.BOG_WATER

func _near(p: Vector2i, radius: int, ids: Array) -> bool:
	for dy in range(-radius, radius + 1, 2):
		for dx in range(-radius, radius + 1, 2):
			var q := p + Vector2i(dx, dy)
			if map.has_cell(q) and map.get_terrain(q) in ids:
				return true
	return false

# Most smaller places are chosen close to a town or city.
func _pick(candidates: Array[Vector2i], type: int, radius: int) -> Vector2i:
	if candidates.is_empty():
		return Vector2i(-1, -1)
	var cluster := type in [1, 2, 3] and rng.randf() < 0.75
	for attempt in 3000:
		var p := candidates[rng.randi_range(0, candidates.size() - 1)]
		var clear := true
		var near_town := false
		for s in list:
			var d := Vector2(p - s.pos).length()
			var gap: int = (radius + s.radius) / Config.DETAIL + 4
			if d < maxi(gap, Config.SETTLEMENT_TYPES[type][5]):
				clear = false
				break
			if s.type > type and s.type >= 3 and d < gap + 100:
				near_town = true
		# Stop insisting on a cluster if there's no room left in one.
		if clear and (near_town or not cluster or attempt > 1500):
			return p
	return Vector2i(-1, -1)

func _road_cost(id: int) -> float:
	match id:
		TerrainData.ROAD, TerrainData.BRIDGE: return 1.0
		TerrainData.RIVER: return 12.0  # bridges are expensive, so roads use few
		TerrainData.SWAMP: return 8.0
		TerrainData.ROCK: return 6.0
		TerrainData.HILLS: return 5.0
		TerrainData.SNOW_PEAK: return 10.0
	return 3.0

# Connects whichever unlinked settlement is closest to the network, in turn.
func _build_roads() -> void:
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, map.size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	for y in map.size.y:
		for x in map.size.x:
			var p := Vector2i(x, y)
			var id := map.get_terrain(p)
			if _is_land(id):
				astar.set_point_weight_scale(p, _road_cost(id) / 2.0 if id != TerrainData.ROAD else 1.0)
			else:
				astar.set_point_solid(p)

	var linked: Array[Settlement] = [list[0]]
	var waiting := list.slice(1)
	while not waiting.is_empty():
		var from: Settlement
		var to: Settlement
		var best := INF
		for a in waiting:
			for b in linked:
				var d := Vector2(a.pos - b.pos).length_squared()
				if d < best:
					best = d
					from = a
					to = b
		var route := astar.get_id_path(from.pos, to.pos)
		roads.append(route)
		for p in route:
			var id := map.get_terrain(p)
			if id != TerrainData.ROAD and id != TerrainData.BRIDGE:
				under[p.y * map.size.x + p.x] = id
			map.tiles[p.y * map.size.x + p.x] = TerrainData.BRIDGE if id == TerrainData.RIVER or id == TerrainData.BRIDGE else TerrainData.ROAD
			astar.set_point_weight_scale(p, 1.0)
		waiting.erase(from)
		linked.append(from)

func _make_name() -> String:
	var first := ["Ash", "Oak", "Elm", "Stone", "Red", "North", "South", "Wolf",
		"Raven", "Iron", "Silver", "Green", "Black", "White", "Fern", "Mill",
		"Salt", "Copper", "Thorn", "Amber", "High", "Frost", "Otter", "Heron"]
	var last := ["ford", "ton", "bury", "wick", "vale", "haven", "field", "stead",
		"brook", "port", "moor", "crest", "cliff", "wood", "gate", "bridge"]
	var title: String = first[rng.randi() % first.size()] + last[rng.randi() % last.size()]
	while _names.has(title):
		title = first[rng.randi() % first.size()] + last[rng.randi() % last.size()]
	_names[title] = true
	return title
