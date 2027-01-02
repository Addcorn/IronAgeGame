class_name Market
extends RefCounted
## Resources in each settlement: what it gathers, uses and can store, and the
## weekly trade with its neighbours, by swapping goods or for silver drachmas.
## Every unit of everything is worth the same for now (see goods.json).

## Every settlement.
var _list: Array[Settlement]
## Where raw materials lie.
var _deposits: Deposits
## Who deals with whom; rebuilt every few weeks.
var _links_cache := {}
var _relay_asked: Array = []  ## by resource: {settlement: units} from its last turn
var _near := {}  ## settlement -> the places close enough to deal with

## Net drachmae that have come in from beyond the map.
var abroad_coin := 0.0
## Goods moved between zones this season: {[a, b]: {good: units from a to b}}.
var season := {}
var last_season := {}   ## the same for the season before

## Remembers the settlements and deposits.
func _init(list: Array[Settlement], deposits: Deposits) -> void:
	_list = list
	_deposits = deposits

## Looks at each place's surroundings once, and fills its stores.
func prepare(world_seed: int, lanes: SeaLanes) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "market"])
	for s in _list:
		var found := _deposits.nearby(s.pos / Config.DETAIL)
		s.sources = {}
		s.coastal = lanes.nearest_water(s.pos, SeaLanes.PORT_REACH).x >= 0
		for name in Goods.traded():
			var best := 0
			for source: String in Goods.info(name).get("sources", []):
				var kind: int = Deposits.FILE_NAMES[source]
				if found.has(kind):
					best = maxi(best, found[kind][1])
			if best > 0:
				s.sources[name] = best
		_build(s, rng)
		s.warehouses = roundi(Hardship.usual_warehouses(s.population, s.type) * rng.randf_range(0.6, 1.3))
		if s.type >= Config.TOWN_TYPE:
			s.warehouses = maxi(s.warehouses, 1)
		s.granaries = 1 if s.type >= 4 else 0
		s.market_hall = s.type >= 4 or (s.type == 3 and rng.randf() < 0.3)
		s.goods = {}
		for name in Goods.traded():
			s.goods[name] = minf(floorf(need(s, name) * rng.randf_range(6.0, 16.0)), capacity(s, name))
		s.goods[Goods.MONEY] = roundf(s.population * Config.STARTING_MONEY * rng.randf_range(0.5, 1.5))
	find_neighbours()

## Works out which places are near enough to trade.
func find_neighbours() -> void:
	_near = {}
	_links_cache = {}
	var reach := Config.TRADE_REACH * Config.DETAIL  # in tiles
	var buckets := {}
	for s in _list:
		if not s.gone:
			buckets.get_or_add(s.pos / reach, []).append(s)
	for s in _list:
		if s.gone:
			continue
		var close := []
		var at := s.pos / reach
		for y in range(at.y - 1, at.y + 2):
			for x in range(at.x - 1, at.x + 2):
				for other: Settlement in buckets.get(Vector2i(x, y), []):
					if other != s and Vector2(other.pos - s.pos).length() <= reach:
						close.append(other)
		close.sort_custom(func(a: Settlement, b: Settlement) -> bool:
			return Vector2(a.pos - s.pos).length_squared() < Vector2(b.pos - s.pos).length_squared())
		_near[s] = close.slice(0, Config.TRADE_NEIGHBOURS)

# ---------- Buildings ----------

