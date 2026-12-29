class_name WorldGenerator
extends RefCounted

## Makes the natural world (height, climate, water and terrain) from a seed.

## Size of the coarse map being made.
var size: Vector2i
## The random numbers every step of generation draws from.
var rng := RandomNumberGenerator.new()
## Height of each cell, 0 to 1.
var elevation := PackedFloat32Array()
## Warmth of each cell, 0 (cold) to 1 (hot).
var temperature := PackedFloat32Array()
## Wetness of each cell, 0 (dry) to 1 (wet).
var moisture := PackedFloat32Array()
var water := PackedByteArray()  ## 0 none, RIVER or LAKE
var river_barrier := PackedByteArray()  ## 1 on medium and large rivers
var navigable := PackedByteArray()  ## 1 where a river is wide enough for barges
var hills := PackedByteArray()  ## 1 where the ground is hilly
var settings: Dictionary  ## the chosen map type (see map_types.gd)
var fertility := PackedByteArray()  ## hundredths (see fertility.gd)
var deposits := Deposits.new()      ## raw materials
## How deeply each cell is cut by the map type's carved valleys and channels.
var _carve := PackedFloat32Array()

## Give custom (the contents of a map file) to build that instead of a map type.
func _init(p_size: Vector2i, world_seed: int, map_type := 0, custom := {}) -> void:
	size = p_size
	settings = MapTypes.settings(map_type) if custom.is_empty() else CustomMap.settings(custom)
	if world_seed == 0:
		rng.randomize()
	else:
		rng.seed = world_seed

## Makes the whole natural map and returns its terrain.
func generate() -> PackedByteArray:
	if settings.has("custom"):
		CustomMap.build(self)
		var drawn := _assign_biomes()
		for i in Config.SMOOTHING_PASSES:
			drawn = _smooth(drawn)
		return CustomMap.paint_regions(self, drawn)
	var mark := Time.get_ticks_usec()
	_make_elevation()   # steps 1 and 2
	mark = _lap("coast and height", mark)
	_raise_ranges()
	mark = _lap("mountain ranges", mark)
	_raise_hills()
	mark = _lap("hills", mark)
	water.resize(size.x * size.y)
	river_barrier.resize(size.x * size.y)
	navigable.resize(size.x * size.y)
	_drain_enclosed_basins()
	mark = _lap("inland basins", mark)
	_make_climate()     # step 3
	mark = _lap("climate", mark)
	_flow_water()       # step 5 (before biomes, so riverbanks get wetter)
	_add_rivers()
	mark = _lap("rivers and lakes", mark)
	var tiles := _assign_biomes()  # step 4
	mark = _lap("biomes", mark)
	for i in Config.SMOOTHING_PASSES:     # step 6
		tiles = _smooth(tiles)
	_lap("smoothing", mark)
	return tiles

