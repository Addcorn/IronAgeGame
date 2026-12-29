## Turns the coarse plan into full-size tiles, then adds roads and buildings.

class_name Expander
extends RefCounted

## Fills the full-detail map from the coarse one, then draws roads and buildings.
static func expand(coarse: GridMap2D, builder: SettlementBuilder,
		full: GridMap2D, rng: RandomNumberGenerator) -> void:
	# A wobble, so edges aren't made of obvious 2 x 2 blocks.
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.12
	var wobble_x := noise.get_seamless_image(256, 256).get_data()
	noise.seed = rng.randi()
	var wobble_y := noise.get_seamless_image(256, 256).get_data()

	var source := coarse.tiles.duplicate()
	for i in builder.under:
		source[i] = builder.under[i]  # roads are redrawn thinner below
	var w := full.size.x
	var cw := coarse.size.x
	# No wobble on or beside a river, so it can't be snapped in two.
	var steady := PackedByteArray()
	steady.resize(source.size())
	for i in source.size():
		if source[i] != TerrainData.RIVER:
			continue
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var j := i + dy * cw + dx
				if j >= 0 and j < source.size():
					steady[j] = 1
	var parts := Parallel.rows(full.size.y, func(first: int, end: int) -> PackedByteArray:
		var out := PackedByteArray()
		out.resize((end - first) * w)
		for y in range(first, end):
			for x in w:
				var k := ((y & 255) << 8) | (x & 255)
				var cx := clampi((x + (wobble_x[k] - 128) / 24) / Config.DETAIL, 0, cw - 1)
				var cy := clampi((y + (wobble_y[k] - 128) / 24) / Config.DETAIL, 0, coarse.size.y - 1)
				var here := (y / Config.DETAIL) * cw + x / Config.DETAIL
				var ground: int = source[here] if steady[here] else source[cy * cw + cx]
				out[(y - first) * w + x] = _shore(source, coarse.size, x, y, wobble_x[k], wobble_y[k], ground)
		return out)
	var tiles := PackedByteArray()
	for part in parts:
		tiles.append_array(part)
	full.tiles = tiles

	for route in builder.roads:
		for n in range(1, route.size()):
			var from: Vector2i = route[n - 1] * Config.DETAIL
			var step: Vector2i = route[n] - route[n - 1]
			for k in Config.DETAIL + 1:
				var p := from + step * k
				var i := p.y * w + p.x
				var id := full.tiles[i]
				var wet := id == TerrainData.RIVER or id == TerrainData.BRIDGE or id == TerrainData.LAKE or id <= TerrainData.SHALLOW_WATER
				full.tiles[i] = TerrainData.BRIDGE if wet else TerrainData.ROAD

	for s in builder.list:
		s.pos *= Config.DETAIL
		_footprint(full, s, coarse, rng)

## Lake shores are drawn from the four nearest coarse cells blended together, so
## they run in curves and diagonals rather than 2 x 2 steps.
static func _shore(source: PackedByteArray, size: Vector2i, x: int, y: int,
		wobble_x: int, wobble_y: int, ground: int) -> int:
	if ground == TerrainData.RIVER:
		return ground
	var fx := clampf((x + (wobble_x - 128) / 40.0 + 0.5) / Config.DETAIL - 0.5, 0.0, size.x - 1.001)
	var fy := clampf((y + (wobble_y - 128) / 40.0 + 0.5) / Config.DETAIL - 0.5, 0.0, size.y - 1.001)
	var i := int(fy) * size.x + int(fx)
	var a := source[i]
	var b := source[i + 1]
	var c := source[i + size.x]
	var d := source[i + size.x + 1]
	var lake := TerrainData.LAKE
	if a != lake and b != lake and c != lake and d != lake:
		return ground
	var across := fx - int(fx)
	var share := lerpf(lerpf(float(a == lake), float(b == lake), across),
		lerpf(float(c == lake), float(d == lake), across), fy - int(fy))
	if share > 0.5:
		return lake
	if ground != lake:
		return ground
	for other in [a, b, c, d]:
		if other != lake:
			return other
	return ground

## Scatters buildings over the town's shape, thicker towards the middle.
static func _footprint(map: GridMap2D, s: Settlement, coarse: GridMap2D,
		rng: RandomNumberGenerator) -> void:
	var coarse_width := coarse.size.x
	for n in s.cells.size():
		var density := 0.8 if n < s.cells.size() / 2 else 0.5
		var corner := Vector2i(s.cells[n] % coarse_width, s.cells[n] / coarse_width) * Config.DETAIL
		var under: int = coarse.tiles[s.cells[n]]
		var wet := Townscape.DRAINED.has(under) or under == TerrainData.SHALLOW_WATER
		for dy in Config.DETAIL:
			for dx in Config.DETAIL:
				var p := corner + Vector2i(dx, dy)
				var ground := map.get_terrain(p)
				if wet and (Townscape.DRAINED.has(ground) or ground <= TerrainData.SHALLOW_WATER):
					ground = TerrainData.GRASSLAND  # drained, or filled in
					map.tiles[p.y * map.size.x + p.x] = ground
				if (ground in SettlementBuilder.BUILDABLE or ground == TerrainData.FARMLAND) and rng.randf() < density:
					map.tiles[p.y * map.size.x + p.x] = TerrainData.BUILDING
	map.tiles[s.pos.y * map.size.x + s.pos.x] = TerrainData.MINE if s.type == 0 else TerrainData.BUILDING
