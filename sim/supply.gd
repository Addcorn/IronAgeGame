class_name Supply
extends RefCounted
## Keeping armies fed. Every army carries some days' bread. While a supply line
## runs back to home, or failing that to a friendly town, it is topped up; when
## the line is cut it eats what it carries, and what it can forage, burn or loot.
## A line runs by land, or overland to a friendly port and by sea from there.
## All figures are the game's own.

const CARRY_DAYS := 21.0     ## the most bread an army's train can hold
const SHORT_DAYS := 7.0      ## the player is warned below this
const REFILL := 3.0          ## days of bread a good line brings each day
const BREAD := 0.001         ## tonnes a man eats in a day
const FORAGE_SET := 0.8      ## days found each day by an army told to forage
const FORAGE_IDLE := 0.3     ## and by one that isn't
const RAID_DAYS := 5.0       ## days of bread taken at each place plundered
const DESERT := 0.012        ## share of men lost each day with nothing to eat
const BLOCK_KM := 3.0        ## how near a line a hostile town, fort or army cuts it
const NEAR_KM := 4.0         ## what stands this near the army itself can't cut it off
const AT_HOME_KM := 2.0      ## an army this near a friendly town eats there
const BLOCKERS := 0.25       ## an army must be this share of yours to cut your line
const TRIED := 3             ## friendly towns and ports tried for a line
const MOST_LOOKS := 2         ## lines sought afresh in one step
const LOOK_EVERY := 7        ## days between fresh looks for a line
const SHARED_TILES := 8.0    ## armies this close together share a way

const WAYS_KEPT := 26         ## weeks a way found is remembered

static var _ways_game := 0   ## the game the remembered ways belong to
static var _week := -1       ## the week the lists below were made
static var _game_id := 0     ## and the game they were made for
static var _friends := {}    ## home town -> the towns that would feed its men
static var _ways := {}       ## [from, to] -> the way overland
static var _hostile := {}    ## [town, town] -> whether they are enemies
static var _hostile_towns := {} ## home town -> the towns against it

## Throws away what was worked out once the week (or the game) has changed.
static func _fresh(war: War) -> void:
	if _week != war._game.clock.week or _game_id != war._game.get_instance_id():
		_week = war._game.clock.week
		_game_id = war._game.get_instance_id()
		if _game_id != _ways_game or _week % WAYS_KEPT == 0:
			_ways.clear()  # the lie of the land changes slowly
			_ways_game = _game_id
		_friends.clear()
		_hostile.clear()
		_hostile_towns.clear()

## Whether two towns' people are enemies.
static func enemies(war: War, a: Settlement, b: Settlement) -> bool:
	_fresh(war)
	var key := [a, b]
	if not _hostile.has(key):
		_hostile[key] = a != b and not war.welcome(a, b) \
			and (war._game.leagues.hostile(a, b) or Peace.at_war(war, war._index(a), war._index(b)))
	return _hostile[key]

## The towns and great places that stand against a home, worked out once a week.
static func _enemy_towns(war: War, home: Settlement) -> Array:
	_fresh(war)
	if not _hostile_towns.has(home):
		# Gathered once for the home, not asked of every town in turn.
		var foes := {}
		for foe: Settlement in war._game.leagues.enemies(home):
			foes[foe] = true
		var mine := war._index(home)
		var fought := {}  # towns it is at blows with outside any great war
		for key: String in war.scores:
			var pair := key.split("|")
			if int(pair[0]) == mine or int(pair[1]) == mine:
				fought[war.town(int(pair[1]) if int(pair[0]) == mine else int(pair[0]))] = true
		_hostile_towns[home] = war._game.settlements.filter(func(s: Settlement) -> bool:
			return not s.gone and s.type >= Config.TOWN_TYPE and s != home \
				and (fought.has(s) or (not foes.is_empty() and foes.has(war._game.leagues.nation(s)))) \
				and not war.welcome(home, s))
	return _hostile_towns[home]

