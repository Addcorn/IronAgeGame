class_name Fertility
extends RefCounted
## How good each coarse cell (1 hectare) is for farming, judged on the natural
## land before any town or field is laid on it. 1.0 is average farmland, 0 grows
## nothing. Stored as hundredths in a byte, so 0 to 2.0.

## What each kind of ground is worth before weather and water are counted.
const GROUND := {
	TerrainData.GRASSLAND: 1.1, TerrainData.PLAINS: 1.05, TerrainData.SAVANNA: 0.85,
	TerrainData.DENSE_FOREST: 0.95, TerrainData.RAINFOREST: 0.8, TerrainData.HILLS: 0.65,
	TerrainData.TAIGA: 0.6, TerrainData.SWAMP: 0.5, TerrainData.BEACH: 0.4,
	TerrainData.TUNDRA: 0.4, TerrainData.WOODED_HILLS: 0.65, TerrainData.SCRUB: 0.7,
	TerrainData.MOUNTAIN_PASTURE: 0.5, TerrainData.SALT_MARSH: 0.35, TerrainData.CLIFF: 0.15,
	TerrainData.DESERT: 0.25, TerrainData.ROCK: 0.1,
}

## Fertility of every coarse cell, in hundredths.
static func survey(world: WorldGenerator, tiles: PackedByteArray) -> PackedByteArray:
	var size := world.size
	var w := size.x
	# Steps from fresh water, out to the edge of the flood plain.
	var away := PackedByteArray()
	away.resize(tiles.size())
	away.fill(255)
	var edge := PackedInt32Array()
	for i in tiles.size():
		if world.water[i] != 0:
			away[i] = 0
			edge.append(i)
	for step in range(1, Config.FLOOD_PLAIN_CELLS + 1):
		var next := PackedInt32Array()
		for i in edge:
			var x := i % w
			for n in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if n >= 0 and n < away.size() and away[n] == 255:
					away[n] = step
					next.append(n)
		edge = next

	var soil := FastNoiseLite.new()  # richer and poorer patches
	soil.seed = hash([world.rng.seed, "soil"])
	soil.frequency = 0.025
	var elevation := world.elevation
	var temperature := world.temperature
	var moisture := world.moisture
	var parts := Parallel.rows(size.y, func(first: int, end: int) -> PackedByteArray:
		var out := PackedByteArray()
		out.resize((end - first) * w)
		for y in range(first, end):
			for x in w:
				var i := y * w + x
				var ground := tiles[i]
				if not GROUND.has(ground):
					continue
				var warmth := clampf(1.15 - absf(temperature[i] - 0.6) * 0.8, 0.7, 1.15)
				var rain := clampf(0.75 + moisture[i] * 0.55, 0.75, 1.15)
				var height := 1.0 - clampf(elevation[i] - 0.55, 0.0, 0.25)
				var value: float = GROUND[ground] * warmth * rain * height
				if away[i] != 255:  # silt and irrigation, mostly on low ground
					var near := 1.0 - float(away[i]) / (Config.FLOOD_PLAIN_CELLS + 1)
					var bonus := Config.FLOOD_PLAIN_BONUS * near * (1.0 if elevation[i] < 0.55 else 0.4)
					if ground == TerrainData.DESERT:
						bonus *= 1.8  # water is everything here
					value += bonus
				value *= 1.0 + soil.get_noise_2d(x, y) * 0.3
				out[(y - first) * w + x] = clampi(roundi(value * 100.0), 1, 200)
		return out)
	var result := PackedByteArray()
	for part in parts:
		result.append_array(part)
	return result

## A word for a fertility value.
static func describe(value: float) -> String:
	if value >= 1.25: return "rich"
	if value >= 1.0: return "good"
	if value >= 0.75: return "fair"
	return "poor"
