class_name Races
extends RefCounted
## Every race the game knows. The built-in ones are in res://races and players
## add their own to user://races. A player's file replaces a built-in race of
## the same name.

## Folder of the races that come with the game.
const BUILT_IN := "res://races"
## Folder for players' own races.
const CUSTOM := "user://races"
const UNITS := {"Olive oil": "L", "Wine": "L"}  ## everything else is in kg
## Keys a race file may use.
const _KEYS := ["name", "plural", "description", "nature", "sexes", "life", "movement_speed", "diet",
	"goods", "skills", "slave_share", "cavalry", "military_dimorphism", "spawn", "relations", "names", "portraits", "colour"]

static var problems := PackedStringArray()  ## what was wrong with race files
## Races by name, once loaded.
static var _all := {}

## Every race.
static func all() -> Array:
	_load()
	return _all.values()

## Whether there is a race of this name.
static func has(name: String) -> bool:
	_load()
	return _all.has(name)

## An unknown name (a removed custom race, say) behaves like a human.
static func named(name: String) -> Race:
	_load()
	return _all.get(name, _all["Human"])

## The unit a diet item is measured in.
static func unit(item: String) -> String:
	return UNITS.get(item, "kg")

## Reads the race files again.
static func reload() -> void:
	_all = {}
	_load()

## Reads the race files the first time they are needed.
static func _load() -> void:
	if not _all.is_empty():
		return
	problems = PackedStringArray()
	_all["Human"] = Race.new()  # there even if every file is missing
	DirAccess.make_dir_recursive_absolute(CUSTOM)
	for folder in [BUILT_IN, CUSTOM]:
		var files := Array(DirAccess.get_files_at(folder))
		files.sort()
		for file: String in files:
			if file.ends_with(".json"):
				add_file(folder.path_join(file))

## Reads one race file. Returns false, and notes why, if it can't be used.
static func add_file(path: String) -> bool:
	_load()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return _reject(path, "line %d: %s" % [json.get_error_line() + 1, json.get_error_message()])
	if not json.data is Dictionary:
		return _reject(path, "the file must hold one { } block")
	var wrong := PackedStringArray()
	var race := _build(json.data, wrong)
	if not wrong.is_empty():
		return _reject(path, "; ".join(wrong))
	race.folder = path.get_base_dir()
	for key: String in json.data:
		if not key in _KEYS:  # most likely a spelling mistake
			_note(path, 'ignored "%s", which is not a setting' % key)
	_all[race.name] = race
	return true

## Records why a file was not loaded; returns false.
static func _reject(path: String, why: String) -> bool:
	_note(path, "not loaded: " + why)
	return false

## Logs a problem with a race file.
static func _note(path: String, what: String) -> void:
	var line := "Race file %s: %s" % [path.get_file(), what]
	problems.append(line)
	GameLog.write("WARNING", line)

## A number from a race file, noting it if it is out of range.
static func _number(from: Dictionary, key: String, usual: float, low: float, high: float,
		wrong: PackedStringArray) -> float:
	var value: Variant = from.get(key, usual)
	if not (value is float or value is int) or value < low or value > high:
		wrong.append('"%s" must be a number from %s to %s' % [key, low, high])
		return usual
	return value

## A list from a race file, noting it if it isn't one.
static func _list(from: Dictionary, key: String, wrong: PackedStringArray) -> Array:
	var value: Variant = from.get(key, [])
	if value is Array:
		return value
	wrong.append('"%s" must be a [ ] list' % key)
	return []

## A block from a race file, noting it if it isn't one.
static func _block(from: Dictionary, key: String, wrong: PackedStringArray) -> Dictionary:
	var value: Variant = from.get(key, {})
	if value is Dictionary:
		return value
	wrong.append('"%s" must be a { } block' % key)
	return {}

