class_name Battles
extends RefCounted
## Fighting that takes time: assaults, battles in the open, raids that move
## about a town's country, and the plunder armies carry until they get home.
## Works on the plain army data kept by War. Each finished action makes a report:
## {kind, title, day, ids, mine, sides: [{name, men, lost, types}], names, loot:
## {coin, food, goods}, lines}.

## Days an assault on a town takes.
const ASSAULT_DAYS := 3.0
## Days two armies take to decide a battle in the open.
const FIELD_DAYS := 2.0
## Days raiders spend at each place they plunder.
const BURN_DAYS := 2.0
## Days a looted place shows its fires.
const SMOKE_DAYS := 56.0
## Most fires shown in one town.
const MOST_FIRES := 24
## Villages and hamlets this near a town are part of its country, in km.
const COUNTRY_KM := 6.0
## Weight one man can carry off, in kilograms.
const CARRY_KG := 60.0
## Share of a village's goods raiders take.
const TAKEN := 0.3
## Chance a leader falls on the beaten side, and on the winning side.
const FALL_CHANCE := [0.12, 0.03]

# ---------- Who is in an army ----------

## Men of each kind for a new army.
static func kinds_for(war: War, home: Settlement, lord: String, men: int) -> Dictionary:
	if lord == War.HOUSE:
		return {"Retainers": men}
	var units: Dictionary = Military.muster(home, war._game.settlements, war._game.world.deposits).units
	return share_out(units, men) if not share_out(units, men).is_empty() else {"Levies": men}

## "count" men divided as "kinds" are.
static func share_out(kinds: Dictionary, count: int) -> Dictionary:
	var total := 0.0
	for kind: String in kinds:
		total += float(kinds[kind])
	var found := {}
	if total <= 0.0 or count <= 0:
		return found
	var left := count
	var names := kinds.keys()
	for n in names.size():
		var number: int = left if n == names.size() - 1 else mini(roundi(count * float(kinds[names[n]]) / total), left)
		left -= number
		if number > 0:
			found[names[n]] = number
	return found

## Takes "count" men out of "kinds" and says how many of each went.
static func take(kinds: Dictionary, count: int) -> Dictionary:
	var gone := share_out(kinds, count)
	for kind: String in gone:
		kinds[kind] = maxi(int(kinds[kind]) - gone[kind], 0)
		if kinds[kind] == 0:
			kinds.erase(kind)
	return gone

# ---------- Reports ----------

## A blank report about an army.
static func report(war: War, kind: String, title: String, army: Dictionary) -> Dictionary:
	return {"kind": kind, "title": title, "day": war._game.clock.day(), "ids": [int(army.id)],
		"mine": war._concerns_me(army), "sides": [], "names": [], "lines": [],
		"loot": {"coin": 0.0, "food": 0.0, "goods": {}}}

## Sends a report out, noting it in the histories of the armies in it.
static func publish(war: War, found: Dictionary) -> void:
	var dead := PackedStringArray()
	for one: Dictionary in found.sides:
		dead.append("%s lost %d" % [one.name, one.lost])
	for id: int in found.ids:
		var army := war.find(id)
		if army.is_empty():
			continue
		var history: Array = army.get("history", [])
		history.append({"day": found.day, "text": "%s. %s." % [found.title, "; ".join(dead)]})
		if history.size() > 40:
			history.pop_front()
		army.history = history
		army.report = found
	war.reported.emit(found)

## Adds a side's dead to a report.
static func side(found: Dictionary, name: String, men: int, types: Dictionary) -> void:
	var lost := 0
	for kind: String in types:
		lost += int(types[kind])
	found.sides.append({"name": name, "men": men, "lost": lost, "types": types})

## Perhaps a named person falls. Returns a line about it, or "".
static func fall(war: War, name: String, chance: float) -> String:
	if name == "" or war._rng.randf() >= chance:
		return ""
	var game := war._game
	var week := game.clock.week
	for house: Family in game.families:
		for person: Person in house.members():
			if person.name == name:
				var heir: String = game.household.heir if house == game.family and game.household != null else ""
				var news := PackedStringArray()
				Dynasty._die(week, house, person, heir, war._rng, news)
				for line in news:
					war.news.emit(line, house == game.family)
				return "%s of the %s was killed." % [name, house.name]
	for s: Settlement in game.settlements:
		var rulers: Array = s.government.get("rulers", [])
		for i in rulers.size():
			if Person.from_data(rulers[i]).name == name:
				rulers[i] = Government._someone(s, war._rng, week, "", [name]).to_data()
				return "%s, a ruler of %s, was killed." % [name, s.title]
	return "%s was killed." % name