## Puts up the workshops a place would have: enough for itself and a little to
## sell, more readily where the materials lie close by.
func _build(s: Settlement, rng: RandomNumberGenerator) -> void:
	s.buildings = {}
	var coastal := s.coastal
	var thousands := s.population / 1000.0
	for industry: Dictionary in Goods.industries():
		if s.type < industry.min_type or s.type > industry.max_type:
			continue
		var needs: String = industry.get("needs", "")
		if needs == "coast" and not coastal:
			continue
		if needs == "fields":
			if s.sources.has(industry.makes) or (s.fertility >= 0.9 and rng.randf() < 0.35):
				s.buildings[industry.name] = 1 + rng.randi() % 3
			continue
		var local := false  # a main ingredient is gathered or made here
		for input: String in industry.uses:
			if s.sources.has(input) or (input == "Grapes" and s.buildings.has("Vineyard")) \
					or (input == "Wool" and s.farm_animals.get("Sheep", 0) > 500) \
					or (input == "Hides" and s.total_animals() > 500):
				local = true
			break
		if not local and s.type < Config.TOWN_TYPE:
			continue
		var wanted: float = thousands * Goods.info(industry.makes).need_per_1000 / industry.per_week
		if local:
			wanted = wanted * 2.0 + 0.6
		elif wanted < 0.5 and rng.randf() > 0.15:
			continue
		var number := int(wanted + rng.randf())
		if s.type >= Config.CITY_STATE_TYPE:
			number = maxi(number, 1)  # a great city has every kind of craft
		if number > 0:
			s.buildings[industry.name] = number
	_count_industry_use(s)

## How fully each kind of worker can be found: [craftsmen, labourers].
static func staffing(s: Settlement) -> Dictionary:
	var wanted := {"craftsmen": 0.0, "labourers": 0.0}
	for name: String in s.buildings:
		var industry := Goods.industry(name)
		wanted[industry.labour] += s.buildings[name] * industry.workers
	var there := {"craftsmen": s.class_total(Pop.SocialClass.MIDDLE),
		"labourers": s.class_total(Pop.SocialClass.SLAVE) + s.class_total(Pop.SocialClass.LOW)}
	var share := {}
	for kind: String in wanted:
		share[kind] = 1.0 if wanted[kind] <= 0.0 else minf(there[kind] * Config.WORKFORCE_SHARE / wanted[kind], 1.0)
	return share

## Works out what a place's workshops want each week.
func _count_industry_use(s: Settlement) -> Dictionary:
	s.industry_use = {}
	if s.buildings.is_empty():
		return {}
	var staff := staffing(s)
	for name: String in s.buildings:
		var industry := Goods.industry(name)
		for input: String in industry.uses:
			s.industry_use[input] = s.industry_use.get(input, 0.0) \
				+ s.buildings[name] * industry.per_week * industry.uses[input] * staff[industry.labour] * quality(s, name)
	return staff

## A week's work: each kind of building makes what its stores and workers allow.
func _work(s: Settlement, staff: Dictionary) -> void:
	s.industry_report = {}
	if s.buildings.is_empty():
		return
	for industry: Dictionary in Goods.industries():
		var number: int = s.buildings.get(industry.name, 0)
		if number == 0:
			continue
		var full: float = number * industry.per_week * quality(s, industry.name)
		var made: float = full * staff[industry.labour] * (1.0 - Hardship.OUTPUT[Hardship.severity] * Hardship.pinch(s))
		# No more than there is room for.
		made = minf(made, maxf(capacity(s, industry.makes) - s.goods.get(industry.makes, 0.0), 0.0))
		for input: String in industry.uses:
			made = minf(made, s.goods.get(input, 0.0) / industry.uses[input])
		for input: String in industry.uses:
			s.goods[input] = maxf(s.goods.get(input, 0.0) - made * industry.uses[input], 0.0)
		s.goods[industry.makes] = s.goods.get(industry.makes, 0.0) + made
		s.industry_report[industry.name] = [made, made / full]

## How much more a town's improved workshops of a kind turn out.
static func quality(s: Settlement, industry: String) -> float:
	return 1.0 + Config.WORKSHOP_GAIN * s.improved.get(industry, 0)

# ---------- What a place has, needs and can hold ----------

## Units of a resource a place uses in a week.
static func need(s: Settlement, name: String) -> float:
	return s.population / 1000.0 * Goods.info(name).get("need_per_1000", 0.0) + s.industry_use.get(name, 0.0)

