class_name Config
extends RefCounted
## Every setting you might want to tune lives here.

# Map types (and their lakes and mountains) are in generation/map_types.gd.

## The world is planned on a coarse grid, then expanded into full detail.
const DETAIL := 2                        ## tiles per coarse cell, each way

## World sizes offered on the start screen: name, coarse cells each way (100 m
## each, so 1581 is 158 km). Use multiples of 3. Map files are always Standard.
const WORLD_SIZES := [
	["Tiny", 792], ["Small", 1119], ["Standard", 1581], ["Large", 1938], ["Huge", 2235],
]
## Coarse cells each way in a Standard world.
const STANDARD_SIDE := 1581

## Set by set_world_side() before a world is built.
static var COARSE_SIZE := Vector2i(STANDARD_SIDE, STANDARD_SIDE)
static var MAP_SIZE := COARSE_SIZE * DETAIL  ## in tiles

## World style, chosen on the start screen. Gameplay gives varied country with
## plenty of good land; realism gives one regional climate, more hill country
## and scarcer metals, as around the ancient Mediterranean.
static var realism := false

## Name of the chosen world style.
static func style_name() -> String:
	return "realism" if realism else "gameplay"

## The world size chosen: cells each way of a square world, and for a map with
## a rectangular frame the size of the square map it keeps the scale of.
static var world_side := STANDARD_SIDE

## Sets the size of the world to be built. A map file's "frame" makes it a
## rectangle at the same scale as a square map "like" degrees across.
static func set_world_side(side: int, frame := {}) -> void:
	world_side = side
	COARSE_SIZE = Vector2i(side, side)
	if not frame.is_empty():
		var per_degree: float = side / float(frame.like)
		COARSE_SIZE = Vector2i(roundi(frame.width * per_degree), roundi(frame.height * per_degree))
	MAP_SIZE = COARSE_SIZE * DETAIL

## This world's area compared with a Standard one. Numbers of settlements,
## people and mountain ranges are multiplied by it.
static func area_share() -> float:
	return float(COARSE_SIZE.x) * COARSE_SIZE.y / (STANDARD_SIDE * STANDARD_SIDE)

## A count for a Standard world, adjusted to this world's size.
static func scaled(count: int) -> int:
	return maxi(roundi(count * area_share()), 1) if count > 0 else 0

const CHUNK := 32                        ## tiles are drawn in 32 x 32 blocks
## Most map blocks drawn in one frame, to avoid stutter.
const CHUNKS_PER_FRAME := 6
const TILE_ZOOM := 0.25                  ## below this, show a picture instead
const WORLD_SEED := 0            ## pre-fills the start screen; 0 = leave blank
const REDISTRIBUTION := 1.5      ## higher = flatter lowlands, rarer peaks
const RIVER_THRESHOLD := 150.0   ## lower = more rivers and streams
const HYDRO := 3                 ## water flow is worked out on 300 m cells
const RANGE_HALF_WIDTH := 55.0   ## coarse cells (100 m each)
## How high mountain ranges rise above their surroundings (0 to 1 scale).
const RANGE_HEIGHT := 0.4
const HILL_AMOUNT := 0.35       ## lower = more rolling hill country
## HILL_AMOUNT used in the realism style.
const REALISM_HILL_AMOUNT := 0.1
## How much warmer the middle of a map is than its top and bottom edges, and how
## much warmth varies from place to place. A real region only 160 km across
## hardly varies at all; gameplay allows more so that there is variety.
const BASE_WARMTH := 0.55
const LATITUDE_SPREAD := {false: 0.3, true: 0.08}   ## realism -> spread
## How much warmth varies from place to place; realism -> amount.
const WARMTH_NOISE := {false: 0.35, true: 0.2}
const ICE_WARMTH := 0.2   ## permanent ice only where it is colder than this
const REALISM_METAL_SHARE := 0.5   ## of the usual number of metal districts
const SHADES := 7                ## light levels for hills and mountains
const SHADE_STRENGTH := 150.0    ## higher = steeper-looking relief
## Times the height field is smoothed.
const SMOOTHING_PASSES := 2
const SWAMP_MAX_HEIGHT := 0.40   ## swamps form on low ground...
const SWAMP_MIN_MOISTURE := 0.7  ## ...that is wet (lower these for fewer/more)
const TILE_METRES := 50.0         ## one tile is 50 m x 50 m = 1/4 hectare
## Real km that one map km stands for. Above 1 on scenario maps, which squeeze a
## whole sea into the world, so journeys still take as long as they should.
static var km_scale := 1.0
## People per square km for each settlement type, which sets how big it is.
const DENSITY := [1000, 1000, 1200, 1800, 2500, 3500, 5000, 5000]
## How towns are drawn in this world: "wide" (sprawled), "compact" (historical:
## only the built-up core) or "full" (as saves from before the choice were made).
static var sprawl := "wide"
## What was ticked on the start screen for the next scenario.
static var scenario_sprawl := false
const WIDE_SPRAWL := 0.85        ## sprawled towns: this share of the full width
const URBAN_SHARE := 0.3         ## compact towns: share of the people living in the core...
const URBAN_DENSITY := 12000.0   ## ...and how many of them to a square km

