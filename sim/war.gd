class_name War
extends RefCounted
## Armies on the map. An army is raised from a town (or your house's retinue),
## marches, fights without your hand on it, besieges walled places, and comes
## home. Kept as plain data so it saves as it is. Times are in days.

## Emitted with war news; "mine" if it concerns the player.
signal news(text: String, mine: bool)
@warning_ignore("unused_signal")  # emitted by Conquest
signal conquered(army: Dictionary)  ## Your army has taken a town and you may decide its fate.
signal intruder(army: Dictionary)  ## a stranger has come into your city's zone
@warning_ignore("unused_signal")  # emitted by Siege
signal terms_asked(army: Dictionary)  ## A besieger of your city names his price.
## News of your armies worth showing but not worth stopping the clock for.
signal mentioned(text: String)
@warning_ignore("unused_signal")  # emitted by Battles
signal reported(report: Dictionary)  ## A battle, raid or siege has ended (see Battles for what a report holds).
@warning_ignore("unused_signal")  # emitted by Battles
signal field_won(winner: Dictionary, loser: Dictionary, report: Dictionary)  ## A battle in the open has been decided.
@warning_ignore("unused_signal")  # emitted by Peace
signal peace_offered(from: int, coin: int)  ## A losing enemy offers tribute for peace.
@warning_ignore("unused_signal")  # emitted by Peace
signal captured(captive: Dictionary)  ## One of yours has been taken, or you have taken one of theirs.

## Share of a city army's plundered coin kept by the house that led it.
const HOUSE_SHARE := 1.0 / 3.0
## Stores drawn by a marching army -> men each unit equips.
const KIT_DRAWN := {"Arms": 10, "Armour": 20}
## Share of a survivor's gear fit to go back into store.
const KIT_KEPT := 0.85
## Men one warship can carry.
const MEN_PER_SHIP := 60
## What walls are worth against men landing at the harbour.
const SEA_WALLS := 1.25
## How much worse a landing that is thrown back suffers.
const LANDING_LOSS := 1.3
## The most a stronger enemy can multiply your losses.
const MOST_HARM := 1.4
const KM_PER_DAY := 22.0      ## an army on the road
const SEA_DAYS := 3.0         ## extra, for loading and landing ships
## Most retainers a house can keep.
const RETINUE_MAX := 300
const WALLS := 1.6            ## how much walls help those behind them
const SPARTA_AT_HOME := 1.3      ## how much harder Spartans fight on their own ground
const SPARTA_SAFE_UNTIL := 425   ## no computer army goes for Sparta itself before this year BC
const DEFENDERS := 0.35       ## share of the muster that turns out at once
const FIELD_METRES := 2000.0  ## hostile armies this close must fight
const SORTIE_KM := 25.0       ## a town marches out once the enemy is this near
const SORTIE_SHARE := 0.85    ## most of its muster it will send out
const HOME_GROUND := 1.2      ## how much harder men fight for their own fields
const SORTIE_ODDS := 0.5      ## weaker than this against them, it stays behind its walls
const SORTIE_FEWEST := 30     ## not worth marching out with fewer
const CHASE_KM := 45.0        ## how far from home it follows them
## Names of the two campaign aims.
const AIMS := {"raid": "Raid", "subdue": "Subdue"}
## What an army can be told to do.
const ORDERS := {"move": "March to", "take": "Take", "pillage": "Pillage the country of",
	"defend": "Defend", "destroy": "Destroy an army", "raid": "Raid", "return": "Return home",
	"hold": "Halt and wait", "join": "Join"}
## Names of the ways an army can be commanded.
const COMMANDS := {"auto": "Automatic", "semi": "Guided", "manual": "Led in person"}
const MEET := 30.0            ## tiles (1.5 km): close enough to join or fight
const MUSTER_WAIT := 90.0     ## days a host waits for late contingents
## Lord of an army raised by your house.
const HOUSE := "house"
## Lord of an army raised by a city.
const CITY := "city"
## Days your army waits under arms at home before it goes back to its fields.
const HOME_DAYS := 84.0
## Days raised after which the player is warned.
const WARN_DAYS := 28.0
## Drachmae a fort costs.
const FORT_COST := 150
## Days it takes to build a fort.
const FORT_DAYS := 56.0
## Most forts a house can hold.
const MOST_FORTS := 5
## Furthest from your city a fort can be built, in km.
const FORT_REACH_KM := 80.0

## Each army is plain data: {id, home, lord, men, parts, target, aim, phase,
## path, from, until, at, edge, siege, loot, command, leader, objective,
## queue, post, muster, mine, kinds, history, food, spoils, victims}. Phases:
## march, battle, raid, siege, hold, return.
var armies: Array = []
var calls: Array = []  ## summonses still on the road
## Places lately plundered: {at, town (-1 for fields), until (day)}.
var burns: Array = []
## Your forts, as plain data: {id, at, name, ready (day), built}. For now they
## are only places to muster.
var forts: Array = []
## Who is ahead between pairs of towns, "a|b" -> score (see Peace).
var scores: Dictionary = {}
## Truces between pairs of towns, "a|b" -> the day they run out.
var truces: Dictionary = {}
## Envoys on the road with offers of peace: {to, terms, due}.
var talks: Array = []
## Prisoners: {name, holder, home, ours, taken_by_us, price, until}.
var captives: Array = []
## Yearly payments agreed in treaties: {from, to, coin, left, due}.
var reparations: Array = []
## The day peace offers were last considered.
var sued_day := -1
## Land routes, built when first needed.
var _land: LandLanes
## Id the next army will get.
var _next := 1
## The running game.
var _game: TerrainGame
## Random numbers for battles and answers.
var _rng := RandomNumberGenerator.new()

## Remembers the game.
func setup(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "war"])

## The settlement with this number.
func town(i: Variant) -> Settlement:
	return _game.settlements[int(i)]

## Number of a settlement.
func _index(s: Settlement) -> int:
	return _game.settlements.find(s)

## Fighting men a town could still send. Those already away have left its people.
func available(s: Settlement) -> int:
	return int(Military.muster(s, _game.settlements, _game.world.deposits).strength)

## How well armed a town's soldiers are, as a multiplier.
func edge_of(s: Settlement) -> float:
	return _edge(s, _muster_of(s))

## What each of a town's own men counts for in a fight: how well armed, how good
## each part of the army is (see Tiers), and a Spartan's nerve.
func strength_of(s: Settlement) -> float:
	var muster := _muster_of(s)
	return _edge(s, muster) * Tiers.worth(s, muster.units) * Tiers.nerve(s)

## Call when arms change hands, so the next question sees them.
func forget_musters() -> void:
	_musters.clear()

## The muster of a town, with what its trading partners can arm it with.
## Asked hundreds of times a week by rulers weighing one another, so kept until
## the week turns or the town's people change.
func _muster_of(s: Settlement) -> Dictionary:
	if _muster_week != _game.clock.week:
		_muster_week = _game.clock.week
		_musters.clear()
	var held: Array = _musters.get(s, [])
	if held.is_empty() or held[0] != s.population or held[1] != s.women_fight or held[2] != s.service_law:
		held = [s.population, s.women_fight, s.service_law,
			Military.muster(s, _game.settlements, _game.world.deposits, _partners(s))]
		_musters[s] = held
	return held[3]

## How well armed and favoured the men of a muster are.
func _edge(s: Settlement, muster: Dictionary) -> float:
	return (0.6 + 0.4 * float(muster.overall)) * float(muster.quality) * _game.omens.factor(s, "war")

## What an army is worth in a fight: its men, their edge, and the nerve of any
## unbeaten Spartans among them.
func fighting(army: Dictionary, stance := "field") -> float:
	var spartans := 0.0
	for part: Array in _parts_of(army):
		if part[0] != null and Tiers.unbeaten(part[0]):
			spartans += part[1]
	var share := minf(spartans / maxf(army.men, 1.0), 1.0)
	return army.men * army.edge * (1.0 + (Tiers.UNBEATEN - 1.0) * share) \
		* Units.factor(army.get("kinds", {}), stance) * Units.hunger(army)

## The towns an army's men come from: [town, men] for each.
func _parts_of(army: Dictionary) -> Array:
	var parts: Array = army.get("parts", [])
	if parts.is_empty():
		return [[town(army.home), float(army.men)]]
	return parts.filter(func(p: Dictionary) -> bool: return p.lord != Mercenaries.LORD) \
		.map(func(p: Dictionary) -> Array: return [town(int(p.home)), float(p.men)])