## Units that fit: an equal share of the town's storehouses for each resource,
## and never less than half a year's use.
static func capacity(s: Settlement, name: String) -> float:
	var info := Goods.info(name)
	var room: float = Hardship.store_room(s) / Goods.traded().size()
	return floorf(maxf(room * _per_m3(info), need(s, name) * Config.SHORT_WEEKS))

## Units to a cubic metre of storehouse. Heavy goods are limited by what a floor
## can bear, not by how small they are.
static func _per_m3(info: Dictionary) -> float:
	return minf(info.kg_per_m3, Config.STORE_MAX_KG_PER_M3) / info.kg_per_unit

## What a unit of a resource fetches here: dearer the shorter the town is of it,
## from a quarter to four times its usual worth.
static func price(s: Settlement, name: String) -> float:
	return price_at(Goods.info(name).value, need(s, name), s.goods.get(name, 0.0))

## The price of a good of this usual value, where this much is needed a week and
## this much is in store.
static func price_at(value: float, weekly: float, stock: float) -> float:
	var wanted := weekly * Config.RESERVE_WEEKS
	if wanted < 1.0:
		return value * (0.6 if stock >= 1.0 else 1.0)
	return value * clampf(sqrt(wanted / maxf(stock, 1.0)), 0.25, 4.0)

## Stock beyond what the town keeps for itself: what it offers to others.
static func surplus(s: Settlement, name: String) -> float:
	return floorf(maxf(s.goods.get(name, 0.0) - need(s, name) * Config.RESERVE_WEEKS, 0.0))

## Units a week gathered locally.
static func output(s: Settlement, name: String) -> float:
	var info := Goods.info(name)
	var made := 0.0
	if s.sources.has(name):  # more people work a source harder, up to a point
		made += info.output_per_source[s.sources[name]] * _hands(s)
	for animal: String in info.get("herd", {}):
		made += s.farm_animals.get(animal, 0) * info.herd[animal]
	return made

## How hard a place can work its sources: more with more people, up to a point,
## while an outpost is there for nothing else.
static func _hands(s: Settlement) -> float:
	return Config.OUTPOST_HANDS if s.type == 0 else clampf(sqrt(s.population / 1000.0), 1.0, 6.0)

# ---------- A week ----------

## Each town's spare and missing units this week, in the order of Goods.traded(),
## so that haggling doesn't have to work them out again for every pair.
var _spare := {}
## Settlement -> what it is still short of this week.
var _missing := {}

## The week's work is heavy, so it can be done in slices, one a frame: see
## step(). "spread" false does it all at once, as the tests do.
var _queue: Array[Callable] = []
var _use := PackedFloat64Array()   ## household use per 1,000, by resource
var _room := PackedFloat64Array()  ## storehouse units per cubic metre of share
## Herds' produce being worked out this week.
var _herds: Array = []

## Towns shop around every this many weeks; goods are made and used every week.
const TRADE_EVERY := 2
## Whether this is one of those weeks.
var _trading := true

## The week's market work is split into this many parts.
const SLICES := 10
## Longest a single part has taken, in milliseconds.
var _worst_ms := 0.0
## Time spent on the market this season, in milliseconds.
var _spent_ms := 0.0

## Starts a week of the market.
func tick(network: TradeNetwork, week := 0, spread := false) -> void:
	flush()
	if spread and week % 13 == 0 and _spent_ms > 0.0:  # a line in the log each season
		GameLog.write("TIME", "Weekly market: %.0f ms a week over several frames, slowest frame %.1f ms" % [
			_spent_ms / 13.0, _worst_ms])
		_spent_ms = 0.0
		_worst_ms = 0.0
	var goods := Goods.traded()
	_use.clear()
	_room.clear()
	_herds.clear()
	for name in goods:
		var info := Goods.info(name)
		_use.append(info.get("need_per_1000", 0.0))
		_room.append(_per_m3(info))
		_herds.append(info.get("herd", {}))
	_spare.clear()
	_missing.clear()
	_trading = week % TRADE_EVERY == 0
	for k in SLICES:
		_queue.append(_produce.bind(k))
	if _trading:
		_queue.append(_relink.bind(network, week))
		_queue.append(_trace.bind(week))
		for k in SLICES:
			_queue.append(_haggle.bind(k))
	_queue.append(_abroad.bind(week))
	if week % 13 == 0:
		last_season = season
		season = {}
	if week > 0 and week % Config.DEMAND_EVERY_WEEKS == 0:
		_queue.append(_demand_tribute.bind(week))
	if not spread:
		flush()

