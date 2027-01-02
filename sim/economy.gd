class_name Economy
extends RefCounted
## Runs one week at a time: farms and herds produce food, surplus is carried to
## those who are short, people eat, and populations grow or shrink.

var short_count := 0      ## settlements that went hungry last week
var riots: Array = []     ## this week's: [settlement, news]
## This week's news lines.
var news: PackedStringArray = []
var blighted: Array = []  ## places struck this week
var shop_news: Array = []  ## this week's workshop changes: [settlement, news]
## Random numbers for unrest and blight.
var _rng := RandomNumberGenerator.new()
## Sea routes, for trade by ship.
var sea_lanes: SeaLanes
## The weather, once a game is under way.
var nature: Nature
var omens: Omens  ## boons that fatten a harvest
## Trading partners.
var network: TradeNetwork
## The goods market.
var market: Market
var spread_work := false  ## true in play: the market's week runs over a few frames
## Used to change populations.
var _manager: SettlementManager
## Every settlement.
var _list: Array[Settlement]
## World seed, for repeatable harvests.
var _seed: int

## Sets up the economy for a world.
func _init(manager: SettlementManager, world_seed: int, lanes: SeaLanes) -> void:
	_manager = manager
	_list = manager.list
	_seed = world_seed
	_rng.seed = hash([world_seed, "unrest"])
	sea_lanes = lanes

## Now and then rot takes the standing crop and the granaries of a whole district.
func _blight(week: int) -> void:
	blighted.clear()
	if week % 52 != 15 or _rng.randf() >= Hardship.BLIGHT[Hardship.severity] or _list.is_empty():
		return
	var centre := _list[_rng.randi() % _list.size()]
	if centre.gone:
		centre = centre.absorbed_by
	var reach := Hardship.BLIGHT_KM * 1000.0 / Config.TILE_METRES
	for s in _list:
		if not s.gone and Vector2(s.pos - centre.pos).length() <= reach:
			s.food *= Hardship.blight_keeps(s)
			s.blighted_until = week + 26
			blighted.append(s)
	news.append("Blight strikes the country around %s: the harvest is lost and stores rot." % centre.title)

## Runs one week of harvest, trade, eating and growth.
func tick(week: int) -> void:
	for job in jobs(week):
		job.call()

## The week's work in parts, to be run in this order. Together they are tick.
func jobs(week: int) -> Array[Callable]:
	return [_gather.bind(week), _trade, _eat_and_grow, _finish.bind(week)]

## Blight, crops, herds and fish.
func _gather(week: int) -> void:
	var _p := Profiler.fn("Economy.gather")
	news.clear()
	_blight(week)
	var produced := _harvest_share(week % 52)
	var season := week % 52 / 13
	for n in _list.size():
		var s := _list[n]
		if s.gone:
			continue
		s.traded = 0.0
		s.food_coin = 0.0
		var crop := 0.0
		if produced > 0.0:
			# Fields with nobody to work them yield nothing.
			var hectares := minf(s.farmland_hectares, s.population * Config.HECTARES_ONE_PERSON_CAN_WORK)
			crop = hectares * Config.FARM_TONNES_PER_HECTARE * s.fertility * produced * _luck(week / 52, n)
			if nature != null:
				crop *= nature.harvest(s, week / 52)
			if omens != null:
				crop *= omens.factor(s.overlord if s.overlord != null else s, "harvest")
			if week < s.blighted_until:
				crop *= 0.1
		var herds := 0.0
		for kind in s.farm_animals:
			herds += s.farm_animals[kind] * Config.ANIMAL_FOOD_KG[kind]
		# Never more beasts than there are people to tend them.
		herds = minf(herds, s.population * 60.0) / 52000.0 * (1.2 if season < 2 else 0.8)
		s.produced = (crop + herds) * s.work_factor()
		s.food += s.produced
		if s.coastal and not s.blockaded:  # the boats go out all year
			s.food += s.food_need() * (Config.FISH_AT_DOCKS if s.harbour else Config.FISH_FROM_SHORE)
## Food moves by cart and ship.
func _trade() -> void:
	_trade_over_land()
	_trade_between_towns()
	_trade_by_sea()