## Logs how long a step took and returns the time now.
func _lap(what: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	GameLog.write("LOAD", "  %-32s %6.2f s" % [what, (now - since) / 1000000.0])
	return now

## A new noise source seeded from the world's random numbers.
func _noise(frequency: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = rng.randi()
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.fractal_gain = 0.5
	return n

## Raises the land: noise shaped by the map type.
func _make_elevation() -> void:
	var noise := _noise(0.003, 6)
	var shaper := LandShaper.new(size, rng)
	var shaped := PackedFloat32Array()
	if not settings.classic:
		shaped = shaper.heights(settings)
	if not settings.carve.is_empty():
		_carve = shaper.carving(settings)
	elevation.resize(size.x * size.y)
	var low := INF
	var high := -INF
	for y in size.y:
		for x in size.x:
			var v := noise.get_noise_2d(x, y)
			elevation[y * size.x + x] = v
			low = minf(low, v)
			high = maxf(high, v)
	var half := Vector2(size) / 2.0
	var roughness: float = settings.roughness
	var classic: bool = settings.classic
	var masked: bool = settings.classic and settings.island_mask
	var raw := elevation
	var parts := Parallel.rows(size.y, func(first: int, end: int) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		out.resize((end - first) * size.x)
		for y in range(first, end):
			for x in size.x:
				var i := y * size.x + x
				var rank := (raw[i] - low) / (high - low)  # 0 to 1
				var e: float
				if classic:
					e = pow(rank, Config.REDISTRIBUTION)
					e = e * 1.4 + 0.04  # stretch so there's enough land and mountain
				else:
					e = shaped[i] + (rank - 0.5) * roughness * 2.0
				if e > 0.75:  # ease off near the top so peaks don't turn flat
					e = 0.75 + (e - 0.75) * 0.45
				if masked:
					var d := ((Vector2(x, y) - half) / half).length()
					e -= smoothstep(0.55, 1.05, d) * 0.7
				out[(y - first) * size.x + x] = clampf(e, 0.0, 1.0)
		return out)
	elevation = PackedFloat32Array()
	for part in parts:
		elevation.append_array(part)
	_apply_carving()

## Sea channels: straits, fjords and reef openings.
func _apply_carving() -> void:
	for i in _carve.size():
		if _carve[i] > 0.0:
			elevation[i] = minf(elevation[i], lerpf(elevation[i], 0.2, minf(_carve[i] * 1.5, 1.0)))

## Large rivers a map type places by hand, such as the arms of a delta.
func _add_rivers() -> void:
	var unit := size.x / 100.0
	var bends := _noise(0.011, 3)
	var branch := 0.0
	for river in settings.rivers:
		for k in river.size() - 1:
			var a := Vector2(river[k][0], river[k][1]) * unit
			var b := Vector2(river[k + 1][0], river[k + 1][1]) * unit
			var side := (b - a).orthogonal().normalized()
			var pieces := maxi(int(a.distance_to(b) / 6.0), 1)
			var last := a
			branch += 137.0  # so no two arms bend alike
			for j in range(1, pieces + 1):
				var along := float(j) / pieces
				var p := a.lerp(b, along)
				# Long loops with small kinks on them, dying away at each end.
				var bend := bends.get_noise_2d(along * a.distance_to(b), branch)
				p += side * bend * 45.0 * minf(1.0, sin(PI * along) * 2.0)
				if j < pieces:
					p += side * rng.randf_range(-2.0, 2.0)
				_paint_stream(_index(last), _index(p), settings.river_width, true)
				last = p

## Cell index of a point, kept inside the map.
func _index(p: Vector2) -> int:
	return clampi(int(p.y), 0, size.y - 1) * size.x + clampi(int(p.x), 0, size.x - 1)

## Works out temperature and moisture.
func _make_climate() -> void:
	var t_noise := _noise(0.002, 3)
	var m_noise := _noise(0.003, 3)
	temperature.resize(size.x * size.y)
	moisture.resize(size.x * size.y)
	for y in size.y:
		var latitude := 1.0 - absf(2.0 * y / (size.y - 1) - 1.0)  # 0 edge, 1 middle
		var shadow := 0.0  # wind blows west to east
		for x in size.x:
			var i := y * size.x + x
			var e := elevation[i]
			var t: float = Config.BASE_WARMTH + (latitude - 0.5) * Config.LATITUDE_SPREAD[Config.realism] \
				+ t_noise.get_noise_2d(x, y) * Config.WARMTH_NOISE[Config.realism] + settings.warmth
			temperature[i] = clampf(t - maxf(e - 0.5, 0.0) * 0.7, 0.0, 1.0)
			shadow = maxf(shadow * 0.97, maxf(e - 0.65, 0.0))
			var m: float = 0.5 + m_noise.get_noise_2d(x, y) * 0.9 - shadow * 0.8 + settings.wetness
			moisture[i] = clampf(m, 0.0, 1.0)

## Mountains follow a few long, wandering spines instead of random blobs.
func _raise_ranges() -> void:
	var spines: Array = _placed_ridges()  # [start, end, width, height] in coarse cells
	var made := 0
	var wanted := Config.scaled(settings.ranges)
	for attempt in 2000:
		if made >= wanted:
			break
		var p := Vector2(rng.randf_range(0.15, 0.85) * size.x, rng.randf_range(0.15, 0.85) * size.y)
		if elevation[int(p.y) * size.x + int(p.x)] < 0.42:
			continue
		made += 1
		var heading := rng.randf() * TAU
		var segments := rng.randi_range(9, 15)
		for k in segments:
			heading += rng.randf_range(-0.45, 0.45)
			var q := p + Vector2.from_angle(heading) * 40.0
			var taper := 0.45 + 0.55 * sin(PI * (k + 0.5) / segments)  # narrow ends
			spines.append([p, q, Config.RANGE_HALF_WIDTH * taper, 1.0])
			p = q

	# Work out the uplift on a small grid, then smoothly enlarge it.
	var small := 8
	var grid := size / small + Vector2i.ONE
	var uplift := PackedFloat32Array()
	uplift.resize(grid.x * grid.y)
	for spine in spines:
		var a: Vector2 = spine[0]
		var b: Vector2 = spine[1]
		var width: float = spine[2]
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(width)
		for gy in range(maxi(int(box.position.y) / small, 0), mini(int(box.end.y) / small + 1, grid.y)):
			for gx in range(maxi(int(box.position.x) / small, 0), mini(int(box.end.x) / small + 1, grid.x)):
				var at := Vector2(gx, gy) * small
				var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b))
				var j := gy * grid.x + gx
				uplift[j] = maxf(uplift[j], (1.0 - d / width) * spine[3])
	var image := Image.create_from_data(grid.x, grid.y, false, Image.FORMAT_RF, uplift.to_byte_array())
	image.resize(grid.x * small, grid.y * small, Image.INTERPOLATE_BILINEAR)
	var full := image.get_data().to_float32_array()

	var ridge := _noise(0.018, 4)
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			var e := elevation[i]
			if e > 0.6:
				e = 0.6 + (e - 0.6) * 0.3  # high peaks only come from ranges
			var f := full[y * grid.x * small + x]
			if f > 0.0 and e > 0.3:
				var rough := clampf((ridge.get_noise_2d(x, y) + 1.0) * 0.5, 0.0, 1.0)
				var coast := clampf((e - 0.3) / 0.12, 0.0, 1.0)
				e += pow(f, 1.3) * Config.RANGE_HEIGHT * (0.45 + 0.75 * rough) * coast
			elevation[i] = minf(e, 1.0)

