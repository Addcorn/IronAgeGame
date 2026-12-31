class_name CustomMap
extends RefCounted
## Builds a world from a map file (see maps/MAP_GUIDE.md) instead of from noise.

## Folders searched for map files.
const FOLDERS := ["res://maps", "user://maps"]
## Width in cells of each river size named in a map file.
const RIVER_WIDTHS := {"small": 1, "medium": 2, "large": 3}
## Terrain for each region name a map file may use.
const REGIONS := {"forest": TerrainData.DENSE_FOREST, "marsh": TerrainData.SWAMP,
	"desert": TerrainData.DESERT, "grassland": TerrainData.GRASSLAND,
	"plains": TerrainData.PLAINS, "scrub": TerrainData.SAVANNA}
## Metres above the sea -> the game's 0 to 1 height.
const HEIGHTS := [[0.0, 0.31], [200.0, 0.40], [500.0, 0.52], [900.0, 0.62],
	[1500.0, 0.72], [2000.0, 0.80], [2700.0, 0.87], [4000.0, 0.97]]
const SMALL := 4  ## heights are planned on every 4th cell, then smoothed

# ---------- Finding and reading files ----------

## Paths of all the map files found.
static func files() -> PackedStringArray:
	var found := PackedStringArray()
	for folder: String in FOLDERS:
		if DirAccess.dir_exists_absolute(folder):
			for file in DirAccess.get_files_at(folder):
				if file.ends_with(".json"):
					found.append(folder.path_join(file))
	return found

## {"data": ..., "error": ""} - data is empty if there is an error.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"data": {}, "error": "the file is missing"}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {"data": {}, "error": "line %d: %s" % [json.get_error_line() + 1, json.get_error_message()]}
	var problems := check(json.data)
	if not problems.is_empty():
		return {"data": {}, "error": problems[0]}
	return {"data": json.data, "error": ""}