## An army has lost a battle: any Spartans in it are no longer unbeaten.
func beaten(army: Dictionary) -> void:
	for part: Array in _parts_of(army):
		town_beaten(part[0])

## A town's men have lost a battle.
func town_beaten(s: Settlement) -> void:
	if not Tiers.unbeaten(s):
		return
	s.government["beaten"] = true
	var text := "The men of %s have been beaten. The fear that went before them is gone." % s.title
	_game.chronicle.add("war", text, s)
	news.emit(text, _game.family != null and s == _game.family.home)

var _muster_week := -1
var _musters := {}  ## town -> [people, women fight, service law, muster]

## The towns a place trades with, whose stores help to arm it. Kept for a week.
func _partners(s: Settlement) -> Array:
	if _game.network == null:
		return []
	if _partners_week != _game.clock.week:
		_partners_week = _game.clock.week
		_partners_cache.clear()
	if not _partners_cache.has(s):
		var centre := _game.influence.centre_at(s.pos, _game.settlements)
		_partners_cache[s] = _game.network.partners_of(centre if centre != null else s).map(
			func(p: Array) -> Settlement: return p[0])
	return _partners_cache[s]

## What would meet an attacker at this town.
func garrison(s: Settlement) -> float:
	var total := available(s) * DEFENDERS * strength_of(s)
	for army: Dictionary in _standing_with(s):
		total += fighting(army, "defence")
	if _game.household != null and _game.family != null and s == _game.family.home:
		total += _game.household.retinue_free()  # your people stand with the city
	return total * wall_factor(s) * (SPARTA_AT_HOME if homeland(s) else 1.0) * _game.omens.factor(s, "defence") + 1.0

## Whether this is Sparta in the historical game: no walls, and the best army
## of the age living in it.
func homeland(s: Settlement) -> bool:
	return Scenario.active() and not Scenario.fantasy and s.title.trim_suffix(Scenario.MADE_UP) == "Sparta"

## Whether computer armies leave this town alone for now. Athens raided the
## coasts of Laconia but did not march on Sparta.
func sheltered(s: Settlement) -> bool:
	return homeland(s) and int(Scenario.info().year) - _game.clock.year() + 1 > SPARTA_SAFE_UNTIL

## What a town's walls are worth to its defenders.
func wall_factor(s: Settlement) -> float:
	return 1.0 if s.walled.is_empty() else WALLS

## Armies camped at a town and ready to fight for it.
func _standing_with(s: Settlement) -> Array:
	var i := _index(s)
	return armies.filter(func(army: Dictionary) -> bool:
		if not (army.phase == "hold" or (army.has("sortie") and army.phase == "march")) or position_of(army, _game.clock.day()).distance_to(Vector2(s.pos)) > MEET:
			return false
		var told: Dictionary = army.get("objective", {})
		return int(army.home) == i or (told.get("kind", "") == "defend" and int(told.get("town", -1)) == i))

## Chance that an attack beats a defence.
static func odds(attack: float, defence: float) -> float:
	# Each side's luck runs from 0.7 to 1.3.
	return clampf((attack / maxf(defence, 1.0) - 0.54) / 1.32, 0.0, 1.0)

## Trading partners by town, and the week they were looked up.
var _partners_cache := {}
## The week of that cache.
var _partners_week := -1

## Coarse cell -> walled town, worked out when first needed (see WallWays).
var _walls: Variant = null

## Walls have been built or lost: armies must look again.
func walls_changed() -> void:
	var _p := Profiler.fn("War.walls_changed")
	_walls = null

## Which walls stand where.
func wall_cells() -> Dictionary:
	var _p := Profiler.fn("War.wall_cells")
	if _walls == null:
		_walls = WallWays.cells_of(_game.settlements)
	return _walls

## Whether the gates of "t" are open to the men of "home".
func welcome(home: Settlement, t: Settlement) -> bool:
	return t == home or t.suzerain == home or t == home.suzerain or t == home.overlord or t.overlord == home \
		or (home.suzerain != null and t.suzerain == home.suzerain) or Alliances.allied(_game, home, t)

## Builds the map of the ways over land, if not yet done. It takes most of a
## second, so it is done while loading rather than the first time it's needed.
func prepare() -> void:
	if _land == null:
		_land = LandLanes.new(_game.overview, _game.terrains)

## The way from one point (in tiles) to another: {days, path}, or {} if none.
## Given the home of the men marching, it keeps them outside every wall but
## those of towns that welcome them and of "enter", a town that has asked them
## in. The town they mean to attack, "shut", is closed to them whatever it was.
func route(a: Vector2, b: Vector2, home: Settlement = null, enter: Settlement = null,
		shut: Settlement = null) -> Dictionary:
	var _p := Profiler.fn("War.route")
	prepare()
	var part := Time.get_ticks_usec()
	var course := way_over(_land, _game.sea_lanes, a, b)
	part = Profiler.lap("  route: way over land or sea", part)
	if course.is_empty():
		return {}
	var found: Array = course.path
	var km: float = course.km
	var days: float = course.days
	if home != null:
		var own := _index(home)
		var also := _index(enter) if enter != null else -1
		# Asked only of the walls the road actually meets, not of every town.
		var open := func(t: int) -> bool:
			return t == own or t == also or (town(t) != shut and welcome(home, town(t)))
		found = WallWays.keep_out(_game.overview, wall_cells(), found, open)
		Profiler.lap("  route: keeping out of walls", part)
		var walked := 0.0
		for i in found.size() - 1:
			walked += Household._km(found[i], found[i + 1])
		days += maxf(walked - km, 0.0) / KM_PER_DAY
	return {"days": maxf(days, 0.05), "path": found.map(func(p: Vector2) -> Array: return [p.x, p.y])}

## Whether there is any way at all from one point to another. Much cheaper than
## working out the whole route round the walls.
func reaches(a: Vector2, b: Vector2) -> bool:
	prepare()
	return not way_over(_land, _game.sea_lanes, a, b).is_empty()

## The way over land, or failing that by sea, with no thought for walls:
## {days, km, path (points)}, or {}. Static, so merchants' routes can be worked
## out away from the main thread (see RouteFinder).
static func way_over(land: LandLanes, lanes: SeaLanes, a: Vector2, b: Vector2) -> Dictionary:
	var found := land.path(a, b)
	var extra := 0.0
	var sea_km := 0.0
	if found.is_empty():  # over water
		var from := lanes.nearest_water(Vector2i(a))
		var to := lanes.nearest_water(Vector2i(b))
		if from.x < 0 or to.x < 0:
			return {}
		var cells := lanes.route(from, to)
		if cells.is_empty():
			return {}
		found = [a]
		for cell in cells:
			found.append(Vector2(lanes.tile_of(cell)))
		found.append(b)
		extra = SEA_DAYS
		for i in range(1, found.size() - 2):
			sea_km += Household._km(found[i], found[i + 1])
	var km := 0.0
	for i in found.size() - 1:
		km += Household._km(found[i], found[i + 1])
	var days := (km - sea_km) / KM_PER_DAY + sea_km / Config.BOAT_KM_PER_DAY + extra
	return {"days": days, "km": km, "path": found}

## The way by ship between two points (in tiles): {days, path}, or {}.
func sea_route(a: Vector2, b: Vector2) -> Dictionary:
	var _p := Profiler.fn("War.sea_route")
	var lanes: SeaLanes = _game.sea_lanes
	var from := lanes.nearest_water(Vector2i(a), 60)
	var to := lanes.nearest_water(Vector2i(b), 60)
	if from.x < 0 or to.x < 0:
		return {}
	var cells := lanes.route(from, to)
	if cells.is_empty():
		return {}
	var found: Array = [[a.x, a.y]]
	for cell in cells:
		var tile := Vector2(lanes.tile_of(cell))
		found.append([tile.x, tile.y])
	found.append([b.x, b.y])
	var km := 0.0
	for i in found.size() - 1:
		km += Household._km(Vector2(found[i][0], found[i][1]), Vector2(found[i + 1][0], found[i + 1][1]))
	return {"days": km / Config.BOAT_KM_PER_DAY + 1.0, "path": found}

# ---------- Ships ----------

## Warships lying idle in your city's harbour.
func ships_at_home() -> Array:
	var at := _game.fleets.harbour_of(_game.family.home)
	var day := _game.clock.day()
	return _game.fleets.mine().filter(func(f: Dictionary) -> bool:
		return f.order == "station" and f.path.is_empty() and _game.fleets.position_of(f, day).distance_to(at) <= Fleets.REACH)

