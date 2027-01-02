class_name CityAI
extends RefCounted
## What the larger independent towns are trying to do. Each picks an aim, works
## at it for up to a year, and uses the same workshops, stores and armies you do.
## Kept in settlement.government.aim: {kind, target, since, tries}; a grievance
## in settlement.government.grudge is the index of whoever last attacked.

const THINK_EVERY := 10     ## weeks between looking at the aim again
const PATIENCE := 52        ## weeks before an aim is abandoned
## Furthest a city will look for a neighbour, in metres.
const REACH_METRES := 45000.0
const PEACE_WEEKS := 52     ## no wars while the world settles
const HOME_GRACE := 104     ## nor against the player's city before this
const MAX_ARMIES := 8       ## computer armies on the road at once
const SURE_ENOUGH := 0.65   ## odds wanted before marching
## Per thousand people, into the public fund at each look: 5 for every 6 weeks.
const DUES := 5.0 * THINK_EVERY / 6.0

## Words for each kind of aim.
const AIMS := {"stores": "lay up stores", "craft": "build up its crafts", "people": "keep its people content",
	"conquer": "bring %s under its rule", "raid": "raid %s", "avenge": "take revenge on %s"}

## Whether this town plans for itself.
static func thinks(s: Settlement) -> bool:
	return s.type >= Config.TOWN_TYPE and s.overlord == null and s.holder == null and not s.government.is_empty()

## A town's current aim in words, or "".
static func describe(game: TerrainGame, s: Settlement) -> String:
	var aim: Dictionary = s.government.get("aim", {})
	if aim.is_empty():
		return ""
	var text: String = AIMS[aim.kind]
	return text % game.settlements[int(aim.target)].title if "%s" in text else text

## How ready a ruler is to fight, around 1.
static func boldness(s: Settlement) -> float:
	var _p := Profiler.fn("CityAI.boldness")
	var ruler := Person.from_data(s.government.rulers[0])
	var bold := 1.0
	for pair: Array in [["Ambitious", 0.8], ["Greedy", 0.5], ["Brave", 0.4], ["Kind", -0.5], ["Cautious", -0.5], ["Lazy", -0.4]]:
		if ruler.has_trait(pair[0]):
			bold += pair[1]
	return maxf(bold, 0.1)

## Whether two places are tied, so they won't fight.
static func _related(a: Settlement, b: Settlement) -> bool:
	return a == b or b.overlord == a or b.suzerain == a or a.suzerain == b or b.holder == a \
		or (a.suzerain != null and b.suzerain == a.suzerain)

## Unrelated towns within reach on the same landmass.
static func _neighbours(game: TerrainGame, s: Settlement) -> Array:
	return game.settlements.filter(func(o: Settlement) -> bool:
		# The cheap tests first: most places are simply too far off.
		return not o.gone and o.type >= 2 and o.island == s.island \
			and o.pos.distance_to(s.pos) * Config.TILE_METRES < REACH_METRES \
			and not _related(s, o) and not Alliances.allied(game, s, o) \
			and not Peace.truce(game.war, game.settlements.find(s), game.settlements.find(o)))

## The neighbour it would be surest of beating, or -1.
static func _prey(game: TerrainGame, s: Settlement, week_number: int) -> int:
	var _p := Profiler.fn("CityAI._prey")
	var strength := game.war.available(s) * 0.5 * game.war.strength_of(s)
	var best := -1
	var liking := -INF
	for o: Settlement in _neighbours(game, s):
		if game.family != null and o == game.family.home and week_number - Config.START_WEEK < HOME_GRACE:
			continue
		var view := game.opinions.of(s, o)
		if view >= 30.0:
			continue  # no one marches on friends
		var chance := War.odds(strength, game.war.garrison(o))
		if not o.walled.is_empty() and strength * 1.6 < Siege.defenders(game.war, o) * Siege.ring_ratio(o):
			chance = minf(chance, SURE_ENOUGH)  # walls it could never ring: not prey
		# Of those it could beat, the easiest and worst liked.
		if chance > SURE_ENOUGH and chance - view / 200.0 > liking:
			liking = chance - view / 200.0
			best = game.settlements.find(o)
	return best

