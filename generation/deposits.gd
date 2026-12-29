class_name Deposits
extends RefCounted
## Raw materials in the ground, the woods and the water. Each coarse cell
## (1 hectare) can hold several, each with its own richness: wooded hills may
## give both timber and iron. Worked out from the natural land and the world's
## seed, so it needs no saving.

## Kinds of raw material; NONE means nothing there.
enum { NONE, TIMBER, FISH, SHELLFISH, GRAPES, STONE, MARBLE, IRON, COPPER, TIN, SILVER, GOLD,
	ROCK_SALT, SALT_PAN, BRINE, CLAY }

## name, map colour. In the order of the ids above.
## Salt came three ways in the Iron Age: dug as rock salt (Hallstatt); left by
## the sun in shallow pans on warm, dry, low shores; or boiled out of salt
## springs and, where summers are too weak, sea water (briquetage).
const KINDS := [
	["", "000000"], ["Timber", "2f6b37"], ["Fish", "55b4d8"], ["Shellfish", "2fe0c0"],
	["Grapes", "9b45d0"], ["Building stone", "b8b8b8"], ["Marble", "ff8fc8"], ["Iron", "c4452c"],
	["Copper", "f08a24"], ["Tin", "b6f25a"], ["Silver", "ffffff"], ["Gold", "ffd814"],
	["Rock salt", "d9c2a0"], ["Sea salt pans", "fff3b0"], ["Brine (boiled for salt)", "7d8cff"], ["Clay", "b5651d"],
]
## For each kind found in patches, on a Standard world: how many districts,
## patches in each, how far apart a district's patches lie, and patch radius
## (distances in coarse cells of 100 m).
const PATCHES := {
	FISH: [90, 1, 0, 18], SHELLFISH: [50, 1, 0, 9],
	STONE: [50, 1, 0, 11], GRAPES: [30, 3, 40, 12], IRON: [16, 2, 35, 12],
	COPPER: [6, 3, 45, 10], MARBLE: [4, 2, 30, 10], TIN: [3, 3, 40, 9],
	SILVER: [3, 2, 35, 9], GOLD: [4, 2, 50, 8],
	ROCK_SALT: [2, 2, 30, 8], SALT_PAN: [12, 1, 0, 7], BRINE: [7, 1, 0, 6],
	CLAY: [70, 1, 0, 12],  # last, so the others stay where they were
}
## Scarce enough that a map listing one of these means "only there".
const ONLY_WHERE_LISTED := [MARBLE, COPPER, TIN, SILVER, GOLD, ROCK_SALT, SALT_PAN]
## Names of the richness grades, by grade number.
const RICHNESS := ["", "poor", "good", "rich"]
const REACH := 50  ## coarse cells a settlement works around itself (5 km)
## What a map file may call each kind.
const FILE_NAMES := {"timber": TIMBER, "fish": FISH, "shellfish": SHELLFISH, "grapes": GRAPES,
	"stone": STONE, "marble": MARBLE, "iron": IRON, "copper": COPPER, "tin": TIN, "silver": SILVER,
	"gold": GOLD, "rock_salt": ROCK_SALT, "salt_pans": SALT_PAN, "brine": BRINE, "clay": CLAY}

## Size of the coarse map.
var size: Vector2i
## Two bits for each kind: 0 = none, 1 to 3 = how rich.
var veins := PackedInt32Array()
var _nearby := {}  ## cell -> what nearby() found there

## The world being surveyed.
var _world: WorldGenerator
## Its terrain, one byte per coarse cell.
var _tiles: PackedByteArray

## "tiles" is the natural land, before towns and fields.
func survey(world: WorldGenerator, tiles: PackedByteArray) -> void:
	size = world.size
	_world = world
	_tiles = tiles
	_nearby = {}
	var rng := RandomNumberGenerator.new()  # its own, so the world itself is unchanged
	rng.seed = hash([world.rng.seed, "deposits"])
	_woods_and_fresh_water(rng)
	# A map file places its historical sites itself. Scarce kinds it lists, and
	# any it rules out, aren't scattered by chance as well.
	var data: Dictionary = world.settings.get("custom", {})
	var sites: Array = data.get("deposits", [])
	var left_out: Array = data.get("no_random", []).duplicate()
	for site: Dictionary in sites:
		if FILE_NAMES[site.type] in ONLY_WHERE_LISTED:
			left_out.append(site.type)
	for what: int in PATCHES:
		if FILE_NAMES.find_key(what) not in left_out:
			_scatter(what, rng)
	for site: Dictionary in sites:
		_place(data, site, rng)
	_world = null
	_tiles = PackedByteArray()

## Woods that have been cleared for fields and houses give no timber.
func clear_felled(tiles: PackedByteArray) -> void:
	_nearby = {}
	for i in veins.size():
		if tiles[i] == TerrainData.FARMLAND or tiles[i] == TerrainData.BUILDING:
			veins[i] = veins[i] & ~(3 << _shift(TIMBER))