## Every place that would cut a line of this army's: [{at, why}].
static func blockers(war: War, army: Dictionary, day: float) -> Array:
	var found: Array = []
	var home := war.town(army.home)
	for s: Settlement in _enemy_towns(war, home):
		if not s.gone:
			found.append({"at": Vector2(s.pos), "why": s.title})
	var marched := war.town(army.target)  # the town marched against cuts lines too
	if marched != home and not enemies(war, home, marched) and army.get("aim", "") != "" \
			and not war.welcome(home, marched):
		found.append({"at": Vector2(marched.pos), "why": marched.title})
	for other: Dictionary in war.armies:
		if other == army or other.phase == "return" or other.men < army.men * BLOCKERS or war.afloat(other, day):
			continue
		var from := war.town(other.home)
		if enemies(war, home, from) or int(other.target) == int(army.home) and int(other.home) != int(army.home):
			found.append({"at": war.position_of(other, day), "why": "the army of %s" % from.title})
	var story := war._game.war_story
	if story != null:
		for title: String in story.forts:
			var site := SeaWar._named(war._game, title)
			var by := war._game.leagues.town(story.forts[title].by)
			if site != null and by != null and enemies(war, home, by):
				found.append({"at": Vector2(site.pos), "why": "the fort at %s" % title})
	return found

## The same, counted on its own in the report on where time goes.
static func _timed_blockers(war: War, army: Dictionary, day: float) -> Array:
	var _p := Profiler.fn("Supply.blockers")
	return blockers(war, army, day)

## The first thing standing on a path, or {}. Whatever is beside the army is
## ignored: a line leaves from the side away from it.
static func _barred(path: Array, here: Vector2, bars: Array) -> Dictionary:
	var _p := Profiler.fn("Supply.barred")
	if path.size() < 2:
		return {}
	var tiles := 1000.0 / Config.TILE_METRES
	var reach := BLOCK_KM * tiles
	var near := NEAR_KM * tiles
	# A way has hundreds of points; one every kilometre or so is plenty.
	var points: Array = [path[0]]
	var box := Rect2(path[0], Vector2.ZERO)
	for point: Vector2 in path:
		if point.distance_squared_to(points[-1]) >= tiles * tiles:
			points.append(point)
			box = box.expand(point)
	points.append(path[-1])
	box = box.expand(path[-1]).grow(reach)
	for bar: Dictionary in bars:
		var at: Vector2 = bar.at
		if not box.has_point(at) or at.distance_squared_to(here) <= near * near:
			continue
		for i in points.size() - 1:
			if Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1]).distance_squared_to(at) <= reach * reach:
				return bar
	return {}

## The overland way between two points as a list of points, or [] if there is none.
static func _overland(war: War, a: Vector2, b: Vector2) -> Array:
	var _p := Profiler.fn("Supply.overland")
	war.prepare()
	if a.distance_to(b) < 2.0:
		return [a, b]
	# Armies near one another share the same way, give or take a few hundred metres.
	var key := [Vector2i(a / SHARED_TILES), Vector2i(b)]  # a tile apart shares a way
	if not _ways.has(key):
		_ways[key] = war._land.path(a, b)
	return _ways[key]

## The island under a spot, going by the nearest town.
static func _island(war: War, here: Vector2) -> int:
	var best: Settlement = null
	var spot := Vector2i(here)
	for s: Settlement in war._game.settlements:
		if not s.gone and (best == null or (s.pos - spot).length_squared() < (best.pos - spot).length_squared()):
			best = s
	return -1 if best == null else best.island

## The friendly towns of an army's home, worked out once a week: asking who is a
## friend of whom is too slow to do for every army every day.
static func friends(war: War, home: Settlement) -> Array:
	_fresh(war)
	if not _friends.has(home):
		_friends[home] = war._game.settlements.filter(func(s: Settlement) -> bool:
			return not s.gone and s.type >= Config.TOWN_TYPE and war.welcome(home, s))
	return _friends[home]

