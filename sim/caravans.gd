class_name Caravans
extends RefCounted
## Merchants who carry goods from where they are cheap to where they are dear:
## carts by land, ships between coasts. A load leaves its town on credit, is sold
## for the other town's coin, and part of the takings buys a load for the way
## home. Prices are judged again on arrival, so a journey can turn out badly.
## Each is {id, home, to, good, units, unsold, back_good, back_units, coin,
## phase ("out" or "back"), from, until, by ("cart" or "ship"), km, path}.

## Zoomed further out than this, merchants are not drawn.
const SEEN_ZOOM := 0.05
## Most merchants on the road and at sea at once.
const MOST := 120
## Days between attempts to fit out another.
const EVERY := 0.25
## What a train of carts carries, in kilograms.
const CART_KG := 4000.0
## What a merchant ship carries, in kilograms.
const SHIP_KG := 20000.0
## Smallest expected profit worth setting out for, in drachmas.
const MIN_PROFIT := 5.0
## Markets looked at before choosing one.
const LOOKS := 12
## Furthest a merchant will go, in kilometres.
const RANGE_KM := 120.0

## Those now travelling.
var list: Array[Dictionary] = []
## The running game.
var _game: TerrainGame
## Which towns to try and what befalls on the way.
var _rng := RandomNumberGenerator.new()
## Ways already worked out, by "from:to".
var _ways := {}
## The day the next one may set out.
var _next := 0.0
## Number for the next merchant.
var _id := 1

## Remembers the game.
func setup(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "caravans"])

## Number of a settlement.
func _town(i: Variant) -> Settlement:
	var s: Settlement = _game.settlements[int(i)]
	return s.absorbed_by if s.gone and s.absorbed_by != null else s

## Share of a load lost over a journey.
func _loss(c: Dictionary, a: Settlement, b: Settlement) -> float:
	if c.by == "ship":
		return minf(c.km * Config.SHIP_LOSS_PER_KM, 0.5) * (0.6 if a.harbour else 1.0) * (0.6 if b.harbour else 1.0)
	return minf(c.km * Config.CART_LOSS_PER_KM * 0.25, 0.4)  # merchants guard their goods

## The road or sea lane between two towns: {by, km, days, path}, or {}.
func way(a: Settlement, b: Settlement) -> Dictionary:
	var key := "%d:%d" % [_game.settlements.find(a), _game.settlements.find(b)]
	if _ways.has(key):
		return _ways[key]
	var found := {}
	var travel := _game.household.travel(a, b)
	if travel.days >= 0.0:
		var by := "ship" if travel.by == "ship" else "cart"
		var path: Array = travel.path.map(func(p: Variant) -> Array: return [p.x, p.y])
		if by == "cart":
			var road := _game.war.route(Vector2(a.pos), Vector2(b.pos))
			path = [] if road.is_empty() else road.path.map(func(p: Variant) -> Array: return [float(p[0]), float(p[1])])
		if path.size() > 1:
			var km := 0.0
			for i in path.size() - 1:
				km += Household._km(Vector2(path[i][0], path[i][1]), Vector2(path[i + 1][0], path[i + 1][1]))
			var days: float = km / Config.BOAT_KM_PER_DAY + Config.HARBOUR_DAYS if by == "ship" else km / Config.CART_KM_PER_DAY
			found = {"by": by, "km": km, "days": maxf(days, 0.25), "path": path}
	_ways[key] = found
	return found

## Sends a merchant out from a town if there is money to be made. True if one went.
func start(home: Settlement, day: float) -> bool:
	var offers: Array[String] = []
	for good in Goods.traded():
		if Market.surplus(home, good) >= 1.0:
			offers.append(good)
	if offers.is_empty():
		return false
	var others := _game.settlements.filter(func(o: Settlement) -> bool:
		return o != home and not o.gone and o.type >= 2 and Household._km(Vector2(o.pos), Vector2(home.pos)) <= RANGE_KM \
			and Diplomacy.will_trade(home, o))
	var best := {}
	var gain := MIN_PROFIT
	for look in mini(LOOKS, others.size()):
		var other: Settlement = others[_rng.randi_range(0, others.size() - 1)]
		var coin: float = other.goods.get(Goods.MONEY, 0.0)
		var rough := Household._km(Vector2(home.pos), Vector2(other.pos))
		for good in offers:
			var here := Market.price(home, good)
			var there := Market.price(other, good)
			if there <= here * 1.2 or Market.need(other, good) <= 0.0:
				continue
			var units := floorf(minf(Market.surplus(home, good), SHIP_KG / Goods.info(good).kg_per_unit))
			units = minf(units, ceilf(Market.need(other, good) * Config.RESERVE_WEEKS))
			units = minf(units, floorf(coin / there))
			var profit := units * (there - here) - units * rough * Config.CART_LOSS_PER_KM * 0.1
			if profit > gain:
				gain = profit
				best = {"to": other, "good": good, "units": units}
	if best.is_empty():
		return false
	var route := way(home, best.to)
	if route.is_empty():
		return false
	if route.by == "cart":
		best.units = minf(best.units, floorf(CART_KG / Goods.info(best.good).kg_per_unit))
	if best.units < 1.0:
		return false
	home.goods[best.good] = home.goods.get(best.good, 0.0) - best.units
	list.append({"id": _id, "home": _game.settlements.find(home), "to": _game.settlements.find(best.to),
		"good": best.good, "units": best.units, "unsold": 0.0, "back_good": "", "back_units": 0.0, "coin": 0.0,
		"phase": "out", "from": day, "until": day + route.days, "by": route.by, "km": route.km, "path": route.path})
	_id += 1
	return true