## Bit position of a material's grade within a cell's value.
static func _shift(what: int) -> int:
	return (what - 1) * 2

## How rich cell number i is in a kind: 0 if it has none.
func grade_of(i: int, what: int) -> int:
	return (veins[i] >> _shift(what)) & 3

## Puts back a survey made earlier.
func restore(world: WorldGenerator, tiles: PackedByteArray, found: PackedInt32Array) -> void:
	_world = world
	_tiles = tiles
	size = world.size
	veins = found
	_nearby = {}

## Records a material at a cell with the given grade.
func _put(i: int, what: int, grade: int) -> void:
	veins[i] = (veins[i] & ~(3 << _shift(what))) | (grade << _shift(what))

## Every kind on cell number i.
func kinds_of(i: int) -> Array[int]:
	var found: Array[int] = []
	var bits := veins[i]
	var what := 1
	while bits != 0:
		if bits & 3:
			found.append(what)
		bits >>= 2
		what += 1
	return found

## "Timber (good), Iron (rich)", or "" where there is nothing.
func describe(cell: Vector2i) -> String:
	var i := cell.y * size.x + cell.x
	return ", ".join(PackedStringArray(kinds_of(i).map(func(what: int) -> String:
		return "%s (%s)" % [KINDS[what][0], RICHNESS[grade_of(i, what)]])))

## What can be worked from a place: kind -> [hectares, best richness].
func nearby(cell: Vector2i, reach := REACH) -> Dictionary:
	var key := Vector3i(cell.x, cell.y, reach)
	if _nearby.has(key):
		return _nearby[key]
	var found := {}
	for y in range(maxi(cell.y - reach, 0), mini(cell.y + reach + 1, size.y)):
		var half := int(sqrt(maxf(reach * reach - (y - cell.y) * (y - cell.y), 0.0)))
		for x in range(maxi(cell.x - half, 0), mini(cell.x + half + 1, size.x)):
			var bits := veins[y * size.x + x]
			var what := 1
			while bits != 0:
				var grade := bits & 3
				if grade:
					if not found.has(what):
						found[what] = [0, 0]
					found[what][0] += 1
					found[what][1] = maxi(found[what][1], grade)
				bits >>= 2
				what += 1
	_nearby[key] = found
	return found

## Places timber in woods and fish in fresh water.
func _woods_and_fresh_water(rng: RandomNumberGenerator) -> void:
	var patchy := FastNoiseLite.new()  # better and worse stands
	patchy.seed = rng.randi()
	patchy.frequency = 0.02
	var tiles := _tiles
	var width := size.x
	var parts := Parallel.rows(size.y, func(first: int, end: int) -> Array:
		var found := PackedInt32Array()
		found.resize((end - first) * width)
		for y in range(first, end):
			for x in width:
				var ground := tiles[y * width + x]
				var here := NONE
				if ground == TerrainData.DENSE_FOREST or ground == TerrainData.RAINFOREST or ground == TerrainData.TAIGA \
						or ground == TerrainData.WOODED_HILLS:
					here = TIMBER
				elif ground == TerrainData.RIVER or ground == TerrainData.LAKE:
					here = FISH
				if here != NONE:
					found[(y - first) * width + x] = clampi(2 + roundi(patchy.get_noise_2d(x, y) * 2.0), 1, 3) << _shift(here)
		return found)
	veins = PackedInt32Array()
	for part in parts:
		veins.append_array(part)

## One site from a map file. History outranks the terrain: it needs only to be
## on land (or in water, for fishing), and sits alongside whatever is there.
func _place(data: Dictionary, site: Dictionary, rng: RandomNumberGenerator) -> void:
	var what: int = FILE_NAMES[site.type]
	var grade := RICHNESS.find(site.get("richness", "good"))
	var centre := Vector2i(CustomMap.to_cell(data, site.at, size)).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	var radius := maxi(roundi(site.get("radius_km", 1.0) * CustomMap.cells_per_km(data, size)), 5)
	var wet := what == FISH or what == SHELLFISH
	for widen: int in [0, 15, 40]:  # a rough position may fall just offshore
		var reach := radius + widen
		var made := 0
		for y in range(maxi(centre.y - reach, 0), mini(centre.y + reach + 1, size.y)):
			for x in range(maxi(centre.x - reach, 0), mini(centre.x + reach + 1, size.x)):
				if Vector2(Vector2i(x, y) - centre).length() > reach * rng.randf_range(0.7, 1.15):
					continue
				var i := y * size.x + x
				var ground := _tiles[i]
				var water := ground <= TerrainData.SHALLOW_WATER or ground == TerrainData.RIVER or ground == TerrainData.LAKE
				if water != wet:
					continue
				_put(i, what, grade)
				made += 1
		if made >= 6:
			return

