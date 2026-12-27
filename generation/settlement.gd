class_name Settlement
extends RefCounted
# Everything we know about one settlement. To change these during play,
# go through SettlementManager so the screen hears about it.

var title: String
var type: int
var pos: Vector2i
var population: int
var radius: int  # size of the built-up area: that of a circle this wide, in tiles
var cells := PackedInt32Array()  # coarse cells it covers, centre outwards

var religion: String            # a cult name from Religion.TREE
var food: int                   # tonnes of grain and other stores
var construction_materials: int # cartloads of timber, stone and clay
var luxury_goods: int           # crates of wine, oil, dyed cloth, silver
var farm_animals := {"Sheep": 0, "Goats": 0, "Cattle": 0, "Pigs": 0}
var farmland_hectares: int
var overlord: Settlement  # the larger centre whose zone this joins, or null

func type_name() -> String:
	return Config.SETTLEMENT_TYPES[type][0]

# What the whole settlement needs each week, rounded down to whole kg or L.
# Worked out when asked, so it follows the population.
func weekly_needs() -> Dictionary:
	var needs := {}
	for item in Config.WEEKLY_NEEDS:
		needs[item] = floori(population * Config.WEEKLY_NEEDS[item][0] + 0.000001)
	return needs

func total_animals() -> int:
	var total := 0
	for kind in farm_animals:
		total += farm_animals[kind]
	return total

func label() -> String:
	return "%s (%s)" % [title, commas(population)]

static func commas(n: int) -> String:
	var text := str(n)
	var i := text.length() - 3
	while i > 0:
		text = text.insert(i, ",")
		i -= 3
	return text