## How many slices of the week's work are still waiting.
func pending() -> int:
	return _queue.size()

## Does the next slice of the week's work, if any is waiting.
func step() -> void:
	if _queue.is_empty():
		return
	var started := Time.get_ticks_usec()
	_queue.pop_front().call()
	var ms := (Time.get_ticks_usec() - started) / 1000.0
	_worst_ms = maxf(_worst_ms, ms)
	_spent_ms += ms

## Finishes any market work still waiting.
func flush() -> void:
	while not _queue.is_empty():
		step()

## Gathering and household use come first, then the workshops.
func _produce(slice: int) -> void:
	var _p := Profiler.fn("Market._produce")
	var goods := Goods.traded()
	var kinds := goods.size()
	for n in range(slice, _list.size(), SLICES):
		var s := _list[n]
		if s.gone:
			continue
		if _trading:  # the deals shown are those since the last time round
			s.deals.clear()
			s.relay = {}
		var staff := _count_industry_use(s)
		var workers := _hands(s)
		var thousands := s.population / 1000.0
		var share: float = Hardship.store_room(s) / kinds
		var without := 0.0
		var used := 0
		s.lacking = {}
		for i in kinds:
			var name := goods[i]
			var made := 0.0
			if s.sources.has(name):
				made = Goods.info(name).output_per_source[s.sources[name]] * workers
			for animal: String in _herds[i]:
				made += s.farm_animals.get(animal, 0) * _herds[i][animal]
			var needed: float = thousands * _use[i] + s.industry_use.get(name, 0.0)
			var wanted: float = thousands * _use[i]
			if wanted >= 0.5:  # what households went without
				used += 1
				var missed := clampf((wanted - s.goods.get(name, 0.0) - made) / wanted, 0.0, 1.0)
				without += missed
				if missed > 0.25:
					s.lacking[name] = missed
			s.goods[name] = clampf(s.goods.get(name, 0.0) + made - wanted, 0.0,
				floorf(maxf(share * _room[i], needed * Config.SHORT_WEEKS)))
		# Smoothed, so one bad week isn't a crisis.
		s.shortfall = lerpf(s.shortfall, without / used if used > 0 else 0.0, 0.25)
		_work(s, staff)
		var spare := PackedFloat64Array()
		var missing := PackedFloat64Array()
		spare.resize(kinds)
		missing.resize(kinds)
		for i in kinds:
			var needed: float = thousands * _use[i] + s.industry_use.get(goods[i], 0.0)
			var stock: float = s.goods[goods[i]]
			spare[i] = floorf(maxf(stock - needed * Config.RESERVE_WEEKS, 0.0))
			missing[i] = floorf(needed * Config.RESERVE_WEEKS - stock) if stock < needed * Config.SHORT_WEEKS else 0.0
		_spare[s] = spare
		_missing[s] = missing
		_mint(s)

## Refreshes the links if due and passes shortages along them.
func _relink(network: TradeNetwork, week: int) -> void:
	var _p := Profiler.fn("Market._relink")
	if _links_cache.is_empty() or week % 8 == 0:
		_links_cache = _links(network)

## Word of shortages passes along those links.
func _trace(week: int) -> void:
	var _p := Profiler.fn("Market._trace")
	_pass_on(_links_cache, _use, week / TRADE_EVERY)  # goods take turns by trading week