## The army's own leader may fall with the rest.
static func _leader_falls(war: War, army: Dictionary, won: bool, found: Dictionary) -> void:
	var line := fall(war, army.get("leader", ""), FALL_CHANCE[1 if won else 0])
	if line != "":
		found.names.append(line)
		army.leader = ""
		army.edge *= 0.9
		if army.command == "manual":
			army.command = "auto"

# ---------- Entering and leaving a fight ----------

## Holds an army where it stands while it fights.
static func engage(war: War, army: Dictionary, day: float, days: float, fight: String) -> void:
	var at := war.position_of(army, day)
	army.before = army.phase
	army.at = [at.x, at.y]
	army.path = []
	army.phase = "battle"
	army.fight = fight
	army.from = day
	army.until = day + days

## Puts a victorious army back to what it was doing.
static func resume(war: War, army: Dictionary, day: float) -> void:
	var before: String = army.get("before", "hold")
	army.erase("before")
	army.erase("fight")
	army.erase("foe")
	army.path = [army.at, army.at]
	army.from = day
	army.until = day + 1.0
	match before:
		"siege":
			army.phase = "siege"
			army.until = day + 7.0
		"raid":
			army.phase = "raid"
			_move_on(war, army, day)
		"return":
			war._go_home(army, day)
		_:
			army.phase = "hold"
			army.path = []
			if army.objective.kind != "hold":
				war._set_objective(army, army.objective, day)

# ---------- Against a town ----------

## An army has reached the town it means to attack.
static func assault(war: War, army: Dictionary, day: float) -> void:
	var target := war.town(army.target)
	engage(war, army, day, ASSAULT_DAYS, "assault")
	war._say(army, "The men of %s fall upon %s." % [war.town(army.home).title, target.title])

## Decides whatever fight an army is in, once its time is up.
static func resolve(war: War, army: Dictionary, day: float) -> void:
	match army.get("fight", ""):
		"assault": _end_assault(war, army, day)
		"field": _end_field(war, army, day)
		_:  # the other side of a battle that has since broken off
			var foe := war.find(int(army.get("foe", -1)))
			if foe.is_empty() or foe.phase != "battle" or int(foe.get("foe", -1)) != int(army.id):
				resume(war, army, day)

## The end of an assault on a town.
static func _end_assault(war: War, army: Dictionary, day: float) -> void:
	var game := war._game
	var told: Dictionary = army.get("objective", {"kind": "take" if army.aim == "subdue" else "raid"})
	var target := war.town(army.target)
	var home := war.town(army.home)
	var defence := war.garrison(target)
	if told.kind == "pillage":  # the fields, not the walls
		defence = defence / war.wall_factor(target) * 0.6
	var out := war._battle(army.men * army.edge, defence)
	var found := report(war, "battle", "%s at %s" % ["Victory" if out.won == war._mine(army) else "Defeat", target.title], army)
	if not war._mine(army) and not found.mine:
		found.title = "Battle at %s" % target.title
	var men := int(army.men)
	var ours := war._bury(army, out.attacker_lost)
	side(found, "Attackers from %s" % home.title, men, ours)
	var guards := war._standing_with(target)
	var town_men := int(war.available(target) * War.DEFENDERS)
	var dead := mini(int(town_men * out.defender_lost), target.population / 2)
	var theirs := share_out(Military.muster(target, game.settlements, game.world.deposits).units, dead)
	game.manager.set_population(target, target.population - dead)
	for guard: Dictionary in guards:
		town_men += int(guard.men)
		var fell := war._bury(guard, out.defender_lost)
		for kind: String in fell:
			theirs[kind] = theirs.get(kind, 0) + fell[kind]
		found.ids.append(int(guard.id))
	side(found, "Defenders of %s" % target.title, town_men, theirs)
	_leader_falls(war, army, out.won, found)
	found.lines.append("The attackers %s." % ("win the field" if out.won else "are beaten back"))
	war._say(army, "Battle at %s: the men of %s %s." % [target.title, home.title,
		"win the field" if out.won else "are beaten back"])
	war._reward(army, out.won)
	army.erase("fight")
	army.phase = "hold"
	if not out.won or army.men < 1:
		publish(war, found)
		war.recall(army, day)
	elif army.aim == "raid":
		publish(war, found)
		start_raid(war, army, day, 5 if told.kind == "pillage" else 3)
	elif not target.walled.is_empty():  # walls: sit down and wait them out
		army.phase = "siege"
		army.path = [army.at, army.at]
		army.siege = clampf(target.food / maxf(target.food_need(), 0.001) * 2.0, 14.0, 90.0)
		if target.harbour:
			army.siege *= War.HARBOUR_HOLD
		army.siege_start = day
		army.from = day
		army.until = day + 7.0
		found.lines.append("%s shuts its gates. The siege begins." % target.title)
		publish(war, found)
		war._say(army, "%s is under siege." % target.title)
	else:
		sack(war, army, target, 0.15, found.loot)
		burn(war, Vector2(target.pos), int(army.target), day, 6 + target.type * 3)
		found.kind = "sack"
		found.lines.append("%s is taken." % target.title)
		publish(war, found)
		war._subdue(army)
		war._finish(army, day)

