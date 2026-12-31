class_name MapRenderer
extends RefCounted
## Draws the tiles near the camera, the hill shading and the map modes.

## Map modes. Each colour ramp runs from the lowest value (0) to the highest (1).
const MODE_NAMES := ["Terrain", "Height", "Temperature", "Moisture", "Movement cost", "Zones of influence", "Fertility", "Raw materials", "Trade routes", "Races", "Regions and areas", "Leagues and alliances", "War", "Cultures", "Supply lines"]
## What the colours of each map mode mean.
const MODE_KEYS := ["", "dark = low, white = high", "blue = cold, red = hot",
	"tan = dry, blue = wet", "green = easy, red = slow, black = blocked",
	"one colour per centre, grey = out of reach",
	"brown = poor, green = rich, dark = nothing grows",
	"colours below, brighter = richer",
	"orange = roads between towns, blue dashes = ships, tan = carts within a zone",
	"each settlement's land in its people's colour",
	"one colour per region, shades are areas; click a name for its page",
	"one colour per league or alliance; click a city to see only it and its enemies",
	"gold = whose view, green = fighting beside them, red = at war with them; click a city for its view",
	"hue = group (red Dorians, blue Ionians ...), shade = culture; click a city, then its culture",
	"green = fed, amber = running short, red = cut, dashed = by sea or broken; rings = what stands in the way"]
## The two modes that colour the country by who stands with whom.
const LEAGUES := 11
const WAR := 12  ## who is fighting whom, from one city's point of view
const CULTURES := 13  ## who lives where
const SUPPLY := 14    ## the lines that feed your armies, over the plain map
## Colour ramp for each map mode that uses one.
const RAMPS := [
	[],
	["101820", "4f7f4a", "b09060", "ffffff"],
	["2c4bd0", "7fd0e8", "f2e26a", "d8382c"],
	["c9a66b", "d9e0b0", "4fb0b8", "17408f"],
	["3fa34d", "e8d44d", "d8382c"],
]

## The map mode showing.
var mode := 0
## Trade links, for the trade map.
var network: TradeNetwork
## Zones, for the zone map.
var influence: Influence
## Every settlement.
var settlements: Array[Settlement]
## The colour of each settlement's country in the leagues and war maps;
## clear (no alpha) leaves it plain. Filled by the game.
var country := PackedColorArray()
## Regions and areas, once a game is under way.
var territories: Territories
## Which drawing of the borders the territory picture shows.
var _territory_drawing := -1
var overview_texture: ImageTexture  ## one pixel per coarse cell
## Shows the current mode's picture over the map.
var mode_layer := Sprite2D.new()
## The zoomed-out picture of the land.
var _overview_image: Image
## The fertility map's picture.
var _fertility_image: Image
## The tile layer for close-up drawing.
var _layer: TileMapLayer
## The map camera.
var _camera: Camera2D
## The full-detail map.
var _map: GridMap2D
## The coarse map.
var _overview: GridMap2D
## The generated world.
var _world: WorldGenerator
## Terrain kinds.
var _terrains: Array[TerrainType]
var _chunks := {}                   ## chunks currently drawn
var _mode_textures := {}            ## built the first time each mode is used
var _detail_relief := FastNoiseLite.new()  ## small gullies and spurs
var _maker: Thread          ## draws the map mode pictures ahead of time
var _made := {}             ## mode -> picture, filled in by that thread
var _guard := Mutex.new()   ## for _made
## Tells the background drawing to give up.
var _stop := false

## Height, temperature, moisture, movement cost and raw materials.
const PREDRAWN := [1, 2, 3, 4, 7]
var _places := 0                          ## marks the places _owned was worked out for
var _owned: Array[PackedInt32Array] = []  ## the cells that take after each settlement
var _ground_picture := PackedByteArray()  ## the plain land, three bytes a cell
var _ground_kind := PackedByteArray()     ## which of GROUNDS each cell is
var _country_used := {}                   ## map mode -> the colours its picture shows

## The zoomed-out picture. Needs no nodes, so it can be made on another thread.
func prepare(map: GridMap2D, overview: GridMap2D, world: WorldGenerator,
		terrains: Array[TerrainType]) -> void:
	_map = map
	_overview = overview
	_world = world
	_terrains = terrains
	_detail_relief.frequency = 0.12
	_build_overview()
	_build_fertility()  # here, so opening that map doesn't pause the game

