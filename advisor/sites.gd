class_name Sites
extends RefCounted
## Finds places worth a colony: empty stretches of coast with shelter for ships,
## good ground and something to dig or catch. The game does the looking, so an
## advisor only has to choose.

const REACH := 500     ## coarse cells (50 km) from the mother city
const STEP := 6        ## how finely the coast is searched
const CLEAR := 30      ## no settlement nearer than this
const APART := 80      ## between one suggestion and the next
## How many colony sites to offer.
const WANTED := 5

## The best stretches of empty coast for a colony from this city.
static func harbours(game: TerrainGame, city: Settlement) -> Array:
	var tiles := game.overview.tiles
	var size := Config.COARSE_SIZE
	var home := city.pos / Config.DETAIL
	var around: Array[Vector2] = []
	for k in 16:
		around.append(Vector2.from_angle(TAU * k / 16.0))
	var found: Array = []  # [score, cell, harbour, fertility]
	for y in range(maxi(home.y - REACH, STEP), mini(home.y + REACH, size.y - STEP), STEP):
		for x in range(maxi(home.x - REACH, STEP), mini(home.x + REACH, size.x - STEP), STEP):
			var ground := tiles[y * size.x + x]
			if ground not in SettlementBuilder.BUILDABLE:
				continue
			var near := _water(tiles, size, Vector2(x, y), around, 6.0)
			if near == 0:
				continue  # not on the shore
			# Water close by for the ships, land further out to break the waves.
			var shelter := 16 - _water(tiles, size, Vector2(x, y), around, 30.0)
			var harbour := 1.0 - absf(shelter - 10) / 10.0 if near <= 10 else 0.0
			var rich := game.world.fertility[y * size.x + x] / 100.0
			found.append([harbour * 2.0 + rich, Vector2i(x, y), harbour, rich])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])

	var places: Array[Vector2i] = []
	for s in game.towns():
		places.append(s.pos / Config.DETAIL)
	var chosen: Array = []
	for entry: Array in found:
		if chosen.size() >= WANTED:
			break
		var cell: Vector2i = entry[1]
		if places.any(func(p: Vector2i) -> bool: return Vector2(p - cell).length() < CLEAR):
			continue
		if chosen.any(func(c: Dictionary) -> bool: return Vector2(c.cell - cell).length() < APART):
			continue
		var water := game.sea_lanes.nearest_water(cell * Config.DETAIL)
		if water.x < 0:
			continue  # no sea route from here: a lake shore
		var nearest: Settlement = null
		for s in game.towns():
			if nearest == null or Vector2(s.pos / Config.DETAIL - cell).length_squared() \
					< Vector2(nearest.pos / Config.DETAIL - cell).length_squared():
				nearest = s
		chosen.append({"cell": cell, "harbour": entry[2], "fertility": entry[3], "nearest": nearest})
	return chosen

## How many of the sixteen points this far out are sea.
static func _water(tiles: PackedByteArray, size: Vector2i, at: Vector2, around: Array[Vector2], out: float) -> int:
	var wet := 0
	for way in around:
		var p := Vector2i(at + way * out).clamp(Vector2i.ZERO, size - Vector2i.ONE)
		if tiles[p.y * size.x + p.x] <= TerrainData.SHALLOW_WATER:
			wet += 1
	return wet
