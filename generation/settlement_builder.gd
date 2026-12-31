## Places settlements on rivers and the coast (outposts by mountains), then joins them by road.

class_name SettlementBuilder
extends RefCounted

## Terrain a settlement can be built on.
const BUILDABLE := [TerrainData.BEACH, TerrainData.DESERT, TerrainData.SAVANNA, TerrainData.RAINFOREST, TerrainData.PLAINS, TerrainData.GRASSLAND,
	TerrainData.DENSE_FOREST, TerrainData.TUNDRA, TerrainData.TAIGA, TerrainData.HILLS,
	TerrainData.WOODED_HILLS, TerrainData.SCRUB, TerrainData.MOUNTAIN_PASTURE]
## The coarse map being settled.
var map: GridMap2D
## The world's random numbers.
var rng: RandomNumberGenerator
## Settlements placed so far.
var list: Array[Settlement] = []
## Names already used.
var _names := {}
## Landmass number of every cell.
var islands: PackedInt32Array:
	get: return _island
var roads: Array = []        ## each road as a list of coarse cells
var under: Dictionary = {}   ## terrain hidden beneath a coarse road
## Whether to settle every sizeable island, not only the largest.
var all_islands := false
var _island := PackedInt32Array()  ## which landmass each cell is on
## Places filed by where they are, so finding room doesn't check all of them.
const BUCKET := 64                  ## cells each way
var _nearby := {}                   ## bucket -> settlements in it
var _towns: Array[Settlement] = []  ## small towns and bigger
var _widest := 0                    ## largest radius so far
var _island_size := {}              ## landmass number -> its cells
var _island_used := {}              ## landmass number -> cells its towns need
## Whether towns must have room: turned off only if nowhere else will do.
var _roomy := true
## Most of an island that towns' streets may cover.
const MOST_BUILT := 0.3
## Share of the country round a town that must be dry land.
const LEAST_LAND := 0.45

## Sets up to settle a map.
func _init(p_map: GridMap2D, p_rng: RandomNumberGenerator, p_all_islands := false) -> void:
	map = p_map
	rng = p_rng
	all_islands = p_all_islands

## custom is the contents of a map file, if the map came from one. Places it
## lists go exactly there; only hamlets, villages and outposts are added.
func build(custom := {}) -> Array[Settlement]:
	var land := _settled_land()
	var riverside: Array[Vector2i] = []
	var coast: Array[Vector2i] = []
	var foothills: Array[Vector2i] = []
	# Bigger worlds need more sites to choose from, or placing them crawls.
	var more := maxf(Config.area_share(), 1.0)
	var waterside_sites := roundi(5000 * more)
	var hill_sites := roundi(800 * more)
	for attempt in roundi(400000 * more):
		if riverside.size() >= waterside_sites and coast.size() >= waterside_sites and foothills.size() >= hill_sites:
			break
		var i: int = land[rng.randi_range(0, land.size() - 1)]
		if map.tiles[i] not in BUILDABLE:
			continue
		var p := Vector2i(i % map.size.x, i / map.size.x)
		if riverside.size() < waterside_sites and _near(p, Config.WATERSIDE_CELLS, [TerrainData.RIVER]):
			riverside.append(p)
		if coast.size() < waterside_sites and _near(p, Config.WATERSIDE_CELLS,
				[TerrainData.DEEP_WATER, TerrainData.SHALLOW_WATER]):
			coast.append(p)
		if foothills.size() < hill_sites and _near(p, 4, [TerrainData.ROCK, TerrainData.SNOW_PEAK]):
			foothills.append(p)

	var listed: Array = custom.get("settlements", [])
	for wanted: Dictionary in listed:
		_place_listed(custom, wanted)
	var fill: bool = custom.get("fill_villages", true)

	var total := 0
	# Eased on small worlds, or one city would leave no room for the villages.
	var share := Config.area_share()
	var cap := roundi(Config.POPULATION_CAP * Config.population_scale * (sqrt(share) if share < 1.0 else share))
	# Biggest first, so smaller places can gather around them.
	for type in range(Config.SETTLEMENT_TYPES.size() - 1, -1, -1):
		var info: Array = Config.SETTLEMENT_TYPES[type]
		if not listed.is_empty() and (type >= Config.TOWN_TYPE or not fill):
			continue
		for n in Config.scaled(roundi(info[1] * Config.population_scale)):
			var population := rng.randi_range(info[2], info[3])
			if total + population >= cap:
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
			if spot.x < 0 and type >= 4:  # a great city must go somewhere
				_roomy = false
				spot = _pick(riverside if not riverside.is_empty() else coast, type, radius)
				_roomy = true
			if spot.x < 0:
				continue
			var s := Settlement.new()
			s.type = type
			s.pos = spot
			s.population = population
			s.radius = radius
			s.title = _make_name()
			_add(s)
			total += population
	var settled_islands := 0
	if fill and all_islands:
		settled_islands = _settle_islands(land, cap - total)
	if not listed.is_empty() or settled_islands > 0:  # the rest of the game expects biggest first
		list.sort_custom(func(a: Settlement, c: Settlement) -> bool: return a.population > c.population)
	_build_roads()
	for s in list:
		if not custom.is_empty():
			s.area_culture = CustomMap.culture_at(custom, Vector2(s.pos), map.size)
		s.island = _island[s.pos.y * map.size.x + s.pos.x]
	return list