## Connects to the tile layer and camera.
func setup(layer: TileMapLayer, camera: Camera2D) -> void:
	_layer = layer
	_camera = camera
	overview_texture = ImageTexture.create_from_image(_overview_image)
	_layer.tile_set = TileArt.build(_terrains)
	_mode_textures[0] = overview_texture
	_mode_textures[6] = ImageTexture.create_from_image(_fertility_image)
	# One pixel per coarse cell, stretched over the map, so switching is quick.
	mode_layer.centered = false
	mode_layer.scale = Vector2(Config.TILE, Config.TILE) * Config.DETAIL
	mode_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mode_layer.z_index = -1  # behind the tiles in terrain mode
	mode_layer.texture = overview_texture
	_layer.add_child(mode_layer)
	# Each takes a second or so, which would freeze the game if left until the
	# map was asked for. What they show never changes.
	_maker = Thread.new()
	_maker.start(_predraw)

## Draws some map mode pictures ahead of time on another thread.
func _predraw() -> void:
	var started := Time.get_ticks_usec()
	for which: int in PREDRAWN:
		if _stop:
			return
		var picture := _build_mode_image(which)
		_guard.lock()
		_made[which] = picture
		_guard.unlock()
	GameLog.write("LOAD", "Map mode pictures drawn in the background in %.2f s" % [
		(Time.get_ticks_usec() - started) / 1000000.0])

## Stops the background drawing, before the scene goes away.
func finish_drawing() -> void:
	_stop = true
	if _maker != null and _maker.is_started():
		_maker.wait_to_finish()
	_maker = null

## Vassals have changed: recolour the zone picture, if it has been made.
func recolour_zones() -> void:
	var _p := Profiler.fn("MapRenderer.recolour_zones")
	if _mode_textures.has(5) and influence.repaint(settlements):
		_mode_textures[5].update(influence.image)

## Has the zone map been looked at yet?
func zones_painted() -> bool:
	return _mode_textures.has(5)

## New streets show up on the zoomed-out picture too.
func built(cells: PackedInt32Array) -> void:
	if cells.is_empty() or _overview_image == null:
		return
	var w := Config.COARSE_SIZE.x
	for i in cells:
		var p := Vector2i(i % w, i / w)
		_overview_image.set_pixelv(p, _overview_colour(_overview.tiles[i], p))
	overview_texture.update(_overview_image)

## The zoomed-out land picture.
func land_picture() -> Image:
	var _p := Profiler.fn("MapRenderer.land_picture")
	return _overview_image

## Zones have changed, so that picture must be drawn again.
func refresh_zones(zones: Influence) -> void:
	var _p := Profiler.fn("MapRenderer.refresh_zones")
	influence = zones
	_mode_textures.erase(5)
	_mode_textures.erase(8)
	if mode == 5 or mode == 8:
		set_mode(mode)

## Switches map mode and returns its picture.
func set_mode(new_mode: int) -> Texture2D:
	var _p := Profiler.fn("MapRenderer.set_mode")
	mode = new_mode
	if mode in PREDRAWN and not _mode_textures.has(mode):
		_guard.lock()
		var picture: Image = _made.get(mode)
		_guard.unlock()
		if picture == null:  # asked for before the background drawing got to it
			picture = _build_mode_image(mode)
		_mode_textures[mode] = ImageTexture.create_from_image(picture)
	if mode == 10:
		if territories == null:  # no game yet
			mode = 0
		elif _territory_drawing != territories.drawings:
			_territory_drawing = territories.drawings
			_mode_textures[10] = ImageTexture.create_from_image(territories.paint(_overview_image))
	if (mode in [LEAGUES, WAR, CULTURES]) and country.is_empty():
		country.resize(settlements.size())  # no game yet: all plain
	if not _mode_textures.has(mode):
		if mode in [LEAGUES, WAR, CULTURES]:
			_country_used[mode] = country.duplicate()
		_mode_textures[mode] = _build_mode_texture(mode)
	# Supply lines are drawn over the ordinary map, so nothing covers it.
	mode_layer.texture = _mode_textures[0 if mode == SUPPLY else mode]
	# Zone pictures are coarser, so they're stretched further.
	var cells := Influence.CELL if mode == 5 else (Territories.PIXEL if mode == 10 else 1)
	mode_layer.scale = Vector2(Config.TILE, Config.TILE) * Config.DETAIL * cells
	mode_layer.z_index = -1 if mode in [0, SUPPLY] else 1
	return _mode_textures[mode]

