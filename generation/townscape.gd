class_name Townscape
extends RefCounted
## Decides the shape of each built-up area, on the coarse map. A town grows
## outwards from its centre over the easiest ground first: along roads and
## waterfronts, around steep slopes, hills and water.

## How hard each kind of ground is to build on. Anything missing can't be built on.
const EFFORT := {
	TerrainData.PLAINS: 1.0, TerrainData.GRASSLAND: 1.0, TerrainData.SAVANNA: 1.0,
	TerrainData.BEACH: 1.3, TerrainData.DESERT: 1.4, TerrainData.TUNDRA: 1.5,
	TerrainData.DENSE_FOREST: 2.2, TerrainData.TAIGA: 2.2, TerrainData.RAINFOREST: 2.6,
	TerrainData.HILLS: 4.0,
	TerrainData.WOODED_HILLS: 4.5, TerrainData.SCRUB: 1.3, TerrainData.MOUNTAIN_PASTURE: 2.0,
}
const STEPS := 4  ## queue buckets per unit of effort
## Wet ground that towns drain and build on, and the work it takes.
const DRAINED := {TerrainData.SWAMP: 2.0, TerrainData.SALT_MARSH: 2.2, TerrainData.BOG_WATER: 3.0}
## The work of filling in shallow sea, for towns hemmed in against a coast.
const RECLAIMED := 3.0
## Smallest size of place that drains marshes and fills in shallows.
const ENGINEERS := 3
## Furthest a town fills in the sea, as a share of the radius of a round town its size.
const RECLAIM_REACH := 1.25

## The work of building on this ground for a town of this size, or -1.
static func ground_effort(ground: int, type: int) -> float:
	if EFFORT.has(ground):
		return EFFORT[ground]
	if type >= ENGINEERS:
		if DRAINED.has(ground):
			return DRAINED[ground]
		if ground == TerrainData.SHALLOW_WATER:
			return RECLAIMED
	return -1.0

## Gives every settlement its built-up cells.
static func lay_out(map: GridMap2D, builder: SettlementBuilder,
		elevation: PackedFloat32Array, river_barrier: PackedByteArray) -> void:
	var noise := FastNoiseLite.new()  # uneven growth (uses no world randomness)
	noise.seed = hash(builder.list.map(func(s: Settlement) -> Vector2i: return s.pos)) + 1
	noise.frequency = 0.09
	var taken := {}  # cells that already belong to a town
	# Every centre is reserved, so a big neighbour can't build over it.
	for s in builder.list:
		taken[s.pos.y * map.size.x + s.pos.x] = s
	var order := builder.list.duplicate()
	order.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	for s: Settlement in order:
		_grow(map, builder, elevation, river_barrier, noise, taken, s, Walls.long_wall_partner(s, builder.list))

## Grows one settlement's cells outwards from its centre.
static func _grow(map: GridMap2D, builder: SettlementBuilder, elevation: PackedFloat32Array,
		river_barrier: PackedByteArray, noise: FastNoiseLite, taken: Dictionary, s: Settlement,
		partner: Vector2) -> void:
	var w := map.size.x
	# The same ground area as a circle of the settlement's radius.
	var wanted := maxi(1, roundi(PI * pow((s.radius + 0.3) / Config.DETAIL, 2)))
	var start := s.pos.y * w + s.pos.x
	var round_radius := sqrt(wanted / PI)  # of a perfectly compact town
	var best := {start: 0.0}  # least effort found to reach each cell
	var queue: Array = [[start]]
	var cells := PackedInt32Array()
	var done := {}
	var bucket := 0
	while bucket < queue.size() and cells.size() < wanted:
		var head := 0
		while head < queue[bucket].size() and cells.size() < wanted:
			var i: int = queue[bucket][head]
			head += 1
			if done.has(i):
				continue
			done[i] = true
			var ground: int = builder.under.get(i, map.tiles[i])
			if i == start or (ground_effort(ground, s.type) >= 0.0 and not taken.has(i)):
				cells.append(i)
				taken[i] = s
			var x := i % w
			var y := i / w
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if (dx == 0 and dy == 0) or not map.has_cell(Vector2i(x + dx, y + dy)):
						continue
					var n := i + dy * w + dx
					if done.has(n) or Walls.over_halfway(Vector2(s.pos), partner, Vector2(x + dx, y + dy)):
						continue
					var effort := _effort(map, builder, river_barrier, n, s.type)
					if effort < 0.0:
						continue
					var reach := Vector2(x + dx - s.pos.x, y + dy - s.pos.y).length() / round_radius
					if reach > RECLAIM_REACH and map.tiles[n] == TerrainData.SHALLOW_WATER:
						continue
					effort *= 1.0 + maxf(reach - 0.9, 0.0) * 5.0  # long thin towns are unhandy
					effort += absf(elevation[n] - elevation[i]) * 120.0  # slopes
					effort *= exp(noise.get_noise_2d(x + dx, y + dy) * 1.2)
					var total: float = best[i] + effort * (1.414 if dx != 0 and dy != 0 else 1.0)
					if total < best.get(n, INF):
						best[n] = total
						var at := maxi(int(total * STEPS), bucket)
						while queue.size() <= at:
							queue.append([])
						queue[at].append(n)
		bucket += 1
	s.cells = cells

## The effort to spread into cell i, or -1 if the town can't go that way.
static func _effort(map: GridMap2D, builder: SettlementBuilder,
		river_barrier: PackedByteArray, i: int, type: int) -> float:
	var on_road := builder.under.has(i)
	var ground: int = builder.under[i] if on_road else map.tiles[i]
	if ground == TerrainData.RIVER:  # bridged, but it slows the town down
		return 9.0 if river_barrier[i] == 1 else 3.0
	var effort := ground_effort(ground, type)
	if effort < 0.0:
		return -1.0
	if on_road:
		return effort * 0.35  # houses string out along roads
	var p := Vector2i(i % map.size.x, i / map.size.x)
	for offset in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		if map.has_cell(p + offset):
			var near := map.get_terrain(p + offset)
			if near == TerrainData.RIVER or near == TerrainData.LAKE or near == TerrainData.SHALLOW_WATER:
				return effort * 0.85  # waterfronts are popular
	return effort