## Chance alone leaves many islands empty, so each one without anybody gets a
## village on its shore, and the bigger ones a hamlet as well.
func _settle_islands(land: PackedInt32Array, room: int) -> int:
	var lived := {}
	for s in list:
		lived[_island[s.pos.y * map.size.x + s.pos.x]] = true
	var shores := {}  # empty island -> places on its coast
	var sizes := {}
	for i in land:
		var island := _island[i]
		if lived.has(island):
			continue
		sizes[island] = sizes.get(island, 0) + 1
		if i % 3 == 0 and map.tiles[i] in BUILDABLE and _near(Vector2i(i % map.size.x, i / map.size.x),
				Config.WATERSIDE_CELLS, [TerrainData.SHALLOW_WATER, TerrainData.DEEP_WATER]):
			if not shores.has(island):
				shores[island] = []
			shores[island].append(Vector2i(i % map.size.x, i / map.size.x))
	var made := 0
	for island: int in shores:
		var sites: Array[Vector2i] = []
		sites.assign(shores[island])
		for type: int in ([2, 1] if sizes[island] >= Config.BIG_ISLAND_CELLS else [2]):
			var info: Array = Config.SETTLEMENT_TYPES[type]
			var population := rng.randi_range(info[2], info[3])
			if population > room:
				continue
			var metres := sqrt(float(population) / Config.DENSITY[type] / PI) * 1000.0
			var radius := maxi(roundi(metres / Config.TILE_METRES), info[4])
			var spot := _pick(sites, type, radius)
			if spot.x < 0:
				continue
			var s := Settlement.new()
			s.type = type
			s.pos = spot
			s.population = population
			s.radius = radius
			s.title = _make_name()
			_add(s)
			room -= population
			made += 1
	return made

## A large town or city takes in any smaller place its streets have reached.
## Places a map file names are left alone. Returns how many were taken in.
func fold_swallowed() -> int:
	var w := map.size.x
	var owner := {}
	for s in list:
		for i in s.cells:
			owner[i] = s
	var gone := {}
	for big in list:  # biggest first
		if big.type < 4 or gone.has(big):
			continue
		var touching := {}
		for i in big.cells:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var other: Settlement = owner.get(i + dy * w + dx)
					if other != null and other != big and other.type < big.type and not other.listed:
						touching[other] = true
		for small: Settlement in touching:
			if gone.has(small):
				continue
			gone[small] = true
			big.population += small.population
			big.radius = roundi(sqrt(float(big.radius * big.radius + small.radius * small.radius)))
			big.cells.append_array(small.cells)
			for i in small.cells:
				owner[i] = big
	list.assign(list.filter(func(s: Settlement) -> bool: return not gone.has(s)))
	return gone.size()

## Places a settlement exactly where a map file lists it.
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
	s.set_race = wanted.get("race", "")
	s.set_mother = wanted.get("colony_of", "")
	_names[s.title] = true
	s.listed = true
	_add(s)

## Adds a settlement and files it for quick lookup by position.
func _add(s: Settlement) -> void:
	list.append(s)
	var island := _island[s.pos.y * map.size.x + s.pos.x]
	_island_used[island] = _island_used.get(island, 0.0) + _ground_needed(s.radius)
	var at := s.pos / BUCKET
	if not _nearby.has(at):
		_nearby[at] = []
	_nearby[at].append(s)
	if s.type >= 3:
		_towns.append(s)
	_widest = maxi(_widest, s.radius)

