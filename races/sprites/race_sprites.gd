class_name RaceSprites
extends RefCounted
### Builds character sprites for any race by stacking part images and swapping colours.
###
###   $Sprite2D.texture = RaceSprites.texture("Goblin", RaceSprites.random_code("Goblin"))
###
### A code such as "032141023401000" fully describes one character of a race: one
### character per trait. Shapes come first, then colours, then body (male or
### female) and the injuries: arm_injury, leg_injury and wounds. A code that stops
### before the body means a healthy man. Save the race and the code, not the image.

## The two body shapes.
enum Body { MALE, FEMALE }
## Which arm or weapon injury a figure has.
enum Arm { WHOLE, LOST_ARM, LOST_HAND, LOST_WEAPON_ARM }
enum Leg { WHOLE, LOST_RIGHT, LOST_LEFT, LOST_BOTH }  ## centaurs: foreleg, hind leg, both
## Injuries to the face and body.
enum Wound { NONE, LOST_EYE, SCARS, BANDAGES }

## Characters used to write sprite codes.
const _DIGITS := "0123456789abcdefghijklmnopqrstuvwxyz"

static var _races: Dictionary = {}     ## race key -> its data
static var _cells: Dictionary = {}     ## race key -> one PackedInt32Array of pixels per part
static var _textures: Dictionary = {}  ## "race:code" -> ImageTexture

## False for a race without sprites, such as one a player added.
static func has(race: String) -> bool:
	return not _load(race).is_empty()

## The race's traits in code order. Each has a "name" and its "options".
static func traits(race: String) -> Array:
	var data := _load(race)
	return [] if data.is_empty() else data["shapes"] + data["colours"] + data["states"]

## A random healthy man or woman. Injuries are never rolled: set them
## with with_trait() when they happen. Pass your own RandomNumberGenerator for repeatable results.
static func random_code(race: String, rng: RandomNumberGenerator = null) -> String:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var code := ""
	for t in traits(race):
		code += _DIGITS[rng.randi_range(0, int(t.get("roll", t["options"].size())) - 1)]
	return code

## The same seed (a character's id, say) always gives the same look.
static func code_from_seed(race: String, value: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(value)
	return random_code(race, rng)

## The same, for a character whose sex you already know.
static func code_for(race: String, value: int, female: bool) -> String:
	return with_trait(race, code_from_seed(race, value), "body", Body.FEMALE if female else Body.MALE)

## Changes one trait and keeps the rest:
##   with_trait("Human", code, "weapon", 1)                          # a sword
##   with_trait("Human", code, "leg_injury", RaceSprites.Leg.LOST_LEFT)
static func with_trait(race: String, code: String, trait_name: String, option: int) -> String:
	var all := traits(race)
	code = code.rpad(all.size(), "0")
	for i in all.size():
		if all[i]["name"] == trait_name:
			option = clampi(option, 0, all[i]["options"].size() - 1)
			return code.substr(0, i) + _DIGITS[option] + code.substr(i + 1)
	push_warning("%s sprites have no trait called %s" % [race, trait_name])
	return code

## The finished sprite, or null if the race has none. Each is built once, then reused.
static func texture(race: String, code: String, empty_handed := false) -> ImageTexture:
	if not has(race):
		return null
	var key := race.to_lower() + ":" + code + (":bare" if empty_handed else "")
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(image(race, code, empty_handed))
	return _textures[key]

## Forgets the built textures.
static func clear_cache() -> void:
	_textures.clear()

## "empty_handed" leaves the weapon out.
static func image(race: String, code: String, empty_handed := false) -> Image:
	var data := _load(race)
	if data.is_empty():
		return null
	var all := traits(race)
	var picks: Array[int] = []
	for i in all.size():
		var v := maxi(0, _DIGITS.find(code[i].to_lower())) if i < code.length() else 0
		picks.append(mini(v, all[i]["options"].size() - 1))

	var pick := {}
	for i in all.size():
		pick[all[i]["name"]] = [picks[i], all[i]["options"].size()]

	var swap := {}
	var colours: Array = data["colours"]
	for i in colours.size():
		var ramps: Dictionary = colours[i]["options"][pick[colours[i]["name"]][0]]["ramps"]
		for ramp in ramps:
			for step in ramps[ramp].size():
				swap[_pixel(data["base"][ramp][step])] = _pixel(ramps[ramp][step])

	var w := int(data["size"][0])
	var h := int(data["size"][1])
	var out := PackedInt32Array()
	out.resize(w * h)
	var cells := _load_cells(race.to_lower(), data)
	for layer in data["layers"]:
		if empty_handed and "weapon" in layer["depends"]:
			continue
		# "cells" lists a part number for every combination of the traits it depends on
		var at := 0
		for t: String in layer["depends"]:
			at = at * pick[t][1] + pick[t][0]
		var cell := int(layer["cells"][at])
		if cell < 0:
			continue
		var src: PackedInt32Array = cells[cell]
		for i in src.size():
			if src[i] != 0:
				out[i] = src[i]
	for i in out.size():
		if out[i] != 0:
			out[i] = swap.get(out[i], out[i])
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out.to_byte_array())

## The folder this script and the part sheets are in.
static func _folder() -> String:
	return (RaceSprites as Script).resource_path.get_base_dir()

## A race's sheet description, loaded once.
static func _load(race: String) -> Dictionary:
	var key := race.to_lower()
	if not _races.has(key):
		var path := "%s/%s/%s_data.json" % [_folder(), key, key]
		_races[key] = (load(path) as JSON).data if ResourceLoader.exists(path) else {}
	return _races[key]

## Cuts <race>_parts.png into its parts.
static func _load_cells(key: String, data: Dictionary) -> Array:
	if not _cells.has(key):
		var sheet := (load("%s/%s/%s_parts.png" % [_folder(), key, key]) as Texture2D).get_image()
		if sheet.is_compressed():
			sheet.decompress()
		sheet.convert(Image.FORMAT_RGBA8)
		var size := Vector2i(int(data["size"][0]), int(data["size"][1]))
		var columns := int(data["columns"])
		var parts := []
		for n in data["cell_names"].size():
			var part := sheet.get_region(Rect2i(Vector2i(n % columns, floori(n / float(columns))) * size, size))
			var px := part.get_data().to_int32_array()
			for i in px.size():
				if (px[i] >> 24) & 0xFF == 0:
					px[i] = 0  # ignore colour hidden under fully transparent pixels
			parts.append(px)
		_cells[key] = parts
	return _cells[key]

## A colour written as a single packed pixel value.
static func _pixel(hex: String) -> int:
	var c := Color.html(hex)
	return PackedByteArray([c.r8, c.g8, c.b8, 255]).decode_s32(0)