## Each place short of something shops around those it deals with.
func _haggle(slice: int) -> void:
	var _p := Profiler.fn("Market._haggle")
	var kinds := Goods.traded().size()
	for n in range(slice, _list.size(), SLICES):
		var s := _list[n]
		if s.gone:
			continue
		var missing: PackedFloat64Array = _missing[s]
		var wanted: Array[int] = []
		for i in kinds:
			if missing[i] >= 1.0:
				wanted.append(i)
		if wanted.is_empty():
			continue
		for seller: Settlement in _links_cache[s]:
			var offered: PackedFloat64Array = _spare[seller]
			for i in wanted:
				if offered[i] >= 1.0 and _missing[s][i] >= 1.0:
					_buy(s, seller, i)

# ---------- Beyond the map ----------

## Whether foreign ships put in at a place.
static func is_port(s: Settlement) -> bool:
	return s.coastal and (s.harbour or s.type >= Config.TOWN_TYPE) and not s.blockaded

## Now and then foreign ships put into a port. They sell what is scarce there,
## dearly, and buy what it has too much of, cheaply.
func _abroad(week: int) -> void:
	var _p := Profiler.fn("Market._abroad")
	# Foreign ships pay well when coin is scarce here, and poorly when it is not.
	var held := 0.0
	var people := 0
	for s in _list:
		if not s.gone:
			held += s.goods.get(Goods.MONEY, 0.0)
			people += s.population
	var pays := Config.ABROAD_PAYS * Bills.foreign_price(held / maxi(people, 1))
	for n in _list.size():
		if (n + week) % Config.ABROAD_EVERY != 0:
			continue
		var s := _list[n]
		if s.gone or not is_port(s):
			continue
		var holds := Config.ABROAD_UNITS * (2 if s.harbour else 1)
		# What it has most to spare goes first, so there is coin to buy with.
		var spare := Goods.traded().filter(func(g: String) -> bool: return surplus(s, g) >= 1.0)
		spare.sort_custom(func(a: String, b: String) -> bool: return surplus(s, a) > surplus(s, b))
		for good: String in spare.slice(0, 2):
			var units := floorf(minf(surplus(s, good), holds))
			var coins := floorf(units * Goods.info(good).value * pays)
			if coins < 1.0:
				continue
			s.goods[good] -= units
			s.goods[Goods.MONEY] = s.goods.get(Goods.MONEY, 0.0) + coins
			abroad_coin += coins
			Purse.note("foreign ships buy", coins)
			var duty := floorf(coins * Taxes.HARBOUR_DUTY)  # the port takes its share of them too
			s.goods[Goods.MONEY] += duty
			Purse.note("harbour duty", duty)
			abroad_coin += duty
			s.deals.append({"text": "Sold %d %s to foreign ships for %d drachmae" % [units, good.to_lower(), coins]})
		for good: String in Config.ABROAD_GOODS:
			var short: float = need(s, good) * Config.RESERVE_WEEKS - s.goods.get(good, 0.0)
			var each: float = Goods.info(good).value * Config.ABROAD_SELLS
			var units := floorf(minf(minf(short, holds), s.goods.get(Goods.MONEY, 0.0) / each))
			if units < 1.0:
				continue
			var coins := floorf(units * each)
			s.goods[good] = s.goods.get(good, 0.0) + units
			s.goods[Goods.MONEY] -= coins
			abroad_coin -= coins
			Purse.note("foreign ships sell", -coins)
			s.deals.append({"text": "Bought %d %s from foreign ships for %d drachmae" % [units, good.to_lower(), coins]})

# ---------- What moves where ----------

## Notes goods carried from one zone to another, for the trade routes map.
func carried(from: Settlement, to: Settlement, good: String, units: float) -> void:
	var a := from.overlord if from.overlord != null else from
	var b := to.overlord if to.overlord != null else to
	if a == b or units <= 0.0:
		return
	var load: Dictionary = season.get_or_add([a, b], {})
	load[good] = load.get(good, 0.0) + units

