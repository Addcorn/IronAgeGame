class_name Farmland
extends RefCounted
## Lays out fields around each settlement, on the coarse map (1 cell = 1 hectare),
## before it is expanded. Bigger populations get more fields. Fields stay on
## the settlement's side of a medium or large river, unless its buildings are
## on both sides.

## Ground that can be ploughed (forest is cleared first).
const FARMABLE := [TerrainData.PLAINS, TerrainData.GRASSLAND, TerrainData.SAVANNA,
	TerrainData.DENSE_FOREST, TerrainData.RAINFOREST,
	TerrainData.SCRUB]  # forests are cleared

## Gives every settlement its fields and works out their fertility.
static func lay_out(map: GridMap2D, builder: SettlementBuilder,
		river_barrier: PackedByteArray, fertility: PackedByteArray) -> void:
	var noise := FastNoiseLite.new()  # ragged edges (uses no world randomness)
	noise.seed = hash(builder.list.map(func(s: Settlement) -> Vector2i: return s.pos))
	noise.frequency = 0.05
	var w := map.size.x
	var built := {}  # cells under buildings are not farmed
	for s in builder.list:
		for i in s.cells:
			built[i] = true

	var visited := PackedInt32Array()
	visited.resize(map.tiles.size())
	var offsets := PackedInt32Array([-1, 1, -w, w])
	# Smallest first, so a village beside a city still gets its own fields.
	var order := builder.list.duplicate()
	order.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population < b.population)
	for n in order.size():
		var s: Settlement = order[n]
		var wanted := roundi(s.population * Config.FARM_HECTARES_PER_PERSON)
		# Spread outwards, nearest cells first, until there is enough land.
		var limit := int(sqrt(wanted / PI) * 3.0) + s.radius / Config.DETAIL + 20
		var rings: Array = []
		rings.resize(limit + 1)
		for i in rings.size():
			rings[i] = []
		# Start from all of the built-up area, on whichever banks it covers.
		for i in s.cells:
			var away := Vector2(i % w - s.pos.x, i / w - s.pos.y)
			rings[mini(int(away.length()), limit)].append(i)
			visited[i] = n + 1
		var got := 0
		var quality := 0  # fertility of every field added up, in hundredths
		for ring in limit + 1:
			var head := 0
			while head < rings[ring].size() and got < wanted:
				var i: int = rings[ring][head]
				head += 1
				var on_road := builder.under.has(i)
				var ground: int = builder.under[i] if on_road else map.tiles[i]
				if not built.has(i) and _farmable(map, i, ground):
					if on_road:
						builder.under[i] = TerrainData.FARMLAND  # fields meet the road
					else:
						map.tiles[i] = TerrainData.FARMLAND
					got += 1
					quality += fertility[i]
				for o in offsets:
					var next := i + o
					if next < 0 or next >= map.tiles.size() or visited[next] == n + 1 or (absi(o) == 1 and next / w != i / w):
						continue
					visited[next] = n + 1
					if _blocked(map, river_barrier, next):
						continue
					var away := Vector2(next % w - s.pos.x, next / w - s.pos.y)
					var score := int(away.length() * (1.0 + noise.get_noise_2d(next % w, next / w) * 0.5))
					if score <= limit:
						rings[maxi(score, ring)].append(next)
			if got >= wanted:
				break
		# A scenario squeezes a real region onto a smaller map, so there is no
		# room to draw every field: the economy counts the ones that don't fit.
		s.farmland_hectares = maxi(got, roundi(wanted * Scenario.FIELDS)) if Scenario.active() else got
		if got > 0:  # harvests depend on the ground the fields actually cover
			s.fertility = quality * 0.01 / got * Config.FERTILITY_SCALE

## Fields can't spread across these.
static func _blocked(map: GridMap2D, river_barrier: PackedByteArray, i: int) -> bool:
	var id := map.tiles[i]
	return river_barrier[i] == 1 or id <= TerrainData.SHALLOW_WATER or id == TerrainData.LAKE

## Desert can be farmed only where there is fresh water nearby to irrigate it.
static func _farmable(map: GridMap2D, i: int, ground: int) -> bool:
	if ground in FARMABLE:
		return true
	if ground != TerrainData.DESERT:
		return false
	var p := Vector2i(i % map.size.x, i / map.size.x)
	for dy in range(-4, 5, 2):
		for dx in range(-4, 5, 2):
			var id := map.get_terrain(p + Vector2i(dx, dy)) if map.has_cell(p + Vector2i(dx, dy)) else -1
			if id == TerrainData.RIVER or id == TerrainData.LAKE:
				return true
	return false