## The mountains a map type places by hand.
func _placed_ridges() -> Array:
	var unit := size.x / 100.0
	var spines: Array = []
	for ridge in settings.ridges:
		var points: Array[Vector2] = []
		var skip := {}
		if ridge.has("ring"):
			var centre := Vector2(ridge.ring[0], ridge.ring[1])
			for k in 33:
				var out: float = ridge.radius * (1.0 + rng.randf_range(-0.07, 0.07))
				points.append(centre + Vector2.from_angle(TAU * k / 32.0) * out)
			points[32] = points[0]
			for angle in ridge.get("gap_at", []):
				var at := roundi(angle / 360.0 * 32.0)
				for k in range(at - 2, at + 2):
					skip[posmod(k, 32)] = true
		else:
			for p in ridge.points:
				points.append(Vector2(p[0], p[1]))
			if points.size() == 1:
				points.append(points[0])
		for k in points.size() - 1:
			if not skip.has(k):
				spines.append([points[k] * unit, points[k + 1] * unit, ridge.width * unit, ridge.tall])
	return spines

## Hills wrap the foot of each range, plus scattered patches of hill country.
func _raise_hills() -> void:
	hills.resize(size.x * size.y)
	if not settings.hills:
		return
	var region := _noise(0.008, 3)   # where hill country is
	var amount := Config.REALISM_HILL_AMOUNT if Config.realism else Config.HILL_AMOUNT
	var bumps := _noise(0.045, 3)    # individual hills
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			var e := elevation[i]
			if e < 0.34 or e > 0.8:
				continue
			var strength := clampf((region.get_noise_2d(x, y) - amount) * 4.0, 0.0, 1.0)
			strength = maxf(strength, smoothstep(0.6, 0.72, e))  # foothills
			var bump := clampf(bumps.get_noise_2d(x, y) * 1.5 + 0.35, 0.0, 1.0)
			if strength * bump > 0.2:
				hills[i] = 1
			elevation[i] = minf(e + strength * bump * 0.08, 0.8)