## The workshops, then the market.
func _finish(week: int) -> void:
	shop_news = Workshops.week(_list, week, _rng)
	if market != null:
		market.tick(network, week, spread_work)

## The share of the year's crop brought in during this week.
func _harvest_share(week: int) -> float:
	if week < 13:
		return 0.05 / 13.0       # early greens
	if week >= 16 and week < 26:
		return 0.7 / 10.0        # the grain harvest
	if week >= 26 and week < 33:
		return 0.25 / 7.0        # olives and vines
	return 0.0

## Good and bad years: the same for a given world, so saves replay the same.
func _luck(year: int, n: int) -> float:
	var everyone := absi(hash([_seed, year])) % 1000 / 999.0
	var local := absi(hash([_seed, year, n])) % 1000 / 999.0
	return lerpf(Hardship.BAD_YEAR[Hardship.severity], 1.18, everyone) * lerpf(0.92, 1.08, local)

# ---------- Trade ----------

## Settlements that share carts: a zone, plus the outlying places supplied by
## one of its towns. Keys are the zone centres.
func trade_groups() -> Dictionary:
	var groups := {}
	for s in _list:
		if s.gone:
			continue
		var centre := s.overlord if s.overlord != null else s
		if s.overlord == null and s.type < Config.ZONE_MIN_TYPE and s.parent != null and s.parent.island == s.island:
			centre = s.parent.overlord if s.parent.overlord != null else s.parent
		if not groups.has(centre):
			groups[centre] = []
		groups[centre].append(s)
	return groups

## Tonnes of food a place wants brought in.
func _wanted(s: Settlement) -> float:
	return maxf(s.food_need() * Config.TRADE_TOP_UP_WEEKS - s.food, 0.0)

## Tonnes of food a place can give away.
func _spare(s: Settlement) -> float:
	return maxf(s.food - s.food_need() * Config.TRADE_KEEP_WEEKS, 0.0)

## Surplus moves by ox cart, barge and road. Some is eaten on the way.
func _trade_over_land() -> void:
	var _p := Profiler.fn("Economy._trade_over_land")
	var groups := trade_groups()
	for centre: Settlement in groups:
		var members: Array = groups[centre]
		var wanted := 0.0
		var spare := 0.0
		for s: Settlement in members:
			wanted += _wanted(s)
			spare += _spare(s)
		var sent := minf(wanted, spare)
		if sent <= 0.0:
			continue
		for s: Settlement in members:
			var want := _wanted(s)
			var give := _spare(s)
			if want > 0.0:
				var km := Vector2(s.pos - centre.pos).length() * Config.TILE_METRES / 1000.0
				var arrives := sent * want / wanted * (1.0 - minf(km * Config.CART_LOSS_PER_KM, 0.6))
				s.food += arrives
				s.traded += arrives
			elif give > 0.0:
				var taken := sent * give / spare
				s.food -= taken
				s.traded -= taken

## A zone that is still short buys from a neighbouring town's zone by road.
func _trade_between_towns() -> void:
	var _p := Profiler.fn("Economy._trade_between_towns")
	if network == null:
		return
	var groups := trade_groups()
	for link: Array in network.land:
		for way: Array in [[link[0], link[1]], [link[1], link[0]]]:
			if not groups.has(way[0]) or not groups.has(way[1]):
				continue
			var wanted := 0.0
			var spare := 0.0
			for s: Settlement in groups[way[0]]:
				wanted += _wanted(s)
			for s: Settlement in groups[way[1]]:
				spare += maxf(s.food - s.food_need() * Config.SEA_KEEP_WEEKS, 0.0)
			var sent := minf(wanted, spare)
			if sent <= 0.001:
				continue
			var sellers := {}
			var buyers := {}
			for s: Settlement in groups[way[1]]:
				sellers[s] = maxf(s.food - s.food_need() * Config.SEA_KEEP_WEEKS, 0.0)
			for s: Settlement in groups[way[0]]:
				buyers[s] = _wanted(s)
			sent *= _sell_food(buyers, sellers, sent, food_price(wanted, spare))
			for s: Settlement in groups[way[1]]:
				var taken: float = sent * sellers[s] / spare
				s.food -= taken
				s.traded -= taken
			var arrives := sent * (1.0 - minf(link[2] * Config.CART_LOSS_PER_KM, 0.6))
			for s: Settlement in groups[way[0]]:
				var share := arrives * _wanted(s) / wanted
				s.food += share
				s.traded += share