## Everything wrong with a map, in plain words. Empty means it will load.
static func check(data: Variant) -> PackedStringArray:
	var bad := PackedStringArray()
	if not data is Dictionary:
		bad.append("the file must hold one JSON object")
		return bad
	if data.get("format") != "ironage-map":
		bad.append('"format" must be "ironage-map"')
	if not data.get("name") is String or data.get("name", "") == "":
		bad.append('"name" is missing')
	var box := [0.0, 0.0, 100.0, 100.0]  # west, north, east, south
	if data.has("bounds"):
		var b: Variant = data.bounds
		if not (b is Dictionary and _number(b.get("west")) and _number(b.get("east"))
				and _number(b.get("south")) and _number(b.get("north"))
				and b.east > b.west and b.north > b.south):
			bad.append('"bounds" needs numbers west < east and south < north')
			return bad
		box = [b.west, b.south, b.east, b.north]
	if data.has("frame"):
		var f: Variant = data.frame
		if not (f is Dictionary and f.get("centre") is Array and f.centre.size() == 2
				and ["width", "height", "like"].all(func(k: String) -> bool: return _number(f.get(k)) and f[k] > 0)):
			bad.append('"frame" needs "centre" [longitude, latitude], "width", "height" and "like"')
	for key in ["land", "highlands", "ridges", "peaks", "rivers", "lakes", "regions", "cultures", "settlements", "deposits", "no_random"]:
		if not data.get(key, []) is Array:
			bad.append('"%s" must be a list' % key)
			return bad
	if data.get("land", []).is_empty():
		bad.append('"land" needs at least one coastline')
	for n in data.get("land", []).size():
		_check_line(bad, data.land[n], 3, "land %d" % (n + 1), box)
	for n in data.get("lakes", []).size():
		_check_line(bad, data.lakes[n], 3, "lake %d" % (n + 1), box)
	for key in ["highlands", "ridges", "rivers", "regions"]:
		for n in data.get(key, []).size():
			var item: Variant = data[key][n]
			var label := "%s %d" % [key, n + 1]
			if not item is Dictionary:
				bad.append(label + " must be an object")
				continue
			var closed: bool = key in ["highlands", "regions"]
			_check_line(bad, item.get("polygon" if closed else "points"), 3 if closed else 2, label, box)
			if key in ["highlands", "ridges"] and not _number(item.get("height_m")):
				bad.append(label + ' needs "height_m"')
			if key == "ridges" and not _number(item.get("width_km")):
				bad.append(label + ' needs "width_km"')
			if key == "rivers" and not RIVER_WIDTHS.has(item.get("size", "medium")):
				bad.append(label + ': "size" must be small, medium or large')
			if key == "regions" and not REGIONS.has(item.get("type")):
				bad.append(label + ': "type" must be one of ' + ", ".join(PackedStringArray(REGIONS.keys())))
	var materials := ", ".join(PackedStringArray(Deposits.FILE_NAMES.keys()))
	for n in data.get("deposits", []).size():
		var d: Variant = data.deposits[n]
		if not (d is Dictionary and Deposits.FILE_NAMES.has(d.get("type")) and _point(d.get("at"), box)):
			bad.append('deposits %d needs "at" inside the map and a "type" from: %s' % [n + 1, materials])
			continue
		if not d.get("richness", "good") in ["poor", "good", "rich"]:
			bad.append('deposits %d: "richness" must be poor, good or rich' % (n + 1))
		if not _number(d.get("radius_km", 1.0)):
			bad.append('deposits %d: "radius_km" must be a number' % (n + 1))
	for name: Variant in data.get("no_random", []):
		if not Deposits.FILE_NAMES.has(name):
			bad.append('"no_random" may only list: ' + materials)
	if data.has("culture") and not data.culture in Pop.CULTURES:
		bad.append('"culture" must be one of ' + ", ".join(PackedStringArray(Pop.CULTURES)))
	for n in data.get("cultures", []).size():
		var area: Variant = data.cultures[n]
		if not (area is Dictionary and area.get("culture") in Pop.CULTURES):
			bad.append('cultures %d needs a "culture" the game knows' % (n + 1))
			continue
		_check_line(bad, area.get("polygon"), 3, "cultures %d" % (n + 1), box)
	for n in data.get("peaks", []).size():
		var p: Variant = data.peaks[n]
		if not (p is Dictionary and _point(p.get("at"), box) and _number(p.get("height_m")) and _number(p.get("radius_km"))):
			bad.append('peak %d needs "at" inside the map, "radius_km" and "height_m"' % (n + 1))
	var names := {}
	for n in data.get("settlements", []).size():
		var s: Variant = data.settlements[n]
		if not (s is Dictionary and s.get("name") is String and _point(s.get("at"), box)
				and _number(s.get("population")) and s.population >= 1):
			bad.append('settlement %d needs "name", "at" inside the map and "population"' % (n + 1))
			continue
		if names.has(s.name):
			bad.append("two settlements are called " + s.name)
		names[s.name] = true
		if s.has("race") and not Races.has(str(s.race)):
			bad.append(s.name + ': "race" is not a race the game knows')
		if s.has("culture") and not s.culture in Pop.CULTURES:
			bad.append(s.name + ': "culture" must be one of ' + ", ".join(PackedStringArray(Pop.CULTURES)))
	for s: Variant in data.get("settlements", []):
		if s is Dictionary and s.has("colony_of") and not names.has(s.colony_of):
			bad.append("%s is a colony of %s, which isn't on the map" % [s.get("name"), s.colony_of])
	if data.has("height_grid"):
		var g: Variant = data.height_grid
		if not (g is Array and g.size() >= 2 and g[0] is Array and g[0].size() >= 2
				and g.all(func(row: Variant) -> bool: return row is Array and row.size() == g[0].size() and row.all(_number))):
			bad.append('"height_grid" must be rows of metres, all the same length')
	return bad