## Only water connected to the map edge is sea. Low ground inland is raised,
## so any lake there comes from the water flow below (and obeys the limit).
func _drain_enclosed_basins() -> void:
	var sea := PackedByteArray()
	sea.resize(elevation.size())
	var queue := PackedInt32Array()
	var w := size.x
	var count := elevation.size()
	var edges := PackedInt32Array()
	for x in w:
		edges.append(x)
		edges.append(count - w + x)
	for y in size.y:
		edges.append(y * w)
		edges.append(y * w + w - 1)
	for i in edges:
		if not sea[i] and elevation[i] < 0.3:
			sea[i] = 1
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % w
		var n := i - 1
		if x > 0 and not sea[n] and elevation[n] < 0.3:
			sea[n] = 1
			queue.append(n)
		n = i + 1
		if x < w - 1 and not sea[n] and elevation[n] < 0.3:
			sea[n] = 1
			queue.append(n)
		n = i - w
		if n >= 0 and not sea[n] and elevation[n] < 0.3:
			sea[n] = 1
			queue.append(n)
		n = i + w
		if n < count and not sea[n] and elevation[n] < 0.3:
			sea[n] = 1
			queue.append(n)
	for i in elevation.size():
		if elevation[i] < 0.3 and not sea[i]:
			elevation[i] = 0.33

