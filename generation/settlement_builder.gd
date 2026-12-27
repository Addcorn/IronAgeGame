# Places settlements on rivers and the coast (outposts by mountains), then joins them by road.
class_name SettlementBuilder
extends RefCounted

const BUILDABLE := [TerrainData.BEACH, TerrainData.DESERT, TerrainData.SAVANNA, TerrainData.RAINFOREST, TerrainData.PLAINS, TerrainData.GRASSLAND,
	TerrainData.DENSE_FOREST, TerrainData.TUNDRA, TerrainData.TAIGA, TerrainData.HILLS]
var map: GridMap2D
var rng: RandomNumberGenerator
var list: Array[Settlement] = []
var _names := {}
var islands: PackedInt32Array:
	get: return _island
var roads: Array = []        # each road as a list of coarse cells
var under: Dictionary = {}   # terrain hidden beneath a coarse road
var all_islands := false
var _island := PackedInt32Array()  # which landmass each cell is on

func _init(p_map: GridMap2D, p_rng: RandomNumberGenerator, p_all_islands := false) -> void:
	map = p_map
	rng = p_rng
	all_islands = p_all_islands

# custom is the contents of a map file, if the map came from one. Places it
# lists go exactly there; only hamlets, villages and outposts are added.
func build(custom := {}) -> Array[Settlement]:
	var land := _settled_land()
	var riverside: Array[Vector2i] = []
	var coast: Array[Vector2i] = []
	var foothills: Array[Vector2i] = []
	for attempt in 400000:
		if riverside.size() >= 5000 and coast.size() >= 5000 and foothills.size() >= 800:
			break
		var i: int = land[rng.randi_range(0, land.size() - 1)]
		if map.tiles[i] not in BUILDABLE:
			continue
		var p := Vector2i(i % map.size.x, i / map.size.x)
		if riverside.size() < 5000 and _near(p, Config.WATERSIDE_CELLS, [TerrainData.RIVER]):
			riverside.append(p)
		if coast.size() < 5000 and _near(p, Config.WATERSIDE_CELLS,
				[TerrainData.DEEP_WATER, TerrainData.SHALLOW_WATER]):
			coast.append(p)
		if foothills.size() < 800 and _near(p, 4, [TerrainData.ROCK, TerrainData.SNOW_PEAK]):
			foothills.append(p)

	var listed: Array = custom.get("settlements", [])
	for wanted: Dictionary in listed:
		_place_listed(custom, wanted)
	var fill: bool = custom.get("fill_villages", true)

	var total := 0
	# Biggest first, so smaller places can gather around them.
	for type in range(Config.SETTLEMENT_TYPES.size() - 1, -1, -1):
		var info: Array = Config.SETTLEMENT_TYPES[type]
		if not listed.is_empty() and (type >= Config.TOWN_TYPE or not fill):
			continue
		for n in info[1]:
			var population := rng.randi_range(info[2], info[3])
			if total + population >= Config.POPULATION_CAP:
				continue
			var square_km: float = float(population) / Config.DENSITY[type]
			var metres := sqrt(square_km / PI) * 1000.0
			var radius := maxi(roundi(metres / Config.TILE_METRES), Config.SETTLEMENT_TYPES[type][4])
			var sites := foothills
			if type > 0:
				sites = riverside if rng.randf() < Config.RIVER_SHARE else coast
			if sites.is_empty():  # e.g. no mountains on an atoll, no sea inland
				sites = coast if not coast.is_empty() else riverside
			var spot := _pick(sites, type, radius)
			if spot.x < 0:  # no room there: use the other kind of waterside
				spot = _pick(coast if sites == riverside else riverside, type, radius)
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
	if not listed.is_empty():  # the rest of the game expects biggest first
		list.sort_custom(func(a: Settlement, c: Settlement) -> bool: return a.population > c.population)
	_build_roads()
	for s in list:
		s.island = _island[s.pos.y * map.size.x + s.pos.x]
	return list

