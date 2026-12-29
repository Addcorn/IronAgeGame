class_name War
extends RefCounted
# Armies on the map. An army is raised from a town (or your house's retinue),
# marches, fights without your hand on it, besieges walled places, and comes
# home. Kept as plain data so it saves as it is. Times are in days.

signal news(text: String, mine: bool)

const KM_PER_DAY := 22.0      # an army on the road
const SEA_DAYS := 3.0         # extra, for loading and landing ships
const RETINUE_MAX := 300
const RETINUE_PRICE := 2      # drachmae a man to raise
const RETINUE_UPKEEP := 0.1   # drachmae a man a week
const WALLS := [1.0, 1.0, 1.0, 1.25, 1.4, 1.6]  # by size of place
const DEFENDERS := 0.35       # share of the muster that turns out at once
const FIELD_METRES := 2000.0  # hostile armies this close must fight
const AIMS := {"raid": "Raid", "subdue": "Subdue"}
const HOUSE := "house"
const CITY := "city"

var armies: Array = []  # {id, home, lord, men, target, aim, phase, path, from, until, pos, edge, siege, loot}
var _next := 1
var _game: TerrainGame
var _rng := RandomNumberGenerator.new()

func setup(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "war"])

func town(i: Variant) -> Settlement:
	return _game.settlements[int(i)]

func _index(s: Settlement) -> int:
	return _game.settlements.find(s)

# Fighting men a town could still send. Those already away have left its people.
func available(s: Settlement) -> int:
	return int(Military.muster(s, _game.settlements, _game.world.deposits).strength)

# How well armed a town's soldiers are, as a multiplier.
func edge_of(s: Settlement) -> float:
	var muster := Military.muster(s, _game.settlements, _game.world.deposits)
	return 0.6 + 0.4 * float(muster.overall)

# What would meet an attacker at this town.
func garrison(s: Settlement) -> float:
	var men := available(s) * DEFENDERS
	for army: Dictionary in armies:  # an army of theirs already at home
		if int(army.home) == _index(s) and army.phase == "home":
			men += army.men
	var total := men * edge_of(s)
	if _game.household != null and _game.family != null and s == _game.family.home:
		total += _game.household.retinue_free()  # your people stand with the city
	return total * WALLS[s.type] + 1.0

static func odds(attack: float, defence: float) -> float:
	# Each side's luck runs from 0.7 to 1.3.
	return clampf((attack / maxf(defence, 1.0) - 0.54) / 1.32, 0.0, 1.0)

func _route(from: Settlement, to: Settlement) -> Dictionary:
	var way := _game.household.travel(from, to)
	if way.days < 0.0:
		return {}
	var days: float = way.days + SEA_DAYS if way.by == "ship" else \
		Household._km(from.pos, to.pos) * Config.ROAD_DETOUR / KM_PER_DAY
	return {"days": maxf(days, 1.0), "path": way.path.map(func(p: Vector2) -> Array: return [p.x, p.y])}

func days_to(from: Settlement, to: Settlement) -> float:
	return _route(from, to).get("days", -1.0)

# Puts an army on the road. The caller has already decided they may.
# Whether no road or sea lane leads from one place to the other.
func march_problem(from: Settlement, to: Settlement) -> bool:
	return _route(from, to).is_empty()

func march(home: Settlement, lord: String, men: int, target: Settlement, aim: String, day: float,
		edge := -1.0) -> Dictionary:
	var way := _route(home, target)
	if men < 1 or home == target or way.is_empty():
		return {}
	if lord == CITY:
		_game.manager.set_population(home, home.population - men)
	# They take bread with them; an army that leaves hungry melts away.
	var bread: float = men * 0.002 * way.days * 2.0
	var fed: bool = home.food >= bread
	home.food = maxf(home.food - bread, 0.0)
	var army := {"id": _next, "home": _index(home), "lord": lord, "men": men, "target": _index(target),
		"aim": aim, "phase": "march", "path": way.path, "from": day, "until": day + way.days,
		"march_days": way.days, "edge": edge if edge > 0.0 else edge_of(home), "siege": 0.0, "loot": 0, "fed": fed}
	_next += 1
	armies.append(army)
	target.government["grudge"] = _index(home)  # it will be remembered
	return army

func recall(army: Dictionary, day: float) -> void:
	if army.phase == "return":
		return
	var share := 1.0
	if army.phase == "march":
		share = clampf((day - army.from) / maxf(army.until - army.from, 0.01), 0.0, 1.0)
	army.phase = "return"
	army.until = day + maxf(army.march_days * share, 0.5)
	army.from = army.until - army.march_days

func position_of(army: Dictionary, day: float) -> Vector2:
	var path: Array = army.path
	var share := clampf((day - army.from) / maxf(army.until - army.from, 0.01), 0.0, 1.0)
	if army.phase == "return":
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

func _mine(army: Dictionary) -> bool:
	if _game.family == null:
		return false
	return army.lord == HOUSE or town(army.home) == _game.family.home

func _concerns_me(army: Dictionary) -> bool:
	return _mine(army) or (_game.family != null and town(army.target) == _game.family.home)

func _say(army: Dictionary, text: String) -> void:
	news.emit(text, _concerns_me(army))

# Both sides lose men; returns true if the attacker wins.
func _battle(attack: float, defence: float) -> Dictionary:
	var a := attack * _rng.randf_range(0.7, 1.3)
	var d := defence * _rng.randf_range(0.7, 1.3)
	var won := a > d
	return {"won": won, "attacker_lost": _rng.randf_range(0.05, 0.15) if won else _rng.randf_range(0.2, 0.4),
		"defender_lost": _rng.randf_range(0.2, 0.4) if won else _rng.randf_range(0.05, 0.15)}

