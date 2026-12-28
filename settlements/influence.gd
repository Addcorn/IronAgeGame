class_name Influence
extends RefCounted
# Zones of influence: how far each settlement's carts and barges can reach.
# Travel is measured in "effort kilometres": 1 is a km over flat open ground.
# A smaller place within a larger one's reach joins it, and its own zone is
# added to the larger one's. Hamlets and outposts that no larger place reaches
# have no zone at all.

const CELL := 2  # coarse cells per zone cell, so one zone cell is 200 m
const GROUND := {
	TerrainData.PLAINS: 1.0, TerrainData.GRASSLAND: 1.0, TerrainData.SAVANNA: 1.0,
	TerrainData.FARMLAND: 1.0, TerrainData.BUILDING: 0.9, TerrainData.MINE: 1.0,
	TerrainData.BEACH: 1.2, TerrainData.TUNDRA: 1.3, TerrainData.DESERT: 1.5,
	TerrainData.DENSE_FOREST: 2.0, TerrainData.TAIGA: 2.0, TerrainData.RAINFOREST: 3.0,
	TerrainData.HILLS: 2.5, TerrainData.ICE: 3.0, TerrainData.SWAMP: 4.0,
	TerrainData.BOG_WATER: 4.0, TerrainData.ROCK: 5.0, TerrainData.SNOW_PEAK: 8.0,
}
enum { BLOCKED, LAND, BRIDGE, WATER }

var width: int
var height: int
var owner := PackedInt32Array()  # settlement number reaching each cell, or -1
var roots := PackedInt32Array()  # settlement number -> the centre it belongs to
var area_km2 := {}               # centre's number -> size of its whole zone
var borders := {}                # Vector2i(a, b): the zones of these centres touch
var image: Image                 # the zone map, once it has been painted
var _cells := {}                 # centre's number -> the pixels of its zone
var _painted := {}               # centre's number -> the colour it was given
var _land: Image
var _kind := PackedByteArray()
var _effort := PackedFloat32Array()
var _rise := PackedFloat32Array()  # height of each cell, for slopes
var _river := PackedByteArray()    # 1 where barges can go

func _init(map: GridMap2D = null, under: Dictionary = {}, world: WorldGenerator = null,
		settlements: Array[Settlement] = []) -> void:
	if map != null:
		_survey(map, under, world)
		_spread(settlements)
		apply(settlements)

# A fresh set of zones over the same ground. Safe to run on another thread:
# call apply() on the result afterwards.
func recalculated(settlements: Array[Settlement]) -> Influence:
	var next := Influence.new()
	next.width = width
	next.height = height
	next._kind = _kind
	next._effort = _effort
	next._rise = _rise
	next._river = _river
	next._spread(settlements)
	return next

# Tells each settlement whose zone it is now in.
func apply(settlements: Array[Settlement]) -> void:
	for n in settlements.size():
		var r := roots[n]
		settlements[n].overlord = settlements[r] if r != n else null

# The centre whose zone covers this map tile, or null.
func centre_at(tile: Vector2i, settlements: Array[Settlement]) -> Settlement:
	var cell := tile / (Config.DETAIL * CELL)
	var n := owner[mini(cell.y, height - 1) * width + mini(cell.x, width - 1)]
	return null if n < 0 else settlements[roots[n]]