## Every patch of land drains downhill to the sea. Streams join into rivers,
## hollows fill into lakes, and wetter ground sheds more water.
func _flow_water() -> void:
	var grid := size / Config.HYDRO
	var count := grid.x * grid.y
	var height := PackedFloat32Array()
	var filled := PackedFloat32Array()
	var down := PackedInt32Array()
	var flow := PackedFloat32Array()
	var state := PackedByteArray()  # 0 untouched, 1 queued, 2 settled
	var spot := PackedInt32Array()  # the coarse cell each one flows through
	height.resize(count)
	filled.resize(count)
	down.resize(count)
	flow.resize(count)
	state.resize(count)
	spot.resize(count)
	down.fill(-1)

	var meander := _noise(0.02, 3)
	var buckets: Array = []
	for b in 4097:
		buckets.append(PackedInt32Array())
	for gy in grid.y:
		for gx in grid.x:
			var i := gy * grid.x + gx
			var x := gx * Config.HYDRO + rng.randi_range(0, Config.HYDRO - 1)
			var y := gy * Config.HYDRO + rng.randi_range(0, Config.HYDRO - 1)
			spot[i] = y * size.x + x
			var e := elevation[spot[i]]
			flow[i] = 0.3 + moisture[spot[i]] * 1.4
			height[i] = e if e < 0.3 else maxf(e + meander.get_noise_2d(x, y) * 0.025, 0.3)
			if e < 0.3 or gx == 0 or gy == 0 or gx == grid.x - 1 or gy == grid.y - 1:
				filled[i] = height[i]
				state[i] = 1
				buckets[int(clampf(height[i], 0.0, 1.0) * 4096)].append(i)

	# Priority flood: work inland from the sea, always from the lowest edge.
	var order := PackedInt32Array()
	for b in 4097:
		var head := 0
		while head < buckets[b].size():
			# Take cells of the same height in random order, so water crossing
			# flat ground finds a crooked way rather than a straight one.
			var pick := rng.randi_range(head, buckets[b].size() - 1)
			var i: int = buckets[b][pick]
			buckets[b][pick] = buckets[b][head]
			head += 1
			state[i] = 2
			order.append(i)
			var gx := i % grid.x
			var gy := i / grid.x
			var steepest := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if (dx == 0 and dy == 0) or gx + dx < 0 or gy + dy < 0 or gx + dx >= grid.x or gy + dy >= grid.y:
						continue
					var n := i + dy * grid.x + dx
					if state[n] == 2:
						# Weighted by chance: always taking the steepest way gives
						# long, ruler-straight rivers.
						var drop := (filled[i] - filled[n]) / (1.414 if dx != 0 and dy != 0 else 1.0) \
							* rng.randf_range(0.15, 1.0)
						if height[i] >= 0.3 and drop > steepest:
							steepest = drop
							down[i] = n
					elif state[n] == 0:
						state[n] = 1
						# A random step, so water on flat ground wanders instead of
						# running in straight lines.
						filled[n] = maxf(height[n], filled[i] + 0.000002 + 0.00006 * rng.randf())
						buckets[int(clampf(filled[n], 0.0, 1.0) * 4096)].append(n)

	for k in range(order.size() - 1, -1, -1):
		var i := order[k]
		if down[i] >= 0:
			flow[down[i]] += flow[i]

	# Lakes: hollows that had to be filled to overflow.
	for i in count:
		if filled[i] - height[i] < 0.012 or height[i] < 0.3:
			continue
		var gx := i % grid.x
		var gy := i / grid.x
		for y in range(gy * Config.HYDRO, (gy + 1) * Config.HYDRO):
			for x in range(gx * Config.HYDRO, (gx + 1) * Config.HYDRO):
				var j := y * size.x + x
				if elevation[j] >= 0.3 and elevation[j] < filled[i]:
					water[j] = TerrainData.LAKE
	_smooth_lakes()
	_limit_lakes()
	_place_lakes()

	# A medium or large river also divides the land along the main channel
	# above it, so fields can't slip round where it is still narrow.
	var main_source := PackedInt32Array()  # the biggest stream feeding each one
	main_source.resize(count)
	main_source.fill(-1)
	for i in count:
		var d := down[i]
		if d >= 0 and (main_source[d] < 0 or flow[i] > flow[main_source[d]]):
			main_source[d] = i
	var divides := PackedByteArray()
	divides.resize(count)
	for i in order:  # from the sea upwards
		if down[i] >= 0 and flow[i] >= Config.RIVER_THRESHOLD:
			var width := 1 if flow[i] < 1200.0 else (2 if flow[i] < 5000.0 else 3)
			if width > 1 or (divides[down[i]] and main_source[down[i]] == i):
				divides[i] = 1
	for i in count:
		if down[i] >= 0 and flow[i] >= Config.RIVER_THRESHOLD:
			var width := 1 if flow[i] < 1200.0 else (2 if flow[i] < 5000.0 else 3)
			_paint_stream(spot[i], spot[down[i]], width, divides[i] == 1)

## Paints a river from one cell to another.
func _paint_stream(from: int, to: int, width: int, barrier: bool) -> void:
	var p := Vector2i(from % size.x, from / size.x)
	var end := Vector2i(to % size.x, to / size.x)
	while true:
		for dy in width:
			for dx in width:
				var x := mini(p.x + dx, size.x - 1)
				var y := mini(p.y + dy, size.y - 1)
				var j := y * size.x + x
				if elevation[j] >= 0.3 and water[j] != TerrainData.LAKE:
					water[j] = TerrainData.RIVER
					if width > 1:
						navigable[j] = 1
					if barrier:
						river_barrier[j] = 1
		if p == end:
			break
		# One step at a time, never diagonally, so rivers have no gaps.
		if absi(end.x - p.x) >= absi(end.y - p.y):
			p.x += signi(end.x - p.x)
		else:
			p.y += signi(end.y - p.y)
	for by in range(maxi(p.y - 4, 0), mini(p.y + 5, size.y), 2):  # fertile banks
		for bx in range(maxi(p.x - 4, 0), mini(p.x + 5, size.x), 2):
			var j := by * size.x + bx
			moisture[j] = minf(moisture[j] + 0.03, 1.0)