## Those of them nearest a spot that pass a test.
static func _nearest(list: Array, here: Vector2, test: Callable) -> Array:
	var found := list.filter(test)
	found.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return Vector2(a.pos).distance_squared_to(here) < Vector2(b.pos).distance_squared_to(here))
	return found.slice(0, TRIED)

## The friendly towns that could feed this army: home first, then the nearest.
static func sources(war: War, army: Dictionary, here: Vector2) -> Array:
	var _p := Profiler.fn("Supply.sources")
	var home := war.town(army.home)
	return [home] + _nearest(friends(war, home), here,
		func(s: Settlement) -> bool: return not s.gone and s != home and s.type >= Config.TOWN_TYPE)

## Whether ships can load or land at a town.
static func _open_port(war: War, s: Settlement) -> Settlement:
	var port := Siege.port(war, s)
	return null if port == null or port.blockaded or s.blockaded else port

## Works out an army's supply line: {path, sea, from, why, spots when cut}. "path" runs from the
## army to its source and "sea" from the port it uses to the source's; "from" is
## the source's number, or -1 if the line is cut, when "why" says what by.
static func line(war: War, army: Dictionary, day: float) -> Dictionary:
	var _p := Profiler.fn("Supply.line")
	var here := war.position_of(army, day)
	var bars := _timed_blockers(war, army, day)
	var list := sources(war, army, here)
	var why := "no way home"
	var shown: Array = []
	# Lines you will see follow the ground. The rest, which no one sees, are
	# judged as the crow flies where the source is on the same island.
	var drawn := war._game.family == null or war.is_mine(army) or war.welcome(war._game.family.home, war.town(army.home))
	var island := _island(war, here)
	for source: Settlement in list:  # by land all the way
		var way := _overland(war, here, Vector2(source.pos)) if drawn \
			else ([here, Vector2(source.pos)] if source.island == island else [])
		if way.is_empty():
			continue
		var bar := _barred(way, here, bars)
		if bar.is_empty():
			return {"path": way, "sea": [], "from": war._index(source), "why": ""}
		if shown.is_empty():
			shown = way
			why = bar.why
	var landings: Array = []  # [port, way to it] that can be reached overland
	for landing: Settlement in _nearest(friends(war, war.town(army.home)), here,
			func(s: Settlement) -> bool: return not s.gone and s.harbour and not s.blockaded):
		var way := _overland(war, here, Vector2(landing.pos)) if drawn \
			else ([here, Vector2(landing.pos)] if landing.island == island else [])
		if not way.is_empty() and _barred(way, here, bars).is_empty():
			landings.append([landing, way])
	if not landings.is_empty():
		for source: Settlement in list:  # through a port, and on by ship
			var loading := _open_port(war, source)
			if loading == null:
				continue
			for entry: Array in landings:
				var landing: Settlement = entry[0]
				if landing == loading:
					continue
				var key := [landing, loading]
				if not _ways.has(key):
					_ways[key] = war.sea_route(Vector2(landing.pos), Vector2(loading.pos))
				var crossing: Dictionary = _ways[key]
				if not crossing.is_empty():
					return {"path": entry[1], "sea": crossing.path.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])),
						"from": war._index(source), "why": ""}
	# Where the things in the way stood, for the supply map.
	var spots: Array = []
	for bar: Dictionary in bars:
		if bar.why == why:
			spots.append([bar.at.x, bar.at.y])
	return {"path": shown, "sea": [], "from": -1, "why": why, "spots": spots}

## Days of bread an army has left.
static func stock(army: Dictionary) -> float:
	return army.get("stock", CARRY_DAYS)

## Adds bread taken from the country, up to what the train can carry.
static func gather(army: Dictionary, days: float) -> void:
	army.stock = minf(stock(army) + days, CARRY_DAYS)