# Works out what each 200 m cell is like to travel through.
func _survey(map: GridMap2D, under: Dictionary, world: WorldGenerator) -> void:
	width = map.size.x / CELL
	height = map.size.y / CELL
	_kind.resize(width * height)
	_effort.resize(width * height)
	_rise.resize(width * height)
	_river.resize(width * height)
	for y in height:
		for x in width:
			var road := false
			var bridge := false
			var barge := false
			var lake := false
			var ground := -1
			for dy in CELL:
				for dx in CELL:
					var i := (y * CELL + dy) * map.size.x + x * CELL + dx
					var id := map.tiles[i]
					if id == TerrainData.ROAD or id == TerrainData.BRIDGE:
						road = true
						bridge = bridge or id == TerrainData.BRIDGE
						id = under.get(i, id)
					if world.navigable[i] == 1:
						barge = true
					elif id == TerrainData.LAKE:
						lake = true
					elif GROUND.has(id) and ground < 0:
						ground = id
			var c := y * width + x
			_rise[c] = world.elevation[y * CELL * map.size.x + x * CELL]
			_river[c] = 1 if barge else 0  # its effort depends on who is travelling
			# A road still slows down in a swamp or over hills.
			var land: float = GROUND.get(ground, 1.0)
			if bridge:  # cross by road, or carry on underneath by barge
				_kind[c] = BRIDGE
				_effort[c] = Config.ROAD_EFFORT
			elif road:
				_kind[c] = LAND
				_effort[c] = land * Config.ROAD_EFFORT
			elif barge or lake:
				_kind[c] = WATER
				_effort[c] = Config.LAKE_EFFORT
			elif ground >= 0:
				_kind[c] = LAND
				_effort[c] = land
			else:
				_kind[c] = BLOCKED  # open sea

func _spread(settlements: Array[Settlement]) -> void:
	var count := settlements.size()
	var size := width * height
	owner.resize(size)
	owner.fill(-1)
	var best := PackedFloat32Array()  # cheapest effort from any settlement
	best.resize(size)
	best.fill(INF)
	var cost := PackedFloat64Array()  # full precision, or cells get queued twice
	cost.resize(size)
	var mark := PackedInt32Array()
	mark.resize(size)
	var home := PackedInt32Array()
	for s in settlements:
		# The last row or column of tiles can fall just outside the zone grid.
		var cell := (s.pos / (Config.DETAIL * CELL)).mini(mini(width, height) - 1)
		home.append(cell.y * width + cell.x)
	var parent := PackedInt32Array()
	parent.resize(count)
	parent.fill(-1)
	var parent_cost := PackedFloat32Array()
	parent_cost.resize(count)
	parent_cost.fill(INF)

	var cell_km := Config.TILE_METRES * Config.DETAIL * CELL / 1000.0
	const BUCKETS := 10.0  # queue buckets per effort km
	# The list runs from the largest type to the smallest, so by the time we get
	# to a settlement we know whether something larger has taken it in.
	var order := []
	for type in range(Config.SETTLEMENT_TYPES.size() - 1, -1, -1):
		for n in count:
			if settlements[n].type == type:
				order.append(n)
	for n: int in order:
		if settlements[n].type < Config.ZONE_MIN_TYPE and parent[n] < 0:
			continue
		var budget: float = Config.ZONE_RANGE_KM[settlements[n].type]
		var river_effort: float = Config.RIVER_EFFORT[settlements[n].type]
		var queue: Array = []
		for b in int(budget * BUCKETS) + 1:
			queue.append([])
		queue[0].append(home[n])
		mark[home[n]] = n + 1
		cost[home[n]] = 0.0
		for b in queue.size():
			var head := 0
			while head < queue[b].size():
				var i: int = queue[b][head]
				head += 1
				if int(cost[i] * BUCKETS) < b:
					continue  # already dealt with more cheaply
				if cost[i] < best[i]:
					best[i] = cost[i]
					owner[i] = n
				var x := i % width
				var y := i / width
				var afloat := _kind[i] == WATER
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var nx := x + dx
						var ny := y + dy
						if (dx == 0 and dy == 0) or nx < 0 or ny < 0 or nx >= width or ny >= height:
							continue
						var j := ny * width + nx
						var kind := _kind[j]
						if kind == BLOCKED:
							continue
						var km := cell_km * (1.414 if dx != 0 and dy != 0 else 1.0)
						var total := cost[i] + km * (river_effort if _river[j] == 1 else _effort[j])
						if kind == LAND:
							total += absf(_rise[j] - _rise[i]) * Config.SLOPE_EFFORT
							if afloat:
								total += Config.LOADING_KM * 0.5  # unloading
						elif kind == WATER and _kind[i] == LAND:
							total += Config.LOADING_KM  # loading a barge
						if total <= budget and (mark[j] != n + 1 or total < cost[j]):
							mark[j] = n + 1
							cost[j] = total
							queue[maxi(int(total * BUCKETS), b)].append(j)
		# Smaller places within reach join this one (or a nearer larger one).
		for m in count:
			if settlements[m].type < settlements[n].type and mark[home[m]] == n + 1 and cost[home[m]] < parent_cost[m]:
				parent_cost[m] = cost[home[m]]
				parent[m] = n

	roots.resize(count)
	for n in count:
		var r := n
		while parent[r] >= 0:
			r = parent[r]
		roots[n] = r
	var cell_area := cell_km * cell_km
	for i in size:
		if owner[i] >= 0:
			var r := roots[owner[i]]
			area_km2[r] = area_km2.get(r, 0.0) + cell_area
			# Note which zones lie against each other (looking right and down).
			for j: int in [i + 1 if i % width < width - 1 else -1, i + width]:
				if j >= 0 and j < size and owner[j] >= 0:
					var q := roots[owner[j]]
					if q != r:
						borders[Vector2i(mini(r, q), maxi(r, q))] = true

