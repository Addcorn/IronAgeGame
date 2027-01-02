class_name Caravans
extends RefCounted
## Merchants who carry goods from where they are cheap to where they are dear:
## carts by land, ships between coasts. A load leaves its town on credit, is sold
## for the other town's coin, and part of the takings buys a load for the way
## home. Prices are judged again on arrival, so a journey can turn out badly.
## Each is {id, home, to, load, unsold, back, coin, phase ("out" or "back"),
## from, until, by ("cart" or "ship"), km, path}. "load", "unsold" and
## "back" are {good: units}: merchants travel together and carry several goods.
## Routes not yet known are searched for on another processor core (RouteFinder),
## and the merchant sets out when the answer comes back. Routes are kept, and
## saved with the game.

## Zoomed further out than this, merchants are not drawn.
const SEEN_ZOOM := 0.05
## Most merchants on the road and at sea at once.
const MOST := 60
## Days between looking in on the next town, to see whether it has reason to send.
const EVERY := 0.25
## A town that has sent none for this many days sends one. (There are near 300
## towns, which already send only about every three months each.)
const QUIET_DAYS := 150.0
## However much changes, a town waits this long between merchants.
const LEAST_DAYS := 60.0
## A major change: what a town has to spare is worth this many times what it was.
const SURGE := 2.0
## Merchants go out seldom, so each takes this many times the load.
const CONVOY := 6.0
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
## Whether new routes are searched for away from the main thread. Off, "start"
## works them out there and then, as tests that call "advance" in a loop need.
var background := true
## The thread searching for routes, once one has been wanted.
var _finder: RouteFinder
## Merchants waiting for their route: [from number, to number].
var _waiting: Array = []
## Routes asked for and not yet back, by "from:to".
var _asked := {}
## Caravan number -> [its path, the points, the distance to each point].
var _courses := {}
## Town number -> [day listed, the markets within reach of it].
var _near := {}
## Town number -> [day it last looked to send, town sent to or -1, worth of its spare goods then].
var _sent := {}
## Whose turn it is to be looked in on.
var _turn := 0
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
## once and used in both directions. Works it out at once if need be.
func way(a: Settlement, b: Settlement) -> Dictionary:
	var _p := Profiler.fn("Caravans.way")
	var from := _game.settlements.find(a)
	var to := _game.settlements.find(b)
	var key := "%d:%d" % [from, to]
	if not _known(from, to):
		_game.war.prepare()
		_ways[key] = RouteFinder.work_out(_game.sea_lanes, _game.war._land, _ends(a, b))
	return _ways[key]

## Whether the way between two towns (by number) has been worked out, in either
## direction. If so, it is filed under "from:to".
func _known(from: int, to: int) -> bool:
	var key := "%d:%d" % [from, to]
	if _ways.has(key):
		return true
	var back := "%d:%d" % [to, from]
	if not _ways.has(back):
		return false
	var found: Dictionary = _ways[back].duplicate()
	if not found.is_empty():
		var reversed: Array = found.path.duplicate()
		reversed.reverse()
		found.path = reversed
	_ways[key] = found
	return true

## What a route search needs to know about its two ends.
static func _ends(a: Settlement, b: Settlement) -> Array:
	return [a.pos, a.island, a.coastal, b.pos, b.island, b.coastal]

## Has the other thread search for the way, and remembers who is waiting on it.
func _ask(home: Settlement, to: Settlement) -> void:
	var from := _game.settlements.find(home)
	var there := _game.settlements.find(to)
	_waiting.append([from, there])
	var key := "%d:%d" % [from, there]
	if _asked.has(key) or _asked.has("%d:%d" % [there, from]):
		return
	if _finder == null:
		_finder = RouteFinder.new()
		_finder.start(_game.overview, _game.terrains)
	_asked[key] = true
	_finder.ask(key, _ends(home, to))

## Files the routes that have come back and sends off those waiting on them.
func _collect(day: float) -> void:
	if _finder == null:
		return
	var found := _finder.take()
	if found.is_empty():
		return
	var _p := Profiler.fn("Caravans._collect")
	for answer: Array in found:
		_ways[answer[0]] = answer[1]
		_asked.erase(answer[0])
	for pair: Array in _waiting.duplicate():
		if not _known(pair[0], pair[1]):
			continue
		_waiting.erase(pair)
		var home: Settlement = _game.settlements[pair[0]]
		var to: Settlement = _game.settlements[pair[1]]
		if list.size() < MOST and not home.gone and not to.gone and Diplomacy.will_trade(home, to):
			_send(home, to, _ways["%d:%d" % pair], _offers(home), day)

## Stops the route thread. Call before the game or this world is left.
func stop() -> void:
	if _finder != null:
		_finder.stop()
		_finder = null
	_waiting.clear()
	_asked.clear()

## The markets a town's merchants might make for.
func _markets(home: Settlement, day: float) -> Array:
	var _p := Profiler.fn("Caravans._markets")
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