## Why "men" men of "home" can't be carried to "target" by sea, or "".
func sea_problem(home: Settlement, target: Settlement, men: int) -> String:
	if _game.family == null or home != _game.family.home:
		return "Only your own city's ships answer to you."
	if not home.harbour or not target.harbour:
		return "Both ends need a harbour."
	var wanted := ceili(men / float(MEN_PER_SHIP))
	var have: int = ships_at_home().reduce(func(sum: int, f: Dictionary) -> int: return sum + int(f.ships), 0)
	if have < wanted:
		return "It takes %d warships lying at home; there are %d." % [wanted, have]
	if sea_route(Vector2(home.pos), Vector2(target.pos)).is_empty():
		return "No sea lies between them."
	return ""

## Takes the ships an army needs out of the harbour.
func _embark(army: Dictionary) -> void:
	var wanted := ceili(army.men / float(MEN_PER_SHIP))
	army.ships = wanted
	for f: Dictionary in ships_at_home():
		var taken := mini(int(f.ships), wanted)
		f.ships -= taken
		wanted -= taken
		if f.ships <= 0:
			_game.fleets.list.erase(f)
		if wanted <= 0:
			break

## Brings an army's ships back into the harbour.
func _moor(army: Dictionary) -> void:
	var ships := int(army.get("ships", 0))
	army.erase("ships")
	if ships <= 0:
		return
	var lying := ships_at_home()
	if not lying.is_empty():
		lying[0].ships += ships
	else:
		_game.fleets._new(int(army.home), ships, _game.fleets.harbour_of(town(army.home)))

## Whether an army is aboard ship and on the water.
func afloat(army: Dictionary, day: float) -> bool:
	var _p := Profiler.fn("War.afloat")
	if int(army.get("ships", 0)) <= 0:
		return false
	var tile := Vector2i(position_of(army, day))
	return _game.map.has_cell(tile) and _game.is_sea(tile)

## Pirates and enemy warships fall upon transports they cross.
func _intercepts(day: float) -> void:
	var _p := Profiler.fn("War._intercepts")
	for army: Dictionary in armies:
		if army.get("avoid", 0.0) > day or not afloat(army, day):
			continue
		var here := position_of(army, day)
		for f: Dictionary in _game.fleets.list.duplicate():
			var hostile: bool = int(f.home) < 0 or int(f.home) == int(army.target) and int(army.target) != int(army.home) \
				or (f.order == "blockade" and int(f.target) == int(army.home))
			if hostile and _game.fleets.position_of(f, day).distance_to(here) <= Fleets.REACH:
				sea_fight(army, f, day)
				break

## Transports against warships: ships are lost on both sides, and men drown.
func sea_fight(army: Dictionary, f: Dictionary, day: float) -> void:
	var out := _battle(army.ships * Tiers.navy_worth(town(army.home)),
		f.ships * Tiers.navy_worth(town(f.home) if int(f.home) >= 0 else null))
	var sunk := mini(ceili(army.ships * out.attacker_lost * 1.5), int(army.ships))
	var theirs := mini(ceili(f.ships * out.defender_lost * 1.5), int(f.ships))
	_bury(army, float(sunk) / army.ships)
	army.ships -= sunk
	f.ships -= theirs
	army.avoid = day + 5.0
	if f.ships <= 0:
		_game.fleets.list.erase(f)
	if army.ships <= 0:
		army.men = 0
	_say(army, "%s fall upon the transports of %s: %d of their ships and %d of the others are sunk." % [
		"Pirates" if int(f.home) < 0 else "The ships of %s" % town(f.home).title, town(army.home).title, sunk, theirs])

## Whether no road or sea lane leads from one place to the other.
func march_problem(from: Settlement, to: Settlement) -> bool:
	return route(Vector2(from.pos), Vector2(to.pos)).is_empty()

## The army with this id, or an empty dictionary.
func find(id: int) -> Dictionary:
	for army: Dictionary in armies:
		if int(army.id) == id:
			return army
	return {}

## Makes an army record standing at its home.
func _new(home: Settlement, lord: String, men: int, edge: float, day: float) -> Dictionary:
	var army := {"id": _next, "home": _index(home), "lord": lord, "men": men,
		"parts": [{"home": _index(home), "lord": lord, "men": men}], "target": _index(home),
		"aim": "subdue", "phase": "hold", "path": [], "from": day, "until": day, "march_days": 1.0,
		"at": [home.pos.x, home.pos.y], "edge": edge, "siege": 0.0, "loot": 0, "fed": true, "fwd": true,
		"command": "", "leader": "", "leader_title": "", "objective": {"kind": "hold"}, "queue": [],
		"post": [], "muster": {}, "mine": false, "raised": day, "history": [], "food": 0.0, "spoils": {},
		"kinds": Battles.kinds_for(self, home, lord, men)}
	army.edge *= Tiers.worth(home, army.kinds)
	army.raised_kinds = army.kinds.duplicate()
	_next += 1
	armies.append(army)
	return army

## Men marching from a town draw arms and armour from its stores, and fight the
## better for it. What survives comes back when they disband.
func _equip(army: Dictionary, home: Settlement) -> void:
	var kit := {}
	var share := 0.0
	for good: String in KIT_DRAWN:
		var wanted := ceilf(army.men / float(KIT_DRAWN[good]))
		var got := floorf(minf(home.goods.get(good, 0.0), wanted))
		if got > 0.0:
			home.goods[good] -= got
			kit[good] = got
		share += got / wanted / KIT_DRAWN.size()
	army.kit = kit
	army.kit_men = army.men
	army.edge *= 0.92 + 0.16 * share

## Hands back the gear of the men who returned, less what wore out.
func _hand_in(army: Dictionary) -> void:
	var whole := clampf(army.men / maxf(army.get("kit_men", army.men), 1.0), 0.0, 1.0)
	var home := town(army.home)
	for good: String in army.get("kit", {}):
		home.goods[good] = home.goods.get(good, 0.0) + floorf(army.kit[good] * KIT_KEPT * whole)
	army.erase("kit")

## They take bread with them; an army that leaves hungry melts away.
func _feed(army: Dictionary, home: Settlement, men: int, days: float) -> void:
	var bread: float = men * 0.002 * days * 2.0
	army.fed = army.fed and home.food >= bread
	army.stock = Supply.CARRY_DAYS if army.fed else Supply.SHORT_DAYS
	home.food = maxf(home.food - bread, 0.0)

## Puts an army on the road. The caller has already decided they may.
func march(home: Settlement, lord: String, men: int, target: Settlement, aim: String, day: float,
		edge := -1.0) -> Dictionary:
	var _p := Profiler.fn("War.march")
	if men < 1 or home == target or march_problem(home, target) or _game.omens.forbidden(home) != "":
		return {}
	var strength := edge if edge > 0.0 else edge_of(home)
	if lord == CITY:
		_game.manager.set_population(home, home.population - men)
	var army := _new(home, lord, men, strength, day)
	army.mine = _game.family != null and (lord == HOUSE or home == _game.family.home)
	if army.mine:
		army.command = "auto"
	if lord == CITY:
		_equip(army, home)
	_set_objective(army, {"kind": "take" if aim == "subdue" else "raid", "town": _index(target)}, day)
	_feed(army, home, men, army.march_days)
	target.government["grudge"] = _index(home)  # it will be remembered
	_game.chronicle.add("war", "%d men of %s march on %s." % [men, home.title, target.title], target)
	return army

# ---------- Orders in the field ----------

## Where an order points, in tiles.
func goal_of(objective: Dictionary, day: float) -> Vector2:
	match objective.kind:
		"destroy", "join":
			var other := find(int(objective.army))
			return position_of(other, day) if not other.is_empty() else Vector2(-1, -1)
		"hold":
			return Vector2(-1, -1)
	if objective.has("at"):
		return Vector2(objective.at[0], objective.at[1])
	return Vector2(town(objective.town).pos)

## An order in words.
func describe(objective: Dictionary) -> String:
	match objective.kind:
		"destroy":
			var other := find(int(objective.army))
			return "hunt down the army of %s" % town(other.home).title if not other.is_empty() else "hunt an army"
		"join": return "join the host"
		"return": return "return home"
		"hold": return "halt and wait"
	var where: String = town(objective.town).title if int(objective.get("town", -1)) >= 0 else "a point in the field"
	return "%s %s%s" % [ORDERS[objective.kind].to_lower(), where, " from the sea" if objective.get("sea", false) else ""]

## Stops an army where it is.
func _halt(army: Dictionary, day: float) -> void:
	var at := position_of(army, day)
	army.at = [at.x, at.y]
	army.path = []
	army.phase = "hold"
	army.from = day
	army.until = day

