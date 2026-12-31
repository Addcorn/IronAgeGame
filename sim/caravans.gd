class_name Caravans
extends RefCounted
## Merchants who carry goods from where they are cheap to where they are dear:
## carts by land, ships between coasts. A load leaves its town on credit, is sold
## for the other town's coin, and part of the takings buys a load for the way
## home. Prices are judged again on arrival, so a journey can turn out badly.
## Each is {id, home, to, load, unsold, back, coin, phase ("out" or "back"),
## from, until, by ("cart" or "ship"), km, len, path}. "load", "unsold" and
## "back" are {good: units}: merchants travel together and carry several goods.

## Zoomed further out than this, merchants are not drawn.
const SEEN_ZOOM := 0.05
## Most merchants on the road and at sea at once.
const MOST := 60
## Days between attempts to fit out another.
const EVERY := 0.25
## What a train of carts carries, in kilograms.
const CART_KG := 8000.0
## What a merchant ship carries, in kilograms.
const SHIP_KG := 40000.0
## Smallest expected profit worth setting out for, in drachmas.
const MIN_PROFIT := 5.0
## Markets looked at before choosing one.
const LOOKS := 12
## Furthest a merchant will go, in kilometres.
const RANGE_KM := 120.0

## Most kinds of goods one caravan or ship carries.
const KINDS := 3
## Microseconds a frame may spend fitting out before leaving the rest for later.
const BUDGET := 2000
## Days a town's list of nearby markets is kept before it is looked at again.
const MARKETS_KEPT := 30.0

## Share of the takings a town keeps from visiting merchants, by its toll setting.
const TOLLS := [0.04, 0.08, 0.15]
## What the settings are called.
const TOLL_NAMES := ["low", "usual", "high"]
## How near an army must pass to seize a cart train, in km.
const SEIZE_KM := 2.0
## Days between looking for cart trains that armies have caught.
const SEIZE_EVERY := 0.25

## Those now travelling.
var list: Array[Dictionary] = []
## The running game.
var _game: TerrainGame
## Which towns to try and what befalls on the way.
var _rng := RandomNumberGenerator.new()
## Ways already worked out, by "from:to".
var _ways := {}
## Town number -> [day listed, the markets within reach of it].
var _near := {}
## The day the next one may set out.
var _next := 0.0
## Number for the next merchant.
var _id := 1
## When to next look for caught cart trains.
var _seize_due := 0.0
## Cart trains seized by armies since the game began.
var seized := 0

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

## The road or sea lane between two towns: {by, km, days, path}, or {}. Found
## once and used in both directions.
func way(a: Settlement, b: Settlement) -> Dictionary:
	var from := _game.settlements.find(a)
	var to := _game.settlements.find(b)
	var key := "%d:%d" % [from, to]
	if _ways.has(key):
		return _ways[key]
	var back := "%d:%d" % [to, from]
	if _ways.has(back):
		var found_back: Dictionary = _ways[back].duplicate()
		if not found_back.is_empty():
			var reversed: Array = found_back.path.duplicate()
			reversed.reverse()
			found_back.path = reversed
		_ways[key] = found_back
		return found_back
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

## The markets a town's merchants might make for.
func _markets(home: Settlement, day: float) -> Array:
	var kept: Array = _near.get(home, [])
	if kept.is_empty() or day - kept[0] > MARKETS_KEPT:
		kept = [day, _game.settlements.filter(func(o: Settlement) -> bool:
			return o != home and not o.gone and o.type >= 2 and Household._km(Vector2(o.pos), Vector2(home.pos)) <= RANGE_KM)]
		_near[home] = kept
	return kept[1]

## What a town takes of a visitor's takings. Its own people pay nothing.
static func toll_rate(there: Settlement, home: Settlement) -> float:
	if home.overlord == there or home.suzerain == there or there.overlord == home or there.suzerain == home:
		return 0.0
	return TOLLS[there.toll]

