class_name Settlement
extends RefCounted
## Everything we know about one settlement. To change these during play,
## go through SettlementManager so the screen hears about it.

## Where a settlement stands politically.
enum Status { CITY_STATE, COLONY, OCCUPIED_CITY_STATE, OCCUPIED_COLONY,
	SATELLITE, OCCUPIED_SATELLITE, FEDERATED_ALLY, MUNICIPAL, INDEPENDENT }

## The settlement's name.
var title: String
var set_culture := ""  ## given by a map file, or empty to be decided
var set_race := ""     ## likewise
var race := "Human"    ## the people the place belongs to
var goods := {}          ## resource name -> units in store, coin included
var warehouses := 0      ## how much can be stored (see sim/hardship.gd)
var granaries := 0       ## food stores that keep the harvest longer
var market_hall := false ## whether it has a market hall for merchants
var improved := {}       ## industry name -> times its workshops have been improved
var shop_record := {}    ## industry name -> [reviews idle, reviews busy] in a row
var toll := 1            ## what merchants pay to trade here (see Caravans.TOLLS)
var food_coin := 0.0     ## drachmae made (or paid, if negative) on food last week
var shortfall := 0.0     ## share of household goods gone without, 0 to 1
var lacking := {}        ## resource name -> share of last week's use missing
var blighted_until := 0  ## week the fields recover
var blockaded := false    ## an enemy fleet lies off its harbour
var sources := {}        ## resource name -> how rich a source lies nearby (1 to 3)
var deals: Array = []    ## last week's trades, for the screen
var government := {}      ## who rules here (see sim/government.gd)
var women_fight := false ## whether women may be called to serve
var service_law := 0     ## who is called up (see Military.LAWS)
var coastal := false      ## whether there is sea close enough for a harbour
var buildings := {}      ## industry name -> how many stand here
var industry_use := {}   ## resource name -> units those buildings want a week
var industry_report := {}  ## industry name -> [units made last week, share of full work]
var relay := {}          ## resource name -> units wanted to pass on to others
var tribute_log: Array = []  ## recent demands made or met, newest first
var tribute_heard := 0   ## week of the last demand
var _food_kg := 0.0    ## eaten each week by everyone here
var _growth := 1.0     ## how fast they multiply, next to humans
var set_mother := ""   ## the city a map file says this is a colony of
var area_culture := "" ## who a map file says lives in this part of the world
var listed := false    ## named by a map file
var deme_of: Settlement     ## the city whose district this is (see sim/demes.gd)
var deme_appointed := false ## whether that city sends its head
var class_system := ""      ## how its society is ordered (see ClassSystems)
var helot_arms := 1         ## helots called to war: 0 none, 1 skirmishers, 2 light infantry too
var born := 0          ## hectares it covered when the world was made
var born_people := 0   ## and the people it had then
var slack := 0.0       ## hectares it holds beyond what its people need
var ruined := PackedInt32Array()  ## coarse cells it has abandoned
var gone := false      ## swallowed by a larger neighbour (see sim/growth.gd)
## Coarse cells inside its walls, if it has any (see sim/walls.gd).
var walled := PackedInt32Array()
var harbour := false   ## whether it has built a harbour
var defences: Array = []  ## works added to its walls: see Siege.WORKS
var armoury := 0.0     ## men whose arms have been bought outright for the city
## The larger place this one became part of, if it is gone.
var absorbed_by: Settlement
## Size class: an index into Config.SETTLEMENT_TYPES.
var type: int
## Founding spot, in coarse cells while generating and in tiles afterwards.
var pos: Vector2i
var population: int       ## always the total of the pops
var pops: Array[Pop] = []  ## who lives here
var radius: int  ## size of the built-up area: that of a circle this wide, in tiles
var cells := PackedInt32Array()  ## coarse cells it covers, centre outwards

var religion: String            ## the official cult; each pop has its own
var food: float                 ## tonnes of grain and other stores
var construction_materials: int ## cartloads of timber, stone and clay
var luxury_goods: int           ## crates of wine, oil, dyed cloth, silver
## Livestock held, by kind.
var farm_animals := {"Sheep": 0, "Goats": 0, "Cattle": 0, "Pigs": 0, "Horses": 0}
## Hectares of fields it works.
var farmland_hectares: int
var overlord: Settlement  ## the larger centre whose zone this joins, or null
## Its political standing.
var status := Status.CITY_STATE
var parent: Settlement    ## the city named in the status, or null for a city state
var holder: Settlement    ## who has subjugated it, if occupied
var island := 0           ## which landmass it stands on
var fertility := 1.0      ## how good the farming is here
var hunger := 0.0         ## share of last week's food that was missing
var produced := 0.0       ## tonnes made last week
var traded := 0.0         ## tonnes received (or sent, if negative) last week
var by_sea := 0.0         ## tonnes ever landed here from ships
var growth := 0.0         ## fraction of a person waiting to be added or lost
var suzerain: Settlement  ## the centre this zone is a vassal of, or null
var loyalty := 0.0        ## a vassal's goodwill towards it, 0 to 100
var vassal_since := 0     ## week it submitted
var free_after := 0       ## week it can next be made a vassal
var faction := false      ## whether it has joined other vassals against its lord
var tribute := 0.0        ## tonnes its zone sent last week

