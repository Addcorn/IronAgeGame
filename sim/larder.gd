class_name Larder
extends RefCounted
## Your house's own grain. In quiet times it is kept topped up from the market;
## under siege nothing comes in. Once it is gone your household lives on the
## city's ration, and when that is gone too your people starve. All figures are
## the game's own.

const BREAD_WEEK := 0.007   ## tonnes one mouth eats in a week
const SERVANTS := 12        ## mouths in the household besides family and retainers
const KEEP_WEEKS := 12.0    ## what is laid by without being asked
const LAY_IN_WEEKS := 52.0  ## the most that can be stored
const PRICE := 20           ## drachmae a tonne
const DEATH_CHANCE := 0.05  ## each week with an empty larder, that one of the family dies

## People fed from your stores.
static func mouths(game: TerrainGame) -> int:
	return game.family.members().size() + game.household.retinue_free() + SERVANTS

## Tonnes eaten in a week.
static func need(game: TerrainGame) -> float:
	return mouths(game) * BREAD_WEEK

## Tonnes in the house.
static func stock(game: TerrainGame) -> float:
	if game.household.larder < 0.0:  # a new house starts well provided
		game.household.larder = need(game) * KEEP_WEEKS
	return game.household.larder

## Weeks it will last.
static func weeks(game: TerrainGame) -> float:
	return stock(game) / maxf(need(game), 0.0001)

## Drachmae to fill the larder for a year.
static func lay_in_cost(game: TerrainGame) -> int:
	return ceili(maxf(need(game) * LAY_IN_WEEKS - stock(game), 0.0) * PRICE)

## Why you can't lay in a year's grain, or "".
static func lay_in_problem(game: TerrainGame) -> String:
	if not Siege.besiegers(game.war, game.family.home).is_empty():
		return "Nothing can be brought in during a siege."
	if lay_in_cost(game) <= 0:
		return "The larder is full."
	return "" if game.household.treasury >= lay_in_cost(game) else "It costs %d drachmae." % lay_in_cost(game)

## Fills the larder for a year.
static func lay_in(game: TerrainGame) -> void:
	if lay_in_problem(game) != "":
		return
	game.household._spend(-lay_in_cost(game), "grain for the larder")
	game.household.larder = need(game) * LAY_IN_WEEKS

## Gives half your grain to the besieged city, and is thanked for it.
static func share(game: TerrainGame) -> void:
	var camps := Siege.besiegers(game.war, game.family.home)
	if camps.is_empty() or stock(game) <= 0.0:
		return
	var given := stock(game) / 2.0
	game.household.larder -= given
	camps[0].city_food = camps[0].get("city_food", game.family.home.food) + given
	game.family.home.food += given
	game.household.favour = minf(game.household.favour + minf(given * 10.0, 15.0), 100.0)
	game.repute.good(game.family.home, "grain")
	game.household.note("Your house opens its stores: %.1f tonnes of grain for the city." % given, true, "city")

## A week's eating.
static func week(game: TerrainGame) -> void:
	if game.family == null or game.family.members().is_empty():
		return
	var house := game.household
	var wanted := need(game)
	var shut := not Siege.besiegers(game.war, game.family.home).is_empty()
	if not shut:
		var short := wanted * KEEP_WEEKS - stock(game)
		if short > 0.0:
			var cost := ceili(short * PRICE)
			if house.treasury >= cost:
				house._spend(-cost, "grain for the larder")
				house.larder += short
		house.larder = maxf(house.larder - wanted, 0.0)
		return
	var had := stock(game)
	house.larder = maxf(had - wanted, 0.0)
	var city_bare: bool = Siege.besiegers(game.war, game.family.home)[0].get("city_food", game.family.home.food) <= 0.0
	if had > 0.0:
		if house.larder <= 0.0:
			house.note("Your larder is empty." + (" Your people are starving." if city_bare
				else " Your household queues for the city's ration."), true, "war")
		return
	if not city_bare:
		return  # there is still a ration to be had
	house.favour = maxf(house.favour - 2.0, 0.0)
	house.retinue = int(house.retinue * 0.95)
	var spare := game.family.members().filter(func(p: Person) -> bool: return p != game.family.head)
	if not spare.is_empty() and game.war._rng.randf() < DEATH_CHANCE:
		var lost: Person = spare[game.war._rng.randi_range(0, spare.size() - 1)]
		house.note("%s has died of hunger." % lost.name, true, "war")
		Battles.fall(game.war, lost.name, 1.0)
