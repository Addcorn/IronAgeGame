class_name TileArt
extends RefCounted
## Paints the placeholder tiles in code, so the game runs with no art files.
## Atlas columns are terrain ids. Rows are different versions of that terrain,
## except for hills and mountains, where the rows are light levels.

## Versions painted of each ordinary terrain.
const VARIANTS := 8
## Field colours: wheat, green crops, ploughed earth, olive grove.
const FIELDS := ["cfae4a", "8fae45", "9a7448", "a9a262"]

## Whether a terrain is drawn with hill shading.
static func has_relief(id: int) -> bool:
	return id == TerrainData.HILLS or id == TerrainData.ROCK or id == TerrainData.SNOW_PEAK \
		or id == TerrainData.WOODED_HILLS or id == TerrainData.MOUNTAIN_PASTURE or id == TerrainData.CLIFF

## A colour lightened or darkened for a shade level.
static func shaded(colour: Color, shade: int) -> Color:
	var light := (shade - Config.SHADES / 2) * 0.11
	return colour.lightened(light * 0.8) if light > 0.0 else colour.darkened(-light)

## Which version of a tile to use: looks random, but never changes.
static func variant_at(pos: Vector2i) -> int:
	var h := pos.x * 374761393 + pos.y * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return (h >> 16) & (VARIANTS - 1)