## One day of eating and resupply for every army.
static func advance(war: War, day: float) -> void:
	var _p := Profiler.fn("Supply.advance")
	var today := int(day)
	var looked := 0
	for army: Dictionary in war.armies.duplicate():
		if int(army.get("supply_day", -1)) == today:
			continue
		var first := not army.has("supply_day")
		army.supply_day = today
		if war.afloat(army, day) or war.at_home(army):
			army.stock = maxf(stock(army), SHORT_DAYS)
			continue
		if _feeds_here(war, army, day):
			gather(army, REFILL)
			army.supply = {"path": [], "sea": [], "from": int(army.home), "why": ""}
			army.fed = true
			continue
		# A line is only looked for again every few days, to save work.
		# Only a few are looked for in one go, so a great war doesn't stutter.
		if not army.has("supply") or first or (today - int(army.get("looked", -999)) >= LOOK_EVERY and looked < MOST_LOOKS):
			looked += 1
			army.looked = today
			var before: String = army.get("supply", {}).get("why", "")
			army.supply = line(war, army, day)
			if army.supply.why != "" and before == "" and war.commandable(army):
				war._say(army, "The supply line of the army of %s is cut by %s. It has bread for %d days." % [
					war.town(army.home).title, army.supply.why, int(stock(army))])
		_eat(war, army, day)

## Whether an army stands close enough to a friendly town to eat from it.
static func _feeds_here(war: War, army: Dictionary, day: float) -> bool:
	var here := war.position_of(army, day)
	var home := war.town(army.home)
	var near := AT_HOME_KM * 1000.0 / Config.TILE_METRES
	var spot := Vector2i(here)
	for s: Settlement in war._game.settlements:
		# Distance first: it is far cheaper than asking who is a friend.
		if (s.pos - spot).length_squared() <= near * near and not s.gone and s.type >= Config.VILLAGE_TYPE \
				and war.welcome(home, s):
			return true
	return false

## A day's bread: from the line if it holds, from the train if not.
static func _eat(war: War, army: Dictionary, day: float) -> void:
	var supply: Dictionary = army.supply
	var had := stock(army)
	var days := had - 1.0
	var from := int(supply.from)
	if from >= 0:
		var source := war.town(from)
		var sent := minf(REFILL, CARRY_DAYS - days)
		var bread: float = army.men * BREAD * sent
		if source.food >= bread:
			source.food -= bread
			days += sent
	if army.get("forage", false) and army.phase == "hold":
		days += FORAGE_SET
		if int(day) % 7 == 0:
			Battles.burn(war, war.position_of(army, day), -1, day, 2)
	else:
		days += FORAGE_IDLE if from < 0 else 0.0
	# Plundered food is eaten rather than go hungry.
	var loot: float = army.get("food", 0.0)
	if days < SHORT_DAYS and loot > 0.0:
		var eaten := minf(loot, army.men * BREAD * (SHORT_DAYS - days))
		army.food = loot - eaten
		days += eaten / maxf(army.men * BREAD, 0.0001)
	army.stock = clampf(days, 0.0, CARRY_DAYS)
	army.fed = army.stock > 0.0
	if had >= SHORT_DAYS and army.stock < SHORT_DAYS and war.commandable(army):
		war._say(army, "The army of %s is running short: %d days of bread left. Forage, raid or fall back." % [
			war.town(army.home).title, int(army.stock)])
	if army.stock <= 0.0:
		war._bury(army, DESERT if army.phase != "return" else DESERT / 2.0)
	# A captain left to himself turns back before his men starve.
	if army.stock < SHORT_DAYS / 2.0 and from < 0 and army.command in ["", "auto"] \
			and army.phase in ["march", "siege", "raid", "hold"]:
		war._say(army, "Out of bread, the army of %s turns for home." % war.town(army.home).title)
		if army.phase == "siege":
			Battles.siege_over(war, army, day, false)
		war.recall(army, day)

## An army's supplies in a few words.
static func words(war: War, army: Dictionary) -> String:
	var days := "%d days of bread" % int(stock(army))
	var supply: Dictionary = army.get("supply", {})
	if supply.is_empty():
		return days
	if int(supply.from) < 0:
		return "%s; supply line cut by %s" % [days, supply.why]
	return "%s; supplied from %s%s" % [days, war.town(supply.from).title, " by sea" if not supply.sea.is_empty() else ""]
