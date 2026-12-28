class_name Config
extends RefCounted
# Every setting you might want to tune lives here.

# Map types (and their lakes and mountains) are in generation/map_types.gd.

# The world is planned on a coarse grid, then expanded into full detail.
const DETAIL := 2                        # tiles per coarse cell, each way

# World sizes offered on the start screen: name, coarse cells each way (100 m
# each, so 1581 is 158 km). Use multiples of 3. Map files are always Standard.
const WORLD_SIZES := [
	["Tiny", 792], ["Small", 1119], ["Standard", 1581], ["Large", 1938], ["Huge", 2235],
]
const STANDARD_SIDE := 1581

# Set by set_world_side() before a world is built.
static var COARSE_SIZE := Vector2i(STANDARD_SIDE, STANDARD_SIDE)
static var MAP_SIZE := COARSE_SIZE * DETAIL  # in tiles

static func set_world_side(side: int) -> void:
	COARSE_SIZE = Vector2i(side, side)
	MAP_SIZE = COARSE_SIZE * DETAIL

# This world's area compared with a Standard one. Numbers of settlements,
# people and mountain ranges are multiplied by it.
static func area_share() -> float:
	return pow(float(COARSE_SIZE.x) / STANDARD_SIDE, 2)

static func scaled(count: int) -> int:
	return maxi(roundi(count * area_share()), 1) if count > 0 else 0

const CHUNK := 32                        # tiles are drawn in 32 x 32 blocks
const CHUNKS_PER_FRAME := 6
const TILE_ZOOM := 0.25                  # below this, show a picture instead
const WORLD_SEED := 0            # pre-fills the start screen; 0 = leave blank
const REDISTRIBUTION := 1.5      # higher = flatter lowlands, rarer peaks
const RIVER_THRESHOLD := 150.0   # lower = more rivers and streams
const HYDRO := 3                 # water flow is worked out on 300 m cells
const RANGE_HALF_WIDTH := 55.0   # coarse cells (100 m each)
const RANGE_HEIGHT := 0.4
const HILL_AMOUNT := 0.35       # lower = more rolling hill country
const SHADES := 7                # light levels for hills and mountains
const SHADE_STRENGTH := 150.0    # higher = steeper-looking relief
const SMOOTHING_PASSES := 2
const SWAMP_MAX_HEIGHT := 0.46   # swamps form on low ground...
const SWAMP_MIN_MOISTURE := 0.58 # ...that is wet (lower these for fewer/more)
const TILE_METRES := 50.0         # one tile is 50 m x 50 m = 1/4 hectare
# People per square km for each settlement type, which sets how big it is.
const DENSITY := [1000, 1000, 1200, 1800, 2500, 3500, 5000, 5000]
const TILE := 32                  # pixels
const STEP_TIME := 0.08
const PAN_SPEED := 900.0
const MIN_ZOOM := 0.02
const MAX_ZOOM := 2.0
const MINIMAP_SIZE := 220.0     # screen pixels

# Farmland per person, in hectares (iron age farming needs a lot of land).
const FARM_HECTARES_PER_PERSON := 0.4

# What one resident gets through in a week (average over all ages).
const WEEKLY_NEEDS := {
	"Grain": [4.0, "kg"],
	"Pulses": [0.3, "kg"],
	"Olive oil": [0.25, "L"],
	"Wine": [1.5, "L"],
	"Meat and cheese": [0.25, "kg"],
}

# At the start, no more than this share of a settlement's free people may be
# of a different culture from the rest.
const MAX_MINORITY_SHARE := 0.1

# Political standing at the start, by settlement type. Towns can be colonies,
# allies and so on. A village or town outside anyone else's zone is
# independent, unless it is big enough to be a city state.
const VILLAGE_TYPE := 2
const TOWN_TYPE := 3
const CITY_STATE_TYPE := 5           # 4 would make large towns city states too
const DISTANT_COLONY_CHANCE := 0.15  # a free town that is a colony

# Desert needs heat and very little rain (moisture runs 0 to 1).
const DESERT_MOISTURE := 0.2

# ---------- Farming ----------
const FLOOD_PLAIN_CELLS := 10    # how far (x100 m) rivers and lakes enrich land
const FLOOD_PLAIN_BONUS := 0.4   # added right beside the water
const FERTILITY_SCALE := 1.0     # turns land quality into harvest