## Makes a Race from a file's contents.
static func _build(data: Dictionary, wrong: PackedStringArray) -> Race:
	var race := Race.new()
	var name: Variant = data.get("name", "")
	if not name is String or name.strip_edges() == "":
		wrong.append('it needs a "name"')
		return race
	race.name = name
	race.plural = str(data.get("plural", name + "s"))
	race.description = str(data.get("description", ""))
	race.colour = Color.from_string(str(data.get("colour", "")), race.colour)

	var nature := _block(data, "nature", wrong)
	race.kind = str(nature.get("kind", "independent"))
	if not race.kind in Race.KINDS:
		wrong.append('nature "kind" must be one of ' + ", ".join(PackedStringArray(Race.KINDS)))
	race.nature = str(nature.get("description", ""))
	race.needs_other_race = bool(nature.get("needs_other_race_to_breed", false))
	race.rises_into = str(nature.get("rises_into", ""))

	race.sexes = data.get("sexes", race.sexes) if data.get("sexes", race.sexes) is Array else []
	if race.sexes.is_empty() or race.sexes.any(func(s: Variant) -> bool: return not s in ["male", "female"]):
		wrong.append('"sexes" must list "male", "female" or both')

	var life := _block(data, "life", wrong)
	race.lifespan = _number(life, "lifespan", race.lifespan, 10, 1000, wrong)
	race.adult_age = int(_number(life, "adult_age", race.adult_age, 3, 200, wrong))
	race.births_per_1000 = _number(life, "births_per_1000", race.births_per_1000, 0, 200, wrong)
	race.movement_speed = _number(data, "movement_speed", 1.0, 0.2, 5.0, wrong)

	race.military_dimorphism = _number(data, "military_dimorphism", 0.0, 0.0, 100.0, wrong)
	race.cavalry = str(data.get("cavalry", "normal"))
	if not race.cavalry in ["normal", "always", "never"]:
		wrong.append('"cavalry" must be "normal", "always" or "never"')
	race.slave_share = _list(data, "slave_share", wrong)
	if not race.slave_share.is_empty() and (race.slave_share.size() != 2
			or race.slave_share.any(func(v: Variant) -> bool: return not v is float or v < 0.0 or v > 0.8)
			or race.slave_share[0] > race.slave_share[1]):
		wrong.append('"slave_share" must be [least, most], both from 0 to 0.8')
		race.slave_share = []

	if data.has("diet"):
		var diet := _block(data, "diet", wrong)
		race.diet = {}
		for item: String in diet:
			race.diet[item] = _number(diet, item, 0.0, 0.0, 100.0, wrong)
		if race.food_kg() <= 0.0:
			wrong.append('"diet" must include some food (wine alone won\'t do)')
	race.goods = _list(data, "goods", wrong)
	if race.goods.any(func(g: Variant) -> bool: return not (g is Dictionary and g.has("name"))):
		wrong.append('each of the "goods" needs a "name"')
		race.goods = []
	var skills := _block(data, "skills", wrong)
	for skill in Race.SKILLS:
		race.skills[skill] = _number(skills, skill, 1.0, 0.0, 5.0, wrong)

	var spawn := _block(data, "spawn", wrong)
	race.homeland = _list(spawn, "homeland", wrong)
	if race.homeland.any(func(t: Variant) -> bool: return not t in Race.TERRAINS):
		wrong.append('"homeland" may hold ' + ", ".join(PackedStringArray(Race.TERRAINS)))
	race.share_of_world = _number(spawn, "share_of_world", 0.0, 0.0, 1.0, wrong)
	race.merchants = _number(spawn, "merchants", 1.0, 0.0, 10.0, wrong)
	race.slaves = _number(spawn, "slaves", 1.0, 0.0, 10.0, wrong)
	race.enclave_chance = _number(spawn, "enclave_chance", 0.0, 0.0, 1.0, wrong)
	race.enclave_share = _number(spawn, "enclave_share", 0.0, 0.0, 0.1, wrong)

	race.relations = _block(data, "relations", wrong)
	var names := _block(data, "names", wrong)
	race.male_names = _list(names, "male", wrong)
	race.female_names = _list(names, "female", wrong)
	race.houses = _list(names, "houses", wrong)
	race.portraits = _block(data, "portraits", wrong)
	return race