## The neighbour a town thinks worst of, if badly enough to fight over, or -1.
static func _foe(game: TerrainGame, s: Settlement, week_number: int) -> int:
	var best := -1
	var worst := -30.0
	for o: Settlement in _neighbours(game, s):
		if game.family != null and o == game.family.home and week_number - Config.START_WEEK < HOME_GRACE:
			continue
		var view := game.opinions.of(s, o)
		if view <= worst:
			worst = view
			best = game.settlements.find(o)
	return best

## Picks a new aim for a town.
static func _choose(game: TerrainGame, s: Settlement, week_number: int, rng: RandomNumberGenerator) -> Dictionary:
	var _p := Profiler.fn("CityAI._choose")
	var aim := {"kind": "people", "target": -1, "since": week_number, "tries": 0}
	var foes := game.leagues.enemies(s)
	# Before the great war, only places already fighting go to war.
	var before_war: bool = Scenario.active() and Scenario.early and int(Scenario.info().year) - game.clock.year() + 1 > 431
	var war_allowed := not before_war and (week_number - Config.START_WEEK >= PEACE_WEEKS or not foes.is_empty())
	# A city at war looks first to the enemies it can reach.
	if not foes.is_empty() and s.type >= 4 and rng.randf() < 0.35 * boldness(s):
		var reach := _neighbours(game, s).filter(func(o: Settlement) -> bool:
			return o in foes and not (game.family != null and o == game.family.home \
				and week_number - Config.START_WEEK < HOME_GRACE / 4))
		if not reach.is_empty():
			aim.kind = "raid" if rng.randf() < 0.6 else "conquer"
			aim.target = game.settlements.find(reach[rng.randi() % reach.size()])
			return aim
	# A goal that asks for a town within reach pulls a bold ruler towards it.
	var wanted: Settlement = game.objectives.wanted_town(s) if war_allowed and s.type >= 4 and game.objectives != null else null
	if wanted != null and wanted in _neighbours(game, s) and rng.randf() < 0.2 * boldness(s):
		aim.kind = "conquer"
		aim.target = game.settlements.find(wanted)
		return aim
	var grudge := int(s.government.get("grudge", -1))
	if war_allowed and grudge >= 0 and not _related(s, game.settlements[grudge]) \
			and not Alliances.allied(game, s, game.settlements[grudge]) \
			and not Peace.truce(game.war, game.settlements.find(s), grudge) \
			and rng.randf() < (0.6 if Peace.score(game.war, grudge, game.settlements.find(s)) > 0.0 else 0.3) * boldness(s):
		aim.kind = "avenge"
		aim.target = grudge
	elif war_allowed and s.type >= 4 and rng.randf() < 0.1 * boldness(s) and _foe(game, s, week_number) >= 0:
		aim.kind = "avenge"
		aim.target = _foe(game, s, week_number)
	elif war_allowed and s.type >= 4 and rng.randf() < 0.15 * boldness(s):
		var target := _prey(game, s, week_number)
		if target >= 0:
			aim.kind = "raid" if s.food < s.food_need() * 12.0 or rng.randf() < 0.4 else "conquer"
			aim.target = target
	if aim.kind != "people":
		return aim
	if s.warehouses < Hardship.usual_warehouses(s.population, s.type):
		aim.kind = "stores"
	elif not s.lacking.is_empty() and rng.randf() < 0.6:
		aim.kind = "craft"
	return aim