# A centre's colour. Vassals take a paler or deeper shade of their leader's.
func colour_of(r: int, settlements: Array[Settlement]) -> Color:
	var lord := settlements[r].suzerain
	if lord == null:
		return Color.from_hsv(fmod(r * 0.618034, 1.0), 0.75, 0.95)
	var hue := fmod(settlements.find(lord) * 0.618034, 1.0)
	if r % 2 == 0:
		return Color.from_hsv(hue, 0.36, 1.0)
	return Color.from_hsv(hue, 0.9, 0.55)

# One pixel per zone cell: a colour for each centre, with dark borders.
func paint(settlements: Array[Settlement], overview: Image) -> Image:
	_land = overview
	_cells.clear()
	_painted.clear()
	image = Image.create_empty(width, height, false, Image.FORMAT_RGB8)
	for y in height:
		for x in width:
			var i := y * width + x
			var under_colour := overview.get_pixel(x * CELL, y * CELL)
			if _kind[i] == BLOCKED:
				image.set_pixel(x, y, under_colour.darkened(0.35))
				continue
			if owner[i] < 0:
				image.set_pixel(x, y, Color.from_hsv(0.0, 0.0, under_colour.get_luminance() * 0.7))
				continue
			var r := roots[owner[i]]
			if not _cells.has(r):
				_cells[r] = PackedInt32Array()
			var edge := false
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < width and q.y < height:
					var j := q.y * width + q.x
					if _kind[j] != BLOCKED and (owner[j] < 0 or roots[owner[j]] != r):
						edge = true
			_cells[r].append(-i - 1 if edge else i)  # negative marks a border pixel
	repaint(settlements)
	return image

# Recolours only the zones whose colour has changed. True if any did.
func repaint(settlements: Array[Settlement]) -> bool:
	var changed := false
	for r: int in _cells:
		var colour := colour_of(r, settlements)
		if _painted.get(r) == colour:
			continue
		_painted[r] = colour
		changed = true
		var border := colour.darkened(0.65)
		for code: int in _cells[r]:
			var i := code if code >= 0 else -code - 1
			var x := i % width
			var y := i / width
			if code < 0:
				image.set_pixel(x, y, border)
				continue
			var under_colour := _land.get_pixel(x * CELL, y * CELL)
			if _kind[i] == WATER:
				image.set_pixel(x, y, under_colour.lerp(colour, 0.25))
			else:  # tinted, so the land still shows through
				var grey := Color.from_hsv(0.0, 0.0, under_colour.get_luminance() * 0.7)
				image.set_pixel(x, y, grey.lerp(colour, 0.6))
	return changed