## Whether there is room for a place of this type and size here.
func _clear(p: Vector2i, type: int, radius: int) -> bool:
	var spacing: int = Config.SETTLEMENT_TYPES[type][5]
	var reach := maxi((radius + _widest) / Config.DETAIL + 4, spacing)
	var from := (p - Vector2i(reach, reach)).maxi(0) / BUCKET
	var to := (p + Vector2i(reach, reach)) / BUCKET
	for by in range(from.y, to.y + 1):
		for bx in range(from.x, to.x + 1):
			for s: Settlement in _nearby.get(Vector2i(bx, by), []):
				var gap: int = (radius + s.radius) / Config.DETAIL + 4
				if Vector2(p - s.pos).length() < maxi(gap, spacing):
					return false
	return true

## Cells of streets a place of this radius covers.
static func _ground_needed(radius: int) -> float:
	return PI * pow(float(radius) / Config.DETAIL, 2)

## Whether there is land enough for a town here: not a small island already full,
## nor a sliver of shore or a narrow neck.
func _spacious(p: Vector2i, type: int, radius: int) -> bool:
	if type < Townscape.ENGINEERS or not _roomy:
		return true
	var island := _island[p.y * map.size.x + p.x]
	if _island_used.get(island, 0.0) + _ground_needed(radius) > _island_size.get(island, 0) * MOST_BUILT:
		return false
	var around := float(radius) / Config.DETAIL * 1.5
	var dry := 0
	var looked := 0
	for ring in range(1, 5):
		for k in 16:
			var q := p + Vector2i(Vector2.from_angle(k * TAU / 16.0) * around * sqrt(ring / 4.0))
			looked += 1
			if map.has_cell(q) and _is_land(map.get_terrain(q)):
				dry += 1
	return float(dry) / looked >= LEAST_LAND

## Whether a bigger town lies close enough to cluster round.
func _near_town(p: Vector2i, type: int, radius: int) -> bool:
	for s in _towns:
		if s.type > type and Vector2(p - s.pos).length() < (radius + s.radius) / Config.DETAIL + 104:
			return true
	return false

## The land to build on: the biggest landmass, or every sizeable island.
## Rivers count as land because they can be bridged.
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
		_island_size[count] = found.size()
		if found.size() > best.size():
			best = found
		if found.size() >= Config.MIN_ISLAND_CELLS:
			every.append_array(found)
	return every if all_islands and not every.is_empty() else best

## Whether a terrain id is dry ground (rivers count, as they can be bridged).
func _is_land(id: int) -> bool:
	return id > TerrainData.SHALLOW_WATER and id != TerrainData.LAKE and id != TerrainData.BOG_WATER

## Whether any of these terrains lies within a square of this radius.
func _near(p: Vector2i, radius: int, ids: Array) -> bool:
	var w := map.size.x
	var left := maxi(p.x - radius, 0)
	var right := mini(p.x + radius + 1, w)
	for y in range(maxi(p.y - radius, 0), mini(p.y + radius + 1, map.size.y)):
		for i in range(y * w + left, y * w + right):
			if ids.has(map.tiles[i]):
				return true
	return false

## Most smaller places are chosen close to a town or city.
func _pick(candidates: Array[Vector2i], type: int, radius: int) -> Vector2i:
	if candidates.is_empty():
		return Vector2i(-1, -1)
	var cluster := type in [1, 2, 3] and rng.randf() < 0.75
	for attempt in 3000:
		var p := candidates[rng.randi_range(0, candidates.size() - 1)]
		# Stop insisting on a cluster if there's no room left in one.
		if _clear(p, type, radius) and _spacious(p, type, radius) and (not cluster or attempt > 1500 or _near_town(p, type, radius)):
			return p
	return Vector2i(-1, -1)

## How costly it is to lay a road over this terrain.
func _road_cost(id: int) -> float:
	match id:
		TerrainData.ROAD, TerrainData.BRIDGE: return 1.0
		TerrainData.RIVER: return 12.0  # bridges are expensive, so roads use few
		TerrainData.SWAMP: return 8.0
		TerrainData.ROCK: return 6.0
		TerrainData.HILLS: return 5.0
		TerrainData.WOODED_HILLS: return 5.5
		TerrainData.MOUNTAIN_PASTURE: return 4.0
		TerrainData.CLIFF: return 6.0
		TerrainData.SALT_MARSH: return 7.0
		TerrainData.SNOW_PEAK: return 10.0
	return 3.0