## Draws the zoomed-out land picture.
func _build_overview() -> void:
	var w := Config.COARSE_SIZE.x
	var parts := Parallel.rows(Config.COARSE_SIZE.y, func(first: int, end: int) -> PackedByteArray:
		var data := PackedByteArray()
		data.resize((end - first) * w * 3)
		var k := 0
		for y in range(first, end):
			for x in w:
				var c := _overview_colour(_overview.tiles[y * w + x], Vector2i(x, y))
				data[k] = c.r8
				data[k + 1] = c.g8
				data[k + 2] = c.b8
				k += 3
		return data)
	var bytes := PackedByteArray()
	for part in parts:
		bytes.append_array(part)
	_overview_image = Image.create_from_data(w, Config.COARSE_SIZE.y, false, Image.FORMAT_RGB8, bytes)

## Draws the fertility picture.
func _build_fertility() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 1.0])
	gradient.colors = PackedColorArray([Color("7a5236"), Color("d6b25e"), Color("8fbf4a"), Color("17662b")])
	var lookup := PackedColorArray()  # one for each hundredth, up to 2.0
	for i in 201:
		lookup.append(gradient.sample(clampf((i / 100.0 - 0.3) / 1.3, 0.0, 1.0)))
	var barren := Color("2a2d36")
	var sea := Color("14233b")
	var data := PackedByteArray()
	data.resize(_overview.tiles.size() * 3)
	for i in _overview.tiles.size():
		var value := _world.fertility[i]
		var c := lookup[value] if value > 0 else barren
		if _overview.tiles[i] <= TerrainData.SHALLOW_WATER:
			c = sea
		elif _overview.tiles[i] == TerrainData.RIVER or _overview.tiles[i] == TerrainData.LAKE:
			c = Color("2f6fc0")
		data[i * 3] = c.r8
		data[i * 3 + 1] = c.g8
		data[i * 3 + 2] = c.b8
	_fertility_image = Image.create_from_data(Config.COARSE_SIZE.x, Config.COARSE_SIZE.y, false, Image.FORMAT_RGB8, data)

## The colour of one coarse cell in the zoomed-out picture and minimap.
func _overview_colour(id: int, pos: Vector2i) -> Color:
	var colour := _terrains[id].colour
	var grain := 0.0
	match id:
		TerrainData.HILLS, TerrainData.ROCK, TerrainData.SNOW_PEAK, TerrainData.MOUNTAIN_PASTURE, TerrainData.CLIFF:
			return TileArt.shaded(colour, _shade_at(Vector2(pos)))
		TerrainData.WOODED_HILLS:  # shaded, with clumps of trees
			var clump := (TileArt.variant_at(pos) / float(TileArt.VARIANTS - 1) - 0.5) * 0.28
			var lit := TileArt.shaded(colour, _shade_at(Vector2(pos)))
			return lit.lightened(clump) if clump > 0.0 else lit.darkened(-clump)
		TerrainData.DEEP_WATER:  # darker the deeper it is
			var depth := clampf((0.3 - _world.elevation[pos.y * Config.COARSE_SIZE.x + pos.x]) / 0.3, 0.0, 1.0)
			return colour.lightened(0.08).lerp(colour.darkened(0.3), depth)
		TerrainData.BUILDING:  # rooftops and bare ground
			colour = Color("a9604c")
			grain = 0.16
		TerrainData.FARMLAND:  # a patchwork of fields
			return Color(TileArt.FIELDS[TileArt.variant_at(pos / 3) % TileArt.FIELDS.size()])
		TerrainData.DENSE_FOREST, TerrainData.RAINFOREST, TerrainData.TAIGA, TerrainData.SCRUB:
			grain = 0.14  # clumps of trees
		TerrainData.DESERT:  # rows of dunes
			var wave := sin((pos.x + pos.y * 2) * 0.55 + _detail_relief.get_noise_2d(pos.x, pos.y) * 6.0)
			grain = 0.05
			colour = colour.lightened(wave * 0.09) if wave > 0.0 else colour.darkened(-wave * 0.09)
		TerrainData.SAVANNA, TerrainData.PLAINS, TerrainData.GRASSLAND, TerrainData.TUNDRA, TerrainData.SWAMP, TerrainData.BOG_WATER, TerrainData.SALT_MARSH:
			grain = 0.08
		TerrainData.ICE, TerrainData.BEACH:
			grain = 0.04
	if grain > 0.0:
		var v := (TileArt.variant_at(pos) / float(TileArt.VARIANTS - 1) - 0.5) * grain * 2.0
		colour = colour.lightened(v) if v > 0.0 else colour.darkened(-v)
	return colour

