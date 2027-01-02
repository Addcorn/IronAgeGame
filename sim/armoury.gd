class_name Armoury
extends RefCounted
## Arms issued to a city's men, by your house as a gift or by the city. They come
## from real stores: your own or the city's first, then bought from towns that
## have them to spare. Each set equips one man whatever the country can't supply,
## so it raises readiness (see Military.muster).

const MEN_PER_UNIT := 10     ## men one unit of the Arms good equips (as War.KIT_DRAWN)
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

## Who might sell arms to your city: itself, its trading partners and the
## towns of its island, nearest first.
static func sellers(game: TerrainGame) -> Array:
	var home := game.family.home
	var found := partners(game, home).filter(func(s: Settlement) -> bool: return not s.gone and s != home)
	var near := game.settlements.filter(func(s: Settlement) -> bool:
		return s != home and not s.gone and s.island == home.island and s not in found and Diplomacy.will_trade(home, s))
	near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(home.pos) < b.pos.distance_squared_to(home.pos))
	return found + near

## Where arms for "men" men would come from: {held (sets from your own
## storerooms), own (units from the city's stores), bought: [[town, units,
## drachmae]], cost, short (men still unarmed)}. "gift" is your house paying;
## it may then buy from the city's own market too.
static func plan(game: TerrainGame, men: int, gift: bool) -> Dictionary:
	game.economy.market.flush()
	var home := game.family.home
	var held := mini(game.household.arms, men) if gift else 0
	var left := men - held
	var own := 0
	if not gift:
		own = mini(int(home.goods.get("Arms", 0.0)), ceili(left / float(MEN_PER_UNIT)))
		left = maxi(left - own * MEN_PER_UNIT, 0)
	var bought := []
	var cost := 0
	var from := sellers(game)
	if gift:
		from.push_front(home)
	for s: Settlement in from:
		if left <= 0:
			break
		var spare := int(s.goods.get("Arms", 0.0) if s == home else Market.surplus(s, "Arms"))
		var units := mini(spare, ceili(left / float(MEN_PER_UNIT)))
		if units <= 0:
			continue
		var price := ceili(units * Market.price(s, "Arms") * MEN_PER_UNIT)
		bought.append([s, units, price])
		cost += price
		left = maxi(left - units * MEN_PER_UNIT, 0)
	return {"held": held, "own": own, "bought": bought, "cost": cost, "short": left}

## The words on the button.
static func words(game: TerrainGame, men: int, gift: bool) -> String:
	var p := plan(game, men, gift)
	var from := PackedStringArray()
	if p.held > 0:
		from.append("%d from your stores" % p.held)
	if p.own > 0:
		from.append("%d from the city's stores" % mini(p.own * MEN_PER_UNIT, men))
	if not p.bought.is_empty():
		from.append("the rest bought for %d drachmae" % p.cost if p.held + p.own > 0 else "bought for %d drachmae" % p.cost)
	return "%s arms for %d men%s" % ["Give the city" if gift else "Have the city issue", men,
		"" if from.is_empty() else " (%s)" % ", ".join(from)]

## Why arms for this many men can't be had, or "".
static func problem(game: TerrainGame, men: int, gift: bool) -> String:
	var home := game.family.home
	if wanted(game, home) <= 0:
		return "The city's men are already as well armed as they can be."
	if not gift and not game.household.commands_city():
		return "Only the city's leader or general may spend its money."
	var p := plan(game, men, gift)
	if p.short > 0:
		return "Not enough arms are for sale nearby: %d men would go without." % p.short
	var purse: float = game.household.treasury if gift else home.goods.get(Goods.MONEY, 0.0)
	return "" if purse >= p.cost else "%s not have %d drachmae." % ["You do" if gift else "The city does", p.cost]

## Takes bought arms out of the sellers' stores and pays them.
static func _purchase(p: Dictionary) -> void:
	for line: Array in p.bought:
		var s: Settlement = line[0]
		s.goods["Arms"] = maxf(s.goods.get("Arms", 0.0) - line[1], 0.0)
		s.goods[Goods.MONEY] = s.goods.get(Goods.MONEY, 0.0) + line[2]

## Arms your city, from stores first and the market after. True if it was done.
static func buy(game: TerrainGame, men: int, gift: bool) -> bool:
	if problem(game, men, gift) != "":
		return false
	var home := game.family.home
	var p := plan(game, men, gift)
	_purchase(p)
	game.war.forget_musters()
	if gift:
		game.household.arms -= p.held
		if p.cost > 0:
			game.household._spend(-p.cost, "arms bought for the city")
		var thanks := minf(men / float(FAVOUR_PER), MOST_FAVOUR)
		game.household.favour = minf(game.household.favour + thanks, 100.0)
		home.government["regard"] = minf(home.government.get("regard", 0.0) + thanks / 2.0, 100.0)
	else:
		home.goods["Arms"] = maxf(home.goods.get("Arms", 0.0) - p.own, 0.0)
		home.goods[Goods.MONEY] = home.goods.get(Goods.MONEY, 0.0) - p.cost
	home.armoury += men
	game.household.note("%s arms for %d men of %s." % ["Your house gives" if gift else "The city issues",
		men, home.title], true, "city")
	return true

## Why you can't buy arms for your own storerooms, or "".
static func stock_problem(game: TerrainGame, men: int) -> String:
	var p := _stock_plan(game, men)
	if p.short > 0:
		return "Not enough arms are for sale nearby."
	return "" if game.household.treasury >= p.cost else "It costs %d drachmae." % p.cost

## A purchase for your own storerooms.
static func _stock_plan(game: TerrainGame, men: int) -> Dictionary:
	var kept := game.household.arms
	game.household.arms = 0
	var p := plan(game, men, true)
	game.household.arms = kept
	return p

## What that would cost.
static func stock_cost(game: TerrainGame, men: int) -> int:
	return _stock_plan(game, men).cost

## Buys arms to keep in your own storerooms.
static func stock_house(game: TerrainGame, men: int) -> void:
	if stock_problem(game, men) != "":
		return
	var p := _stock_plan(game, men)
	_purchase(p)
	game.war.forget_musters()
	game.household._spend(-p.cost, "arms for your storerooms")
	game.household.arms += men
	game.household.note("Arms for %d men are laid up in your house (%d in all)." % [men, game.household.arms])

## Arms rust, break and walk off.
static func week(game: TerrainGame) -> void:
	for s: Settlement in game.settlements:
		if s.armoury > 0.0:
			s.armoury = maxf(s.armoury * (1.0 - WEAR), 0.0)