## Whether a value is a number.
static func _number(v: Variant) -> bool:
	return v is float or v is int

## Whether a value is an [x, y] pair inside the box.
static func _point(v: Variant, box: Array) -> bool:
	return v is Array and v.size() == 2 and _number(v[0]) and _number(v[1]) \
		and v[0] >= box[0] and v[0] <= box[2] and v[1] >= box[1] and v[1] <= box[3]

## Adds a complaint if a line in a map file has too few or bad points.
static func _check_line(bad: PackedStringArray, line: Variant, least: int, label: String, box: Array) -> void:
	if not (line is Array and line.size() >= least):
		bad.append("%s needs at least %d points" % [label, least])
		return
	for p: Variant in line:
		if not _point(p, box):
			bad.append("%s has a point outside the map or badly written: %s" % [label, str(p)])
			return

## The culture a map gives to this cell, or "" to let the game decide.
static func culture_at(data: Dictionary, cell: Vector2, size: Vector2i) -> String:
	for area: Dictionary in data.get("cultures", []):
		if Geometry2D.is_point_in_polygon(cell, _line(data, area.polygon, size)):
			return area.culture
	return data.get("culture", "")

## The settings the world generator expects, in place of a map type.
static func settings(data: Dictionary) -> Dictionary:
	var all: Dictionary = MapTypes.DEFAULTS.duplicate()
	all.merge({"name": data.name, "custom": data, "all_islands": true,
		"warmth": data.get("warmth", 0.0), "wetness": data.get("wetness", 0.0)}, true)
	return all

# ---------- Map coordinates ----------

## Longitude and latitude (or percentages) to coarse cells, keeping the shape.
static func to_cell(data: Dictionary, p: Array, size: Vector2i) -> Vector2:
	if not data.has("bounds"):
		return Vector2(p[0], p[1]) / 100.0 * Vector2(size)
	if data.has("frame"):
		return _framed(data.frame, p, size)
	var b: Dictionary = data.bounds
	var shrink := cos(deg_to_rad((b.north + b.south) / 2.0))
	var across: float = (b.east - b.west) * shrink
	var down: float = b.north - b.south
	var scale := size.x / maxf(across, down)
	var spare := (Vector2(size) - Vector2(across, down) * scale) / 2.0
	return spare + Vector2((p[0] - b.west) * shrink, b.north - p[1]) * scale

## The same for a map with a "frame": a rectangle of "width" by "height"
## degrees of latitude round "centre", the land turned "turn" degrees
## anticlockwise within it.
static func _framed(frame: Dictionary, p: Array, size: Vector2i) -> Vector2:
	var at := Vector2((p[0] - frame.centre[0]) * cos(deg_to_rad(frame.centre[1])), p[1] - frame.centre[1])
	at = at.rotated(deg_to_rad(frame.get("turn", 0.0)))
	return Vector2(at.x + frame.width / 2.0, frame.height / 2.0 - at.y) * (size.x / float(frame.width))

## How many cells make one kilometre of the real place.
static func cells_per_km(data: Dictionary, size: Vector2i) -> float:
	if not data.has("bounds"):
		return 1000.0 / (Config.TILE_METRES * Config.DETAIL)
	if data.has("frame"):
		return size.x / float(data.frame.width) / 111.32
	var a := to_cell(data, [data.bounds.west, data.bounds.south], size)
	var b := to_cell(data, [data.bounds.west, data.bounds.north], size)
	return a.distance_to(b) / ((data.bounds.north - data.bounds.south) * 111.32)