func _bury(army: Dictionary, share: float) -> int:
	var dead := mini(ceili(army.men * share), int(army.men))
	army.men -= dead
	if army.lord == HOUSE and _game.household != null:
		_game.household.retinue = maxi(_game.household.retinue - dead, 0)
	return dead

func _arrive(army: Dictionary, day: float) -> void:
	var target := town(army.target)
	var home := town(army.home)
	var defence := garrison(target)
	var out := _battle(army.men * army.edge, defence)
	var lost := _bury(army, out.attacker_lost)
	var dead := mini(int(available(target) * DEFENDERS * out.defender_lost), target.population / 2)
	_game.manager.set_population(target, target.population - dead)
	_say(army, "Battle at %s: the men of %s %s, losing %d; the defenders lose %d." % [target.title, home.title,
		"win the field" if out.won else "are beaten back", lost, dead])
	_reward(army, out.won)
	if not out.won or army.men < 1:
		recall(army, day)
		return
	if army.aim == "raid":
		_plunder(army, 0.25)
		recall(army, day)
	elif target.type >= 3:  # walls: sit down and wait them out
		army.phase = "siege"
		army.siege = clampf(target.food / maxf(target.food_need(), 0.001) * 2.0, 14.0, 90.0)
		army.from = day
		army.until = day + 7.0
		_say(army, "%s is under siege." % target.title)
	else:
		_subdue(army)
		recall(army, day)

# A week of siege.
func _besiege(army: Dictionary, day: float) -> void:
	var target := town(army.target)
	army.siege -= 7.0
	target.food = maxf(target.food - target.food_need(), 0.0)
	Events._cheer(target, -3.0)
	_bury(army, 0.03 if army.fed else 0.08)  # camp fever, and worse if hungry
	if army.men < 20:
		_say(army, "The siege of %s is given up." % target.title)
		recall(army, day)
	elif army.siege <= 0.0:
		_say(army, "%s opens its gates." % target.title)
		_plunder(army, 0.15)
		_subdue(army)
		recall(army, day)
	else:
		army.until = day + 7.0

func _plunder(army: Dictionary, share: float) -> void:
	var target := town(army.target)
	var coin := floori(target.goods.get(Goods.MONEY, 0.0) * share)
	target.goods[Goods.MONEY] = target.goods.get(Goods.MONEY, 0.0) - coin
	target.food *= 1.0 - share * 0.8
	Events._cheer(target, -8.0)
	army.loot += coin

func _subdue(army: Dictionary) -> void:
	var target := town(army.target)
	var home := town(army.home)
	var lord := home.overlord if home.overlord != null else home
	if target == lord or target.suzerain == lord:
		return
	if target.overlord == null and lord.suzerain != target:
		for s: Settlement in _game.settlements:  # it can't keep vassals of its own
			if s.suzerain == target:
				s.suzerain = null
		target.suzerain = lord
		target.vassal_since = _game.clock.week
		target.loyalty = 30.0
		_say(army, "%s is now a vassal of %s." % [target.title, lord.title])
	else:
		target.holder = lord
		target.status = Settlement.Status.OCCUPIED_COLONY if target.parent != null \
			else Settlement.Status.OCCUPIED_CITY_STATE
		_say(army, "%s is occupied by %s." % [target.title, lord.title])

# What winning or losing does for the one who sent them.
func _reward(army: Dictionary, won: bool) -> void:
	var target := town(army.target)
	var house := _game.household
	if not _mine(army) or house == null:
		return
	house.favour = clampf(house.favour + (6.0 if won else -8.0), 0.0, 100.0)
	target.government.regard = -60.0

func _come_home(army: Dictionary) -> void:
	var home := town(army.home)
	armies.erase(army)
	if army.lord == CITY:
		_game.manager.set_population(home, home.population + int(army.men))
		home.goods[Goods.MONEY] = home.goods.get(Goods.MONEY, 0.0) + army.loot
	elif _game.household != null and army.loot > 0:
		_game.household._spend(army.loot, "plunder brought home")
	_say(army, "%d men come home to %s with %d drachmae in plunder." % [army.men, home.title, army.loot])

# Enemy armies that meet in the open fight it out.
func _clashes(day: float) -> void:
	for a: Dictionary in armies.duplicate():
		for b: Dictionary in armies.duplicate():
			if a == b or a not in armies or b not in armies or a.phase == "return" or int(a.target) != int(b.home):
				continue
			var apart := position_of(a, day).distance_to(position_of(b, day)) * Config.TILE_METRES
			if apart > FIELD_METRES or b.phase == "return":
				continue
			var out := _battle(a.men * a.edge, b.men * b.edge)
			_bury(a, out.attacker_lost)
			_bury(b, out.defender_lost)
			_say(a, "The armies of %s and %s meet in the field, and %s has the better of it." % [
				town(a.home).title, town(b.home).title, town(a.home if out.won else b.home).title])
			recall(b if out.won else a, day)

func advance(day: float) -> void:
	for army: Dictionary in armies.duplicate():
		if army.men < 1:
			armies.erase(army)
			_say(army, "Nothing is left of the army from %s." % town(army.home).title)
			continue
		if day < army.until:
			continue
		match army.phase:
			"march": _arrive(army, day)
			"siege": _besiege(army, day)
			"return": _come_home(army)
	_clashes(day)

func to_data() -> Dictionary:
	return {"next": _next, "armies": armies}

func from_data(data: Dictionary) -> void:
	_next = int(data.get("next", 1))
	armies = data.get("armies", [])