## The radius in tiles of a town of so many people and this type.
static func town_radius(population: int, type: int) -> int:
	var km2: float = population * URBAN_SHARE / URBAN_DENSITY if sprawl == "compact" \
		else population / float(DENSITY[type])
	var metres := sqrt(km2 / PI) * 1000.0 * (WIDE_SPRAWL if sprawl == "wide" else 1.0)
	return maxi(roundi(metres / TILE_METRES), SETTLEMENT_TYPES[type][4])
const SLOW_WEEK_MS := 50.0   ## a week that takes longer than this is logged
const TILE := 32                  ## pixels
## Seconds the player's unit takes per step.
const STEP_TIME := 0.08
## Camera speed, in pixels a second at normal zoom.
const PAN_SPEED := 900.0
## How many times faster the camera pans while Shift is held.
const PAN_FAST := 4.0
## Furthest the camera can zoom out.
const MIN_ZOOM := 0.02
## Closest the camera can zoom in.
const MAX_ZOOM := 2.0
const MINIMAP_SIZE := 220.0     ## screen pixels

## Farmland per person, in hectares (iron age farming needs a lot of land).
const FARM_HECTARES_PER_PERSON := 0.4

## At the start, no more than this share of a settlement's free people may be
## of a different culture from the rest.
const MAX_MINORITY_SHARE := 0.1

## Other races. Settlements from this size up (large towns) have merchant
## quarters, and at most this share of a place's slaves are of another race.
const MERCHANT_TYPE := 4
## Largest share of a settlement's slaves that may be of another race.
const FOREIGN_SLAVE_SHARE := 0.5
## Bigger eaters also get through more farm work. 1 would cancel out their
## appetite; 0 would leave their towns to go hungry.
const APPETITE_WORK := 0.85

# ---------- Soldiers ----------
## Horses a settlement keeps for each person.
const HORSES_PER_PERSON := 0.02
const MILITARY_AGE := 16          ## or the race's adult age, if later
const PAST_SERVICE_SHARE := 0.1   ## of males, too old to fight
const UNFIT_SHARE := 0.1          ## of those of age
## Kinds of soldier, from lightest to heaviest, then cavalry.
const TROOPS := ["Skirmishers", "Light infantry", "Medium infantry", "Heavy infantry",
	"Light cavalry", "Heavy cavalry"]
## How the fighting men of each class serve. Low class: the poorest third are
## skirmishers. Middle: the better off ride or serve as heavy infantry.
const CLASS_TROOPS := {
	Pop.SocialClass.HIGH: {"Heavy cavalry": 1.0},
	Pop.SocialClass.MIDDLE: {"Light cavalry": 0.15, "Heavy infantry": 0.3, "Medium infantry": 0.45, "Light infantry": 0.1},
	Pop.SocialClass.LOW: {"Skirmishers": 0.35, "Light infantry": 0.45, "Medium infantry": 0.2},
}
## What it takes to equip one man of each kind.
const KIT := {
	"Skirmishers": {"Timber": 1.0},
	"Light infantry": {"Timber": 1.0, "Hides": 1.0},
	"Medium infantry": {"Timber": 1.0, "Hides": 1.0, "Metal": 1.0},
	"Heavy infantry": {"Timber": 1.0, "Hides": 1.0, "Metal": 3.0},
	"Light cavalry": {"Horses": 1.0, "Timber": 1.0, "Hides": 1.0, "Metal": 0.5},
	"Heavy cavalry": {"Horses": 1.0, "Hides": 1.0, "Metal": 3.0},
}
const KIT_PER_SOURCE := [0, 200, 500, 1000]  ## men supplied by a poor, good or rich source
const KIT_FROM_PARTNERS := 0.5               ## how much of a trading partner's sources reach you