## The goods most carried from one zone centre to another lately, in words.
func carried_words(from: Settlement, to: Settlement) -> String:
	var total := {}
	for held: Dictionary in [last_season, season]:
		var load: Dictionary = held.get([from, to], {})
		for good: String in load:
			total[good] = total.get(good, 0.0) + load[good]
	var goods := total.keys()
	goods.sort_custom(func(a: String, b: String) -> bool: return total[a] > total[b])
	return Caravans.words(goods.slice(0, 4).reduce(func(out: Dictionary, good: String) -> Dictionary:
		out[good] = total[good]
		return out, {}))

## What a zone has sent and taken in lately: [words, other centre], busiest first.
func traffic(centre: Settlement) -> Array:
	var found := {}  # other centre -> true
	for held: Dictionary in [last_season, season]:
		for pair: Array in held:
			if pair[0] == centre or pair[1] == centre:
				found[pair[1] if pair[0] == centre else pair[0]] = true
	var lines := []
	for other: Settlement in found:
		var parts := PackedStringArray()
		var out := carried_words(centre, other)
		var back := carried_words(other, centre)
		if out != "":
			parts.append("sends " + out)
		if back != "":
			parts.append("takes " + back)
		lines.append(["%s: %s" % [other.title, "; ".join(parts)], other, _volume(centre, other) + _volume(other, centre)])
	lines.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return lines.map(func(line: Array) -> Array: return [line[0], line[1]])

## Units carried one way lately.
func _volume(from: Settlement, to: Settlement) -> float:
	var total := 0.0
	for held: Dictionary in [last_season, season]:
		for units: float in held.get([from, to], {}).values():
			total += units
	return total

# ---------- Tribute ----------

## Whom a place must answer to when tribute is called for, or null.
static func lord_of(s: Settlement) -> Settlement:
	if s.suzerain != null:
		return s.suzerain
	if s.holder != null:
		return s.holder
	if s.status == Settlement.Status.SATELLITE or s.status == Settlement.Status.OCCUPIED_SATELLITE:
		return s.parent
	return null

## Each month lords call on their subjects for something they are short of, or
## can sell onwards, and otherwise for silver.
func _demand_tribute(week: int) -> void:
	var _p := Profiler.fn("Market._demand_tribute")
	var goods := Goods.traded()
	for s in _list:
		var lord := lord_of(s)
		if lord == null or lord == s:
			continue
		var amount := ceilf(s.population / 1000.0 * Config.DEMAND_PER_1000)
		var chosen := -1
		var most := 0.0
		for i in goods.size():
			var worth: float = minf(minf(_missing[lord][i], _spare[s][i]), amount)
			if worth > most:
				most = worth
				chosen = i
		var parts := PackedStringArray()
		var paid := 0.0
		if chosen >= 0:
			_move(s, lord, chosen, most)
			paid = most
			parts.append("%d %s" % [int(most), goods[chosen].to_lower()])
		var coins := floorf(minf(amount - paid, s.goods.get(Goods.MONEY, 0.0)))
		if coins >= 1.0:
			s.goods[Goods.MONEY] -= coins
			lord.goods[Goods.MONEY] = lord.goods.get(Goods.MONEY, 0.0) + coins
			paid += coins
			parts.append("%d drachma%s" % [int(coins), "" if int(coins) == 1 else "s"])
		var unmet := paid < amount * 0.5
		var asked := goods[chosen].to_lower() if chosen >= 0 else "silver"
		var given := " and ".join(parts) if not parts.is_empty() else "nothing"
		if s.suzerain != null:
			s.loyalty = maxf(s.loyalty - (Config.DEMAND_UNMET_LOYALTY if unmet else Config.DEMAND_PAID_LOYALTY), 0.0)
		elif unmet:
			for p in s.pops:
				p.satisfaction = maxf(p.satisfaction - 1.0, 0.0)
		var tail := ", less than half" if unmet else ""
		_note(s, week, "%s demanded %d in %s: sent %s%s" % [lord.title, int(amount), asked, given, tail], lord)
		_note(lord, week, "Asked %s for %d in %s: received %s%s" % [s.title, int(amount), asked, given, tail], s)

