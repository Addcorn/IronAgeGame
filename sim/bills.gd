class_name Bills
extends RefCounted
## What a city must pay for week by week: soldiers in the field, ships at sea,
## and the upkeep of walls, temples and festivals. A city that can't pay loses
## men and its ships come home. Rich towns also spend abroad, on foreign goods
## and hired hands, so coin doesn't pile up for ever.
## The sums are made up for play (far below real wages, as coin is scarce here).

const SOLDIER := 0.1        ## drachmae a man a week in the field
const SHIP := 0.5           ## a ship a week (as for your own fleet)
const DESERT := 0.05        ## share of an unpaid army that goes home each week
const WALLS := 0.002        ## a week for each stretch (cell) of wall
const TEMPLE := 1.0         ## a week for each temple the city has raised
const FESTIVALS := 0.03     ## a week for each thousand people, from town size up
const PLENTY := 0.5         ## drachmae a head a town can hold before it spends freely
const SPENDS := 0.004       ## share of the coin above that which goes abroad each week
const WORLD_LEVEL := 0.35   ## drachmae a head, all towns together, that trade steers towards

## Drachmae a head held by all the towns together.
static func per_head(game: TerrainGame) -> float:
	var coin := 0.0
	var people := 0
	for s: Settlement in game.settlements:
		if not s.gone:
			coin += s.goods.get(Goods.MONEY, 0.0)
			people += s.population
	return coin / maxi(people, 1)

## Takes up to "due" from a town's coin and says how much was found.
static func _pay(s: Settlement, due: float, reason: String) -> float:
	var coin: float = s.goods.get(Goods.MONEY, 0.0)
	var paid := minf(floorf(due), floorf(coin))
	if paid <= 0.0:
		return 0.0
	s.goods[Goods.MONEY] = coin - paid
	Purse.note(reason, -paid)
	return paid

## Small sums are only asked for once they come to a whole coin: "due" is the
## weekly rate, and over many weeks the whole of it is collected.
static func _whole(due: float, at: int, who: int) -> float:
	return floorf((at + who) * due) - floorf((at + who - 1) * due)

## What a city pays each week as things stand: [name, drachmae, what it is].
static func weekly(game: TerrainGame, s: Settlement) -> Array:
	var i := game.settlements.find(s)
	var lines := []
	var walls := s.walled.size() * WALLS
	var temples: float = s.government.get("temples", []).size() * TEMPLE
	var festivals := s.population / 1000.0 * FESTIVALS if s.type >= Config.TOWN_TYPE else 0.0
	var men := 0
	for army: Dictionary in game.war.armies:
		if army.lord == War.CITY and int(army.home) == i and not game.war.at_home(army):
			men += int(army.men)
	var spare: float = maxf(s.goods.get(Goods.MONEY, 0.0) - s.population * PLENTY, 0.0)
	for row: Array in [["Walls", walls, "%d stretches of wall" % s.walled.size()],
			["Temples", temples, "Temples the city has raised"], ["Festivals", festivals, "The city's holy days"],
			["Soldiers' pay", men * SOLDIER, "%d men in the field" % men],
			["Spent abroad", spare * SPENDS, "A rich town buys foreign goods and hires help"]]:
		if row[1] >= 0.5:
			lines.append([row[0], roundi(row[1]), row[2]])
	return lines

const SHORT_FOOD := 8.0     ## weeks of food below which a town calls for help
const ENOUGH := 10.0        ## weeks of food it asks to be brought up to
const KEEP_VASSAL := 16.0   ## weeks a subject keeps back for itself
const KEEP_FRIEND := 26.0   ## weeks an ally keeps back

## Who owes whom, and who counts as which nation. Made once for all the towns
## that are short: asking every town about every other took seconds.
static func _kin(game: TerrainGame) -> Dictionary:
	var subjects := {}  # lord -> its subjects
	var peoples := {}   # a nation's number -> the numbers of its towns
	var nation_of := {}
	for i in game.settlements.size():
		var s: Settlement = game.settlements[i]
		if s.gone:
			continue
		var lord := Market.lord_of(s)
		if lord != null:
			if not subjects.has(lord):
				subjects[lord] = []
			subjects[lord].append(s)
		var x := game.settlements.find(game.leagues.nation(s))
		nation_of[s] = x
		if not peoples.has(x):
			peoples[x] = []
		peoples[x].append(i)
	return {"subjects": subjects, "peoples": peoples, "nation_of": nation_of}

## The towns of every nation that has signed a league or pact with this one's.
static func _friends(game: TerrainGame, s: Settlement, kin: Dictionary) -> Array:
	var x: int = kin.nation_of.get(s, -1)
	var nations := {}
	for entry: Dictionary in game.leagues.list:
		if x in entry.members:
			for y: int in entry.members:
				if y != x:
					nations[y] = true
	var numbers: Array = []
	for y: int in nations:
		numbers.append_array(kin.peoples.get(y, []))
	numbers.sort()
	return numbers.map(func(i: int) -> Settlement: return game.settlements[i])

