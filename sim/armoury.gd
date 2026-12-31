class_name Armoury
extends RefCounted
## Arms bought outright for a city, by your house as a gift or by the city from
## its own purse. Each set equips one man whatever the country can't supply, so
## it raises readiness (see Military.muster). The prices are the game's own.

const PRICE := 2             ## drachmae to arm one man
const LOTS := [100, 500]     ## men armed by one purchase
const WEAR := 0.0025         ## share of the bought arms worn out each week
const FAVOUR_PER := 100      ## men armed by your gift for one point of standing
const MOST_FAVOUR := 8.0     ## the most one gift can win

## Fighting men of a town who have no equipment.
static func wanted(game: TerrainGame, s: Settlement) -> int:
	var muster := Military.muster(s, game.settlements, game.world.deposits, partners(game, s))
	return ceili(muster.strength * (1.0 - float(muster.overall)))

## The towns a place trades with.
static func partners(game: TerrainGame, s: Settlement) -> Array:
	if game.network == null:
		return []
	var centre := game.influence.centre_at(s.pos, game.settlements)
	return game.network.partners_of(centre if centre != null else s).map(func(p: Array) -> Settlement: return p[0])

## Why arms for this many men can't be bought, or "". "gift" is your house paying.
static func problem(game: TerrainGame, men: int, gift: bool) -> String:
	var home := game.family.home
	if wanted(game, home) <= 0:
		return "The city's men are already as well armed as they can be."
	if gift:
		return "" if game.household.treasury >= men * PRICE else "It costs %d drachmae." % (men * PRICE)
	if not game.household.commands_city():
		return "Only the city's leader or general may spend its money."
	return "" if home.goods.get(Goods.MONEY, 0.0) >= men * PRICE else "The city does not have %d drachmae." % (men * PRICE)

## Buys arms for your city. True if it was done.
static func buy(game: TerrainGame, men: int, gift: bool) -> bool:
	if problem(game, men, gift) != "":
		return false
	var home := game.family.home
	if gift:
		game.household._spend(-men * PRICE, "arms given to the city")
		var thanks := minf(men / float(FAVOUR_PER), MOST_FAVOUR)
		game.household.favour = minf(game.household.favour + thanks, 100.0)
		home.government["regard"] = minf(home.government.get("regard", 0.0) + thanks / 2.0, 100.0)
	else:
		home.goods[Goods.MONEY] -= men * PRICE
	home.armoury += men
	game.household.note("%s of arms for %d men for %s." % ["Your house makes a gift" if gift else "The city buys a store",
		men, home.title], true, "city")
	return true

## Arms rust, break and walk off.
static func week(game: TerrainGame) -> void:
	for s: Settlement in game.settlements:
		if s.armoury > 0.0:
			s.armoury = maxf(s.armoury * (1.0 - WEAR), 0.0)