## The 0 to 1 value a map mode shows for tile number i (-1 = blocked).
func _mode_value(which: int, i: int) -> float:
	match which:
		1: return _world.elevation[i]
		2: return _world.temperature[i]
		3: return _world.moisture[i]
	var terrain := _terrains[_overview.tiles[i]]
	return maxf(terrain.move_cost - 1.0, 0.0) / 7.0 if terrain.passable else -1.0

## The zones of influence picture, or the trade routes.
func _build_mode_texture(which: int) -> ImageTexture:
	var _p := Profiler.fn("MapRenderer._build_mode_texture")
	if which == SUPPLY:
		return _mode_textures[0]
	if which == 8:
		return ImageTexture.create_from_image(network.paint(_overview_image))
	if which == 9:
		return ImageTexture.create_from_image(_build_races())
	if which in [LEAGUES, WAR, CULTURES]:
		return ImageTexture.create_from_image(_build_country(country))
	if influence.image == null:
		influence.paint(settlements, _overview_image)
	else:
		influence.repaint(settlements)
	return ImageTexture.create_from_image(influence.image)

## Draws the picture for a map mode.
func _build_mode_image(which: int) -> Image:
	var _p := Profiler.fn("MapRenderer._build_mode_image")
	if which == 7:
		return _build_resources()
	var ramp: Array = RAMPS[which]
	var gradient := Gradient.new()
	var offsets := PackedFloat32Array()
	var colours := PackedColorArray()
	for i in ramp.size():
		offsets.append(float(i) / (ramp.size() - 1))
		colours.append(Color(ramp[i]))
	gradient.offsets = offsets
	gradient.colors = colours
	var lookup := PackedColorArray()  # 256 steps is plenty
	for i in 256:
		lookup.append(gradient.sample(i / 255.0))

	var data := PackedByteArray()
	data.resize(_overview.tiles.size() * 3)
	for i in _overview.tiles.size():
		var value := _mode_value(which, i)
		var c := Color.BLACK if value < 0.0 else lookup[clampi(int(value * 255.0), 0, 255)]
		# Darken the sea so coastlines stay readable.
		if which != 4 and _overview.tiles[i] <= TerrainData.SHALLOW_WATER:
			c = c.darkened(0.35)
		data[i * 3] = c.r8
		data[i * 3 + 1] = c.g8
		data[i * 3 + 2] = c.b8
	return Image.create_from_data(Config.COARSE_SIZE.x, Config.COARSE_SIZE.y, false, Image.FORMAT_RGB8, data)

## Each material in its own colour, over a dim grey picture of the land. Where
## several share the ground their colours are dotted together.
func _build_resources() -> Image:
	var deposits := _world.deposits
	var lookup := PackedColorArray()  # four shades for each kind: none, poor, good, rich
	for what: Array in Deposits.KINDS:
		var colour := Color(what[1])
		for grade in 4:
			lookup.append(colour.darkened([0.0, 0.4, 0.18, 0.0][grade]))
	var width := Config.COARSE_SIZE.x
	var data := PackedByteArray()
	data.resize(_overview.tiles.size() * 3)
	for i in _overview.tiles.size():
		var c: Color
		if deposits.veins[i] != 0:
			var here := deposits.kinds_of(i)
			# Blocks of 2 x 2 cells, so the dots still show when zoomed out.
			var what: int = here[((i % width) / 2 + (i / width) / 2) % here.size()]
			c = lookup[what * 4 + deposits.grade_of(i, what)]
		else:
			c = _plain_ground(i)
		data[i * 3] = c.r8
		data[i * 3 + 1] = c.g8
		data[i * 3 + 2] = c.b8
	return Image.create_from_data(width, Config.COARSE_SIZE.y, false, Image.FORMAT_RGB8, data)