## Whether an army is standing at home, waiting to be used or sent away.
func at_home(army: Dictionary) -> bool:
	return army.has("home_since")

## Starts an army on an order, from wherever it now stands. False if it can't get there.
func _set_objective(army: Dictionary, objective: Dictionary, day: float) -> bool:
	if objective.kind == "return":
		recall(army, day)
		return true
	_halt(army, day)
	if objective.kind != "hold":
		army.erase("home_since")
	if objective.kind == "take" and army.lord == HOUSE and army.parts.size() < 2:
		objective = objective.merged({"kind": "raid"}, true)  # too few to hold a town
	army.objective = objective
	army.siege = 0.0
	if objective.kind == "hold":
		return true
	var here := Vector2(army.at[0], army.at[1])
	var goal := goal_of(objective, day)
	if goal.x < 0.0:
		army.objective = {"kind": "hold"}
		return false
	var enter: Settlement = null
	if int(objective.get("town", -1)) >= 0 and objective.kind not in ["take", "raid", "pillage"] \
			and welcome(town(army.home), town(objective.town)):
		enter = town(objective.town)
	var attacking: bool = objective.kind in ["take", "raid", "pillage"] and int(objective.get("town", -1)) >= 0
	var barred: String = _game.omens.forbidden(town(army.home)) if attacking else ""
	if barred != "":
		army.objective = {"kind": "hold"}
		if _mine(army):
			_say(army, barred)
		return false
	var way: Dictionary
	if objective.get("sea", false) or int(army.get("ships", 0)) > 0:  # once aboard, they stay with the ships
		if int(army.get("ships", 0)) <= 0:
			var why := sea_problem(town(army.home), town(objective.town), int(army.men))
			if here.distance_to(Vector2(town(army.home).pos)) > MEET:
				why = "They must embark at home."
			if why != "":
				army.objective = {"kind": "hold"}
				_say(army, "The army of %s cannot sail. %s" % [town(army.home).title, why])
				return false
			_embark(army)
			var against := town(objective.town)
			if attacking and against.type >= 4:  # a great port puts its guard ships to sea
				_game.fleets._new(int(objective.town), _rng.randi_range(2, against.type * 2), _game.fleets.harbour_of(against))
		way = sea_route(here, goal)
	else:
		way = route(here, goal, town(army.home), enter, town(objective.town) if attacking else null)
	if way.is_empty():
		army.objective = {"kind": "hold"}
		return false
	if int(objective.get("town", -1)) >= 0:
		army.target = int(objective.town)
	if objective.kind == "raid" or objective.kind == "pillage":
		army.aim = "raid"
	elif objective.kind == "take":
		army.aim = "subdue"
	army.phase = "march"
	army.path = way.path
	army.from = day
	army.until = day + way.days
	army.march_days = way.days
	if objective.kind in ["take", "raid", "pillage"] and int(army.get("holy", -1)) != int(army.target) \
			and not welcome(town(army.home), town(army.target)) \
			and Lore.next_festival(town(army.target).title, _game.clock.week).get("weeks", -1) == 0:
		army.holy = int(army.target)
		_game.repute.deed(town(army.home), "festival", town(army.target))
	if objective.kind in ["take", "raid", "pillage"] and Peace.truce(self, int(army.home), int(army.target)):
		truces.erase(Peace.key(int(army.home), int(army.target)))  # an oath broken
		var wronged := town(army.target)
		if wronged.government.has("regard"):
			wronged.government.regard = maxf(wronged.government.regard - Alliances.BETRAYAL, -100.0)
		if _mine(army):
			_game.household.favour = maxf(_game.household.favour - 8.0, 0.0)
		_say(army, "%s breaks its truce with %s." % [town(army.home).title, wronged.title])
		_game.repute.deed(town(army.home), "truce", wronged)
	if objective.kind == "take" and _game.dispatches != null:  # taking a town means war
		_game.dispatches.declare(town(army.home), town(army.target), day)
	if objective.kind in ["take", "raid", "pillage"] and int(army.get("rallied", -1)) != int(army.target):
		army.rallied = int(army.target)
		var from := town(army.home)
		var against := town(army.target)
		if Alliances.allied(_game, from, against):
			Alliances.leave(_game, from, against)
			_game.repute.deed(from, "alliance", against)
			if against.government.has("regard"):
				against.government.regard = maxf(against.government.regard - Alliances.BETRAYAL, -100.0)
		Alliances.rally(_game, against, from, day)
	return true

## Sends part of a town's men to stand with another until the danger passes.
func relieve(from: Settlement, to: Settlement, day: float) -> Dictionary:
	var index := _index(to)
	for army: Dictionary in armies:
		if int(army.get("relief", -1)) == index and int(army.home) == _index(from):
			return {}  # already on its way
	var men := int(available(from) * Alliances.CONTINGENT)
	if men < Alliances.FEWEST or march_problem(from, to):
		return {}
	var army := _new(from, CITY, men, edge_of(from), day)
	army.relief = index
	army.command = "auto"
	if not _set_objective(army, {"kind": "defend", "town": index}, day):
		armies.erase(army)
		return {}
	_game.manager.set_population(from, from.population - men)
	_equip(army, from)
	_feed(army, from, men, army.march_days)
	_say(army, "%s sends %d men to help %s." % [from.title, men, to.title], false)
	return army

## Whether anyone is still marching on or besieging a town.
func threatened(index: int) -> bool:
	return armies.any(func(a: Dictionary) -> bool:
		return int(a.target) == index and int(a.home) != index and a.phase in ["march", "siege", "raid", "battle"] \
			and not a.has("relief") and a.get("objective", {}).get("kind", "") in ["take", "raid", "pillage"])

## How long a rider takes to reach an army with new orders.
func order_delay(army: Dictionary, day: float) -> float:
	if army.command == "manual" or _game.family == null:
		return 0.0  # you are with it
	var km := Household._km(Vector2(_game.family.home.pos), position_of(army, day))
	return 0.0 if km < 2.0 else km * Config.ROAD_DETOUR / Config.RIDER_KM_PER_DAY

## Gives your army an order. leg adds it to a guided army's list instead of
## replacing what it is doing; wait is days it rests before setting off.
func order(army: Dictionary, objective: Dictionary, day: float, leg := false, wait := 0.0) -> float:
	Profiler.count("Army orders")
	var delay := order_delay(army, day)
	var message := {"arrives": day + delay, "objective": objective, "leg": leg, "wait": wait}
	if delay <= 0.0:
		_receive(army, message, day)
	else:
		army.post.append(message)
	return delay

## Acts on an order that has reached an army.
func _receive(army: Dictionary, message: Dictionary, day: float) -> void:
	if message.leg:
		army.queue.append({"objective": message.objective, "wait": message.wait})
		return
	army.queue = []
	army.erase("then")
	if message.objective.kind != "return":
		army.erase("stand_down")  # given new work after all
	if not _set_objective(army, message.objective, day):
		_say(army, "The army of %s can find no way to obey." % town(army.home).title)

## What an army does once it has finished an order.
func _finish(army: Dictionary, day: float) -> void:
	if army.command == "" or (army.command == "auto" and army.queue.is_empty()):
		recall(army, day)
	else:
		_halt(army, day)
		army.objective = {"kind": "hold"}

## Sends an army home. Contingents from other places part ways and go to their own.
func recall(army: Dictionary, day: float) -> void:
	if army.phase == "return" or at_home(army):
		return
	_halt(army, day)
	army.queue = []
	army.erase("then")
	for part: Dictionary in army.parts.duplicate():
		if int(part.home) == int(army.home):
			continue
		army.parts.erase(part)
		army.men -= int(part.men)
		var other := _new(town(part.home), part.lord, int(part.men), army.edge, day)
		other.edge = army.edge  # already counts their quality
		Battles.take(army.get("kinds", {}), int(part.men))
		other.at = army.at.duplicate()
		other.mine = army.mine
		_go_home(other, day)
	_go_home(army, day)

## Turns an army for home.
func _go_home(army: Dictionary, day: float) -> void:
	var here := Vector2(army.at[0], army.at[1])
	var way := sea_route(here, Vector2(town(army.home).pos)) if int(army.get("ships", 0)) > 0 \
		else route(here, Vector2(town(army.home).pos), town(army.home))
	if way.is_empty():
		way = {"days": 1.0, "path": [army.at, [town(army.home).pos.x, town(army.home).pos.y]]}
	army.phase = "return"
	army.objective = {"kind": "return"}
	army.fwd = true
	army.path = way.path
	army.from = day
	army.until = day + way.days
	army.march_days = way.days