## How far (x100 m) each size of settlement colours the Races map.
const RACE_MAP_REACH := [20, 25, 35, 55, 80, 110, 150, 200]

## Political standing at the start, by settlement type. Towns can be colonies,
## allies and so on. A village or town outside anyone else's zone is
## independent, unless it is big enough to be a city state.
const VILLAGE_TYPE := 2
## Smallest settlement type counted as a town (small town).
const TOWN_TYPE := 3
const CITY_STATE_TYPE := 5           ## 4 would make large towns city states too
const DISTANT_COLONY_CHANCE := 0.15  ## a free town that is a colony

## Desert needs heat and very little rain (moisture runs 0 to 1).
const DESERT_MOISTURE := 0.2

# ---------- Farming ----------
const FLOOD_PLAIN_CELLS := 10    ## how far (x100 m) rivers and lakes enrich land
const FLOOD_PLAIN_BONUS := 0.4   ## added right beside the water
const FERTILITY_SCALE := 1.0     ## turns land quality into harvest

# ---------- Time and food ----------
const SECONDS_PER_WEEK := 2.0   ## at 1x speed
const START_WEEK := 26          ## early autumn of year 1, just after harvest
const FARM_TONNES_PER_HECTARE := 0.7    ## a year, after seed, on average land
## Hectares of farmland one person can keep in crop.
const HECTARES_ONE_PERSON_CAN_WORK := 0.6
## Food each animal gives in a year, in kg.
const ANIMAL_FOOD_KG := {"Sheep": 15.0, "Goats": 20.0, "Cattle": 150.0, "Pigs": 40.0, "Horses": 0.0}
const TRADE_TOP_UP_WEEKS := 4   ## carts bring stores up to this...
const TRADE_KEEP_WEEKS := 12    ## ...from those with more than this
const SEA_KEEP_WEEKS := 20      ## ships only take from comfortable zones
const CART_LOSS_PER_KM := 0.012  ## eaten by oxen and drivers on the way
## Share of food lost for each km carried by ship.
const SHIP_LOSS_PER_KM := 0.0015
const MAX_STORE_WEEKS := 80     ## anything above this spoils
const FISH_AT_DOCKS := 0.18     ## share of a town's food its docks land each week
const FISH_FROM_SHORE := 0.07   ## the same for a coast with no harbour built
const GROWTH_STORE_WEEKS := 6   ## people only multiply with food in store
const GROWTH_RATE := 0.0003     ## a week, about 1.6% a year
const STARVATION_RATE := 0.012  ## a week, when there is nothing to eat
const FAMINE_FLIGHT := 0.7      ## share of those lost to hunger who flee and live
const FLIGHT_KM := 60.0         ## how far they will walk to a fed town
const USUAL_SATISFACTION := [70.0, 62.0, 50.0, 25.0, 35.0]  ## High ... Refugee
## Satisfaction lost by the people of an occupied place.
const OCCUPATION_UNREST := 15.0
## Population at which a settlement becomes each type (hamlet upwards).
const PROMOTE_AT := [0, 20, 200, 1500, 20000, 100000]
const SEA_TILES_PER_STEP := 3   ## how much faster a boat is than walking

## The player's family and the notable houses of their city.
const START_CITY_TYPE := 3     ## smallest home on offer: small town
## Notable families generated in the chosen city.
const NOTABLE_FAMILIES := 5
## Most children a family starts with.
const MAX_CHILDREN := 5
## Oldest age of a starting child.
const OLDEST_CHILD := 35