## Coastal zones that are still short buy from other coasts, islands included.
func _trade_by_sea() -> void:
	var _p := Profiler.fn("Economy._trade_by_sea")
	if sea_lanes == null:
		return
	var groups := trade_groups()
	var ports := sea_lanes.ports_of(groups)
	for centre: Settlement in ports:
		var wanted := 0.0
		for s: Settlement in groups[centre]:
			wanted += _wanted(s)
		if wanted <= 0.0:
			continue
		for partner in sea_lanes.partners(centre, ports):
			var other: Settlement = partner[0]
			var spare := 0.0
			for s: Settlement in groups[other]:
				spare += maxf(s.food - s.food_need() * Config.SEA_KEEP_WEEKS, 0.0)
			var sent := minf(wanted, spare)
			if sent <= 0.0:
				continue
			var shut: bool = centre.blockaded or other.blockaded
			if not shut:  # nothing is paid for a cargo that can't sail
				var sellers := {}
				var buyers := {}
				for s: Settlement in groups[other]:
					sellers[s] = maxf(s.food - s.food_need() * Config.SEA_KEEP_WEEKS, 0.0)
				for s: Settlement in groups[centre]:
					buyers[s] = _wanted(s)
				sent *= _sell_food(buyers, sellers, sent, food_price(wanted, spare))
			for s: Settlement in groups[other]:
				var taken := sent * maxf(s.food - s.food_need() * Config.SEA_KEEP_WEEKS, 0.0) / spare
				s.food -= taken
				s.traded -= taken
			var loss := minf(partner[1] * Config.SHIP_LOSS_PER_KM, 0.5)
			# Good harbours at either end lose less to storms and spoiling.
			loss *= (0.6 if centre.harbour else 1.0) * (0.6 if other.harbour else 1.0)
			var arrives := sent * (1.0 - loss)
			if centre.blockaded or other.blockaded:
				arrives = 0.0  # seized or turned back
			var still := 0.0
			for s: Settlement in groups[centre]:
				still += _wanted(s)
			for s: Settlement in groups[centre]:
				var share := arrives * _wanted(s) / still if still > 0.0 else 0.0
				s.food += share
				s.traded += share
				s.by_sea += share
			wanted -= sent
			if wanted <= 0.001:
				break

## What a tonne of food fetches between zones: dearer when more is wanted than
## there is to spare, from half to twice the usual.
static func food_price(wanted: float, spare: float) -> float:
	return Config.FOOD_PRICE * clampf(sqrt(wanted / maxf(spare, 0.001)), 0.5, 2.0)

## Buyers pay sellers for food. "buyers" and "sellers" are {settlement: tonnes
## wanted or spare}. Returns the share of the food that is sent: all of it when
## paid for, less when the buyers are short of coin, since not every seller
## will give credit.
func _sell_food(buyers: Dictionary, sellers: Dictionary, tonnes: float, price: float) -> float:
	var _p := Profiler.fn("Economy._sell_food")
	var wanted := 0.0
	var spare := 0.0
	for s: Settlement in buyers:
		wanted += buyers[s]
	for s: Settlement in sellers:
		spare += sellers[s]
	var owed := tonnes * price
	if owed <= 0.0 or wanted <= 0.0 or spare <= 0.0:
		return 1.0
	var paid := 0.0
	for s: Settlement in buyers:
		# Coin is only ever in whole drachmae.
		var due := floorf(minf(owed * buyers[s] / wanted + _rng.randf(), s.goods.get(Goods.MONEY, 0.0)))
		if due >= 1.0:
			s.goods[Goods.MONEY] -= due
			s.food_coin -= due
			paid += due
	var left := paid
	var last: Settlement = null
	for s: Settlement in sellers:
		if sellers[s] <= 0.0:
			continue
		var share := minf(floorf(paid * sellers[s] / spare), left)
		s.goods[Goods.MONEY] = s.goods.get(Goods.MONEY, 0.0) + share
		s.food_coin += share
		left -= share
		last = s
	if last != null and left > 0.0:  # the odd coins
		last.goods[Goods.MONEY] += left
		last.food_coin += left
	var share := lerpf(Config.FOOD_ON_CREDIT, 1.0, clampf(paid / owed, 0.0, 1.0))
	if market != null:
		var from: Settlement = sellers.keys()[0]
		var to: Settlement = buyers.keys()[0]
		market.carried(from, to, "Food", tonnes * share)
	return share