## Where an army is, in tiles, at a moment.
func position_of(army: Dictionary, day: float) -> Vector2:
	var _p := Profiler.fn("War.position_of")
	var path: Array = army.path
	if path.size() < 2:
		if army.has("at"):
			return Vector2(army.at[0], army.at[1])
		return Vector2(town(army.home).pos)
	var share := clampf((day - army.from) / maxf(army.until - army.from, 0.01), 0.0, 1.0)
	if army.phase == "return" and not army.get("fwd", false):  # armies from older saves
		share = 1.0 - share
	elif army.phase == "siege":
		share = 1.0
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

## Whether an army is one of yours.
func _mine(army: Dictionary) -> bool:
	if _game.family == null:
		return false
	return army.get("mine", false) or army.lord == HOUSE or town(army.home) == _game.family.home

## Whether the player owns or directs this army.
func is_mine(army: Dictionary) -> bool:
	return _mine(army)

## Whether your house may give this army orders.
func commandable(army: Dictionary) -> bool:
	return _mine(army) and (army.get("mine", false) or army.lord == HOUSE or _game.household.commands_city())

## Whether news of this army matters to the player.
func _concerns_me(army: Dictionary) -> bool:
	return _mine(army) or (_game.family != null and town(army.target) == _game.family.home)

## Records and announces news about an army.
func _say(army: Dictionary, text: String, halt := true) -> void:
	var history: Array = army.get("history", [])
	history.append({"day": _game.clock.day(), "text": text})
	if history.size() > 40:
		history.pop_front()
	army.history = history
	_game.chronicle.add("war", text, town(army.target))
	news.emit(text, halt and _concerns_me(army))  # only halting news stops the clock
	if not halt and _concerns_me(army):
		mentioned.emit(text)

## Both sides lose men; returns true if the attacker wins.
func _battle(attack: float, defence: float) -> Dictionary:
	var _p := Profiler.fn("War._battle")
	Profiler.count("Fights resolved")
	var a := attack * _rng.randf_range(0.7, 1.3)
	var d := defence * _rng.randf_range(0.7, 1.3)
	var won := a > d
	# A small band can do a great host little harm, and suffers badly itself.
	var against_a := clampf(defence / maxf(attack, 1.0), 0.02, MOST_HARM)
	var against_d := clampf(attack / maxf(defence, 1.0), 0.02, MOST_HARM)
	return {"won": won, "attacker_lost": (_rng.randf_range(0.03, 0.08) if won else _rng.randf_range(0.1, 0.25)) * against_a,
		"defender_lost": (_rng.randf_range(0.1, 0.25) if won else _rng.randf_range(0.03, 0.08)) * against_d}

## Takes some men out of an army who have walked away unpaid.
func desert(army: Dictionary, men: int) -> void:
	_bury(army, men / maxf(army.men, 1.0))

## Puts some of the fallen back in the ranks (they were only hurt). Takes them
## off "dead" as it goes and returns how many came back.
func recover(army: Dictionary, dead: Dictionary, share: float) -> int:
	var back := 0
	for kind: String in dead:
		var number := int(dead[kind] * share)
		if number <= 0:
			continue
		dead[kind] -= number
		back += number
		army.kinds[kind] = int(army.kinds.get(kind, 0)) + number
	if back > 0 and not army.get("parts", []).is_empty():
		var part: Dictionary = army.parts[0]
		part.men += back
		army.men = int(army.men) + back
		if part.lord == HOUSE and _game.household != null:
			_game.household.retinue += back
	elif back > 0:
		army.men = int(army.men) + back
	return back

## Removes a share of an army's men as dead; returns how many of each kind.
func _bury(army: Dictionary, share: float) -> Dictionary:
	var dead := mini(ceili(army.men * share), int(army.men))
	if not army.has("parts"):
		army.parts = [{"home": army.home, "lord": army.lord, "men": army.men}]
	var left := dead
	for i in army.parts.size():
		var part: Dictionary = army.parts[i]
		var fell := left if i == army.parts.size() - 1 else mini(ceili(dead * float(part.men) / maxf(army.men, 1.0)), left)
		fell = mini(fell, int(part.men))
		part.men -= fell
		left -= fell
		if part.lord == HOUSE and _game.household != null:
			_game.household.retinue = maxi(_game.household.retinue - fell, 0)
	army.men -= dead
	if not army.has("kinds"):
		army.kinds = Battles.kinds_for(self, town(army.home), army.lord, int(army.men) + dead)
	return Battles.take(army.kinds, dead)

## What an army does on reaching the end of its march.
func _arrive(army: Dictionary, day: float) -> void:
	var _p := Profiler.fn("War._arrive")
	var told: Dictionary = army.get("objective", {"kind": "take" if army.aim == "subdue" else "raid"})
	if told.kind not in ["take", "raid", "pillage"]:
		_halt(army, day)
		if told.kind == "move":
			_say(army, "The army of %s has arrived." % town(army.home).title, false)
		elif told.kind == "defend":
			var guarded := town(told.town)
			if guarded != town(army.home) and Alliances.allied(_game, town(army.home), guarded) \
					and not army.get("aided", false):
				army.aided = true
				_game.repute.good(town(army.home), "aid")
			_say(army, "The army of %s stands guard at %s." % [town(army.home).title, town(told.town).title], false)
		return
	var target := town(army.target)
	if _index(target) == int(army.home) or target.suzerain == town(army.home):
		_finish(army, day)  # it is already ours
		return
	Battles.assault(self, army, day)

## Makes a beaten town a vassal or takes hold of it.
func _subdue(army: Dictionary) -> void:
	var target := town(army.target)
	var home := town(army.home)
	var lord := home.overlord if home.overlord != null else home
	if target == lord or target.suzerain == lord:
		return
	Conquest.throw_off(lord, target)
	_game.repute.took(lord, Repute.size_of(target))
	if target.overlord == null:
		for s: Settlement in _game.settlements:  # it can't keep vassals of its own
			if s.suzerain == target:
				s.suzerain = null
		target.suzerain = lord
		target.vassal_since = _game.clock.week
		Diplomacy.forced_under(target, _index(lord), _game.clock.week)
		target.loyalty = 30.0
		news.emit("%s is now a vassal of %s." % [target.title, lord.title], _concerns_me(army))
	else:
		target.holder = lord
		target.status = Settlement.Status.OCCUPIED_COLONY if target.parent != null \
			else Settlement.Status.OCCUPIED_CITY_STATE
		news.emit("%s is occupied by %s." % [target.title, lord.title], _concerns_me(army))
	Conquest.decide(self, army)

## What winning or losing does for the one who sent them.
func _reward(army: Dictionary, won: bool) -> void:
	var target := town(army.target)
	var house := _game.household
	if not _mine(army) or house == null:
		return
	house.favour = clampf(house.favour + (6.0 if won else -8.0), 0.0, 100.0)
	target.government.regard = minf(target.government.get("regard", 0.0), -60.0)

## Whether an army is standing in its own town, and so could break up where it is.
func is_home(army: Dictionary, day: float) -> bool:
	return army.phase == "hold" and (at_home(army) \
		or position_of(army, day).distance_to(Vector2(town(army.home).pos)) <= MEET)

## Stands an army down: at once if it is at home, otherwise it marches back and
## breaks up there, so its plunder still has to make the journey.
func stand_down(army: Dictionary, day: float) -> void:
	if is_home(army, day):
		disband(army)
		return
	if army.phase != "return":
		order(army, {"kind": "return"}, day)
	army.stand_down = true

## An army that has reached home. Yours stays under arms for a while; others go
## straight back to their fields.
func _come_home(army: Dictionary, day: float) -> void:
	var home := town(army.home)
	Mercenaries.discharge_all(army)
	var stays: bool = _game.family != null and army.men > 0 and _mine(army) \
		and (army.lord == HOUSE or home == _game.family.home) and not army.get("stand_down", false)
	_unload(army)
	_moor(army)
	army.erase("wronged")  # another outing would be another offence
	if not stays:
		disband(army)
		return
	army.phase = "hold"
	army.objective = {"kind": "hold"}
	army.queue = []
	army.path = []
	army.at = [home.pos.x, home.pos.y]
	army.target = army.home
	army.home_since = day
	_say(army, "%d men come home to %s and stand ready." % [army.men, home.title])