# ---------- Time and food ----------
const SECONDS_PER_WEEK := 2.0   # at 1x speed
const START_WEEK := 26          # early autumn of year 1, just after harvest
const FARM_TONNES_PER_HECTARE := 0.7    # a year, after seed, on average land
const HECTARES_ONE_PERSON_CAN_WORK := 0.6
# Food each animal gives in a year, in kg.
const ANIMAL_FOOD_KG := {"Sheep": 15.0, "Goats": 20.0, "Cattle": 150.0, "Pigs": 40.0}
const TRADE_TOP_UP_WEEKS := 4   # carts bring stores up to this...
const TRADE_KEEP_WEEKS := 12    # ...from those with more than this
const SEA_KEEP_WEEKS := 20      # ships only take from comfortable zones
const CART_LOSS_PER_KM := 0.012  # eaten by oxen and drivers on the way
const SHIP_LOSS_PER_KM := 0.0015
const MAX_STORE_WEEKS := 80     # anything above this spoils
const GROWTH_STORE_WEEKS := 10  # people only multiply with food in store
const GROWTH_RATE := 0.00025    # a week, about 1.3% a year
const STARVATION_RATE := 0.012  # a week, when there is nothing to eat
const USUAL_SATISFACTION := [70.0, 62.0, 50.0, 25.0, 35.0]  # High ... Refugee
const OCCUPATION_UNREST := 15.0
# Population at which a settlement becomes each type (hamlet upwards).
const PROMOTE_AT := [0, 20, 200, 1500, 20000, 100000]
const SEA_TILES_PER_STEP := 3   # how much faster a boat is than walking

# The player's family and the notable houses of their city.
const START_CITY_TYPE := 3     # smallest home on offer: small town
const NOTABLE_FAMILIES := 5
const MAX_CHILDREN := 5
const OLDEST_CHILD := 35
const PARENT_GAP := 16         # years, at least, between a parent and a child
const ADULT_AGE := 18          # youngest head of a house

# Vassals. A zone touching a more populous one may become its vassal.
const VASSAL_CHANCE := 0.015      # a month, when the neighbour is twice the size
const TRIBUTE_AFTER_WEEKS := 26   # grace before the first payment
const TRIBUTE_SHARE := 0.1        # of the food the vassal zone makes
const TRIBUTE_LUXURY_SHARE := 0.02  # of its luxury goods, each month
const REVOLT_BELOW := 35.0        # loyalty under this risks a break...
const REVOLT_CHANCE := 0.1        # ...this often each month (0 = never)
const REVOLT_PEACE_WEEKS := 104   # before a freed zone can submit again

# Zones of influence. How far goods can be hauled before it stops paying, by
# settlement type, in km over flat open ground. Roads and barges stretch it.
const ZONE_RANGE_KM := [4.0, 4.0, 7.0, 10.0, 12.0, 14.0, 16.0, 18.0]
const ZONE_MIN_TYPE := 2     # smaller places (hamlets, outposts) have no zone of their own
const ROAD_EFFORT := 0.7    # a road makes the ground this much easier
# Effort along medium and large rivers, by settlement type (lower = further).
# Outposts and hamlets go no further than by road; villages and small towns
# get half the barge reach of large towns and cities.
const RIVER_EFFORT := [ROAD_EFFORT, ROAD_EFFORT, 0.4, 0.4, 0.2, 0.2, 0.2, 0.2]
const LAKE_EFFORT := 0.25
# Effort over the open sea by settlement type (0 = they don't put to sea).
const LAND_TRADE_KM := 45.0      # furthest overland trading partner
const LAND_TRADE_PARTNERS := 3   # each town seeks out this many
const SEA_ROUTES_SHOWN := 3      # nearest ports drawn for each
const SEA_EFFORT := [0.0, 0.0, 0.85, 0.75, 0.65, 0.55, 0.55, 0.55]
const LOADING_KM := 1.0     # effort to load a barge (half as much to unload)
const SLOPE_EFFORT := 8.0    # extra effort for climbing

# Everything but outposts is built this close to a river or the sea, in coarse
# cells of 100 m.
const WATERSIDE_CELLS := 2
const RIVER_SHARE := 0.6   # the rest of them go on the coast
const MIN_ISLAND_CELLS := 500   # smallest island settled (5 km2)
const BIG_ISLAND_CELLS := 4000  # these get a second, smaller place too

# Settlements. The total population is kept under this limit.
const POPULATION_CAP := 1000000
# name, how many, population range, smallest radius, spacing, marker colour.
# A metropolis or megalopolis needs 1,000,000+, so none are generated.
const SETTLEMENT_TYPES := [
	["Resource outpost", 40, 12, 100, 1, 25, "9aa0a6"],
	["Hamlet", 200, 20, 99, 1, 12, "ffffff"],
	["Village", 60, 200, 1000, 2, 20, "ffe08a"],
	["Small town", 20, 1500, 12000, 4, 50, "ffa040"],
	["Large town", 6, 20000, 45000, 6, 100, "ff6040"],
	["City", 1, 100000, 130000, 9, 150, "e040fb"],
	["Metropolis", 0, 1000000, 2000000, 14, 300, "e040fb"],
	["Megalopolis", 0, 3000000, 10000000, 20, 500, "e040fb"],
]