## Connects whichever unlinked settlement is closest to the network, in turn.
func _build_roads() -> void:
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, map.size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	# Most ground has the same cost, so set that in one go and then the rest.
	var usual := _road_cost(TerrainData.GRASSLAND) / 2.0
	astar.fill_weight_scale_region(astar.region, usual)
	for y in map.size.y:
		for x in map.size.x:
			var p := Vector2i(x, y)
			var id := map.get_terrain(p)
			if _is_land(id):
				var weight := _road_cost(id) / 2.0 if id != TerrainData.ROAD else 1.0
				if weight != usual:
					astar.set_point_weight_scale(p, weight)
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

## An unused place name made from two halves; in a scenario, a Greek one.
func _make_name() -> String:
	if Scenario.active():
		return _scenario_name()
	var first := ["Ash", "Oak", "Elm", "Stone", "Red", "North", "South", "Wolf",
		"Raven", "Iron", "Silver", "Green", "Black", "White", "Fern", "Mill",
		"Salt", "Copper", "Thorn", "Amber", "High", "Frost", "Otter", "Heron",
		"Birch", "Crow", "Gold", "Deer"]
	var last := ["ford", "ton", "bury", "wick", "vale", "haven", "field", "stead",
		"brook", "port", "moor", "crest", "cliff", "wood", "gate", "bridge",
		"mouth", "shore"]
	var title: String = first[rng.randi() % first.size()] + last[rng.randi() % last.size()]
	var tries := 0
	while _names.has(title):
		title = first[rng.randi() % first.size()] + last[rng.randi() % last.size()]
		tries += 1
		if tries > 100:  # big worlds use nearly every plain name (504 of them)
			title = ["Upper ", "Lower ", "Little ", "Old ", "New "][rng.randi() % 5] + title
	_names[title] = true
	return title

## Small places of the Greek world, handed out to the villages a scenario adds.
## Where each one is put is made up.
const SCENARIO_NAMES := ["Alopeke", "Anagyrous", "Aphidna", "Araphen", "Halai", "Kephale", "Kolonai",
	"Lamptrai", "Myrrhinous", "Paiania", "Pallene", "Phlya", "Prasiai", "Rhamnous", "Sounion",
	"Sphettos", "Steiria", "Thria", "Trikorynthos", "Oinoe", "Phegaia", "Hekale", "Erchia", "Kydathen",
	"Krommyon", "Sidous", "Peiraion", "Tenea", "Kleonai", "Nemea", "Orneai", "Hysiai", "Thyrea",
	"Anthene", "Zarax", "Kyphanta", "Akriai", "Las", "Teuthrone", "Kardamyle", "Leuktron", "Aulon",
	"Phigaleia", "Alipheira", "Kaphyai", "Pheneos", "Kleitor", "Psophis", "Kynaitha", "Bura", "Helike",
	"Olenos", "Pharai", "Tritaia", "Askra", "Leuktra", "Kreusis", "Siphai", "Anthedon", "Hyria",
	"Aulis", "Delion", "Akraiphia", "Kopai", "Chaironeia", "Lebadeia", "Panopeus", "Daulis",
	"Lilaia", "Kytinion", "Boion", "Kalydon", "Pleuron", "Chalkis", "Molykreion", "Oiniadai",
	"Astakos", "Alyzia", "Palairos", "Sollion", "Amphilochion", "Gomphoi", "Kierion", "Atrax",
	"Gonnoi", "Krannon", "Skotoussa", "Meliboia", "Kasthanaia", "Antron", "Pteleon", "Halos",
	"Apollonis", "Galepsos", "Oisyme", "Stryme", "Doriskos", "Serrhion", "Zone", "Tyrodiza",
	"Elaious", "Madytos", "Alopekonnesos", "Paktye", "Neandria", "Larisa", "Kolonae", "Gargara",
	"Atarneus", "Pitane", "Gryneion", "Myrina", "Temnos", "Lebedos", "Notion", "Pygela", "Myous",
	"Teichioussa", "Iasos", "Bargylia", "Keramos", "Loryma", "Telmessos", "Patara", "Myra",
	"Itanos", "Olous", "Lato", "Dreros", "Axos", "Eleutherna", "Lappa", "Aptera", "Polyrrhenia",
	"Phalasarna", "Lissos", "Matala", "Lebena", "Hierapytna"]

## A small place's name from the list, marked as placed by the game.
func _scenario_name() -> String:
	var at := rng.randi() % SCENARIO_NAMES.size()
	for n in SCENARIO_NAMES.size():
		var title := Scenario.made_up(SCENARIO_NAMES[(at + n) % SCENARIO_NAMES.size()])
		if not _names.has(title):
			_names[title] = true
			return title
	var extra := Scenario.made_up("%s %d" % [SCENARIO_NAMES[at], _names.size()])
	_names[extra] = true
	return extra