## Hands over what an army carried off.
func _unload(army: Dictionary) -> void:
	var home := town(army.home)
	var spoils: Dictionary = army.get("spoils", {})
	if not spoils.is_empty() or army.get("food", 0.0) > 0.0:
		for good: String in spoils:
			home.goods[good] = home.goods.get(good, 0.0) + spoils[good]
		home.food += army.get("food", 0.0)
		_say(army, "The stores of %s take in the army's plunder." % home.title)
		army.spoils = {}
		army.food = 0.0
	army.erase("victims")
	if army.loot <= 0:
		return
	if army.lord == CITY:
		# A house that led the city's men keeps a share of the coin.
		var share := int(army.loot * HOUSE_SHARE) if army.command != "" and army.mine and _game.household != null else 0
		if share > 0:
			_game.household._spend(share, "your share of the plunder")
		home.goods[Goods.MONEY] = home.goods.get(Goods.MONEY, 0.0) + army.loot - share
	elif army.lord == HOUSE and _game.household != null:
		_game.household._spend(army.loot, "plunder brought home")
	_say(army, "The army of %s brings home %d drachmae in plunder." % [home.title, army.loot])
	army.loot = 0

## Ends an army, sending its men back to the places they came from.
func disband(army: Dictionary) -> void:
	Mercenaries.discharge_all(army)
	_hand_in(army)
	_moor(army)
	_unload(army)
	armies.erase(army)
	for part: Dictionary in army.get("parts", [{"home": army.home, "lord": army.lord, "men": army.men}]):
		if part.lord == CITY:
			var from := town(part.home)
			_game.manager.set_population(from, from.population + int(part.men))
	_say(army, "%d men of %s are stood down." % [army.men, town(army.home).title])

## Days since your longest-serving army was raised, for each army raised too long.
func overdue(day: float) -> Array:
	return armies.filter(func(a: Dictionary) -> bool: return _mine(a) and day - a.get("raised", day) > WARN_DAYS)

# ---------- Forts ----------

## The fort with this id, or an empty dictionary.
func fort(id: int) -> Dictionary:
	for f: Dictionary in forts:
		if int(f.id) == id:
			return f
	return {}

## Where a fort stands, in tiles.
func fort_tile(f: Dictionary) -> Vector2i:
	return Vector2i(int(f.at[0]), int(f.at[1]))

## Why a fort can't be built on this tile, or "".
func fort_problem(tile: Vector2i) -> String:
	if forts.size() >= MOST_FORTS:
		return "You can't hold more than %d forts." % MOST_FORTS
	if not _game.map.has_cell(tile) or _game.is_sea(tile) or _game.map.get_terrain(tile) == TerrainData.LAKE:
		return "A fort needs dry ground."
	if _game.manager.at(tile) != null:
		return "A town already stands there."
	if Household._km(Vector2(tile), Vector2(_game.family.home.pos)) > FORT_REACH_KM:
		return "That is too far from your city (more than %d km)." % FORT_REACH_KM
	for f: Dictionary in forts:
		if Household._km(Vector2(tile), Vector2(fort_tile(f))) < 3.0:
			return "There is already a fort close by."
	if route(Vector2(_game.family.home.pos), Vector2(tile)).is_empty():
		return "There is no way there."
	if _game.household.treasury < FORT_COST:
		return "It costs %d drachmae." % FORT_COST
	return ""

## A name for a fort on this tile, after the nearest town.
func fort_name(tile: Vector2i) -> String:
	var best: Settlement = null
	for s: Settlement in _game.settlements:
		if not s.gone and s.type >= Config.VILLAGE_TYPE and (best == null
				or s.pos.distance_squared_to(tile) < best.pos.distance_squared_to(tile)):
			best = s
	return "Fort near %s" % best.title if best != null else "Fort"

## Pays for a fort and starts building it.
func build_fort(tile: Vector2i, day: float) -> Dictionary:
	if fort_problem(tile) != "":
		return {}
	_game.household._spend(-FORT_COST, "building a fort")
	var f := {"id": _next, "at": [tile.x, tile.y], "name": fort_name(tile), "ready": day + FORT_DAYS, "built": false}
	_next += 1
	forts.append(f)
	_game.chronicle.add("city", "Work begins on the %s." % f.name.replace("Fort", "fort"), _game.family.home)
	return f

## Pulls a fort down.
func demolish(id: int) -> void:
	forts.erase(fort(id))

## Whether a will set upon b if they meet.
func _hostile(a: Dictionary, b: Dictionary) -> bool:
	if a.phase in ["return", "battle"] or b.phase == "battle":
		return false
	var told: Dictionary = a.get("objective", {})
	if told.get("kind", "") == "destroy" and int(told.army) == int(b.id):
		return true
	if _mine(a) and _mine(b):
		return false
	# Plunder on its way home can be taken back by those it was taken from.
	var robbed: bool = b.get("victims", []).any(func(v: Variant) -> bool:
		return int(v) == int(a.home) or (_mine(a) and _game.family != null and town(v) == _game.family.home))
	if robbed:
		return true
	if b.phase == "return":
		return false
	var attacking: bool = a.phase in ["march", "siege", "raid"]
	# Men sent to help a town fight whoever comes against it.
	if b.has("relief") and int(b.relief) == int(a.target) and int(a.home) != int(b.relief) \
			and not a.has("relief") and attacking:
		return true
	if int(a.target) == int(b.home) and attacking:
		return true
	if attacking and _game.leagues.hostile(town(a.home), town(b.home)):
		return true
	# Your armies bar the way of anyone coming for your city.
	return _game.family != null and not _mine(a) and _mine(b) and town(a.target) == _game.family.home

## Whether "a" beat "b" lately, would not chase it, and "b" is still making off.
func _spared(a: Dictionary, b: Dictionary, day: float) -> bool:
	return day < float(a.get("let_go", {}).get(str(int(b.id)), 0.0)) and b.phase in ["hold", "return"] \
		and not a.get("pursue", false)

## Armies that meet in the open and mean harm join battle.
func _clashes(day: float) -> void:
	var _p := Profiler.fn("War._clashes")
	for a: Dictionary in armies:
		for b: Dictionary in armies:
			if a == b or a.get("avoid", 0.0) > day or b.get("avoid", 0.0) > day or not _hostile(a, b) \
					or afloat(a, day) != afloat(b, day) or _spared(a, b, day) or _spared(b, a, day):
				continue
			var at_a := position_of(a, day)
			var at_b := position_of(b, day)
			if at_a.distance_to(at_b) * Config.TILE_METRES <= FIELD_METRES \
					and WallWays.town_at(wall_cells(), at_a) == WallWays.town_at(wall_cells(), at_b):
				Battles.meet(self, a, b, day)

## Towns that are being come for raise their own men and go out to meet the
## enemy, if they have any hope of beating them. Your own city does so too when
## its army is not yours to command.
func _sorties(day: float) -> void:
	var _p := Profiler.fn("War._sorties")
	for foe: Dictionary in armies.duplicate():
		if foe.phase not in ["march", "raid", "siege"] or foe.has("relief") or foe.has("sortie") \
				or foe.get("objective", {}).get("kind", "") not in ["take", "raid", "pillage"]:
			continue
		var t := town(foe.target)
		if t.gone or t.type < Config.TOWN_TYPE or int(foe.target) == int(foe.home) or welcome(t, town(foe.home)):
			continue
		if _game.family != null and t == _game.family.home and _game.household.commands_city():
			continue  # that is for you to decide
		var met: Array = foe.get("met", [])
		var at := position_of(foe, day)
		if int(foe.target) in met or Household._km(at, Vector2(t.pos)) > SORTIE_KM:
			continue
		if _game.family == null or t != _game.family.home:  # others call out all they can
			if not Laws.locked(t, "service"):
				t.service_law = maxi(t.service_law, Military.ALL_FREE)
		var edge := edge_of(t) * HOME_GROUND
		var each := strength_of(t) * HOME_GROUND
		var theirs := fighting(foe)
		var men := mini(int(available(t) * SORTIE_SHARE), ceili(theirs * 1.3 / each))
		if men < SORTIE_FEWEST or men * each < theirs * SORTIE_ODDS:
			continue  # better to stay behind the walls
		var army := _new(t, CITY, men, edge, day)
		army.sortie = int(foe.id)
		army.command = "auto"
		if not _set_objective(army, {"kind": "destroy", "army": int(foe.id)}, day):
			armies.erase(army)
			continue
		army.repath = day + 1.0
		met.append(int(foe.target))
		foe.met = met
		_game.manager.set_population(t, t.population - men)
		_equip(army, t)
		_feed(army, t, men, army.march_days)
		_say(army, "%s raises %d men to drive off the army of %s." % [t.title, men, town(foe.home).title], false)

# ---------- Raising and mustering ----------