## A siege has ended, one way or the other.
static func siege_over(war: War, army: Dictionary, day: float, taken: bool) -> void:
	var target := war.town(army.target)
	var found := report(war, "sack" if taken else "siege",
		("%s falls" if taken else "The siege of %s is given up") % target.title, army)
	found.lines.append("The siege lasted %d days." % roundi(day - army.get("siege_start", day)))
	var spent: Dictionary = army.get("siege_dead", {})
	side(found, "Besiegers from %s (fever and hunger)" % war.town(army.home).title, int(army.men), spent)
	army.erase("siege_dead")
	if taken:
		sack(war, army, target, 0.2, found.loot)
		burn(war, Vector2(target.pos), int(army.target), day, 6 + target.type * 3)
		var rulers: Array = target.government.get("rulers", [])
		if not rulers.is_empty():
			var line := fall(war, Person.from_data(rulers[0]).name, FALL_CHANCE[0])
			if line != "":
				found.names.append(line)
	publish(war, found)

# ---------- Plunder ----------

## Weight of what an army is already carrying, in kilograms.
static func carried(army: Dictionary) -> float:
	var kg: float = army.get("food", 0.0) * 1000.0
	for good: String in army.get("spoils", {}):
		kg += army.spoils[good] * Goods.info(good).kg_per_unit
	return kg

## Takes coin, food and goods from a place into an army's baggage, adding them
## to "tally" as well. "share" is how much of the place's stores are within reach.
static func sack(war: War, army: Dictionary, from: Settlement, share: float, tally: Dictionary) -> void:
	war._game.economy.market.flush()
	var coin := floorf(from.goods.get(Goods.MONEY, 0.0) * share)
	from.goods[Goods.MONEY] = from.goods.get(Goods.MONEY, 0.0) - coin
	army.loot += int(coin)
	tally.coin += coin
	var room := maxf(army.men * CARRY_KG - carried(army), 0.0)
	var food := minf(from.food * share, room / 2000.0)  # half the room for food
	from.food -= food
	army.food = army.get("food", 0.0) + food
	tally.food += food
	room = maxf(army.men * CARRY_KG - carried(army), 0.0)
	var spoils: Dictionary = army.get("spoils", {})
	var goods := Goods.traded().duplicate()
	goods.sort_custom(func(a: String, b: String) -> bool: return Goods.info(a).value > Goods.info(b).value)
	for good: String in goods:  # the dearest first
		var weight: float = Goods.info(good).kg_per_unit
		var units := floorf(minf(from.goods.get(good, 0.0) * share, room / weight))
		if units < 1.0:
			continue
		from.goods[good] -= units
		spoils[good] = spoils.get(good, 0.0) + units
		tally.goods[good] = tally.goods.get(good, 0.0) + units
		room -= units * weight
	army.spoils = spoils
	Events._cheer(from, -8.0)
	var index := war._game.settlements.find(from)
	var victims: Array = army.get("victims", [])
	if index not in victims:
		victims.append(index)
	army.victims = victims