## Scatters districts of one material over ground that suits it.
func _scatter(what: int, rng: RandomNumberGenerator) -> void:
	var rule: Array = PATCHES[what]
	var taken: Array[Vector2i] = []  # where districts already are
	var wanted := Config.scaled(rule[0])
	if Config.realism and what in [COPPER, TIN, SILVER, GOLD, MARBLE]:
		wanted = maxi(roundi(wanted * Config.REALISM_METAL_SHARE), 1)
	for attempt in 60000:
		if taken.size() >= wanted:
			break
		var centre := Vector2i(rng.randi() % size.x, rng.randi() % size.y)
		if not _suits(what, centre):
			continue
		if taken.any(func(p: Vector2i) -> bool: return Vector2(p - centre).length() < rule[3] * 5):
			continue
		taken.append(centre)
		var grade := 1 if rng.randf() < 0.45 else (2 if rng.randf() < 0.7 else 3)
		_patch(what, centre, rule[3], grade, rng)
		var made := 1
		for again in 200:  # the rest of the district, close by
			if made >= rule[1]:
				break
			var near := centre + Vector2i(rng.randi_range(-rule[2], rule[2]), rng.randi_range(-rule[2], rule[2]))
			if near.x < 0 or near.y < 0 or near.x >= size.x or near.y >= size.y or not _suits(what, near):
				continue
			_patch(what, near, rule[3], grade, rng)
			made += 1

## Marks one ragged patch of a material round a centre.
func _patch(what: int, centre: Vector2i, radius: int, grade: int, rng: RandomNumberGenerator) -> void:
	var reach := radius * rng.randf_range(0.7, 1.3)
	var edge := int(reach * 1.5) + 1
	for y in range(maxi(centre.y - edge, 0), mini(centre.y + edge + 1, size.y)):
		for x in range(maxi(centre.x - edge, 0), mini(centre.x + edge + 1, size.x)):
			# A ragged outline rather than a circle.
			if Vector2(Vector2i(x, y) - centre).length() > reach * rng.randf_range(0.6, 1.3):
				continue
			var i := y * size.x + x
			if not _suits(what, Vector2i(x, y)):
				continue
			_put(i, what, maxi(grade, grade_of(i, what)))

## Can this kind be found on this cell?
func _suits(what: int, cell: Vector2i) -> bool:
	var i := cell.y * size.x + cell.x
	var ground := _tiles[i]
	var upland := ground == TerrainData.HILLS or ground == TerrainData.ROCK \
		or ground == TerrainData.WOODED_HILLS or ground == TerrainData.MOUNTAIN_PASTURE
	match what:
		FISH:  # coastal fishing grounds, within a short row of land
			return ground <= TerrainData.SHALLOW_WATER and _by_land(cell, 16)
		SHELLFISH:  # warm enough shallows close to land
			return ground <= TerrainData.SHALLOW_WATER and _world.temperature[i] > 0.35 and _by_land(cell, 4)
		GRAPES:  # sunny slopes, neither parched nor sodden
			return (ground == TerrainData.HILLS or ground == TerrainData.SCRUB) and _world.temperature[i] > 0.42 and _world.temperature[i] < 0.85 \
				and _world.moisture[i] > 0.22 and _world.moisture[i] < 0.7
		SALT_PAN:  # flat, warm, dry ground that the sea can be let onto
			return _low_shore(cell) and _world.temperature[i] > 0.45 and _world.moisture[i] < 0.68
		BRINE:  # cool shores to boil sea water on, or springs inland
			if _world.temperature[i] <= 0.55 and _low_shore(cell):
				return true
			return ground > TerrainData.BEACH and ground != TerrainData.RIVER and ground != TerrainData.LAKE \
				and _world.elevation[i] > 0.36 and _world.elevation[i] < 0.52
		GOLD:  # veins in the uplands, or washed down into a stream
			return upland or (ground == TerrainData.RIVER and _world.elevation[i] > 0.48)
	return upland

## Whether a cell is low shoreline, where salt can be panned.
func _low_shore(cell: Vector2i) -> bool:
	var i := cell.y * size.x + cell.x
	var ground := _tiles[i]
	if ground <= TerrainData.SHALLOW_WATER or ground == TerrainData.RIVER or ground == TerrainData.LAKE \
			or _world.elevation[i] > 0.37:
		return false
	for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var p := (cell + step * 6).clamp(Vector2i.ZERO, size - Vector2i.ONE)
		if _tiles[p.y * size.x + p.x] <= TerrainData.SHALLOW_WATER:
			return true
	return false

## Whether there is land within reach of a cell along the compass points.
func _by_land(cell: Vector2i, reach: int) -> bool:
	for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var p := (cell + step * reach).clamp(Vector2i.ZERO, size - Vector2i.ONE)
		if _tiles[p.y * size.x + p.x] > TerrainData.SHALLOW_WATER:
			return true
	return false