## For example "Colony of Ashford". "show" can change how the other
## settlements' names are written, e.g. to turn them into links.
func status_text(show := Callable()) -> String:
	var of := ""
	var by := ""
	if parent != null:
		of = show.call(parent) if show.is_valid() else parent.title
	if holder != null:
		by = show.call(holder) if show.is_valid() else holder.title
	match status:
		Status.COLONY: return "Colony of " + of
		Status.OCCUPIED_CITY_STATE: return "Occupied city state, held by " + by
		Status.OCCUPIED_COLONY: return "Occupied colony of %s, held by %s" % [of, by]
		Status.SATELLITE: return "Satellite of " + of
		Status.OCCUPIED_SATELLITE: return "Occupied satellite of " + of
		Status.FEDERATED_ALLY: return "Federated ally of " + of
		Status.MUNICIPAL: return "Municipal of " + of
		Status.INDEPENDENT: return "Independent " + ("village" if type < Config.TOWN_TYPE else "town")
	return "City state"

## Whether another city holds it by force.
func is_occupied() -> bool:
	return status in [Status.OCCUPIED_CITY_STATE, Status.OCCUPIED_COLONY, Status.OCCUPIED_SATELLITE]

## Name of its size class.
func type_name() -> String:
	return Config.SETTLEMENT_TYPES[type][0]

## What the whole settlement needs each week, rounded down to whole kg or L.
## Worked out when asked, so it follows the people and what each race eats.
func weekly_needs() -> Dictionary:
	var needs := {}
	for p in pops:
		var diet: Dictionary = Races.named(p.race).diet
		for item in diet:
			needs[item] = needs.get(item, 0.0) + p.number * diet[item]
	for item in needs:
		needs[item] = floori(needs[item] + 0.000001)
	return needs

## Sets population to the number of people in the pops.
func recount() -> void:
	population = 0
	var kg := 0.0
	var rate := 0.0
	var human := Races.named("Human").growth_per_1000()
	for p in pops:
		population += p.number
		var folk := Races.named(p.race)
		kg += p.number * folk.food_kg()
		rate += p.number * folk.growth_per_1000()
	_food_kg = kg
	_growth = rate / (population * maxf(human, 1.0)) if population > 0 else 1.0

## How much these people farm, next to the same number of humans.
func work_factor() -> float:
	var usual := population * Races.named("Human").food_kg()
	return lerpf(1.0, _food_kg / usual, Config.APPETITE_WORK) if usual > 0.0 else 1.0

## How fast this mix of people multiplies, next to an all-human town.
func growth_factor() -> float:
	return _growth

## How many of its people belong to a social class.
func class_total(social_class: Pop.SocialClass) -> int:
	var total := 0
	for p in pops:
		if p.social_class == social_class:
			total += p.number
	return total

## Average mood, weighted by group size. Give a class to ask about it alone.
func satisfaction(social_class := -1) -> float:
	var sum := 0.0
	var people := 0
	for p in pops:
		if social_class < 0 or p.social_class == social_class:
			sum += p.satisfaction * p.number
			people += p.number
	return sum / people if people > 0 else 0.0

## How many people share each value of "culture", "race" or "religion".
func breakdown(key: String) -> Dictionary:
	var totals := {}
	for p in pops:
		var value: String = p.get(key)
		totals[value] = totals.get(value, 0) + p.number
	return totals

## Tonnes of food eaten each week (wine isn't counted).
func food_need() -> float:
	return _food_kg / 1000.0

## The culture that gives the place its character: that of most of its free
## people, or of everyone in helot country, where the bound folk are the people
## of the land.
func main_culture() -> String:
	if class_system in [ClassSystems.SERF, ClassSystems.HELOT_LAND, ClassSystems.BOUND]:
		return _largest(breakdown("culture"))
	return citizen_culture()

## The culture of those who rule it: of most of its highest class, or of the
## city's, for a deme whose head the city sends.
func ruler_culture() -> String:
	if deme_of != null and deme_appointed and deme_of != self:
		return deme_of.ruler_culture()
	var totals := {}
	for p in pops:
		if p.social_class == Pop.SocialClass.HIGH:
			totals[p.culture] = totals.get(p.culture, 0) + p.number
	return _largest(totals) if not totals.is_empty() else citizen_culture()

## The culture of most of its people, free or not.
func populace_culture() -> String:
	return _largest(breakdown("culture"))

## The culture of most of its free people, who are the ones counted citizens.
func citizen_culture() -> String:
	var totals := {}
	for p in pops:
		if p.social_class != Pop.SocialClass.SLAVE:
			totals[p.culture] = totals.get(p.culture, 0) + p.number
	return _largest(totals if not totals.is_empty() else breakdown("culture"))

## The commonest key of a tally.
func _largest(totals: Dictionary) -> String:
	var best := ""
	for culture: String in totals:
		if best == "" or totals[culture] > totals[best]:
			best = culture
	return best

## All its livestock added together.
func total_animals() -> int:
	var total := 0
	for kind in farm_animals:
		total += farm_animals[kind]
	return total

## The name, with who it answers to if it is a vassal.
func full_name() -> String:
	return title if suzerain == null else "%s (vassal of %s)" % [title, suzerain.title]

## Name and population, as written on the map.
func label() -> String:
	if suzerain == null:
		return "%s (%s)" % [title, commas(population)]
	return "%s  %s" % [full_name(), commas(population)]

## A number with thousands separators.
static func commas(n: int) -> String:
	var text := str(n)
	var i := text.length() - 3
	while i > 0:
		text = text.insert(i, ",")
		i -= 3
	return text