## Those who could lead: [{name, title, traits, family}]. Only your own house may
## lead an army in person.
func commanders(in_person: bool) -> Array:
	var found: Array = []
	var home := _game.family.home
	var busy := armies.map(func(a: Dictionary) -> String: return a.get("leader", ""))
	var add := func(person: Person, title: String, race: String) -> void:
		if person.age(_game.clock.week) < Races.named(race).adult_age or person.name in busy \
				or Peace.captive(self, person.name) or Intrigue.wounded(_game, person.name):
			return
		if person.female and not home.women_fight:
			return
		found.append({"name": person.name, "title": title, "traits": person.traits})
	for person: Person in _game.family.members():
		add.call(person, "head of your house" if person == _game.family.head else "of your house", _game.family.race)
	if in_person:
		return found
	for house: Family in _game.families:
		if house != _game.family:
			add.call(house.head, "head of the %s" % house.name, house.race)
	for data: Array in home.government.rulers:
		var ruler := Person.from_data(data)
		if found.all(func(c: Dictionary) -> bool: return c.name != ruler.name):
			add.call(ruler, "of the city's rulers", home.race)
	return found

## Fighting bonus a leader's traits give.
static func leadership(traits: Array) -> float:
	var bonus := 1.0
	for pair: Array in [["Brave", 0.1], ["Cautious", 0.04], ["Intelligent", 0.06], ["Cowardly", -0.1],
			["Reckless", -0.04], ["Lazy", -0.06]]:
		if pair[0] in traits:
			bonus += pair[1]
	return bonus

## The most allied cities that will send men to one muster: the nearest.
const MOST_ALLIES := 12
## Share of its muster an allied city sends.
const ALLY_SHARE := 0.25

## Who could be called to a muster: [{kind, town, house, name, men, chance, days}].
func callable(against := -1) -> Array:
	var found: Array = []
	if _game.household == null or _game.family == null:
		return found
	var home := _game.family.home
	var commands := _game.household.commands_city()
	for i in _game.families.size():
		var house: Family = _game.families[i]
		if house != _game.family and house.allied:
			found.append({"kind": "allies", "town": _index(home), "house": i, "name": house.title(),
				"men": 40, "chance": 1.0, "days": 1.0})
	var others: Array = []
	for s: Settlement in _game.settlements:
		# The town marched against is not asked to help.
		if s == home or s.gone or (against >= 0 and (_index(s) == against or s.suzerain == town(against))):
			continue
		var vassal: bool = s.suzerain == home or (s.overlord == home and s.type >= 2)
		var km := Household._km(Vector2(s.pos), Vector2(home.pos))
		var kind := ""
		var chance := 1.0
		var ally := Alliances.allied(_game, home, s)
		if ally:
			kind = "allies"
			chance = clampf(0.9 - km / 400.0, 0.2, 0.9)  # the far ones find reasons
		elif vassal:
			if not commands:
				continue
			kind = "vassals"
		elif s.type >= Config.TOWN_TYPE and s.government.has("regard") and km <= 150.0:
			var regard: float = s.government.regard
			kind = "allies" if regard >= 30.0 else "cities"
			chance = clampf(0.1 + regard / 120.0 + _game.household.favour / 300.0
				+ _game.opinions.of(s, home) / 300.0, 0.03, 0.95)
			if not Diplomacy.will_trade(home, s) and not Cheats.yes_man:
				continue
		else:
			continue
		var share := 0.4 if kind == "vassals" else ALLY_SHARE
		var men := int(available(s) * share)
		if men < 10:
			continue
		var entry := {"kind": kind, "town": _index(s), "house": -1, "name": s.title, "men": men,
			"chance": 1.0 if Cheats.yes_man else chance, "days": km * Config.ROAD_DETOUR / Config.RIDER_KM_PER_DAY, "km": km}
		if kind == "cities":
			others.append(entry)
		else:
			found.append(entry)
	others.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.km < b.km)
	var sworn := found.filter(func(e: Dictionary) -> bool: return e.kind == "allies" and e.house < 0)
	if sworn.size() > MOST_ALLIES:
		sworn.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.km < b.km)
		for far: Dictionary in sworn.slice(MOST_ALLIES):
			found.erase(far)
	found.append_array(others.slice(0, 8))
	return found

## Sends riders to ask for contingents to join a host.
func summon(host: Dictionary, entries: Array, day: float) -> void:
	for entry: Dictionary in entries:
		var asked := calls.any(func(c: Dictionary) -> bool:
			return c.name == entry.name and int(c.join) == int(host.id))
		if not asked:
			calls.append(entry.duplicate().merged({"join": int(host.id), "arrives": day + entry.days}, true))

## How many summoned forces are still on the way to a host.
func expected(host: Dictionary) -> int:
	var _p := Profiler.fn("War.expected")
	var count := 0
	for summons: Dictionary in calls:
		if int(summons.join) == int(host.id):
			count += 1
	for army: Dictionary in armies:
		if army.get("objective", {}).get("kind", "") == "join" and int(army.objective.army) == int(host.id):
			count += 1
	return count

## What a summoned force does when the call reaches it.
func _answer(summons: Dictionary, day: float) -> void:
	var _p := Profiler.fn("War._answer")
	var host := find(int(summons.join))
	if host.is_empty() or host.phase == "return":
		return
	var from := town(summons.town)
	if _rng.randf() >= summons.chance and not Cheats.yes_man:
		_say(host, "%s will send no men." % summons.name, false)
		return
	var men := int(summons.men)
	var lord := "ally"  # a house's own followers leave no city short
	if int(summons.house) < 0:
		lord = CITY
		men = mini(men, available(from))
		if men < 10:
			_say(host, "%s has no men to send." % summons.name, false)
			return
		_game.manager.set_population(from, from.population - men)
	var army := _new(from, lord, men, edge_of(from), day)
	army.mine = true
	army.command = "auto"
	if lord == CITY:
		_equip(army, from)
	_say(host, "%s answers the call with %d men." % [summons.name, men], false)
	_set_objective(army, {"kind": "join", "army": int(host.id)}, day)
	_feed(army, from, men, army.march_days)

## Raises a new army from your city and retinue. plan: {command, leader, title,
## traits, city_men, house_men, muster: {at, town}, objective, allies}.
## Returns why not, or "".
func raise_problem(plan: Dictionary) -> String:
	var _p := Profiler.fn("War.raise_problem")
	var house := _game.household
	var home := _game.family.home
	if plan.city_men + plan.house_men < 10:
		return "There are too few men."
	if plan.city_men > 0 and not house.commands_city():
		return "Only the strategos or the head of the city may call out its army."
	if plan.city_men > available(home) or plan.house_men > house.retinue_free():
		return "You don't have that many men."
	if plan.leader == "":
		return "No one is free to lead it."
	if plan.command == "auto" and plan.objective.kind == "take" and plan.city_men == 0 and plan.allies.is_empty():
		return "A retinue can raid, but it can't hold a town."
	if plan.objective.get("sea", false):
		var why := sea_problem(home, town(plan.objective.town), plan.city_men + plan.house_men)
		if why != "":
			return why
		if int(plan.muster.get("town", -1)) != _index(home):
			return "Ships load at home: muster there."
	if int(plan.muster.get("town", -1)) != _index(home) and \
			route(Vector2(home.pos), Vector2(plan.muster.at[0], plan.muster.at[1])).is_empty():
		return "There is no way to the muster point."
	return ""

## Raises an army from a plan.
func raise(plan: Dictionary, day: float) -> Dictionary:
	var _p := Profiler.fn("War.raise")
	Profiler.count("Armies raised")
	if raise_problem(plan) != "":
		return {}
	var home := _game.family.home
	var city_men: int = plan.city_men
	var house_men: int = plan.house_men
	var lord := CITY if city_men > 0 else HOUSE
	var edge := (city_men * edge_of(home) + house_men) / float(city_men + house_men)
	var army := _new(home, lord, city_men + house_men, edge * leadership(plan.traits), day)
	army.parts = []
	if city_men > 0:
		army.parts.append({"home": _index(home), "lord": CITY, "men": city_men})
		_game.manager.set_population(home, home.population - city_men)
	if house_men > 0:
		army.parts.append({"home": _index(home), "lord": HOUSE, "men": house_men})
	army.mine = true
	if city_men > 0:
		_equip(army, home)
	army.command = plan.command
	army.leader = plan.leader
	army.leader_title = plan.title
	army.muster = plan.muster
	_feed(army, home, army.men, 14.0)
	summon(army, plan.allies, day)
	if int(plan.muster.get("town", -1)) != _index(home):
		_set_objective(army, {"kind": "move", "at": plan.muster.at, "town": int(plan.muster.get("town", -1))}, day)
	if plan.command == "auto" and plan.objective.kind != "hold":
		army.then = plan.objective
		army.wait_until = day + MUSTER_WAIT
	_say(army, "%s raises %d men at %s." % [plan.leader, army.men, home.title], false)
	return army