## Water flow is worked out on a coarser grid, which leaves square shores. Each
## cell near a lake takes the weighted vote of those around it, with a little
## noise so the shore wanders.
func _smooth_lakes() -> void:
	var w := size.x
	var near := {}
	for i in water.size():
		if water[i] != TerrainData.LAKE:
			continue
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				near[i + dy * w + dx] = true
	var wander := FastNoiseLite.new()  # its own, so nothing else in the world moves
	wander.seed = hash([rng.seed, "shores"])
	wander.frequency = 0.11
	var weight := [1, 4, 6, 4, 1]
	var before := water.duplicate()
	for i: int in near:
		var x := i % w
		var y := i / w
		if i < 0 or x < 2 or x >= w - 2 or y < 2 or y >= size.y - 2 or elevation[i] < 0.3:
			continue
		var votes := 0
		for dy in 5:
			var row := i + (dy - 2) * w - 2
			for dx in 5:
				if before[row + dx] == TerrainData.LAKE:
					votes += weight[dy] * weight[dx]
		var wet := votes / 256.0 + wander.get_noise_2d(x, y) * 0.28 > 0.45
		if wet:
			water[i] = TerrainData.LAKE
		elif water[i] == TerrainData.LAKE:
			water[i] = 0

## Lakes a map type places by hand, such as those along a rift.
func _place_lakes() -> void:
	var unit := size.x / 100.0
	var ragged := _noise(0.02, 3)
	for lake in settings.lakes:  # [x, y, half across, half down, degrees]
		var at := Vector2(lake[0], lake[1]) * unit
		var half := Vector2(lake[2], lake[3]) * unit
		var angle := deg_to_rad(lake[4])
		var reach := int(maxf(half.x, half.y) * 1.4) + 1
		for y in range(maxi(int(at.y) - reach, 0), mini(int(at.y) + reach, size.y)):
			for x in range(maxi(int(at.x) - reach, 0), mini(int(at.x) + reach, size.x)):
				var d := ((Vector2(x, y) - at).rotated(-angle) / half).length()
				var i := y * size.x + x
				if d < 1.0 + ragged.get_noise_2d(x, y) * 0.6 and elevation[i] >= 0.3:
					water[i] = TerrainData.LAKE

## Any lake over the limit keeps only its deepest part.
func _limit_lakes() -> void:
	var limit := int(settings.max_lake_km2 * 1000000.0 / pow(Config.TILE_METRES * Config.DETAIL, 2))
	var seen := PackedByteArray()
	seen.resize(water.size())
	for start in water.size():
		if water[start] != TerrainData.LAKE or seen[start]:
			continue
		var lake := PackedInt32Array([start])
		seen[start] = 1
		var head := 0
		while head < lake.size():
			var i := lake[head]
			head += 1
			var x := i % size.x
			for n in [i - 1 if x > 0 else -1, i + 1 if x < size.x - 1 else -1, i - size.x, i + size.x]:
				if n >= 0 and n < water.size() and water[n] == TerrainData.LAKE and not seen[n]:
					seen[n] = 1
					lake.append(n)
		if lake.size() <= limit:
			continue
		var deepest: Array = []
		for i in lake:
			deepest.append(Vector2(elevation[i], i))
		deepest.sort()
		for k in range(limit, deepest.size()):
			water[int(deepest[k].y)] = 0