## Vassals. A zone touching a more populous one may become its vassal.
const VASSAL_CHANCE := 0.015      ## a month, when the neighbour is twice the size
const TRIBUTE_AFTER_WEEKS := 26   ## grace before the first payment
const TRIBUTE_SHARE := 0.1        ## of the food the vassal zone makes
const TRIBUTE_LUXURY_SHARE := 0.02  ## of its luxury goods, each month
const REVOLT_BELOW := 35.0        ## loyalty under this makes a vassal want out...
const REVOLT_CHANCE := 0.25       ## ...and, if it also dares and can, it goes this often each month (0 = never)
const VASSAL_BOUND_WEEKS := 156   ## no vassal may break away sooner than this
const RETAKEN_BOUND_WEEKS := 520  ## and one retaken after breaking away, sooner than this
const FACTION_JOIN := 45.0        ## loyalty under this joins fellow vassals against the lord
const FACTION_LEAVE := 55.0       ## loyalty over this leaves them again
const BREAK_STRENGTH := 0.5       ## rebels need this share of their lord's fighting strength
const FEARED_WITHIN_KM := 30.0    ## a hostile power this close can frighten a vassal into staying
const FEARED_RATIO := 1.5         ## ...if it has this many times the men
const FRIENDLY_ENOUGH := 20.0     ## a power that thinks this well of you is not feared
const REVOLT_PEACE_WEEKS := 104   ## before a freed zone can submit again

## Zones of influence. How far goods can be hauled before it stops paying, by
## settlement type, in km over flat open ground. Roads and barges stretch it.
const ZONE_RANGE_KM := [4.0, 4.0, 7.0, 10.0, 12.0, 14.0, 16.0, 18.0]
const ZONE_MIN_TYPE := 2     ## smaller places (hamlets, outposts) have no zone of their own
const ROAD_EFFORT := 0.7    ## a road makes the ground this much easier
## Effort along medium and large rivers, by settlement type (lower = further).
## Outposts and hamlets go no further than by road; villages and small towns
## get half the barge reach of large towns and cities.
const RIVER_EFFORT := [ROAD_EFFORT, ROAD_EFFORT, 0.4, 0.4, 0.2, 0.2, 0.2, 0.2]
## Cost of travel across lakes, against flat open ground (lower = further).
const LAKE_EFFORT := 0.25
## Effort over the open sea by settlement type (0 = they don't put to sea).
const LAND_TRADE_KM := 45.0      ## furthest overland trading partner
const LAND_TRADE_PARTNERS := 3   ## each town seeks out this many
const SEA_ROUTES_SHOWN := 3      ## nearest ports drawn for each
## Cost of travel over open sea by settlement type; 0 means they don't put to sea.
const SEA_EFFORT := [0.0, 0.0, 0.85, 0.75, 0.65, 0.55, 0.55, 0.55]
const LOADING_KM := 1.0     ## effort to load a barge (half as much to unload)
const SLOPE_EFFORT := 8.0    ## extra effort for climbing

## Everything but outposts is built this close to a river or the sea, in coarse
## cells of 100 m.
const WATERSIDE_CELLS := 2
const RIVER_SHARE := 0.6   ## the rest of them go on the coast
const MIN_ISLAND_CELLS := 500   ## smallest island settled (5 km2)
const BIG_ISLAND_CELLS := 4000  ## these get a second, smaller place too

## Settlements. The total population is kept under this limit.
const POPULATION_CAP := 1000000
## Chosen on the start screen: multiplies the number of places and the limit.
static var population_scale := 1.0
static var fold_villages := true  ## cities absorb places they have grown against
## name, how many, population range, smallest radius, spacing, marker colour.
## A metropolis or megalopolis needs 1,000,000+, so none are generated.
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

