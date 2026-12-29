class_name MapReport
extends RefCounted
## Figures describing a finished world, for the log and the generation test.

## Counts terrain, settlements and people in a world.
static func figures(game: TerrainGame) -> Dictionary:
	var tiles := game.overview.tiles
	var count := PackedInt32Array()
	count.resize(TerrainData.TERRAIN_DATA.size())
	for id in tiles:
		count[id] += 1
	var sea := count[TerrainData.DEEP_WATER] + count[TerrainData.SHALLOW_WATER]
	var land := maxi(tiles.size() - sea, 1)
	var share := func(ids: Array) -> float:
		var total := 0
		for id: int in ids:
			total += count[id]
		return 100.0 * total / land
	var types := PackedInt32Array()
	types.resize(Config.SETTLEMENT_TYPES.size())
	var people := 0
	var hungry := 0
	var islands := {}
	var races := {}
	for s in game.towns():
		types[s.type] += 1
		people += s.population
		islands[s.island] = true
		for pop in s.pops:
			races[pop.race] = races.get(pop.race, 0) + pop.number
		if s.hunger > 0.01:
			hungry += 1
	var found := PackedInt32Array()
	found.resize(Deposits.KINDS.size())
	var mixed := 0
	for i in game.world.deposits.veins.size():
		var here := game.world.deposits.kinds_of(i)
		for kind in here:
			found[kind] += 1
		if here.size() > 1:
			mixed += 1
	var missing := PackedStringArray()
	for kind in range(1, Deposits.KINDS.size()):
		if found[kind] == 0:
			missing.append(Deposits.KINDS[kind][0])
	return {
		"land": 100.0 * land / tiles.size(),
		"mountain": share.call([TerrainData.ROCK, TerrainData.SNOW_PEAK, TerrainData.MOUNTAIN_PASTURE]),
		"hills": share.call([TerrainData.HILLS, TerrainData.WOODED_HILLS]),
		"forest": share.call([TerrainData.DENSE_FOREST, TerrainData.TAIGA, TerrainData.RAINFOREST]),
		"open": share.call([TerrainData.PLAINS, TerrainData.GRASSLAND, TerrainData.SAVANNA,
			TerrainData.SCRUB, TerrainData.FARMLAND]),
		"farmed": share.call([TerrainData.FARMLAND]),
		"desert": share.call([TerrainData.DESERT]),
		"cold": share.call([TerrainData.TUNDRA, TerrainData.ICE]),
		"wet": share.call([TerrainData.SWAMP, TerrainData.BOG_WATER, TerrainData.SALT_MARSH]),
		"river": share.call([TerrainData.RIVER]),
		"lake": share.call([TerrainData.LAKE]),
		"settlements": game.settlements.size(), "types": types, "people": people,
		"islands": islands.size(), "races": races, "hungry": hungry, "missing": missing, "mixed": mixed,
	}

## The figures as lines of text.
static func lines(game: TerrainGame) -> PackedStringArray:
	var f := figures(game)
	var named := PackedStringArray()
	for i in range(f.types.size() - 1, -1, -1):
		if f.types[i] > 0:
			named.append("%d %s" % [f.types[i], Config.SETTLEMENT_TYPES[i][0]])
	return PackedStringArray([
		"Land %.0f%% of the map. Of the land: mountain %.0f%%, hills %.0f%%, forest %.0f%%, open %.0f%% (farmed %.0f%%)" % [
			f.land, f.mountain, f.hills, f.forest, f.open, f.farmed],
		"desert %.1f%%, tundra and ice %.1f%%, marsh %.1f%%, rivers %.1f%%, lakes %.1f%%" % [
			f.desert, f.cold, f.wet, f.river, f.lake],
		"%d settlements on %d islands, %s people: %s" % [
			f.settlements, f.islands, Settlement.commas(f.people), ", ".join(named)],
		"Races: " + ", ".join(PackedStringArray(f.races.keys().map(func(r: String) -> String:
			return "%s %s" % [r, Settlement.commas(f.races[r])]))),
		"Raw materials not found anywhere: " + (", ".join(f.missing) if not f.missing.is_empty() else "none"),
	])