## Contingents that have reached their host fold into it.
func _merge(day: float) -> void:
	for army: Dictionary in armies.duplicate():
		var told: Dictionary = army.get("objective", {})
		if told.get("kind", "") != "join" or army not in armies:
			continue
		var host := find(int(told.army))
		if host.is_empty() or host.phase == "return":
			recall(army, day)
			continue
		var here := position_of(army, day)
		if here.distance_to(position_of(host, day)) <= MEET:
			var total: float = host.men + army.men
			host.edge = (host.edge * host.men + army.edge * army.men) / maxf(total, 1.0)
			host.men = int(total)
			host.parts.append_array(army.parts)
			var gear: Dictionary = host.get_or_add("kit", {})
			for good: String in army.get("kit", {}):
				gear[good] = gear.get(good, 0.0) + army.kit[good]
			host.kit_men = host.get("kit_men", 0) + army.get("kit_men", 0)
			host.fed = host.fed and army.fed
			for kind: String in army.get("kinds", {}):
				host.kinds[kind] = host.get("kinds", {}).get(kind, 0) + army.kinds[kind]
				var raised: Dictionary = host.get_or_add("raised_kinds", {})
				raised[kind] = raised.get(kind, 0) + army.get("raised_kinds", army.kinds).get(kind, 0)
			armies.erase(army)
			_say(host, "%d men of %s join the host, now %d strong." % [army.men, town(army.home).title, host.men], false)
		elif army.phase == "hold" or day >= army.get("repath", 0.0):
			# Make for where the host is going to stop, or where it is now.
			var goal := position_of(host, day)
			if host.phase == "march" and not host.path.is_empty():
				goal = Vector2(host.path[-1][0], host.path[-1][1])
			# The host's friends let in those who come to join it.
			var inside := WallWays.town_at(wall_cells(), goal)
			var way := route(here, goal, town(army.home),
				town(inside) if inside >= 0 and welcome(town(host.home), town(inside)) else null)
			army.repath = day + 2.0
			if not way.is_empty() and here.distance_to(goal) > 1.0:
				army.at = [here.x, here.y]
				army.phase = "march"
				army.path = way.path
				army.from = day
				army.until = day + way.days
				army.march_days = way.days

## A hunter keeps turning toward its quarry.
func _hunt(army: Dictionary, day: float) -> void:
	var quarry := find(int(army.objective.army))
	var too_far: bool = army.has("sortie") and not quarry.is_empty() \
		and Household._km(position_of(quarry, day), Vector2(town(army.home).pos)) > CHASE_KM
	if too_far or quarry.is_empty() or (quarry.phase == "return" and quarry.get("victims", []).is_empty()):
		_say(army, "The quarry is gone.")
		army.objective = {"kind": "hold"}
		_finish(army, day)
	elif day >= army.get("repath", 0.0):
		var told: Dictionary = army.objective
		_set_objective(army, told, day)
		army.repath = day + 1.0

## What a standing army does next.
func _wait(army: Dictionary, day: float) -> void:
	if army.has("then"):  # gathering before setting out
		if expected(army) == 0 or day >= army.wait_until:
			var told: Dictionary = army.then
			army.erase("then")
			if told.kind == "take" and army.lord == HOUSE and army.parts.size() < 2:
				told = {"kind": "raid", "town": told.town}
			if _set_objective(army, told, day) and int(told.get("town", -1)) >= 0 and told.kind in ["take", "raid", "pillage"]:
				town(told.town).government["grudge"] = int(army.home)
				_say(army, "%d men of %s march on %s." % [army.men, town(army.home).title, town(told.town).title], false)
	elif not army.get("queue", []).is_empty():
		var next: Dictionary = army.queue[0]
		if not next.has("due"):
			next.due = day + next.wait
		if day >= next.due:
			army.queue.pop_front()
			_set_objective(army, next.objective, day)

## Moves all calls and armies forward to this moment.
func advance(day: float) -> void:
	var _p := Profiler.fn("War.advance")
	for summons: Dictionary in calls.duplicate():
		if day >= summons.arrives:
			calls.erase(summons)
			_answer(summons, day)
	for f: Dictionary in forts:
		if not f.built and day >= f.ready:
			f.built = true
			var text := "The %s is finished." % f.name.replace("Fort", "fort")
			_game.chronicle.add("city", text, _game.family.home)
			news.emit(text, true)
	for army: Dictionary in armies.duplicate():
		if army not in armies:
			continue
		Tactics.weary(army, day, _game.clock.season() == "Winter")
		if at_home(army) and day - army.home_since >= HOME_DAYS and not army.has("then"):
			disband(army)
			continue
		if army.has("relief") and army.phase not in ["return", "battle"] and not threatened(int(army.relief)):
			recall(army, day)
			continue
		if army.men < 1:
			armies.erase(army)
			_say(army, "Nothing is left of the army from %s." % town(army.home).title)
			continue
		for message: Dictionary in army.get("post", []).duplicate():
			if day >= message.arrives and army.phase not in ["return", "battle"]:
				army.post.erase(message)
				_receive(army, message, day)
		var kind: String = army.get("objective", {}).get("kind", "")
		if kind == "destroy" and army.phase not in ["return", "battle"]:
			_hunt(army, day)
		if army.phase == "hold":
			if kind != "join" and kind != "destroy":
				_wait(army, day)
			continue
		if day < army.until:
			continue
		match army.phase:
			"march":
				if kind == "join":
					_halt(army, day)
				else:
					_arrive(army, day)
			"battle": Battles.resolve(self, army, day)
			"raid": Battles.raid_step(self, army, day)
			"siege": Siege.week(self, army, day)
			"return": _come_home(army, day)
	Alliances.envoys_due(_game, day)
	_game.dispatches.advance(day)
	Peace.advance(self, day)
	_sorties(day)
	_merge(day)
	_clashes(day)
	Supply.advance(self, day)
	_intercepts(day)
	_watch_borders(day)
	_game.scouting.advance(day)

## Your city's zone, and those of its vassals.
func _our_ground(tile: Vector2) -> bool:
	var _p := Profiler.fn("War._our_ground")
	var centre := _game.influence.centre_at(Vector2i(tile), _game.settlements)
	var home := _game.family.home
	return centre != null and (centre == home or centre.suzerain == home or centre == home.overlord)

## Reports each foreign army once, as it crosses the border.
func _watch_borders(day: float) -> void:
	var _p := Profiler.fn("War._watch_borders")
	if _game.family == null:
		return
	var home := _game.family.home
	for army: Dictionary in armies:
		var from := town(army.home)
		if _mine(army) or from == home or from.suzerain == home or from.overlord == home:
			continue
		var inside := _our_ground(position_of(army, day))
		if inside and not army.get("seen", false) and army.phase != "return":
			# Only a force that means you harm is worth stopping the clock for.
			var aimed := int(army.get("target", -1))
			var at_us: bool = aimed >= 0 and (town(aimed) == home or town(aimed).suzerain == home)
			if at_us or Peace.at_war(self, _index(home), int(army.home)):
				intruder.emit(army)
		army.seen = inside

## Armies and calls as plain data for saving.
func to_data() -> Dictionary:
	return {"next": _next, "armies": armies, "calls": calls, "forts": forts, "burns": burns,
		"scores": scores, "truces": truces, "talks": talks, "captives": captives,
		"reparations": reparations, "scouting": _game.scouting.to_data()}

## Restores armies and calls from saved data.
func from_data(data: Dictionary) -> void:
	_next = int(data.get("next", 1))
	armies = data.get("armies", [])
	calls = data.get("calls", [])
	forts = data.get("forts", [])
	for army: Dictionary in armies:  # fill in what older saves lack
		army.merge({"raised": army.from, "parts": [{"home": army.home, "lord": army.lord, "men": army.men}], "command": "",
			"leader": "", "leader_title": "", "queue": [], "post": [], "muster": {}, "mine": false,
			"objective": {"kind": "return" if army.phase == "return" else
				("take" if army.aim == "subdue" else "raid"), "town": int(army.target)}})
	burns = data.get("burns", [])
	scores = data.get("scores", {})
	truces = data.get("truces", {})
	talks = data.get("talks", [])
	captives = data.get("captives", [])
	reparations = data.get("reparations", [])
	_game.scouting.from_data(data.get("scouting", {}))
