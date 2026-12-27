class_name Config
extends RefCounted
# Every setting you might want to tune lives here.

# The world is planned on a coarse grid, then expanded into full detail.
const COARSE_SIZE := Vector2i(1581, 1581)
const DETAIL := 2                        # tiles per coarse cell, each way
const MAP_SIZE := COARSE_SIZE * DETAIL   # 3162 x 3162 = about 25,000 km2
const CHUNK := 32                        # tiles are drawn in 32 x 32 blocks
const CHUNKS_PER_FRAME := 6
const TILE_ZOOM := 0.25                  # below this, show a picture instead
const WORLD_SEED := 0            # 0 = new world each run
const ISLAND_MASK := true        # false = land can run off the map edges
const REDISTRIBUTION := 1.5      # higher = flatter lowlands, rarer peaks
const MAX_LAKE_KM2 := 15.0
const RIVER_THRESHOLD := 150.0   # lower = more rivers and streams
const HYDRO := 3                 # water flow is worked out on 300 m cells
const RANGE_COUNT := 6           # mountain ranges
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

# Settlements. The total population is kept under this limit.
const POPULATION_CAP := 500000
# name, how many, population range, smallest radius, spacing, marker colour.
# A metropolis or megalopolis needs 1,000,000+, so the cap rules them out.
const SETTLEMENT_TYPES := [
	["Resource outpost", 20, 12, 100, 1, 25, "9aa0a6"],
	["Hamlet", 50, 20, 99, 1, 12, "ffffff"],
	["Village", 30, 200, 1000, 2, 20, "ffe08a"],
	["Small town", 10, 1500, 12000, 4, 50, "ffa040"],
	["Large town", 3, 20000, 45000, 6, 100, "ff6040"],
	["City", 1, 100000, 130000, 9, 150, "e040fb"],
	["Metropolis", 0, 1000000, 2000000, 14, 300, "e040fb"],
	["Megalopolis", 0, 3000000, 10000000, 20, 500, "e040fb"],
]