## The cargo worth taking from one town to another: {load, gain}. Takes the most
## profitable goods first, within the room and the buyers' coin.
func _cargo(home: Settlement, other: Settlement, offers: Array[String], room: float) -> Dictionary:
	var coin: float = other.goods.get(Goods.MONEY, 0.0)
	var rough := Household._km(Vector2(home.pos), Vector2(other.pos))
	var choices := []
	for good in offers:
		var here := Market.price(home, good)
		var there := Market.price(other, good)
		var kept := there * (1.0 - toll_rate(other, home))
		if kept <= here * 1.2 or Market.need(other, good) <= 0.0:
			continue
		var units := floorf(minf(Market.surplus(home, good), room / Goods.info(good).kg_per_unit))
		units = minf(units, ceilf(Market.need(other, good) * Config.RESERVE_WEEKS))
		units = minf(units, floorf(coin / there))
		var profit := units * (kept - here) - units * rough * Config.CART_LOSS_PER_KM * 0.1
		if profit > 0.0:
			choices.append([profit, good, units, there])
	choices.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var cargo := {}
	var gain := 0.0
	var left := room
	for choice: Array in choices:
		if cargo.size() >= KINDS + (1 if home.market_hall else 0):
			break
		var kg: float = Goods.info(choice[1]).kg_per_unit
		var units := floorf(minf(minf(choice[2], left / kg), coin / choice[3]))
		if units < 1.0:
			continue
		cargo[choice[1]] = units
		gain += choice[0] * units / choice[2]
		left -= units * kg
		coin -= units * choice[3]
	return {"load": cargo, "gain": gain}

## Sends a merchant out from a town if there is money to be made. True if one went.
func start(home: Settlement, day: float) -> bool:
	var offers: Array[String] = []
	for good in Goods.traded():
		if Market.surplus(home, good) >= 1.0:
			offers.append(good)
	if offers.is_empty():
		return false
	var others := _markets(home, day)
	var to: Settlement = null
	var gain := MIN_PROFIT
	for look in mini(LOOKS, others.size()):
		var other: Settlement = others[_rng.randi_range(0, others.size() - 1)]
		if other.gone or not Diplomacy.will_trade(home, other):
			continue
		var cargo := _cargo(home, other, offers, SHIP_KG)
		var draw: float = cargo.gain * (1.15 if other.market_hall else 1.0)
		if draw > gain:
			gain = draw
			to = other
	if to == null:
		return false
	var route := way(home, to)
	if route.is_empty():
		return false
	var room := (SHIP_KG if route.by == "ship" else CART_KG) * (1.5 if home.market_hall else 1.0)
	var goods: Dictionary = _cargo(home, to, offers, room).load
	if goods.is_empty():
		return false
	for good: String in goods:
		home.goods[good] = home.goods.get(good, 0.0) - goods[good]
	Profiler.count("Merchants set out")
	list.append({"id": _id, "home": _game.settlements.find(home), "to": _game.settlements.find(to),
		"load": goods, "unsold": {}, "back": {}, "coin": 0.0,
		"phase": "out", "from": day, "until": day + route.days, "by": route.by, "km": route.km, "path": route.path})
	_id += 1
	return true

## Sells at the far end, and buys something for the way home.
func _sell(c: Dictionary) -> void:
	var home := _town(c.home)
	var there := _town(c.to)
	var kept := 1.0 - _loss(c, home, there)
	var takings := 0.0
	for good: String in c.load:
		var arrived := floorf(c.load[good] * kept)
		var price := Market.price(there, good)
		var sold := floorf(minf(arrived, there.goods.get(Goods.MONEY, 0.0) / price))
		var paid := floorf(sold * price)
		there.goods[Goods.MONEY] = there.goods.get(Goods.MONEY, 0.0) - paid
		there.goods[good] = there.goods.get(good, 0.0) + sold
		takings += paid
		if sold > 0.0:
			_game.economy.market.carried(home, there, good, sold)
		if arrived > sold:
			c.unsold[good] = arrived - sold
	takings -= _levy(there, home, takings)
	var choices := []
	for good in Goods.traded():
		if not c.load.has(good) and Market.surplus(there, good) >= 1.0 and Market.need(home, good) > 0.0:
			var worth := Market.price(home, good) / Market.price(there, good)
			if worth > 1.3:
				choices.append([worth, good])
	choices.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var left := SHIP_KG if c.by == "ship" else CART_KG
	for choice: Array in choices:
		if c.back.size() >= KINDS:
			break
		var good: String = choice[1]
		var cost := Market.price(there, good)
		var kg: float = Goods.info(good).kg_per_unit
		var units := floorf(minf(minf(Market.surplus(there, good), takings / cost), left / kg))
		if units < 1.0:
			continue
		var paid := floorf(units * cost)
		there.goods[good] -= units
		there.goods[Goods.MONEY] += paid
		takings -= paid
		left -= units * kg
		c.back[good] = units
		_game.economy.market.carried(there, home, good, units)
	c.coin = takings

## Takes the town's toll from a merchant. If your house heads that city, half
## of it comes to you. Returns what the merchant paid.
func _levy(there: Settlement, home: Settlement, takings: float) -> float:
	var toll := floorf(takings * toll_rate(there, home))
	if toll < 1.0:
		return 0.0
	var mine := 0.0
	var house := _game.household
	if house != null and _game.family != null and there == _game.family.home and house.posts.has(Offices.HEAD):
		mine = floorf(toll * 0.5)
		if mine >= 1.0:
			house._spend(int(mine), "market tolls")
	there.goods[Goods.MONEY] = there.goods.get(Goods.MONEY, 0.0) + toll - mine
	return toll