## Keeps the last few demands, the latest week first.
func _note(s: Settlement, week: int, text: String, other: Settlement) -> void:
	if s.tribute_heard != week:
		s.tribute_heard = week
		while s.tribute_log.size() > 8:
			s.tribute_log.pop_back()
	s.tribute_log.push_front({"text": text, "with": other})
	if s.tribute_log.size() > 24:
		s.tribute_log.pop_back()

## Who deals with whom: near neighbours and trade partners, in both directions,
## leaving out those on bad terms.
func _links(network: TradeNetwork) -> Dictionary:
	var sets := {}
	for s in _list:
		if not s.gone:
			sets[s] = {}
	# Every road and sea link sorted by town in one pass: asking the network town
	# by town read the whole list hundreds of times and stalled the game.
	var far := {}  # settlement -> the other ends of its routes
	if network != null:
		for routes: Array in [network.land, network.sea]:
			for link: Array in routes:
				for end in 2:
					if not far.has(link[end]):
						far[link[end]] = []
					far[link[end]].append(link[1 - end])
	for s: Settlement in sets:
		var others: Array = _near.get(s, [])
		if s.overlord == null and far.has(s):
			others = others.duplicate()
			others.append_array(far[s])
		for other: Settlement in others:
			if not other.gone and not sets[s].has(other) and Diplomacy.will_trade(s, other):  # not twice
				sets[s][other] = true
				sets[other][s] = true
	var links := {}
	for s: Settlement in sets:
		links[s] = sets[s].keys()
	return links

## Shortages travel down the chain of places towards whoever has the goods: each
## one on the way asks for half as much as the one before, to sell onwards.
func _pass_on(links: Dictionary, use: PackedFloat64Array, week: int) -> void:
	var goods := Goods.traded()
	_relay_asked.resize(goods.size())
	for i in goods.size():
		# Half the chains are traced each week; the rest stand as they were.
		if i % 2 != week % 2 and _relay_asked[i] != null:
			_apply_relay(i, _relay_asked[i], use)
			continue
		_relay_asked[i] = {}
		var short: Array[Settlement] = []
		var frontier: Array[Settlement] = []
		var nearer := {}  # settlement -> its next step towards a supplier
		var steps := {}
		for s in _list:
			if s.gone:
				continue
			if _missing[s][i] >= 1.0:
				short.append(s)
			if _spare[s][i] >= Config.RELAY_WORTH_FETCHING:
				frontier.append(s)
				steps[s] = 0
		if short.is_empty() or frontier.is_empty():
			continue
		for hop in range(1, Config.RELAY_LINKS + 1):
			var further: Array[Settlement] = []
			for s in frontier:
				for other: Settlement in links[s]:
					if not steps.has(other):
						steps[other] = hop
						nearer[other] = s
						further.append(other)
			frontier = further
		var asked: Dictionary = _relay_asked[i]
		for s in short:
			if steps.get(s, 0) < 2:  # no one has it, or a neighbour does
				continue
			var amount: float = _missing[s][i]
			var via: Settlement = nearer[s]
			while steps[via] > 0:
				amount *= Config.RELAY_SHARE
				asked[via] = maxf(asked.get(via, 0.0), amount)
				via = nearer[via]
		_apply_relay(i, asked, use)