## A town running short asks its subjects for food before anything else, then
## the friends bound to it. Returns the tonnes brought in. "kin" saves working
## out the ties again for each town (see _kin).
static func call_for_food(game: TerrainGame, s: Settlement, kin := {}) -> float:
	var need := s.food_need()
	if need <= 0.0 or s.food >= need * SHORT_FOOD:
		return 0.0
	if kin.is_empty():
		kin = _kin(game)
	var wanted := need * ENOUGH - s.food
	var brought := 0.0
	for friends in [false, true]:
		if brought >= wanted:
			break
		var others: Array = _friends(game, s, kin) if friends else kin.subjects.get(s, [])
		for other: Settlement in others:
			if brought >= wanted:
				break
			if other == s or other.gone or other.blockaded or (friends and Market.lord_of(other) == s):
				continue
			var spare := other.food - other.food_need() * (KEEP_FRIEND if friends else KEEP_VASSAL)
			var sent := minf(spare, wanted - brought)
			if sent <= 0.0:
				continue
			other.food -= sent
			brought += sent
	s.food += brought
	return brought

## Once a month, the towns that are short send round for food.
static func _hunger(game: TerrainGame, week_number: int) -> void:
	if week_number % 4 != 1 or game.leagues == null:
		return
	var kin := {}
	for s: Settlement in game.settlements:
		if s.gone or s.type < Config.TOWN_TYPE or s.blockaded or s.food >= s.food_need() * SHORT_FOOD:
			continue
		if kin.is_empty():
			kin = _kin(game)
		var got := call_for_food(game, s, kin)
		if got >= 1.0 and game.household != null and game.family != null and s == game.family.home:
			game.household.note("%s was running short and called in %d t of food from its subjects and friends." % [s.title, roundi(got)], false, "city")

## One week of bills, for every town.
static func week(game: TerrainGame, week_number: int) -> void:
	var _p := Profiler.fn("Bills.week")
	_armies(game)
	_fleets(game)
	_hunger(game, week_number)
	for n in game.settlements.size():
		var s: Settlement = game.settlements[n]
		if s.gone:
			continue
		var upkeep: float = s.walled.size() * WALLS + s.government.get("temples", []).size() * TEMPLE
		if s.type >= Config.TOWN_TYPE:
			upkeep += s.population / 1000.0 * FESTIVALS
		_pay(s, _whole(upkeep, week_number, n), "walls, temples and festivals")
		var spare: float = s.goods.get(Goods.MONEY, 0.0) - s.population * PLENTY
		if spare > 0.0:
			_pay(s, _whole(spare * SPENDS, week_number, n), "spent abroad")

## City armies are paid from their own city; the unpaid drift home.
static func _armies(game: TerrainGame) -> void:
	for army: Dictionary in game.war.armies:
		if army.lord != War.CITY or army.men < 1:
			continue
		var home: Settlement = game.war.town(army.home)
		if home.gone or game.war.at_home(army):
			continue
		var due := ceilf(army.men * SOLDIER)
		var paid := _pay(home, due, "soldiers' pay")
		if paid >= due:
			army.erase("unpaid")
			continue
		var gone := mini(ceili(army.men * DESERT * (1.0 - paid / due)), int(army.men) - 1)
		if gone <= 0:
			continue
		var before := int(army.men)
		game.war.desert(army, gone)
		gone = before - int(army.men)
		game.manager.set_population(home, home.population + gone)  # they walk home
		if army.get("mine", false) and not army.get("unpaid", false):
			game.household.note("%s cannot pay its army in the field: men are drifting home." % home.title, true, "war")
		army.unpaid = true

## Ships away from home are paid for by their city, or come back to harbour.
## Your own city's ships are on your family's account already (see Fleets.upkeep).
static func _fleets(game: TerrainGame) -> void:
	var mine: Array = game.fleets.mine()
	for f: Dictionary in game.fleets.list:
		if int(f.home) < 0 or f in mine or f.order in ["idle", "return"]:
			continue
		var home: Settlement = game.war.town(f.home)
		var due := ceilf(maxi(int(f.ships) - int(f.get("free", 0)), 0) * SHIP)
		if due > 0.0 and _pay(home, due, "ships' pay") < due:
			game.fleets.order(f, "return", game.clock.day())

## How good a price foreign ships give, next to the usual: more when coin is
## scarce in the world, less when there is plenty.
static func foreign_price(level: float) -> float:
	return clampf(WORLD_LEVEL / maxf(level, 0.001), 0.25, 1.25)