## Armies out to raid or conquer take any cart train of their enemy they pass.
func _seize(day: float) -> void:
	var war := _game.war
	if war == null or war.armies.is_empty():
		return
	var reach := SEIZE_KM * 1000.0 / Config.TILE_METRES
	for army: Dictionary in war.armies:
		if army.get("objective", {}).get("kind", "") not in ["take", "raid", "pillage"] \
				or army.phase not in ["march", "siege", "raid"]:
			continue
		var target := _town(army.target)
		var at: Vector2 = war.position_of(army, day)
		for c: Dictionary in list.duplicate():
			if c.by != "cart" or (_town(c.home) != target and _town(c.to) != target) \
					or _town(c.home) == _town(army.home) or position_of(c, day).distance_to(at) > reach:
				continue
			var taken := int(c.get("coin", 0.0)) + int(cargo_value(c) * 0.5) + 5
			army.loot += taken
			list.erase(c)
			seized += 1
			var house := _game.household
			if house != null and (army.mine or (_game.family != null and _town(c.home) == _game.family.home)):
				house.note("The army of %s seizes a cart train from %s, worth %d drachmae." % [
					_town(army.home).title, _town(c.home).title, taken], not army.mine, "war")

## Unloads at home.
func _return(c: Dictionary) -> void:
	var home := _town(c.home)
	var kept := 1.0 - _loss(c, home, _town(c.to))
	home.goods[Goods.MONEY] = home.goods.get(Goods.MONEY, 0.0) + c.coin
	for good: String in c.unsold:
		home.goods[good] = home.goods.get(good, 0.0) + floorf(c.unsold[good] * kept)
	for good: String in c.back:
		home.goods[good] = home.goods.get(good, 0.0) + floorf(c.back[good] * kept)

## What a merchant's cargo is worth at ordinary prices.
func cargo_value(c: Dictionary) -> float:
	var total := 0.0
	var aboard: Array = [c.load] if c.phase == "out" else [c.unsold, c.back]
	for part: Dictionary in aboard:
		for good: String in part:
			total += part[good] * Goods.info(good).value
	return total

## A cargo in words, such as "40 wine and 12 oil".
static func words(cargo: Dictionary) -> String:
	var parts: PackedStringArray = []
	for good: String in cargo:
		parts.append("%d %s" % [int(cargo[good]), good.to_lower()])
	if parts.size() < 2:
		return "" if parts.is_empty() else parts[0]
	var last := parts[-1]
	parts.remove_at(parts.size() - 1)
	return ", ".join(parts) + " and " + last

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
	if day >= _seize_due:
		_seize_due = day + SEIZE_EVERY
		_seize(day)
	_next = maxf(_next, day - 1.0)
	var tries := 0
	var began := Time.get_ticks_usec()
	while day >= _next and tries < 4 and Time.get_ticks_usec() - began < BUDGET:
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
	if not c.has("len"):  # measured once: many things ask where merchants are
		var measured := 0.0
		for i in path.size() - 1:
			measured += Vector2(path[i][0], path[i][1]).distance_to(Vector2(path[i + 1][0], path[i + 1][1]))
		c["len"] = measured
	var total: float = c["len"]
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
		var how := "by ship" if c.by == "ship" else "by cart"
		if int(c.home) == index:
			var other := _town(c.to)
			if c.phase == "out":
				found.append(["Taking %s to %s %s" % [words(c.load), other.title, how], other])
			else:
				found.append(["Coming home with takings from %s sold at %s, %s" % [words(c.load), other.title, how], other])
		elif int(c.to) == index and c.phase == "out":
			found.append(["%s is bringing %s %s" % [_town(c.home).title, words(c.load), how], _town(c.home)])
	return found

## For the save file.
func to_data() -> Dictionary:
	return {"list": list, "next": _next, "id": _id}

## From the save file.
func from_data(data: Dictionary) -> void:
	list.assign(data.get("list", []))
	for c: Dictionary in list:
		if c.has("good"):  # saves from before merchants carried several goods
			c["load"] = {c.good: c.units}
			c["unsold"] = {c.good: c.unsold} if c.unsold > 0.0 else {}
			c["back"] = {c.back_good: c.back_units} if c.back_good != "" else {}
			for old: String in ["good", "units", "back_good", "back_units"]:
				c.erase(old)
	_next = data.get("next", 0.0)
	_id = int(data.get("id", 1))