## Converts a list of map file points to cells.
static func _line(data: Dictionary, points: Array, size: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(to_cell(data, p, size))
	return out

## Breaks long straight edges into ragged ones.
static func _ragged(line: PackedVector2Array, closed: bool, noise: FastNoiseLite, amount: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var edges := line.size() if closed else line.size() - 1
	for k in edges:
		var a := line[k]
		var b := line[(k + 1) % line.size()]
		var side := (b - a).orthogonal().normalized()
		var pieces := maxi(int(a.distance_to(b) / 4.0), 1)
		for j in pieces:
			var p := a.lerp(b, float(j) / pieces)
			var fade := minf(1.0, sin(PI * j / pieces) * 3.0)  # corners stay put
			out.append(p + side * noise.get_noise_2dv(p) * amount * fade)
	if not closed:
		out.append(line[line.size() - 1])
	return out

## Calls mark.call(first, end) for each run of cells inside the polygon, by row.
static func _fill(poly: PackedVector2Array, size: Vector2i, mark: Callable) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	for y in range(maxi(int(box.position.y), 0), mini(int(box.end.y) + 1, size.y)):
		var crossings := PackedFloat32Array()
		var line := y + 0.5
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			if (a.y <= line) != (b.y <= line):
				crossings.append(a.x + (line - a.y) / (b.y - a.y) * (b.x - a.x))
		crossings.sort()
		for k in range(0, crossings.size() - 1, 2):
			var first := clampi(ceili(crossings[k] - 0.5), 0, size.x)
			var end := clampi(ceili(crossings[k + 1] - 0.5), 0, size.x)
			if end > first:
				mark.call(y * size.x + first, y * size.x + end)

## Steps from the nearest cell where mask is 1, up to "reach".
static func _distance(mask: PackedByteArray, size: Vector2i, reach: int) -> PackedByteArray:
	var w := size.x
	var away := PackedByteArray()
	away.resize(mask.size())
	away.fill(reach)
	var edge := PackedInt32Array()
	for i in mask.size():
		if mask[i]:
			away[i] = 0
			var x := i % w
			if (x > 0 and not mask[i - 1]) or (x < w - 1 and not mask[i + 1]) \
					or (i >= w and not mask[i - w]) or (i < mask.size() - w and not mask[i + w]):
				edge.append(i)
	for step in range(1, reach):
		var next := PackedInt32Array()
		for i in edge:
			var x := i % w
			for n in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if n >= 0 and n < away.size() and away[n] > step:
					away[n] = step
					next.append(n)
		edge = next
	return away

## The height value that stands for this many metres above sea level.
static func _height_for(metres: float) -> float:
	for k in range(1, HEIGHTS.size()):
		if metres <= HEIGHTS[k][0]:
			var t: float = (metres - HEIGHTS[k - 1][0]) / (HEIGHTS[k][0] - HEIGHTS[k - 1][0])
			return lerpf(HEIGHTS[k - 1][1], HEIGHTS[k][1], clampf(t, 0.0, 1.0))
	return HEIGHTS[-1][1]

# ---------- Building the world ----------

## Fills the world's heights, water and terrain from a map file.
static func build(world: WorldGenerator) -> void:
	var data: Dictionary = world.settings.custom
	var size := world.size
	var count := size.x * size.y
	var km := cells_per_km(data, size)
	var coast_noise := world._noise(0.06, 4)

	# Land and sea.
	var land := PackedByteArray()
	land.resize(count)
	for outline: Array in data.land:
		var poly := _ragged(_line(data, outline, size), true, coast_noise, data.get("coast_roughness", 5.0))
		_fill(poly, size, func(first: int, end: int) -> void:
			for i in range(first, end):
				land[i] = 1)
	var water_mask := PackedByteArray()
	water_mask.resize(count)
	for i in count:
		water_mask[i] = 1 - land[i]
	var from_coast := _distance(water_mask, size, 40)  # for land
	var from_land := _distance(land, size, 40)         # for sea

	var metres := _planned_metres(data, size, km, world._noise(0.02, 4))
	var rough := world._noise(0.02, 5)
	var bumps := world._noise(0.045, 3)
	var sea_floor := world._noise(0.01, 3)
	world.elevation.resize(count)
	world.hills.resize(count)
	var hills := world.hills
	var parts := Parallel.rows(size.y, func(first: int, end: int) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		out.resize((end - first) * size.x)
		for y in range(first, end):
			for x in size.x:
				var i := y * size.x + x
				var e: float
				if land[i]:
					var m: float = metres[i] * (1.0 + rough.get_noise_2d(x, y) * 0.45)
					m += (rough.get_noise_2d(x * 3.0, y * 3.0) + 0.3) * 60.0
					m *= clampf(from_coast[i] / 25.0, 0.08, 1.0)  # shores are low
					e = _height_for(maxf(m, 0.0))
				else:  # shallows along the shore, then deep water
					var out_to_sea := from_land[i] + sea_floor.get_noise_2d(x, y) * 4.0
					e = 0.27 if out_to_sea < 7.0 else clampf(0.22 - (out_to_sea - 7.0) * 0.003, 0.08, 0.22)
				out[(y - first) * size.x + x] = e
		return out)
	world.elevation = PackedFloat32Array()
	for part in parts:
		world.elevation.append_array(part)
	for i in count:  # hill country, broken up into separate hills
		var e := world.elevation[i]
		if e > 0.48 and e <= 0.8 and bumps.get_noise_2d(i % size.x, i / size.x) > -0.15:
			hills[i] = 1

	world.water.resize(count)
	world.river_barrier.resize(count)
	world.navigable.resize(count)
	_climate(world)

	for outline: Array in data.get("lakes", []):
		var poly := _ragged(_line(data, outline, size), true, coast_noise, 2.0)
		var water := world.water
		_fill(poly, size, func(first: int, end: int) -> void:
			for i in range(first, end):
				if land[i]:
					water[i] = TerrainData.LAKE)
		world.water = water

	var bends := world._noise(0.05, 3)
	for river: Dictionary in data.get("rivers", []):
		var width: int = RIVER_WIDTHS[river.get("size", "medium")]
		var path := _ragged(_line(data, river.points, size), false, bends, 9.0)
		for k in path.size() - 1:
			world._paint_stream(world._index(path[k]), world._index(path[k + 1]), width, width > 1)

## Heights in metres as drawn in the file, before the ground is roughened.
static func _planned_metres(data: Dictionary, size: Vector2i, km: float,
		edges: FastNoiseLite) -> PackedFloat32Array:
	var grid := size / SMALL + Vector2i.ONE
	var out := PackedFloat32Array()
	out.resize(grid.x * grid.y)
	out.fill(data.get("base_height_m", 150.0))
	if data.has("height_grid"):  # rows run north to south, west to east
		var rows: Array = data.height_grid
		var image := Image.create(rows[0].size(), rows.size(), false, Image.FORMAT_RF)
		for y in rows.size():
			for x in rows[0].size():
				image.set_pixel(x, y, Color(rows[y][x], 0, 0))
		# Stretch it over the bounds, not the whole square.
		var b: Dictionary = data.get("bounds", {"west": 0, "north": 0, "east": 100, "south": 100})
		var corner := to_cell(data, [b.west, b.north], size) / SMALL
		var far := to_cell(data, [b.east, b.south], size) / SMALL
		var area := Vector2i(far - corner).clamp(Vector2i.ONE, grid)
		image.resize(area.x, area.y, Image.INTERPOLATE_BILINEAR)
		for y in area.y:
			for x in area.x:
				var j := (int(corner.y) + y) * grid.x + int(corner.x) + x
				if j >= 0 and j < out.size():
					out[j] = image.get_pixel(x, y).r
	for area: Dictionary in data.get("highlands", []):
		var poly := _ragged(_line(data, area.polygon, size), true, edges, 25.0)
		for k in poly.size():
			poly[k] /= SMALL
		_fill(poly, grid, func(first: int, end: int) -> void:
			for i in range(first, end):
				out[i] = maxf(out[i], area.height_m))
	var spines: Array = []  # start, end, half width, metres
	for ridge: Dictionary in data.get("ridges", []):
		var line := _line(data, ridge.points, size)
		for k in line.size() - 1:
			spines.append([line[k], line[k + 1], ridge.width_km * km / 2.0, ridge.height_m])
	for peak: Dictionary in data.get("peaks", []):
		var at := to_cell(data, peak.at, size)
		spines.append([at, at, peak.radius_km * km, peak.height_m])
	for spine in spines:
		var a: Vector2 = spine[0]
		var b: Vector2 = spine[1]
		var half: float = maxf(spine[2], SMALL * 1.5)
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(half)
		for gy in range(maxi(int(box.position.y) / SMALL, 0), mini(int(box.end.y) / SMALL + 1, grid.y)):
			for gx in range(maxi(int(box.position.x) / SMALL, 0), mini(int(box.end.x) / SMALL + 1, grid.x)):
				var at := Vector2(gx, gy) * SMALL
				var f := 1.0 - at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) / half
				if f > 0.0:
					var j := gy * grid.x + gx
					out[j] = maxf(out[j], lerpf(out[j], spine[3], pow(f, 0.9)))
	var picture := Image.create_from_data(grid.x, grid.y, false, Image.FORMAT_RF, out.to_byte_array())
	picture.resize(grid.x * SMALL, grid.y * SMALL, Image.INTERPOLATE_BILINEAR)
	var full := picture.get_data().to_float32_array()
	var result := PackedFloat32Array()
	for y in size.y:
		result.append_array(full.slice(y * grid.x * SMALL, y * grid.x * SMALL + size.x))
	return result

## Sets temperature and moisture across a map built from a file.
static func _climate(world: WorldGenerator) -> void:
	var size := world.size
	var t_noise := world._noise(0.004, 3)
	var m_noise := world._noise(0.006, 3)
	world.temperature.resize(size.x * size.y)
	world.moisture.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			var high := maxf(world.elevation[i] - 0.5, 0.0)
			var t: float = 0.57 + world.settings.warmth + t_noise.get_noise_2d(x, y) * 0.08
			world.temperature[i] = clampf(t - high * 0.7, 0.0, 1.0)
			var m: float = 0.5 + world.settings.wetness + m_noise.get_noise_2d(x, y) * 0.35 + high * 0.4
			world.moisture[i] = clampf(m, 0.0, 1.0)

## Forests, marshes and so on that the file places itself.
static func paint_regions(world: WorldGenerator, tiles: PackedByteArray) -> PackedByteArray:
	var data: Dictionary = world.settings.custom
	var noise := world._noise(0.025, 4)
	var out := tiles.duplicate()
	for region: Dictionary in data.get("regions", []):
		var poly := _ragged(_line(data, region.polygon, world.size), true, noise, 30.0)
		var id: int = REGIONS[region.type]
		_fill(poly, world.size, func(first: int, end: int) -> void:
			for i in range(first, end):
				var here := out[i]
				if here > TerrainData.BEACH and here != TerrainData.RIVER and here != TerrainData.LAKE \
						and here != TerrainData.HILLS and here != TerrainData.SNOW_PEAK \
						and here != TerrainData.WOODED_HILLS and here != TerrainData.CLIFF:
					out[i] = id)
	return out

## The land cell nearest to a map position, for placing a settlement.
static func nearest_land(map: GridMap2D, at: Vector2) -> Vector2i:
	var start := Vector2i(at).clamp(Vector2i.ZERO, map.size - Vector2i.ONE)
	for r in 120:
		var best := Vector2i(-1, -1)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var p := start + Vector2i(dx, dy)
				if map.has_cell(p) and map.get_terrain(p) in SettlementBuilder.BUILDABLE \
						and (best.x < 0 or (p - start).length_squared() < (best - start).length_squared()):
					best = p
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)