## The colours _plain_ground can give.
const GROUNDS: Array[Color] = [Color("14233b"), Color("5a564e"), Color("7c7c80"), Color("3b3d40")]

## The dim grey picture of the land that coloured things are drawn over.
func _plain_ground(i: int) -> Color:
	var tile := _overview.tiles[i]
	if tile <= TerrainData.SHALLOW_WATER:
		return Color("14233b")
	if tile in [TerrainData.HILLS, TerrainData.ROCK, TerrainData.WOODED_HILLS,
			TerrainData.MOUNTAIN_PASTURE, TerrainData.CLIFF]:
		return Color("5a564e")
	return Color("7c7c80") if tile == TerrainData.SNOW_PEAK else Color("3b3d40")

## The country round each settlement in the colour of its people.
func _build_races() -> Image:
	var _p := Profiler.fn("MapRenderer._build_races")
	var colours := {}
	for race: Race in Races.all():
		colours[race.name] = race.colour
	var each := PackedColorArray()
	for s in settlements:
		each.append(colours.get(s.race, Color.WHITE))
	return _build_country(each)

## Takes a new set of colours for the leagues, war or cultures map. The picture is
## only drawn again if they differ from those it was drawn with.
func recolour_country(colours: PackedColorArray) -> Texture2D:
	var _p := Profiler.fn("MapRenderer.recolour_country")
	country = colours
	if _country_used.get(mode) != colours:
		_mode_textures.erase(mode)
	return set_mode(mode)

## A colour for the land round each settlement.
func _build_country(each: PackedColorArray) -> Image:
	var _p := Profiler.fn("MapRenderer._build_country")
	var places := settlements.map(func(s: Settlement) -> Array: return [s.pos, s.type]).hash()
	if places != _places:
		_places = places
		_share_out_country()
	var data := _ground_picture.duplicate()
	var mixed := PackedColorArray()  # a place's colour over each kind of ground
	mixed.resize(GROUNDS.size())
	for n in mini(each.size(), _owned.size()):
		if each[n].a <= 0.0:
			continue
		for kind in GROUNDS.size():
			mixed[kind] = GROUNDS[kind].lerp(Color(each[n], 1.0), 0.85)
		for i: int in _owned[n]:
			var c := mixed[_ground_kind[i]]
			data[i * 3] = c.r8
			data[i * 3 + 1] = c.g8
			data[i * 3 + 2] = c.b8
	return Image.create_from_data(Config.COARSE_SIZE.x, Config.COARSE_SIZE.y, false, Image.FORMAT_RGB8, data)

## Works out which cells take after which settlement: the nearest within reach.
## Only needed again when places appear or change size.
func _share_out_country() -> void:
	var _p := Profiler.fn("MapRenderer._share_out_country")
	var width := Config.COARSE_SIZE.x
	if _ground_picture.is_empty():
		_ground_picture.resize(_overview.tiles.size() * 3)
		_ground_kind.resize(_overview.tiles.size())
		for i in _overview.tiles.size():
			var c := _plain_ground(i)
			_ground_kind[i] = maxi(GROUNDS.find(c), 0)
			_ground_picture[i * 3] = c.r8
			_ground_picture[i * 3 + 1] = c.g8
			_ground_picture[i * 3 + 2] = c.b8
	var owner := PackedInt32Array()
	var far := PackedFloat32Array()
	owner.resize(_overview.tiles.size())
	owner.fill(-1)
	far.resize(_overview.tiles.size())
	far.fill(INF)
	for n in settlements.size():
		var s := settlements[n]
		var centre := s.pos / Config.DETAIL
		var reach: int = Config.RACE_MAP_REACH[s.type]
		for y in range(maxi(centre.y - reach, 0), mini(centre.y + reach + 1, Config.COARSE_SIZE.y)):
			for x in range(maxi(centre.x - reach, 0), mini(centre.x + reach + 1, width)):
				var i := y * width + x
				var gap := Vector2(x - centre.x, y - centre.y).length() / reach
				if gap <= 1.0 and gap < far[i] and _overview.tiles[i] > TerrainData.SHALLOW_WATER:
					far[i] = gap
					owner[i] = n
	_owned.clear()
	for n in settlements.size():
		_owned.append(PackedInt32Array())
	for i in owner.size():
		if owner[i] >= 0:
			_owned[owner[i]].append(i)
	_country_used.clear()

