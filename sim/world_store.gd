class_name WorldStore
extends RefCounted
## Keeps a copy of each world as it was first made, beside the saves. Loading a
## save reads that copy instead of building the world again, so a later change
## to the map generator can't spoil it.

## Settlement fields that are rebuilt rather than stored.
const _SKIP := ["pops", "absorbed_by", "overlord", "parent", "holder", "suzerain"]
## Fields of the generated world worth keeping.
const _WORLD := ["elevation", "temperature", "moisture", "water", "river_barrier", "navigable", "hills", "fertility"]

## Packs a freshly built world into a compressed block. "ground" is the coarse
## map before the towns were painted on it.
static func capture(game: TerrainGame, ground: PackedByteArray, under: Dictionary) -> PackedByteArray:
	var places := []
	for s: Settlement in game.settlements:
		var fields := {}
		for property: Dictionary in s.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not property.name in _SKIP:
				var value: Variant = s.get(property.name)
				fields[property.name] = value.duplicate(true) if value is Dictionary or value is Array else value
		var links := {}
		for link: String in ["overlord", "parent", "holder", "suzerain"]:
			links[link] = game.settlements.find(s.get(link))
		var pops := []
		for p: Pop in s.pops:
			pops.append([p.social_class, p.culture, p.race, p.religion, p.number, p.satisfaction, p.origin])
		places.append({"fields": fields, "links": links, "pops": pops})
	var data := {"tiles": game.map.tiles, "ground": ground, "under": under, "islands": game._islands,
		"settings": game.world.settings, "veins": game.world.deposits.veins, "places": places}
	for key: String in _WORLD:
		data[key] = game.world.get(key)
	var raw := var_to_bytes(data)
	var block := PackedByteArray()
	block.resize(8)
	block.encode_u64(0, raw.size())
	block.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return block

## The name a world is filed under, from what is in it.
static func key_of(block: PackedByteArray) -> String:
	return "%d-%x" % [block.size(), hash(block)]

## Where a world is kept.
static func file_of(key: String) -> String:
	return SaveGame.folder.path_join("worlds").path_join(key + ".world")

## Writes a world to disk if it isn't there already. Returns its name, or "".
static func keep(block: PackedByteArray) -> String:
	if block.is_empty():
		return ""
	var key := key_of(block)
	var path := file_of(key)
	if not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return ""
		file.store_buffer(block)
	return key

## A kept world as a block, or empty if there is none by that name.
static func fetch(key: String) -> PackedByteArray:
	if key == "" or not FileAccess.file_exists(file_of(key)):
		return PackedByteArray()
	return FileAccess.get_file_as_bytes(file_of(key))

## Fills the game's maps and settlements from a block. Returns the unpacked data,
## or an empty dictionary if the block is damaged.
static func unpack(game: TerrainGame, block: PackedByteArray) -> Dictionary:
	if block.size() < 9:
		return {}
	var data: Variant = bytes_to_var(block.slice(8).decompress(block.decode_u64(0), FileAccess.COMPRESSION_ZSTD))
	if not data is Dictionary or data.tiles.size() != game.map.tiles.size():
		return {}
	game.map.tiles = data.tiles
	game.overview.tiles = data.ground.duplicate()
	for key: String in _WORLD:
		game.world.set(key, data[key])
	game.world.settings = data.settings
	game.world.deposits.restore(game.world, data.ground.duplicate(), data.veins)
	game._islands = data.islands
	var list: Array[Settlement] = []
	for place: Dictionary in data.places:
		var s := Settlement.new()
		for name: String in place.fields:
			var value: Variant = place.fields[name]
			var current: Variant = s.get(name)
			if current is Array:
				current.assign(value)  # keeps the list's type
			else:
				s.set(name, value)
		for p: Array in place.pops:
			s.pops.append(Pop.new(int(p[0]) as Pop.SocialClass, p[1], p[2], p[3], int(p[4]), p[5], p[6]))
		list.append(s)
	for n in list.size():
		for link: String in data.places[n].links:
			var to: int = data.places[n].links[link]
			list[n].set(link, null if to < 0 else list[to])
	game.settlements = list
	return data