## Sells at the far end, and buys something for the way home.
func _sell(c: Dictionary) -> void:
	var home := _town(c.home)
	var there := _town(c.to)
	var good: String = c.good
	var arrived := floorf(c.units * (1.0 - _loss(c, home, there)))
	var price := Market.price(there, good)
	var sold := floorf(minf(arrived, there.goods.get(Goods.MONEY, 0.0) / price))
	var takings := floorf(sold * price)
	there.goods[Goods.MONEY] = there.goods.get(Goods.MONEY, 0.0) - takings
	there.goods[good] = there.goods.get(good, 0.0) + sold
	c.unsold = arrived - sold
	var chosen := ""
	var ratio := 1.3
	for other in Goods.traded():
		if other != good and Market.surplus(there, other) >= 1.0 and Market.need(home, other) > 0.0:
			var worth := Market.price(home, other) / Market.price(there, other)
			if worth > ratio:
				ratio = worth
				chosen = other
	if chosen != "":
		var cost := Market.price(there, chosen)
		var limit: float = (SHIP_KG if c.by == "ship" else CART_KG) / Goods.info(chosen).kg_per_unit
		var units := floorf(minf(minf(Market.surplus(there, chosen), takings / cost), limit))
		var paid := floorf(units * cost)
		if units >= 1.0:
			there.goods[chosen] -= units
			there.goods[Goods.MONEY] += paid
			takings -= paid
			c.back_good = chosen
			c.back_units = units
	c.coin = takings

## Unloads at home.
func _return(c: Dictionary) -> void:
	var home := _town(c.home)
	var kept := 1.0 - _loss(c, home, _town(c.to))
	home.goods[Goods.MONEY] = home.goods.get(Goods.MONEY, 0.0) + c.coin
	home.goods[c.good] = home.goods.get(c.good, 0.0) + floorf(c.unsold * kept)
	if c.back_good != "":
		home.goods[c.back_good] = home.goods.get(c.back_good, 0.0) + floorf(c.back_units * kept)

## Moves merchants on to this moment, and now and then fits out another.
func advance(day: float) -> void:
	for c: Dictionary in list.duplicate():
		if day < c.until:
			continue
		if c.phase == "out":
			_sell(c)
			c.phase = "back"
			c.until += c.until - c.from
			c.from = day
		else:
			_return(c)
			list.erase(c)
	_next = maxf(_next, day - 1.0)
	var tries := 0
	while day >= _next and tries < 4:
		_next += EVERY
		tries += 1
		if list.size() >= MOST:
			continue
		var towns := _game.settlements.filter(func(s: Settlement) -> bool:
			return not s.gone and s.type >= Config.TOWN_TYPE)
		if not towns.is_empty():
			start(towns[_rng.randi_range(0, towns.size() - 1)], day)

## Where a merchant is, in tiles.
func position_of(c: Dictionary, day: float) -> Vector2:
	var path: Array = c.path
	var share := clampf((day - c.from) / maxf(c.until - c.from, 0.01), 0.0, 1.0)
	if c.phase == "back":
		share = 1.0 - share
	var total := 0.0
	for i in path.size() - 1:
		total += Vector2(path[i][0], path[i][1]).distance_to(Vector2(path[i + 1][0], path[i + 1][1]))
	var left := total * share
	for i in path.size() - 1:
		var a := Vector2(path[i][0], path[i][1])
		var b := Vector2(path[i + 1][0], path[i + 1][1])
		var leg := a.distance_to(b)
		if left <= leg and leg > 0.0:
			return a.lerp(b, left / leg)
		left -= leg
	return Vector2(path[-1][0], path[-1][1])

## Lines about the merchants going to or from a town: [text, other town].
func about(s: Settlement) -> Array:
	var index := _game.settlements.find(s)
	var found := []
	for c: Dictionary in list:
		var what := "%d %s" % [int(c.units), str(c.good).to_lower()]
		var how := "by ship" if c.by == "ship" else "by cart"
		if int(c.home) == index:
			var other := _town(c.to)
			found.append([("Taking %s to %s %s" if c.phase == "out" else "Coming home with takings from %s sold at %s, %s")
				% [what, other.title, how], other])
		elif int(c.to) == index and c.phase == "out":
			found.append(["%s is bringing %s %s" % [_town(c.home).title, what, how], _town(c.home)])
	return found

## For the save file.
func to_data() -> Dictionary:
	return {"list": list, "next": _next, "id": _id}

## From the save file.
func from_data(data: Dictionary) -> void:
	list.assign(data.get("list", []))
	_next = data.get("next", 0.0)
	_id = int(data.get("id", 1))
