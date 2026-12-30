class_name Hardship
extends RefCounted
## How much going without hurts, by the severity setting, and what storage holds.

## Names of the severity settings.
const NAMES := ["Gentle", "Meaningful", "Harsh"]
## What each severity setting does.
const ABOUT := ["mostly mood; rarely dangerous", "lower mood, growth and output; unrest if it lasts",
	"famine, flight and riots come quickly"]
const MOOD := [12.0, 30.0, 55.0]        ## satisfaction lost when everything is missing
const GROWTH := [0.3, 0.9, 1.2]         ## share of growth lost
const OUTPUT := [0.0, 0.25, 0.45]       ## share of workshop output lost
const BAD_YEAR := [0.9, 0.68, 0.45]     ## the poorest harvest
const STARVE := [0.5, 1.0, 1.8]         ## times the usual starvation rate
const RIOT := [0.0, 0.008, 0.02]        ## chance a week, in an unhappy town
const BLIGHT := [0.0, 0.35, 0.7]        ## chance a year of blight somewhere
const BLIGHT_KEEPS := [1.0, 0.35, 0.15] ## share of stored food that survives it
## How far a blight spreads, in km.
const BLIGHT_KM := 25.0
const TOLERATED := 0.08                 ## everyone lacks something
## Satisfaction below which people may riot.
const RIOT_MOOD := 35.0

## The chosen setting: 0 gentle, 1 meaningful, 2 harsh.
static var severity := 1

## The warehouses a town of this size would usually have.
static func usual_warehouses(population: int, type: int) -> int:
	var number := roundi(population * Config.STORE_M3_PER_PERSON / Config.WAREHOUSE_M3)
	return maxi(number, 1 if type >= Config.TOWN_TYPE else 0)

## Cubic metres of goods a settlement can store.
static func store_room(s: Settlement) -> float:
	return Config.STORE_BASE_M3 + s.population * Config.CELLAR_M3_PER_PERSON + s.warehouses * Config.WAREHOUSE_M3

## Weeks of food that can be kept before the rest spoils.
static func food_weeks(s: Settlement) -> float:
	var usual := usual_warehouses(s.population, s.type)
	var share := 1.0 if usual == 0 else minf(s.warehouses / float(usual), 2.0)
	return Config.FOOD_WEEKS_BARE + (Config.MAX_STORE_WEEKS - Config.FOOD_WEEKS_BARE) * share \
		+ s.granaries * Config.GRANARY_WEEKS

## Share of stored food that survives a blight: granaries keep out the rot.
static func blight_keeps(s: Settlement) -> float:
	return lerpf(BLIGHT_KEEPS[severity], 1.0, 0.25 * s.granaries)

## How much worse than usual the town's lack of goods is, 0 to 1.
static func pinch(s: Settlement) -> float:
	return maxf(s.shortfall - TOLERATED, 0.0) / (1.0 - TOLERATED)

## A crowd breaks into the stores. Returns the news, or "" if all stayed quiet.
static func riot(s: Settlement, rng: RandomNumberGenerator) -> String:
	if s.satisfaction() >= RIOT_MOOD or (pinch(s) <= 0.0 and s.hunger <= 0.01) or rng.randf() >= RIOT[severity]:
		return ""
	for name: String in s.goods:
		if name != Goods.MONEY:
			s.goods[name] = floorf(s.goods[name] * 0.8)
	s.food *= 0.85
	var burned := s.warehouses > 0 and rng.randf() < 0.25
	if burned:
		s.warehouses -= 1
	for p in s.pops:  # the anger is spent for a while
		p.satisfaction = minf(p.satisfaction + 6.0, 100.0)
	return "Riot in %s: the stores are broken open%s." % [s.title, " and a warehouse burns" if burned else ""]