## Height at any point, blended between the coarse cells around it.
func _height_at(p: Vector2) -> float:
	var q := p.clamp(Vector2.ZERO, Vector2(Config.COARSE_SIZE) - Vector2(1.001, 1.001))
	var x := int(q.x)
	var y := int(q.y)
	var i := y * Config.COARSE_SIZE.x + x
	var top := lerpf(_world.elevation[i], _world.elevation[i + 1], q.x - x)
	var bottom := lerpf(_world.elevation[i + Config.COARSE_SIZE.x], _world.elevation[i + Config.COARSE_SIZE.x + 1], q.x - x)
	return lerpf(top, bottom, q.y - y) + _detail_relief.get_noise_2dv(p) * 0.012

## Sunlight from the north-west: slopes facing it are bright, the far side dark.
func _shade_at(p: Vector2) -> int:
	var rise := _height_at(p + Vector2.ONE) - _height_at(p - Vector2.ONE)
	return clampi(Config.SHADES / 2 + roundi(rise * Config.SHADE_STRENGTH), 0, Config.SHADES - 1)

## Draws only the chunks near the camera, a few per frame.
func update_chunks() -> void:
	var _p := Profiler.fn("MapRenderer.update_chunks")
	if _camera.zoom.x < Config.TILE_ZOOM:
		if not _chunks.is_empty():
			_layer.clear()
			_chunks.clear()
		return
	var view := _layer.get_viewport_rect().size / _camera.zoom.x
	var centre := _camera.get_screen_center_position()
	var last := (Config.MAP_SIZE - Vector2i.ONE) / Config.CHUNK
	var from := Vector2i((centre - view / 2.0) / (Config.TILE * Config.CHUNK)).clamp(Vector2i.ZERO, last)
	var to := Vector2i((centre + view / 2.0) / (Config.TILE * Config.CHUNK)).clamp(Vector2i.ZERO, last)

	var wanted := Rect2i(from, to - from + Vector2i.ONE)
	var keep := wanted.grow(2)
	for chunk in _chunks.keys():
		if not keep.has_point(chunk):
			_draw_chunk(chunk, false)
			_chunks.erase(chunk)

	var drawn := 0
	for cy in range(wanted.position.y, wanted.end.y):
		for cx in range(wanted.position.x, wanted.end.x):
			var chunk := Vector2i(cx, cy)
			if drawn < Config.CHUNKS_PER_FRAME and not _chunks.has(chunk):
				_draw_chunk(chunk, true)
				_chunks[chunk] = true
				drawn += 1

## Draws one block of tiles.
func _draw_chunk(chunk: Vector2i, show_tiles: bool) -> void:
	var _p := Profiler.fn("MapRenderer._draw_chunk")
	for y in range(chunk.y * Config.CHUNK, mini((chunk.y + 1) * Config.CHUNK, Config.MAP_SIZE.y)):
		for x in range(chunk.x * Config.CHUNK, mini((chunk.x + 1) * Config.CHUNK, Config.MAP_SIZE.x)):
			if show_tiles:
				_redraw_cell(Vector2i(x, y))
			else:
				_layer.erase_cell(Vector2i(x, y))

## Draws one tile with its shading.
func _redraw_cell(pos: Vector2i) -> void:
	var id := _map.get_terrain(pos)
	var row: int
	if TileArt.has_relief(id):
		row = _shade_at((Vector2(pos) + Vector2(0.5, 0.5)) / Config.DETAIL - Vector2(0.5, 0.5))
	elif id == TerrainData.FARMLAND:
		row = TileArt.variant_at(pos / 4)  # one crop across a whole field
	else:
		row = TileArt.variant_at(pos)
	_layer.set_cell(pos, 0, Vector2i(id, row))

## Redraws a tile that changed.
func on_cell_changed(pos: Vector2i) -> void:
	if _chunks.has(pos / Config.CHUNK):
		_redraw_cell(pos)