## Works a step towards the aim. True once it is done or hopeless.
static func _pursue(game: TerrainGame, s: Settlement, aim: Dictionary, week_number: int) -> bool:
	var _p := Profiler.fn("CityAI._pursue")
	var coin: float = s.goods.get(Goods.MONEY, 0.0)
	var fund: float = s.government.get("fund", 0.0)
	match aim.kind:
		"stores":
			var cost := Politics.price(s, "warehouse")
			if coin + fund >= cost:
				_pay(s, cost)
				Workshops.put_up(s, "Warehouse")
			return s.warehouses >= Hardship.usual_warehouses(s.population, s.type)
		"craft":
			var cost := Politics.price(s, "workshop")
			if coin + fund >= cost:
				_pay(s, cost)
				Politics.add_workshop(s)
				return true
			return false
		"people":
			return s.satisfaction() > 55.0 or week_number - int(aim.since) > 12
	var target: Settlement = game.settlements[int(aim.target)]
	var index := game.settlements.find(s)
	var busy := 0
	for army: Dictionary in game.war.armies:
		if army.lord == War.CITY:
			busy += 0 if army.has("relief") else 1
			if int(army.home) == index:
				return false  # wait for it to come back
	if Alliances.allied(game, s, target) or Peace.truce(game.war, index, int(aim.target)) \
			or game.war.sheltered(target):
		return true
	if int(aim.tries) > 0 and (_related(s, target) or int(aim.tries) >= 2 or aim.kind == "raid"):
		return true
	if busy >= MAX_ARMIES or (game.family != null and s == game.family.home):
		if busy >= MAX_ARMIES:
			PlayLog.decision(s, "waits to march on %s: too many armies already on the road" % target.title)
		return false  # your own city marches only on your word
	# A town is not taken without a declaration: the herald goes first.
	if aim.kind != "raid" and not game.leagues.hostile(s, target):
		if game.dispatches.declare_problem(s, target) == "":
			PlayLog.decision(s, "declares war on %s" % target.title)
			game.dispatches.declare(s, target, game.clock.day())
		return false
	var siege: bool = aim.kind != "raid" and not target.walled.is_empty()
	var men := int(game.war.available(s) * (0.85 if siege else 0.5))
	var strength := men * game.war.strength_of(s)
	if men < 50 or (strength < Siege.defenders(game.war, target) * Siege.ring_ratio(target) if siege
			else War.odds(strength, game.war.garrison(target)) < SURE_ENOUGH - 0.1):
		PlayLog.decision(s, "holds back from %s (%s): %d men worth %.0f against %.0f" % [target.title, aim.kind, men, strength,
			Siege.defenders(game.war, target) * Siege.ring_ratio(target) if siege else game.war.garrison(target)])
		if siege:  # too weak to ring the walls: burn the fields instead
			aim.kind = "raid"
		return false
	var army := game.war.march(s, War.CITY, men, target, "raid" if aim.kind == "raid" else "subdue", game.clock.day())
	if army.is_empty():
		return true
	PlayLog.decision(s, "marches on %s (%s) with %d men worth %.0f, odds %.2f" % [target.title, aim.kind, men, strength,
		War.odds(strength, game.war.garrison(target))])
	aim.tries = int(aim.tries) + 1
	if game.household != null and target == game.family.home and game.scouting.sees(Vector2(s.pos)):
		game.household.note("%s is marching on %s with %d men: %s away." % [s.title, target.title, men,
			Words.days(ceili(army.march_days))], true, "war")
	return false

## The public fund goes first, then the town's own coin.
static func _pay(s: Settlement, cost: float) -> void:
	var fund: float = s.government.get("fund", 0.0)
	s.government["fund"] = maxf(fund - cost, 0.0)
	if cost > fund:
		s.goods[Goods.MONEY] = maxf(s.goods.get(Goods.MONEY, 0.0) - (cost - fund), 0.0)

## Gives a share of the towns their turn to think.
static func week(game: TerrainGame, week_number: int, rng: RandomNumberGenerator) -> void:
	var _p := Profiler.fn("CityAI.week")
	for n in game.settlements.size():
		if (week_number + n) % THINK_EVERY != 0:
			continue
		var s: Settlement = game.settlements[n]
		if s.gone or not thinks(s):
			continue
		s.government["fund"] = s.government.get("fund", 0.0) + s.population / 1000.0 * DUES
		if s.service_law != Military.CUSTOM and not game.war.threatened(n) and not Laws.locked(s, "service"):
			s.service_law = Military.CUSTOM  # the danger has passed
		Alliances.seek(game, s, game.settlements.filter(func(o: Settlement) -> bool:
			return o != s and not o.gone and o.island == s.island and not _related(s, o) \
				and o.pos.distance_to(s.pos) * Config.TILE_METRES < REACH_METRES), rng)
		var aim: Dictionary = s.government.get("aim", {})
		if aim.is_empty() or week_number - int(aim.since) > PATIENCE:
			aim = _choose(game, s, week_number, rng)
			s.government["aim"] = aim
			Profiler.count("City aim: " + aim.kind)
			if aim.kind in ["conquer", "raid", "avenge"]:
				PlayLog.decision(s, "new aim: " + describe(game, s))
		if _pursue(game, s, aim, week_number):
			if int(s.government.get("grudge", -1)) == int(aim.target) and aim.kind == "avenge":
				s.government.erase("grudge")
			s.government.erase("aim")