## Sets fires at a place: "fires" more of them, spread through the streets of a
## town or about a spot in the fields. Damage mounts if it is hit again.
static func burn(war: War, tile: Vector2, town: int, day: float, fires: int) -> void:
	var spots: Array = []
	for b: Dictionary in war.burns:
		if town >= 0 and int(b.town) == town and b.until > day:
			spots = b.get("spots", [])
	war.burns = war.burns.filter(func(b: Dictionary) -> bool: return b.until > day and (town < 0 or int(b.town) != town))
	var cells := PackedInt32Array() if town < 0 else war.town(town).cells
	var w := Config.COARSE_SIZE.x
	for n in mini(fires, MOST_FIRES - spots.size()):
		var spot := tile + Vector2(war._rng.randf_range(-9.0, 9.0), war._rng.randf_range(-7.0, 7.0))
		if not cells.is_empty():
			var i: int = cells[war._rng.randi_range(0, cells.size() - 1)]
			spot = Vector2(Vector2i(i % w, i / w) * Config.DETAIL) + Vector2.ONE
		spots.append([spot.x, spot.y])
	war.burns.append({"at": [tile.x, tile.y], "town": town, "spots": spots, "until": day + SMOKE_DAYS})

## Sends a raiding army round the fields and villages of its target.
static func start_raid(war: War, army: Dictionary, day: float, visits: int) -> void:
	var game := war._game
	var target := war.town(army.target)
	var home := war.town(army.home)
	var villages := game.settlements.filter(func(v: Settlement) -> bool:
		return not v.gone and v.type >= 1 and v.type <= 2 and v != home and not CityAI._related(home, v) \
			and v.walled.is_empty() and v.island == target.island and Household._km(Vector2(v.pos), Vector2(target.pos)) <= COUNTRY_KM)
	villages.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(target.pos) < b.pos.distance_squared_to(target.pos))
	var stops := []
	var next_village := 0
	for n in visits:
		if n % 2 == 1 and next_village < villages.size():
			var v: Settlement = villages[next_village]
			next_village += 1
			stops.append({"at": [v.pos.x, v.pos.y], "town": game.settlements.find(v)})
			continue
		for attempt in 20:  # somewhere in the fields
			var reach: float = target.radius + war._rng.randf_range(20.0, 70.0)
			var spot := Vector2i(Vector2(target.pos) + Vector2.from_angle(war._rng.randf() * TAU) * reach)
			if game.map.has_cell(spot) and not game.is_sea(spot) and WallWays.town_at(war.wall_cells(), Vector2(spot)) < 0 and game.map.get_terrain(spot) != TerrainData.LAKE \
					and not war.route(Vector2(army.at[0], army.at[1]), Vector2(spot)).is_empty():
				stops.append({"at": [spot.x, spot.y], "town": -1})
				break
	army.stops = stops
	army.stop = 0
	army.phase = "raid"
	army.haul = {"coin": 0.0, "food": 0.0, "goods": {}}
	army.raid_dead = {}
	army.raided = []
	_move_on(war, army, day)

## Sets out for the next place to plunder, or ends the raid.
static func _move_on(war: War, army: Dictionary, day: float) -> void:
	while int(army.stop) < army.stops.size():
		var goal: Array = army.stops[int(army.stop)].at
		var way := war.route(Vector2(army.at[0], army.at[1]), Vector2(goal[0], goal[1]), war.town(army.home))
		if way.is_empty():
			army.stop = int(army.stop) + 1
			continue
		army.path = way.path
		army.burning = false
		army.from = day
		army.until = day + clampf(way.days, 0.5, 5.0)
		return
	_end_raid(war, army, day)