# ---------- People ----------

## Feeds everyone, then grows or shrinks each population.
func _eat_and_grow() -> void:
	var _p := Profiler.fn("Economy._eat_and_grow")
	short_count = 0
	riots.clear()
	var fleeing: Array = []  # [town, people] leaving hunger behind
	for s in _list:
		if s.gone:
			continue
		var need := s.food_need()
		var eaten := minf(s.food, need)
		s.food -= eaten
		s.food = minf(s.food, need * Hardship.food_weeks(s))  # the rest spoils
		s.hunger = 1.0 - eaten / need if need > 0.0 else 0.0
		var change := 0.0
		if s.hunger > 0.01:
			short_count += 1
			change = -Config.STARVATION_RATE * Hardship.STARVE[Hardship.severity] * s.hunger
		elif s.food > need * Config.GROWTH_STORE_WEEKS:
			change = Config.GROWTH_RATE * s.growth_factor() * clampf(s.satisfaction() / 50.0, 0.2, 1.5) \
				* (1.0 - Hardship.GROWTH[Hardship.severity] * Hardship.pinch(s))
		for p in s.pops:
			if s.hunger > 0.01:
				p.satisfaction = maxf(p.satisfaction - 6.0 * s.hunger, 0.0)
			else:  # slowly back to what is usual for their place in life
				var usual: float = Config.USUAL_SATISFACTION[p.social_class]
				if s.is_occupied():
					usual -= Config.OCCUPATION_UNREST
				usual -= Hardship.MOOD[Hardship.severity] * Hardship.pinch(s)
				p.satisfaction = move_toward(p.satisfaction, usual, 0.5)
		var unrest := Hardship.riot(s, _rng)
		if unrest != "":
			riots.append([s, unrest])
		# Fractions of a person are carried over until they add up.
		s.growth += s.population * change
		var whole := int(s.growth)
		if whole != 0:
			s.growth -= whole
			if whole < 0 and s.hunger > 0.01:
				fleeing.append([s, roundi(-whole * Config.FAMINE_FLIGHT)])
			_manager.set_population(s, s.population + whole)
		else:
			_manager.changed.emit(s)
	_shelter(fleeing)

## The hungry who leave rather than die walk to the nearest fed town.
func _shelter(fleeing: Array) -> void:
	var reach := Config.FLIGHT_KM * 1000.0 / Config.TILE_METRES
	var havens := _list.filter(func(s: Settlement) -> bool:
		return not s.gone and s.type >= Config.TOWN_TYPE and s.hunger <= 0.01)
	for group: Array in fleeing:
		var from: Settlement = group[0]
		var best: Settlement = null
		for s: Settlement in havens:
			if s.island == from.island and s.pos.distance_to(from.pos) <= reach \
					and (best == null or s.pos.distance_squared_to(from.pos) < best.pos.distance_squared_to(from.pos)):
				best = s
		if best != null and group[1] > 0:
			_manager.set_population(best, best.population + int(group[1]))

## Moves settlements up or down a size as they grow or shrink. True if any did.
func reclassify() -> bool:
	var _p := Profiler.fn("Economy.reclassify")
	var any := false
	for s in _list:
		if s.type == 0 or s.gone:
			continue
		var old := s.type
		# A bit of slack on the way down, so places don't flicker between sizes.
		while s.type < 5 and s.population >= Config.PROMOTE_AT[s.type + 1]:
			s.type += 1
		while s.type > 1 and s.population < Config.PROMOTE_AT[s.type] * 0.8:
			s.type -= 1
		if s.type != old:
			any = true
			_manager.changed.emit(s)
	return any