## What a town has to spare: [good, price at home, units spare, kg a unit,
## weekly need a thousand people, usual value]. Gathered once however many
## markets are then weighed against it.
func _offers(home: Settlement) -> Array:
	var offers := []
	for good in Goods.traded():
		var spare := Market.surplus(home, good)
		if spare >= 1.0:
			var info := Goods.info(good)
			offers.append([good, Market.price(home, good), spare, info.kg_per_unit, info.get("need_per_1000", 0.0), info.value])
	return offers

## The cargo worth taking from one town to another: {load, gain}. Takes the most
## profitable goods first, within the room and the buyers' coin.
func _cargo(home: Settlement, other: Settlement, offers: Array, room: float) -> Dictionary:
	var _p := Profiler.fn("Caravans._cargo")
	var coin: float = other.goods.get(Goods.MONEY, 0.0)
	var rough := Household._km(Vector2(home.pos), Vector2(other.pos))
	var share := 1.0 - toll_rate(other, home)
	var people := other.population / 1000.0
	var choices := []
	for offer: Array in offers:
		var good: String = offer[0]
		var need: float = people * offer[4] + other.industry_use.get(good, 0.0)
		if need <= 0.0:
			continue
		var there := Market.price_at(offer[5], need, other.goods.get(good, 0.0))
		var kept := there * share
		if kept <= offer[1] * 1.2:
			continue
		var units := floorf(minf(offer[2], room / offer[3]))
		units = minf(units, ceilf(need * Config.RESERVE_WEEKS * 2.0))
		units = minf(units, floorf(coin / there))
		var profit: float = units * (kept - offer[1]) - units * rough * Config.CART_LOSS_PER_KM * 0.1
		if profit > 0.0:
			choices.append([profit, good, units, there, offer[3]])
	var cargo := {}
	var gain := 0.0
	if choices.is_empty():
		return {"load": cargo, "gain": gain}
	choices.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var left := room
	var kinds := KINDS + (1 if home.market_hall else 0)
	for choice: Array in choices:
		if cargo.size() >= kinds:
			break
		var kg: float = choice[4]
		var units := floorf(minf(minf(choice[2], left / kg), coin / choice[3]))
		if units < 1.0:
			continue
		cargo[choice[1]] = units
		gain += choice[0] * units / choice[2]
		left -= units * kg
		coin -= units * choice[3]
	return {"load": cargo, "gain": gain}

## What everything a town has to spare is worth.
func _spare_worth(home: Settlement) -> float:
	var total := 0.0
	for good in Goods.traded():
		total += floorf(Market.surplus(home, good)) * Goods.info(good).value
	return total

## Whether a town has reason to send a merchant: it has been a long while, the
## road it last used is shut, or it suddenly has far more to sell.
func due(home: Settlement, day: float) -> bool:
	var last: Array = _sent.get(_game.settlements.find(home), [])
	if last.is_empty() or day - float(last[0]) >= QUIET_DAYS:
		return true
	if day - float(last[0]) < LEAST_DAYS:
		return false
	if int(last[1]) >= 0:
		var there: Settlement = _game.settlements[int(last[1])]
		if there.gone or not Diplomacy.will_trade(home, there):
			return true  # the old road is shut
	return _spare_worth(home) > maxf(float(last[2]) * SURGE, MIN_PROFIT)

## Sends a merchant out from a town if there is money to be made. True if one
## went at once; false too when it must wait for its route to be found.
func start(home: Settlement, day: float) -> bool:
	var _p := Profiler.fn("Caravans.start")
	_sent[_game.settlements.find(home)] = [day, -1, _spare_worth(home)]
	var offers := _offers(home)
	if offers.is_empty():
		return false
	var others := _markets(home, day)
	var to: Settlement = null
	var gain := MIN_PROFIT
	for look in mini(LOOKS, others.size()):
		var other: Settlement = others[_rng.randi_range(0, others.size() - 1)]
		if other.gone or not Diplomacy.will_trade(home, other):
			continue
		var cargo := _cargo(home, other, offers, SHIP_KG * CONVOY)
		var draw: float = cargo.gain * (1.15 if other.market_hall else 1.0)
		if draw > gain:
			gain = draw
			to = other
	if to == null:
		return false
	if background and not _known(_game.settlements.find(home), _game.settlements.find(to)):
		_ask(home, to)
		return false
	return _send(home, to, way(home, to), offers, day)

## Loads up and sets out along a route already found. True if one went.
func _send(home: Settlement, to: Settlement, route: Dictionary, offers: Array, day: float) -> bool:
	if route.is_empty():
		return false
	var room := (SHIP_KG if route.by == "ship" else CART_KG) * CONVOY * (1.5 if home.market_hall else 1.0)
	var goods: Dictionary = _cargo(home, to, offers, room).load
	if goods.is_empty():
		return false
	for good: String in goods:
		home.goods[good] = home.goods.get(good, 0.0) - goods[good]
	Profiler.count("Merchants set out")
	_sent[_game.settlements.find(home)] = [day, _game.settlements.find(to), _spare_worth(home)]
	list.append({"id": _id, "home": _game.settlements.find(home), "to": _game.settlements.find(to),
		"load": goods, "unsold": {}, "back": {}, "coin": 0.0,
		"phase": "out", "from": day, "until": day + route.days, "by": route.by, "km": route.km, "path": route.path})
	_id += 1
	return true