## Chooses each cell's terrain from its height, warmth and wetness.
func _assign_biomes() -> PackedByteArray:
	# Rows: cold, temperate, hot. Columns: dry, medium, wet.
	var matrix := [
		[TerrainData.TUNDRA, TerrainData.TAIGA, TerrainData.ICE],
		[TerrainData.PLAINS, TerrainData.GRASSLAND, TerrainData.DENSE_FOREST],
		[TerrainData.DESERT, TerrainData.SAVANNA, TerrainData.RAINFOREST],
	]
	var pools := _noise(0.06, 2)  # patches of standing water in swamps
	var scrub := _noise(0.02, 3)   # patches of maquis
	var marsh := _noise(0.015, 2)  # stretches of marshy shore
	var tiles := PackedByteArray()
	tiles.resize(size.x * size.y)
	for i in tiles.size():
		var e := elevation[i]
		var id: int
		if e < 0.24: id = TerrainData.DEEP_WATER
		elif e < 0.3: id = TerrainData.SHALLOW_WATER
		elif water[i] != 0: id = water[i]
		elif e < 0.325 and _by_sea(i):
			id = TerrainData.SALT_MARSH if settings.marsh \
					and marsh.get_noise_2d(i % size.x, i / size.x) > 0.45 else TerrainData.BEACH
		elif e > 0.34 and e <= 0.87 and _sea_beside(i): id = TerrainData.CLIFF
		elif e > 0.87: id = TerrainData.SNOW_PEAK
		elif e > 0.8: id = TerrainData.ROCK
		elif hills[i]:
			id = TerrainData.WOODED_HILLS if moisture[i] > 0.52 else TerrainData.HILLS
		elif e > 0.72 and temperature[i] < 0.65: id = TerrainData.MOUNTAIN_PASTURE
		else:
			var t := temperature[i]
			var m := moisture[i]
			var row := 0 if t < 0.35 else (1 if t < 0.65 else 2)
			var col := 0 if m < 0.38 else (1 if m < 0.62 else 2)
			id = matrix[row][col]
			if id == TerrainData.ICE and t >= Config.ICE_WARMTH:
				id = TerrainData.TAIGA  # cold and wet, but not frozen all year
			if id == TerrainData.DESERT and m > Config.DESERT_MOISTURE:
				id = TerrainData.SAVANNA  # dry scrub rather than bare sand
			# Warm, dryish country grows thorny evergreen scrub in places.
			if t >= 0.45 and m < 0.55 and id != TerrainData.DESERT \
					and scrub.get_noise_2d(i % size.x, i / size.x) > 0.12:
				id = TerrainData.SCRUB
			if e < Config.SWAMP_MAX_HEIGHT and m > Config.SWAMP_MIN_MOISTURE and t >= 0.35 \
					and settings.marsh and not settings.has("custom"):
				var pool := pools.get_noise_2d(i % size.x, i / size.x)
				id = TerrainData.BOG_WATER if pool > 0.25 else TerrainData.SWAMP
		tiles[i] = id
	return tiles

## Sea within a couple of cells: high ground there drops straight into it.
func _sea_beside(i: int) -> bool:
	for offset in [-2, 2, -2 * size.x, 2 * size.x]:
		var j: int = i + offset
		if j >= 0 and j < elevation.size() and elevation[j] < 0.3:
			return true
	return false

## Whether there is low sea-level ground a few cells away.
func _by_sea(i: int) -> bool:
	for offset in [-4, 4, -4 * size.x, 4 * size.x]:
		var j: int = i + offset
		if j >= 0 and j < elevation.size() and elevation[j] < 0.3:
			return true
	return false

## Water only swaps with water and land with land. Rivers and lakes are kept.
func _group(id: int) -> int:
	if id == TerrainData.RIVER or id == TerrainData.LAKE: return 0
	return 1 if id <= TerrainData.SHALLOW_WATER else 2

## One pass of smoothing, so single stray cells disappear.
func _smooth(src: PackedByteArray) -> PackedByteArray:
	var w := size.x
	var offsets := PackedInt32Array([-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1])
	var parts := Parallel.rows(size.y, func(first: int, end: int) -> PackedByteArray:
		var out := src.slice(first * w, end * w)
		var counts := PackedByteArray()
		counts.resize(TerrainData.TERRAIN_DATA.size())
		for y in range(maxi(first, 1), mini(end, size.y - 1)):
			for x in range(1, w - 1):
				var i := y * w + x
				var mine := src[i]
				var group := _group(mine)
				if group == 0:
					continue
				var same := 0
				for o in offsets:
					if src[i + o] == mine:
						same += 1
				if same > 3:
					continue  # can't have 5 of any other type
				counts.fill(0)
				for o in offsets:
					var other := src[i + o]
					if other != mine and _group(other) == group:
						counts[other] += 1
						if counts[other] >= 5:
							out[i - first * w] = other
		return out)
	var smoothed := PackedByteArray()
	for part in parts:
		smoothed.append_array(part)
	return smoothed
