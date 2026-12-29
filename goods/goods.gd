class_name Goods
extends RefCounted
## The database of resources, read from goods.json. Each entry holds:
##   name, description, value (in drachmas), kg_per_unit, kg_per_m3,
##   need_per_1000 (units used a week by 1,000 people),
##   sources and output_per_source (raw materials that yield it, and units a
##   week from a poor, good or rich one), herd (units a week per animal),
##   money, mints/mint_yield, and kept_as for stores held elsewhere.

## File listing every resource.
const PATH := "res://goods/goods.json"
## File listing every industry.
const INDUSTRIES := "res://goods/industries.json"
## Name of the coin resource.
const MONEY := "Silver Drachma"

## Resources by name, once loaded.
static var _all := {}
## Names of the resources that are traded.
static var _traded: Array[String] = []
## Every industry, once loaded.
static var _industries: Array = []
## Industries by name.
static var _by_name := {}

## The buildings that turn one thing into another, inputs before outputs.
static func industries() -> Array:
	if _industries.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDUSTRIES))
		if data is Array:
			_industries = data
		else:
			GameLog.write("WARNING", "industries.json could not be read, so nothing is made")
	return _industries

## One industry's entry, or an empty dictionary.
static func industry(name: String) -> Dictionary:
	if _by_name.is_empty():
		for entry: Dictionary in industries():
			_by_name[entry.name] = entry
	return _by_name.get(name, {})

## Reads the resource file the first time it is needed.
static func _load() -> void:
	if not _all.is_empty():
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Array:
		GameLog.write("WARNING", "goods.json could not be read, so there is nothing to trade")
		return
	for entry: Dictionary in data:
		_all[entry.name] = entry
		if not entry.has("kept_as") and not entry.get("money", false):
			_traded.append(entry.name)

## Every resource name.
static func names() -> Array:
	_load()
	return _all.keys()

## Those the market buys and sells (money and stores held elsewhere are not).
static func traded() -> Array[String]:
	_load()
	return _traded

## One resource's entry, or an empty dictionary.
static func info(name: String) -> Dictionary:
	_load()
	return _all.get(name, {})