## Sells at the far end, and buys something for the way home.
func _sell(c: Dictionary) -> void:
	var _p := Profiler.fn("Caravans._sell")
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
	var left := (SHIP_KG if c.by == "ship" else CART_KG) * CONVOY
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
	var _p := Profiler.fn("Caravans._seize")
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
	var _p := Profiler.fn("Caravans._return")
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
	var _p := Profiler.fn("Caravans.advance")
	_collect(day)
	if _courses.size() > MOST * 4:
		_courses.clear()  # mostly merchants who have long since come home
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
	var towns: Array = []
	while day >= _next and tries < 4 and Time.get_ticks_usec() - began < BUDGET:
		_next += EVERY
		tries += 1
		if list.size() + _waiting.size() >= MOST:
			continue
		if towns.is_empty():
			towns = _game.settlements.filter(func(s: Settlement) -> bool:
				return not s.gone and s.type >= Config.TOWN_TYPE)
		if towns.is_empty():
			continue
		var home: Settlement = towns[_turn % towns.size()]
		_turn += 1
		if due(home, day):
			start(home, day)

## Where a merchant is, in tiles.
func position_of(c: Dictionary, day: float) -> Vector2:
	var _p := Profiler.fn("Caravans.position_of")
	var share := clampf((day - c.from) / maxf(c.until - c.from, 0.01), 0.0, 1.0)
	if c.phase == "back":
		share = 1.0 - share
	var course: Array = _courses.get(c.id, [])
	if course.is_empty() or not is_same(course[0], c.path):
		course = _measure(c.path)  # once a journey: many things ask where merchants are
		_courses[c.id] = course
	var points: PackedVector2Array = course[1]
	var reached: PackedFloat64Array = course[2]
	var gone := reached[-1] * share
	var i := maxi(reached.bsearch(gone), 1)
	while i < points.size() and reached[i] <= reached[i - 1]:
		i += 1
	if i >= points.size():
		return points[-1]
	return points[i - 1].lerp(points[i], (gone - reached[i - 1]) / (reached[i] - reached[i - 1]))

## [the path, its points, the distance travelled by each point].
static func _measure(path: Array) -> Array:
	var points := PackedVector2Array()
	var reached := PackedFloat64Array()
	var so_far := 0.0
	for p: Array in path:
		var point := Vector2(p[0], p[1])
		if not points.is_empty():
			so_far += points[-1].distance_to(point)
		points.append(point)
		reached.append(so_far)
	return [path, points, reached]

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
	var packed := {"list": list, "next": _next, "id": _id, "sent": _sent, "turn": _turn}
	packed.merge(_pack_ways())
	return packed

## The routes found so far, squeezed small. A way and its return are one.
func _pack_ways() -> Dictionary:
	var kept := {}
	for key: String in _ways:
		var ends := key.split(":")
		if kept.has("%s:%s" % [ends[1], ends[0]]):
			continue
		var way_found: Dictionary = _ways[key]
		if way_found.is_empty():
			kept[key] = []
			continue
		var points := PackedVector2Array()
		for p: Array in way_found.path:
			points.append(Vector2(p[0], p[1]))
		kept[key] = [way_found.by, way_found.km, way_found.days, points]
	var raw := var_to_bytes(kept)
	return {"ways": Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD)), "ways_size": raw.size()}

## Reads back what "_pack_ways" made. Saves from before routes were kept, or with
## anything amiss, just leave them to be found again.
func _unpack_ways(data: Dictionary) -> void:
	_ways.clear()
	var size := int(data.get("ways_size", 0))
	if size <= 0:
		return
	var raw := Marshalls.base64_to_raw(data.get("ways", "")).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return
	var kept: Variant = bytes_to_var(raw)
	if not kept is Dictionary:
		return
	for key: String in kept:
		var entry: Array = kept[key]
		if entry.is_empty():
			_ways[key] = {}
			continue
		var path: Array = Array(entry[3]).map(func(p: Vector2) -> Array: return [p.x, p.y])
		_ways[key] = {"by": entry[0], "km": entry[1], "days": entry[2], "path": path}

## From the save file.
func from_data(data: Dictionary) -> void:
	stop()  # anything still being searched for belongs to the game left behind
	_courses.clear()
	_near.clear()
	_unpack_ways(data)
	list.assign(data.get("list", []))
	for c: Dictionary in list:
		if c.has("good"):  # saves from before merchants carried several goods
			c["load"] = {c.good: c.units}
			c["unsold"] = {c.good: c.unsold} if c.unsold > 0.0 else {}
			c["back"] = {c.back_good: c.back_units} if c.back_good != "" else {}
			for old: String in ["good", "units", "back_good", "back_units"]:
				c.erase(old)
	_sent.clear()
	var sent: Dictionary = data.get("sent", {})
	for key: Variant in sent:
		_sent[int(key)] = sent[key]
	_turn = int(data.get("turn", 0))
	_next = data.get("next", 0.0)
	_id = int(data.get("id", 1))