## Paints the tile atlas and builds the tile set.
static func build(terrains: Array[TerrainType]) -> TileSet:
	var size := Config.TILE
	var rows := maxi(VARIANTS, Config.SHADES)
	var image := Image.create_empty(size * terrains.size(), size * rows, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var source := TileSetAtlasSource.new()
	for t in terrains:
		var id := t.atlas_coords.x
		if has_relief(id):
			_paint_relief(image, t, rng)
		else:
			for v in VARIANTS:
				var tile := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
				_paint(tile, id, v, t.colour, rng)
				image.blit_rect(tile, Rect2i(0, 0, size, size), Vector2i(id, v) * size)
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(size, size)
	for t in terrains:
		for row in (Config.SHADES if has_relief(t.atlas_coords.x) else VARIANTS):
			source.create_tile(Vector2i(t.atlas_coords.x, row))
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(size, size)
	tiles.add_source(source, 0)
	return tiles

## Hills and mountains: a grainy texture in several light levels.
static func _paint_relief(image: Image, t: TerrainType, rng: RandomNumberGenerator) -> void:
	var speckle := PackedFloat32Array()
	for i in 64:
		speckle.append(rng.randf_range(-0.07, 0.07))
	for shade in Config.SHADES:
		var colour := shaded(t.colour, shade)
		for py in range(0, Config.TILE, 4):
			for px in range(0, Config.TILE, 4):
				var v := speckle[(py / 4) * 8 + px / 4]
				var dab := colour.lightened(v) if v > 0.0 else colour.darkened(-v)
				image.fill_rect(Rect2i(t.atlas_coords.x * Config.TILE + px, shade * Config.TILE + py, 4, 4), dab)
		_decorate_relief(image, t.atlas_coords.x, shade, colour)

## What grows or shows on top of the slope.
static func _decorate_relief(image: Image, id: int, shade: int, colour: Color) -> void:
	if id != TerrainData.WOODED_HILLS and id != TerrainData.MOUNTAIN_PASTURE and id != TerrainData.CLIFF:
		return
	var tile := Image.create_empty(Config.TILE, Config.TILE, false, Image.FORMAT_RGBA8)
	var where := Rect2i(Vector2i(id, shade) * Config.TILE, Vector2i(Config.TILE, Config.TILE))
	tile.blit_rect(image, where, Vector2i.ZERO)
	if id == TerrainData.WOODED_HILLS:
		for at: Vector2i in [Vector2i(8, 9), Vector2i(22, 6), Vector2i(17, 18), Vector2i(7, 24), Vector2i(25, 24)]:
			_tree(tile, at, 5, shaded(Color("39602f"), shade))
	elif id == TerrainData.MOUNTAIN_PASTURE:
		for at: Vector2i in [Vector2i(6, 8), Vector2i(19, 13), Vector2i(10, 22), Vector2i(25, 26)]:
			_rect(tile, at.x, at.y - 2, 1, 4, colour.darkened(0.3))
			_rect(tile, at.x + 2, at.y - 1, 1, 3, colour.darkened(0.3))
		_disc(tile, Vector2i(24, 7), 2, colour.lightened(0.45))
	else:  # ledges of pale rock
		for y in [5, 14, 23]:
			_rect(tile, 2, y, 20, 2, colour.lightened(0.3))
			_rect(tile, 4, y + 2, 24, 3, colour.darkened(0.35))
	image.blit_rect(tile, Rect2i(0, 0, Config.TILE, Config.TILE), where.position)

# ---------- One flat terrain tile ----------

## Paints one version of a terrain.
static func _paint(tile: Image, id: int, v: int, base: Color, rng: RandomNumberGenerator) -> void:
	tile.fill(base)
	var dark := base.darkened(0.22)
	var light := base.lightened(0.22)
	match id:
		TerrainData.DEEP_WATER:
			if v < 4:
				_wave(tile, rng, base.lightened(0.2))
		TerrainData.SHALLOW_WATER:
			_speckle(tile, rng, base.lightened(0.07), 6, 3)
			if v < 5:
				_wave(tile, rng, base.lightened(0.4))
		TerrainData.RIVER, TerrainData.LAKE:
			_speckle(tile, rng, base.darkened(0.06), 5, 4)
			if v < 4:
				_wave(tile, rng, base.lightened(0.4))
		TerrainData.BEACH:
			_speckle(tile, rng, dark, 7, 2)
			_speckle(tile, rng, light, 9, 2)
			if v == 0:  # a shell
				_disc(tile, _spot(rng, 5), 2, Color("fff6e0"))
		TerrainData.DESERT:
			_speckle(tile, rng, base.darkened(0.08), 8, 2)
			if v < 5:
				_dune(tile, rng, base.lightened(0.25), base.darkened(0.18))
			elif v == 5 and rng.randf() < 0.9:  # a cactus
				var at := _spot(rng, 9)
				_rect(tile, at.x, at.y - 6, 3, 12, Color("5f7a3a"))
				_rect(tile, at.x - 4, at.y - 2, 4, 2, Color("5f7a3a"))
				_rect(tile, at.x - 4, at.y - 5, 2, 4, Color("5f7a3a"))
		TerrainData.SAVANNA:
			_tufts(tile, rng, base.darkened(0.2), 4)
			_tufts(tile, rng, Color("d9c870"), 3)
			if v == 0:  # a flat-topped tree
				var at := _spot(rng, 9)
				_rect(tile, at.x - 1, at.y, 2, 7, Color("6b4a2a"))
				_rect(tile, at.x - 6, at.y + 6, 13, 2, dark)
				_rect(tile, at.x - 7, at.y - 3, 15, 4, Color("6f7a30"))
				_rect(tile, at.x - 4, at.y - 5, 9, 2, Color("8a9440"))
		TerrainData.PLAINS:
			_speckle(tile, rng, base.darkened(0.07), 6, 3)
			_tufts(tile, rng, dark, 3)
			if v == 0:  # wild flowers
				_speckle(tile, rng, Color("f2e6a0"), 5, 2)
		TerrainData.GRASSLAND:
			_speckle(tile, rng, base.lightened(0.07), 6, 3)
			_tufts(tile, rng, dark, 6)
			_tufts(tile, rng, light, 3)
			if v == 0:  # a bush
				_tree(tile, _spot(rng, 7), 4, base.darkened(0.3))
		TerrainData.DENSE_FOREST:
			_speckle(tile, rng, dark, 10, 3)
			for i in 4 + v % 3:
				_tree(tile, _spot(rng, 6), rng.randi_range(5, 6), Color("3f6e3a").lightened(rng.randf_range(-0.05, 0.1)))
		TerrainData.RAINFOREST:
			_speckle(tile, rng, dark, 12, 4)
			for i in 9:
				_tree(tile, _spot(rng, 5), rng.randi_range(4, 6), base.lightened(rng.randf_range(-0.1, 0.2)))
		TerrainData.TAIGA:
			_speckle(tile, rng, base.darkened(0.1), 8, 3)
			for i in 3 + v % 3:
				_pine(tile, _spot(rng, 7), Color("24503c").lightened(rng.randf_range(0.0, 0.08)))
		TerrainData.TUNDRA:
			_speckle(tile, rng, Color("8f8a70"), 6, 4)
			_speckle(tile, rng, Color("c3c4ae"), 6, 3)
			_tufts(tile, rng, Color("7c8a5c"), 2)
			if v < 2:  # a boulder
				var at := _spot(rng, 6)
				_disc(tile, at + Vector2i(1, 1), 3, dark)
				_disc(tile, at, 3, Color("b8b8b0"))
		TerrainData.ICE:
			_speckle(tile, rng, Color.WHITE, 8, 3)
			if v < 4:  # a crack
				var p := _spot(rng, 10)
				for i in 8:
					_rect(tile, p.x, p.y, 2, 1, Color("9cc4dc"))
					p += Vector2i(rng.randi_range(1, 2), rng.randi_range(-1, 1))
		TerrainData.SWAMP, TerrainData.BOG_WATER:
			var murk := Color("2f4a44") if id == TerrainData.SWAMP else Color("506048")
			for i in 2:
				_disc(tile, _spot(rng, 6), rng.randi_range(3, 5), murk)
			for i in 3:
				var at := _spot(rng, 6)
				_rect(tile, at.x, at.y - 3, 2, 6, Color("9a9a4a"))
				_rect(tile, at.x + 3, at.y - 1, 2, 4, Color("9a9a4a"))
		TerrainData.SCRUB:
			_speckle(tile, rng, Color("b8a878"), 8, 3)  # bare, stony soil
			for i in 4 + v % 3:
				_tree(tile, _spot(rng, 5), rng.randi_range(2, 4), Color("5d6e38").lightened(rng.randf_range(-0.08, 0.1)))
		TerrainData.SALT_MARSH:
			for i in 2:
				_disc(tile, _spot(rng, 6), rng.randi_range(3, 5), Color("5b8494"))
			_tufts(tile, rng, Color("56703c"), 5)
			_speckle(tile, rng, Color("e8e4d0"), 6, 2)  # crusts of salt
		TerrainData.FARMLAND:
			var crop := v % FIELDS.size()
			var soil := Color(FIELDS[crop])
			tile.fill(soil)
			if crop == 3:  # olive trees in a grid
				for at in [Vector2i(8, 8), Vector2i(24, 8), Vector2i(8, 24), Vector2i(24, 24)]:
					_tree(tile, at, 4, Color("5c7048"))
			else:  # furrows
				for y in range(2, Config.TILE, 6):
					_rect(tile, 0, y, Config.TILE, 2, soil.darkened(0.2))
					_rect(tile, 0, y + 2, Config.TILE, 1, soil.lightened(0.2))
		TerrainData.ROAD:
			_speckle(tile, rng, dark, 14, 2)
			_speckle(tile, rng, light, 10, 2)
		TerrainData.BRIDGE:
			for x in range(0, Config.TILE, 8):
				_rect(tile, x, 0, 1, Config.TILE, dark)
				_rect(tile, x + 1, 0, 1, Config.TILE, light)
			_rect(tile, 0, 0, Config.TILE, 3, Color("6b4a2a"))
			_rect(tile, 0, Config.TILE - 3, Config.TILE, 3, Color("6b4a2a"))
		TerrainData.BUILDING:  # four small roofs on bare ground
			tile.fill(Color("a89878"))
			for corner in [Vector2i(2, 2), Vector2i(18, 3), Vector2i(3, 18), Vector2i(17, 17)]:
				var at: Vector2i = corner + Vector2i(rng.randi_range(0, 1), rng.randi_range(0, 1))
				var roof := base if rng.randf() < 0.7 else Color("6e6a70")
				_rect(tile, at.x + 2, at.y + 2, 11, 10, Color("6a5c48"))
				_rect(tile, at.x, at.y, 11, 5, roof.lightened(0.15))
				_rect(tile, at.x, at.y + 5, 11, 5, roof.darkened(0.2))
		TerrainData.MINE:
			_speckle(tile, rng, Color("6a625a"), 14, 3)
			_disc(tile, Vector2i(16, 16), 9, Color("4a443e"))
			_disc(tile, Vector2i(16, 17), 6, Color("151515"))
	# A faint edge, so the square grid can still be seen.
	if id != TerrainData.BRIDGE:
		var edge := tile.get_pixel(0, 0).darkened(0.06)
		_rect(tile, 0, 0, Config.TILE, 1, edge)
		_rect(tile, 0, 0, 1, Config.TILE, edge)

# ---------- Brushes ----------

## A rectangle, clipped to the tile.
static func _rect(tile: Image, x: int, y: int, w: int, h: int, colour: Color) -> void:
	tile.fill_rect(Rect2i(x, y, w, h).intersection(Rect2i(0, 0, Config.TILE, Config.TILE)), colour)

## A random point at least `margin` pixels in from the edge.
static func _spot(rng: RandomNumberGenerator, margin: int) -> Vector2i:
	return Vector2i(rng.randi_range(margin, Config.TILE - 1 - margin), rng.randi_range(margin, Config.TILE - 1 - margin))

## Scatters small dots.
static func _speckle(tile: Image, rng: RandomNumberGenerator, colour: Color, count: int, dot: int) -> void:
	for i in count:
		var at := _spot(rng, 1)
		_rect(tile, at.x, at.y, dot, dot, colour)

## A filled circle.
static func _disc(tile: Image, centre: Vector2i, radius: int, colour: Color) -> void:
	for dy in range(-radius, radius + 1):
		var half := int(sqrt(radius * radius - dy * dy + radius * 0.8))
		_rect(tile, centre.x - half, centre.y + dy, half * 2 + 1, 1, colour)

## A round tree crown with a shadow below and a highlight on the sunny side.
static func _tree(tile: Image, at: Vector2i, radius: int, leaf: Color) -> void:
	_disc(tile, at + Vector2i(2, 2), radius, leaf.darkened(0.45))
	_disc(tile, at, radius, leaf)
	_disc(tile, at - Vector2i(1, 2), radius / 2, leaf.lightened(0.16))

## A conifer in three tiers, lit from the left, with a shadow to the right.
static func _pine(tile: Image, at: Vector2i, leaf: Color) -> void:
	_rect(tile, at.x - 1, at.y + 5, 2, 3, Color("4a3524"))
	for row in 12:
		var half := 1 + row % 4 + row / 4
		var y := at.y - 7 + row
		_rect(tile, at.x + 2, y + 2, half, 1, leaf.darkened(0.45))
		_rect(tile, at.x - half, y, half, 1, leaf.lightened(0.28))
		_rect(tile, at.x, y, half, 1, leaf)

## Little crosses of grass.
static func _tufts(tile: Image, rng: RandomNumberGenerator, colour: Color, count: int) -> void:
	for i in count:
		var at := _spot(rng, 4)
		_rect(tile, at.x, at.y - 2, 1, 4, colour)
		_rect(tile, at.x - 2, at.y, 1, 2, colour)
		_rect(tile, at.x + 2, at.y - 1, 1, 3, colour)

## A short water ripple.
static func _wave(tile: Image, rng: RandomNumberGenerator, colour: Color) -> void:
	var at := Vector2i(rng.randi_range(2, 18), rng.randi_range(4, 27))
	_rect(tile, at.x, at.y + 1, 3, 1, colour)
	_rect(tile, at.x + 3, at.y, 5, 1, colour)
	_rect(tile, at.x + 8, at.y + 1, 3, 1, colour)

## A curved dune crest: sunlit on one side, shadow on the other.
static func _dune(tile: Image, rng: RandomNumberGenerator, lit: Color, shadow: Color) -> void:
	var at := Vector2i(rng.randi_range(2, 10), rng.randi_range(9, 24))
	var width := rng.randi_range(14, 20)
	for x in width:
		var y := at.y - int(sin(PI * x / width) * 5.0)
		_rect(tile, at.x + x, y - 1, 1, 2, lit)
		_rect(tile, at.x + x, y + 1, 1, 2, shadow)