# ---------- The market ----------
const RESERVE_WEEKS := 12         ## stock a town keeps back before selling
const SHORT_WEEKS := 8            ## it buys when it has less than this
const TRADE_REACH := 300          ## coarse cells (30 km) to a neighbour
## Most neighbouring places each settlement trades with.
const TRADE_NEIGHBOURS := 12
const STORE_BASE_M3 := 200.0      ## storehouse room in any settlement
## Storehouse room for each inhabitant, in cubic metres.
const STORE_M3_PER_PERSON := 0.3
## Heaviest load a cubic metre of storage can take, in kg.
const STORE_MAX_KG_PER_M3 := 1500.0
const WAREHOUSE_M3 := 1500.0        ## room in one warehouse
const CELLAR_M3_PER_PERSON := 0.05  ## what households keep for themselves
const FOOD_WEEKS_BARE := 30.0       ## food kept with no warehouses at all
const WAREHOUSE_COST := 120         ## drachmae to have one built
const GRANARY_COST := 140         ## drachmae to have a granary built
const MARKET_COST := 180          ## drachmae to have a market hall built
const GRANARY_WEEKS := 12.0       ## longer food keeps for each granary
const GRANARIES_MOST := 3         ## as many as a town can use
const STARTING_MONEY := 0.05      ## drachmas a head
const MINT_BELOW := 0.02          ## strike new coin when there is less than this a head
const RELAY_SHARE := 0.5          ## how much of a shortage each link in a chain asks for
const OUTPOST_HANDS := 4.0        ## an outpost works its source as hard as a town
const RELAY_WORTH_FETCHING := 10  ## less spare than this doesn't make a supplier
const RELAY_LINKS := 5            ## how far a request is passed along
const WORKFORCE_SHARE := 0.3      ## most of a class that industry can employ

# ---------- Food for coin ----------
## Drachmae for a tonne of food sold beyond a town's own zone, when supply meets demand.
const FOOD_PRICE := 0.25
## Share of food still sent to a buyer with no coin at all.
const FOOD_ON_CREDIT := 0.8

# ---------- Trade beyond the map ----------
const ABROAD_EVERY := 8           ## weeks between a port's visits from foreign ships
const ABROAD_GOODS := ["Salt", "Iron", "Tin", "Copper"]  ## what they bring to sell
const ABROAD_SELLS := 1.6         ## times the usual worth they ask
const ABROAD_PAYS := 0.7          ## times the usual worth they give for a town's surplus
const ABROAD_UNITS := 30          ## most units of one good a ship carries

# ---------- Workshops during play ----------
const WORKSHOP_REVIEW := 13       ## weeks between a town looking over its workshops
const WORKSHOP_IDLE := 0.08       ## working below this share counts as idle
const WORKSHOP_CLOSE_AFTER := 8   ## reviews in a row idle before one closes
const WORKSHOP_BETTER_AFTER := 6  ## reviews in a row fully busy before it can be improved
const WORKSHOP_LEVELS := 2        ## most times a kind of workshop can be improved
const WORKSHOP_GAIN := 0.2        ## extra output for each improvement

# ---------- Building materials ----------
## What goes into each building: {resource: units}.
const MATERIALS := {
	"Workshop": {"Timber": 6, "Building stone": 3},
	"Warehouse": {"Timber": 12, "Building stone": 10},
	"Granary": {"Timber": 8, "Building stone": 14},
	"Market": {"Timber": 10, "Building stone": 12},
}

# ---------- Tribute demands ----------
## Weeks between demands for tribute.
const DEMAND_EVERY_WEEKS := 4
const DEMAND_PER_1000 := 4.0      ## units asked for per 1,000 people
const DEMAND_UNMET_LOYALTY := 4.0 ## loyalty lost when less than half is paid
const DEMAND_PAID_LOYALTY := 1.0  ## loyalty lost even when it is paid

# ---------- Your house and its messengers ----------
const RIDER_KM_PER_DAY := 40.0    ## a mounted messenger on the roads and tracks of the day
## Distance a ship covers in a day.
const BOAT_KM_PER_DAY := 80.0
const CART_KM_PER_DAY := 20.0     ## bought goods coming home overland
const HARBOUR_DAYS := 0.5         ## finding a ship and loading it
const ROAD_DETOUR := 1.3          ## roads are longer than the straight line
## Days it takes to build a workshop or warehouse.
const BUILD_DAYS := 28.0
const CARRIAGE_SHARE := 0.1       ## added to the price for bringing goods home
## Drachmae given with a marriage.
const DOWRY := 100
const CAMPAIGN_DAYS := 28.0      ## from standing for an office to the answer