## Raises what go-between places ask for, so they can pass goods on.
func _apply_relay(i: int, asked: Dictionary, use: PackedFloat64Array) -> void:
	var goods := Goods.traded()
	for via: Settlement in asked:
		var needed: float = via.population / 1000.0 * use[i] + via.industry_use.get(goods[i], 0.0)
		if via.gone or not _missing.has(via):
			continue  # swallowed by a city since the chain was traced
		if _missing[via][i] >= 1.0:
			continue  # short itself, and already asking
		var target := floorf(needed * Config.RESERVE_WEEKS + asked[via])
		var wanted: float = floorf(target - via.goods[goods[i]])
		wanted = minf(wanted, floorf(capacity(via, goods[i]) - via.goods[goods[i]]))
		if wanted >= 1.0:
			_missing[via][i] = wanted
			via.relay[goods[i]] = floorf(asked[via])

## Silver is struck into coin when the treasury runs low.
func _mint(s: Settlement) -> void:
	var coins: float = s.goods.get(Goods.MONEY, 0.0)
	if coins >= s.population * Config.MINT_BELOW:
		return
	for name in Goods.traded():
		var info := Goods.info(name)
		if info.get("mints", "") != Goods.MONEY:
			continue
		var used := floorf(minf(s.goods.get(name, 0.0), ceilf(s.population * Config.STARTING_MONEY - coins)))
		if used >= 1.0:
			s.goods[name] -= used
			s.goods[Goods.MONEY] = coins + used * info.mint_yield
			Purse.note("new coin struck", used * info.mint_yield)
			s.deals.append({"text": "Struck %d drachmas from silver" % int(used * info.mint_yield)})

## Buys what it can of one resource: first by swapping goods the seller is short
## of, then with coin.
func _buy(buyer: Settlement, seller: Settlement, kind: int) -> void:
	var goods := Goods.traded()
	var name := goods[kind]
	var units := floorf(minf(_missing[buyer][kind], _spare[seller][kind]))
	if units < 1.0:
		return
	var unit_value: float = Goods.info(name).value
	var owed := units * unit_value
	var swapped := {}  # kind -> units given in exchange
	var mine: PackedFloat64Array = _spare[buyer]
	var theirs: PackedFloat64Array = _missing[seller]
	for other in goods.size():
		if owed < 1.0:
			break
		if other == kind or mine[other] < 1.0 or theirs[other] < 1.0:
			continue
		var worth: float = Goods.info(goods[other]).value
		var give := floorf(minf(minf(mine[other], theirs[other]), owed / worth))
		if give >= 1.0:
			swapped[other] = give
			owed -= give * worth
	var coins := floorf(minf(owed, buyer.goods.get(Goods.MONEY, 0.0)))
	var bought := floorf((units * unit_value - owed + coins) / unit_value)
	if bought < 1.0:
		return
	carried(seller, buyer, name, bought)
	_move(seller, buyer, kind, bought)
	var paid := PackedStringArray()
	for other: int in swapped:
		_move(buyer, seller, other, swapped[other])
		paid.append("%d %s" % [int(swapped[other]), goods[other].to_lower()])
	if coins > 0.0:
		buyer.goods[Goods.MONEY] -= coins
		seller.goods[Goods.MONEY] = seller.goods.get(Goods.MONEY, 0.0) + coins
		paid.append("%d drachma%s" % [int(coins), "" if int(coins) == 1 else "s"])
	var cost := " and ".join(paid)
	buyer.deals.append({"text": "Bought %d %s from %s for %s" % [int(bought), name.to_lower(), seller.title, cost],
		"with": seller})
	seller.deals.append({"text": "Sold %d %s to %s for %s" % [int(bought), name.to_lower(), buyer.title, cost],
		"with": buyer})

## Carries units of a resource from one place to another.
func _move(from: Settlement, to: Settlement, kind: int, units: float) -> void:
	var name := Goods.traded()[kind]
	from.goods[name] -= units
	to.goods[name] += units
	_spare[from][kind] = maxf(_spare[from][kind] - units, 0.0)
	_missing[to][kind] = maxf(_missing[to][kind] - units, 0.0)