func _place_listed(custom: Dictionary, wanted: Dictionary) -> void:
	var spot := CustomMap.nearest_land(map, CustomMap.to_cell(custom, wanted.at, map.size))
	if spot.x < 0 or list.any(func(o: Settlement) -> bool: return o.pos == spot):
		return
	var s := Settlement.new()
	s.population = int(wanted.population)
	s.type = 1
	while s.type < Config.PROMOTE_AT.size() - 1 and s.population >= Config.PROMOTE_AT[s.type + 1]:
		s.type += 1
	var metres := sqrt(float(s.population) / Config.DENSITY[s.type] / PI) * 1000.0
	s.radius = maxi(roundi(metres / Config.TILE_METRES), Config.SETTLEMENT_TYPES[s.type][4])
	s.pos = spot
	s.title = wanted.name
	s.set_culture = wanted.get("culture", "")
	s.set_mother = wanted.get("colony_of", "")
	_names[s.title] = true
	list.append(s)

# The land to build on: the biggest landmass, or every sizeable island.
# Rivers count as land because they can be bridged.
func _settled_land() -> PackedInt32Array:
	var w := map.size.x
	_island.resize(map.tiles.size())
	var best := PackedInt32Array()
	var every := PackedInt32Array()
	var count := 0
	var offsets := PackedInt32Array([-1, 1, -w, w])
	for start in map.tiles.size():
		if _island[start] or not _is_land(map.tiles[start]):
			continue
		count += 1
		var found := PackedInt32Array([start])
		_island[start] = count
		var head := 0
		while head < found.size():
			var i := found[head]
			head += 1
			for o in offsets:
				var n := i + o
				if n < 0 or n >= map.tiles.size() or (absi(o) == 1 and n / w != i / w):
					continue
				if not _island[n] and _is_land(map.tiles[n]):
					_island[n] = count
					found.append(n)
		if found.size() > best.size():
			best = found
		if found.size() >= Config.MIN_ISLAND_CELLS:
			every.append_array(found)
	return every if all_islands and not every.is_empty() else best

func _is_land(id: int) -> bool:
	return id > TerrainData.SHALLOW_WATER and id != TerrainData.LAKE and id != TerrainData.BOG_WATER

func _near(p: Vector2i, radius: int, ids: Array) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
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

	var waiting: Array[Settlement] = []
	var nearest := {}  # each unlinked place -> the closest linked one
	var first := {}    # the biggest settlement on each island starts its roads
	for s in list:
		var island := _island[s.pos.y * map.size.x + s.pos.x]
		if first.has(island):
			waiting.append(s)
			nearest[s] = first[island]
		else:
			first[island] = s
	while not waiting.is_empty():
		var from: Settlement
		var to: Settlement
		var best := INF
		for a in waiting:
			var d := Vector2(a.pos - nearest[a].pos).length_squared()
			if d < best:
				best = d
				from = a
				to = nearest[a]
		var route := astar.get_id_path(from.pos, to.pos)
		roads.append(route)
		for p in route:
			var id := map.get_terrain(p)
			if id != TerrainData.ROAD and id != TerrainData.BRIDGE:
				under[p.y * map.size.x + p.x] = id
			map.tiles[p.y * map.size.x + p.x] = TerrainData.BRIDGE if id == TerrainData.RIVER or id == TerrainData.BRIDGE else TerrainData.ROAD
			astar.set_point_weight_scale(p, 1.0)
		waiting.erase(from)
		for a in waiting:
			if _island[a.pos.y * map.size.x + a.pos.x] != _island[from.pos.y * map.size.x + from.pos.x]:
				continue
			if Vector2(a.pos - from.pos).length_squared() < Vector2(a.pos - nearest[a].pos).length_squared():
				nearest[a] = from

func _make_name() -> String:
	var first := ["Ash", "Oak", "Elm", "Stone", "Red", "North", "South", "Wolf",
		"Raven", "Iron", "Silver", "Green", "Black", "White", "Fern", "Mill",
		"Salt", "Copper", "Thorn", "Amber", "High", "Frost", "Otter", "Heron",
		"Birch", "Crow", "Gold", "Deer"]
	var last := ["ford", "ton", "bury", "wick", "vale", "haven", "field", "stead",
		"brook", "port", "moor", "crest", "cliff", "wood", "gate", "bridge",
		"mouth", "shore"]
	var title: String = first[rng.randi() % first.size()] + last[rng.randi() % last.size()]
	while _names.has(title):
		title = first[rng.randi() % first.size()] + last[rng.randi() % last.size()]
	_names[title] = true
	return title