## Called when a raiding army's march or plundering is done.
static func raid_step(war: War, army: Dictionary, day: float) -> void:
	if not army.has("stops") or int(army.stop) >= army.stops.size():
		_end_raid(war, army, day)
		return
	var stop: Dictionary = army.stops[int(army.stop)]
	var at := Vector2(stop.at[0], stop.at[1])
	if not army.get("burning", false):
		army.burning = true
		army.at = [at.x, at.y]
		army.path = []
		army.from = day
		army.until = day + BURN_DAYS
		burn(war, at, int(stop.town), day, 5)
		return
	var target := war.town(army.target)
	var where: String
	if int(stop.town) >= 0:
		var village := war.town(stop.town)
		sack(war, army, village, TAKEN, army.haul)
		var dead := village.population / 50
		war._game.manager.set_population(village, village.population - dead)
		where = village.title
	else:  # barns and farmsteads of the town's own country
		sack(war, army, target, 0.04, army.haul)
		where = "the fields of " + target.title
	army.raided.append(where)
	war._say(army, "Raiders from %s plunder %s." % [war.town(army.home).title, where])
	var fell := war._bury(army, war._rng.randf_range(0.0, 0.03))  # farmers fight back
	for kind: String in fell:
		army.raid_dead[kind] = army.raid_dead.get(kind, 0) + fell[kind]
	army.stop = int(army.stop) + 1
	if army.men < 1:
		_end_raid(war, army, day)
	else:
		_move_on(war, army, day)

## Reports what a raid came to and turns for home.
static func _end_raid(war: War, army: Dictionary, day: float) -> void:
	var target := war.town(army.target)
	var found := report(war, "raid", "Raid on %s" % target.title, army)
	side(found, "Raiders from %s" % war.town(army.home).title, int(army.men), army.get("raid_dead", {}))
	found.loot = army.get("haul", found.loot)
	found.lines.append("Plundered: %s." % (", ".join(PackedStringArray(army.get("raided", []))) if not army.get("raided", []).is_empty() else "nothing"))
	for key: String in ["stops", "stop", "burning", "haul", "raid_dead", "raided"]:
		army.erase(key)
	army.phase = "hold"
	army.path = []
	publish(war, found)
	war._finish(army, day)

# ---------- In the open ----------

## Two hostile armies have met.
static func meet(war: War, a: Dictionary, b: Dictionary, day: float) -> void:
	engage(war, a, day, FIELD_DAYS, "field")
	engage(war, b, day, FIELD_DAYS, "held")
	a.foe = int(b.id)
	b.foe = int(a.id)
	war._say(a if war._mine(a) else b, "The armies of %s and %s come to blows." % [war.town(a.home).title, war.town(b.home).title])

## The end of a battle in the open.
static func _end_field(war: War, a: Dictionary, day: float) -> void:
	var b := war.find(int(a.get("foe", -1)))
	if b.is_empty() or b.phase != "battle" or int(b.get("foe", -1)) != int(a.id):
		resume(war, a, day)
		return
	var out := war._battle(a.men * a.edge, b.men * b.edge)
	var winner := a if out.won else b
	var loser := b if out.won else a
	var mine := war._mine(a) or war._mine(b)
	var found := report(war, "field", "", winner)
	found.ids = [int(a.id), int(b.id)]
	found.mine = mine or found.mine
	found.title = ("Victory in the field" if war._mine(winner) else "Defeat in the field") if mine else "Battle in the field"
	for pair: Array in [[a, out.attacker_lost, out.won], [b, out.defender_lost, not out.won]]:
		var army: Dictionary = pair[0]
		var men := int(army.men)
		side(found, "Army of %s" % war.town(army.home).title, men, war._bury(army, pair[1]))
		_leader_falls(war, army, pair[2], found)
	found.lines.append("The army of %s has the better of it." % war.town(winner.home).title)
	if loser.loot > 0 or carried(loser) > 0.0:
		winner.loot += loser.loot
		winner.food = winner.get("food", 0.0) + loser.get("food", 0.0)
		var spoils: Dictionary = winner.get("spoils", {})
		for good: String in loser.get("spoils", {}):
			spoils[good] = spoils.get(good, 0.0) + loser.spoils[good]
		winner.spoils = spoils
		found.loot = {"coin": float(loser.loot), "food": loser.get("food", 0.0), "goods": loser.get("spoils", {}).duplicate()}
		found.lines.append("The baggage and plunder of the beaten are seized.")
		loser.loot = 0
		loser.food = 0.0
		loser.spoils = {}
	publish(war, found)
	war._say(winner, "%s has the better of the battle." % war.town(winner.home).title)
	for army: Dictionary in [a, b]:
		army.erase("foe")
		army.erase("fight")
	loser.erase("before")
	loser.phase = "hold"
	loser.erase("stops")
	war.recall(loser, day)
	resume(war, winner, day)
