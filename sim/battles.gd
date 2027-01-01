class_name Battles
extends RefCounted
## Fighting that takes time: assaults, battles in the open, raids that move
## about a town's country, and the plunder armies carry until they get home.
## Works on the plain army data kept by War. Each finished action makes a report:
## {kind, title, day, ids, mine, sides: [{name, men, lost, types}], names, loot:
## {coin, food, goods}, lines}.

const SPARED_DAYS := 30.0   ## how long a victor who will not chase leaves the beaten be
## Days an assault on a town takes.
const ASSAULT_DAYS := 3.0
## Days two armies spend finding each other's line before they can fight.
const SCOUT_DAYS := 1.0
## Days each round of fighting in the open takes.
const ROUND_DAYS := 1.0
## Rounds before night and exhaustion end a battle that neither side can win.
const ROUNDS := 4  ## the first of them is the skirmish
## How much blood and nerve a skirmish costs beside a clash.
const SKIRMISH_COST := 0.4
## Shares of the fallen who were only hurt and rejoin: the winner's, the loser's.
const WOUNDED := [0.3, 0.1]
## Of those run down in flight, the share taken alive, and their ransom.
const TAKEN_ALIVE := 0.5
const RANSOM := 2.0
## What each victory in the field adds to a veteran army, and how often.
const VETERAN := 0.03
const MOST_VICTORIES := 3
## A side whose spirit falls to this breaks and runs.
const BREAKS := 0.45
## Below this share of the enemy's strength an army would rather not fight.
const SHY := 0.7
## Days an army that slipped away cannot be brought to battle again.
const AVOID_DAYS := 4.0
## Days of work before a besieger's rams and ladders are ready.
const ENGINE_DAYS := 21.0
## What walls are still worth against engines.
const BREACHED := 1.15
## The least share of its men an army loses going over a wall.
const STORM_COST := 0.08
## Days before terms can be offered again after a refusal.
const TERMS_WAIT := 14.0
## Days raiders spend at each place they plunder.
const BURN_DAYS := 2.0
## Share of a town ruined by each fire.
const DAMAGE_A_FIRE := 0.012
## Share of a town rebuilt in a week of peace.
const MEND_DAMAGE := 0.012
## Days a looted place shows its fires.
const SMOKE_DAYS := 56.0
## Most fires shown in one town.
const MOST_FIRES := 24
## Villages and hamlets this near a town are part of its country, in km.
const COUNTRY_KM := 6.0
## Weight one man can carry off, in kilograms.
const CARRY_KG := 60.0
## Share of the stores within reach in the fields of a raided town.
const FIELD_TAKEN := 0.08
## Share of a town's stores taken when it is stormed or starved out.
const SACKED := {"assault": 0.35, "siege": 0.4}
## Beasts one man can drive off.
const BEASTS_A_MAN := 0.5
## What raiders get for each beast, in drachmae.
const BEAST_PRICE := {"Sheep": 0.5, "Goats": 0.4, "Cattle": 3.0, "Pigs": 0.8, "Horses": 6.0}
## Share of a village's goods raiders take.
const TAKEN := 0.5
## Chance a leader falls on the beaten side, and on the winning side.
const FALL_CHANCE := [0.12, 0.03]

# ---------- Who is in an army ----------

## Men of each kind for a new army.
static func kinds_for(war: War, home: Settlement, lord: String, men: int) -> Dictionary:
	if lord == War.HOUSE:
		var house := war._game.household
		return {house.retinue_type if house != null else "Medium retainers": men}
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
	_tally(war, found)
	war.reported.emit(found)

## Keeps score between the two towns of a finished action.
static func _tally(war: War, found: Dictionary) -> void:
	var first := war.find(int(found.ids[0]))
	if first.is_empty():
		return
	var home := int(first.home)
	match found.kind:
		"field":  # the winner comes first
			var other := war.find(int(found.ids[1]))
			if not other.is_empty():
				Peace.record(war, home, int(other.home), 1.0)
		"raid": Peace.record(war, home, int(first.target), 0.5)
		"sack": Peace.record(war, home, int(first.target), 2.0)
		"siege": pass
		"battle":
			var won: bool = found.get("won", false)
			var target := int(first.target)
			Peace.record(war, home if won else target, target if won else home, 1.0)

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
static func _leader_falls(war: War, army: Dictionary, won: bool, found: Dictionary, holder := -1) -> void:
	var name: String = army.get("leader", "")
	var line := ""
	Intrigue.fought(war._game, name, won)
	if name != "" and not won and holder >= 0 and war._rng.randf() < FALL_CHANCE[0] \
			and war._rng.randf() < Peace.CAPTURE_CHANCE:
		Peace.take(war, name, holder, int(army.home))
		line = "%s was taken prisoner by %s." % [name, war.town(holder).title]
	else:
		line = fall(war, name, FALL_CHANCE[1 if won else 0])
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
	var _p := Profiler.fn("Battles.assault")
	var target := war.town(army.target)
	# No one rushes a wall: an army come to take a walled town sits down before it.
	if army.aim == "subdue" and not target.walled.is_empty() \
			and army.get("objective", {}).get("kind", "take") == "take":
		Siege.invest(war, army, day)
		return
	engage(war, army, day, ASSAULT_DAYS, "assault")
	var kind: String = army.get("objective", {}).get("kind", "take" if army.aim == "subdue" else "raid")
	_resent(war, army, target, kind)
	if kind in ["raid", "pillage"] and int(army.get("blamed", -1)) != int(army.target):
		army.blamed = int(army.target)
		war._game.repute.deed(war.town(army.home), "raid", target)
	war._say(army, "The men of %s fall upon %s." % [war.town(army.home).title, target.title])

## The wronged remember who did it: once for each place and kind of attack
## until the army is home again.
static func _resent(war: War, army: Dictionary, victim: Settlement, kind: String) -> void:
	var done: Array = army.get_or_add("wronged", [])
	var mark := "%d %s" % [war._game.settlements.find(victim), kind]
	if mark not in done and Opinions.WRONGS.has(kind):
		done.append(mark)
		war._game.opinions.wrong(victim, war.town(army.home), army.get("leader", ""), kind)

## Decides whatever fight an army is in, once its time is up.
static func resolve(war: War, army: Dictionary, day: float) -> void:
	match army.get("fight", ""):
		"assault": _end_assault(war, army, day)
		"field": _end_field(war, army, day)
		"storm": _end_storm(war, army, day)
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
	var landing := int(army.get("ships", 0)) > 0
	if told.kind in ["pillage", "raid"] and not target.walled.is_empty():  # the fields, not the walls
		defence = defence / war.wall_factor(target) * 0.6
	var out := war._battle(war.fighting(army, "assault"), defence)
	if landing and not out.won:
		out.attacker_lost *= War.LANDING_LOSS
	var found := report(war, "battle", "%s at %s" % ["Victory" if out.won == war._mine(army) else "Defeat", target.title], army)
	if not war._mine(army) and not found.mine:
		found.title = "Battle at %s" % target.title
	var men := int(army.men)
	var ours := war._bury(army, out.attacker_lost)
	side(found, "Attackers from %s" % home.title, men, ours)
	found.won = out.won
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
	_leader_falls(war, army, out.won, found, int(army.target))
	if not out.won:
		war.beaten(army)
	else:
		for guard: Dictionary in guards:
			war.beaten(guard)
		if told.kind not in ["pillage", "raid"]:  # burnt fields are not a lost battle
			war.town_beaten(target)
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
	else:
		sack(war, army, target, SACKED.assault, found.loot)
		_resent(war, army, target, "sack")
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
		sack(war, army, target, SACKED.siege, found.loot)
		_resent(war, army, target, "sack")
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

## What "men" men, with "room" kilograms of space left, would take from a place:
## {coin, beasts, food, goods}. Nothing is moved.
static func takings(from: Settlement, share: float, men: int, room: float) -> Dictionary:
	var coin := floorf(from.goods.get(Goods.MONEY, 0.0) * share)
	var beasts := {}
	var herd := from.total_animals()
	var reach := minf(1.0, men * BEASTS_A_MAN / maxf(herd * share, 1.0))  # no more than can be driven
	for kind: String in from.farm_animals:
		var driven := int(from.farm_animals[kind] * share * reach)
		if driven > 0:
			beasts[kind] = driven
			coin += floorf(driven * BEAST_PRICE.get(kind, 0.5))
	var food := minf(from.food * share, room / 2000.0)  # half the room for food
	room = maxf(room - food * 1000.0, 0.0)
	var taken := {}
	var goods := Goods.traded().duplicate()
	goods.sort_custom(func(a: String, b: String) -> bool: return Goods.info(a).value > Goods.info(b).value)
	for good: String in goods:  # the dearest first
		var weight: float = Goods.info(good).kg_per_unit
		var units := floorf(minf(from.goods.get(good, 0.0) * share, room / weight))
		if units >= 1.0:
			taken[good] = units
			room -= units * weight
	return {"coin": coin, "beasts": beasts, "food": food, "goods": taken}

## Takes coin, beasts, food and goods from a place into an army's baggage, adding
## them to "tally" as well. "share" is how much of the place's stores are within reach.
static func sack(war: War, army: Dictionary, from: Settlement, share: float, tally: Dictionary) -> void:
	war._game.economy.market.flush()
	var got := takings(from, share, int(army.men), maxf(army.men * CARRY_KG - carried(army), 0.0))
	from.goods[Goods.MONEY] = maxf(from.goods.get(Goods.MONEY, 0.0) - floorf(from.goods.get(Goods.MONEY, 0.0) * share), 0.0)
	for kind: String in got.beasts:
		from.farm_animals[kind] -= got.beasts[kind]
	army.loot += int(got.coin)
	tally.coin += got.coin
	from.food -= got.food
	army.food = army.get("food", 0.0) + got.food
	tally.food += got.food
	var spoils: Dictionary = army.get("spoils", {})
	for good: String in got.goods:
		from.goods[good] -= got.goods[good]
		spoils[good] = spoils.get(good, 0.0) + got.goods[good]
		tally.goods[good] = tally.goods.get(good, 0.0) + got.goods[good]
	army.spoils = spoils
	Supply.gather(army, Supply.RAID_DAYS)
	Conquest.flee(war._game, from, int(Conquest.free_people(from) * share * Conquest.FLIGHT), war.town(army.home))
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
	if town >= 0:  # it takes far longer to rebuild than to burn
		var hit := war.town(town)
		hit.government["damage"] = minf(float(hit.government.get("damage", 0.0)) + fires * DAMAGE_A_FIRE, 1.0)

## The open villages round a town that raiders from "home" could reach, nearest first.
static func _villages(war: War, target: Settlement, home: Settlement) -> Array:
	var villages := war._game.settlements.filter(func(v: Settlement) -> bool:
		return not v.gone and v.type >= 1 and v.type <= 2 and v != home and not CityAI._related(home, v) \
			and v.walled.is_empty() and v.island == target.island and Household._km(Vector2(v.pos), Vector2(target.pos)) <= COUNTRY_KM)
	villages.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(target.pos) < b.pos.distance_squared_to(target.pos))
	return villages

## The most "men" men from "home" could hope to bring back from a town:
## {coin, food, worth (of goods)}, or {}. "kind" is "raid", "pillage" or "take".
static func expected(war: War, men: int, home: Settlement, target: Settlement, kind: String) -> Dictionary:
	if men <= 0 or target == null or home == null:
		return {}
	var places: Array = []  # [settlement, share]
	if kind == "take":
		places.append([target, SACKED.assault])
	else:
		var villages := _villages(war, target, home)
		for n in (5 if kind == "pillage" else 3):
			if n % 2 == 1 and not villages.is_empty():
				places.append([villages.pop_front(), TAKEN])
			else:
				places.append([target, FIELD_TAKEN])
	var room := men * CARRY_KG
	var coin := 0.0
	var food := 0.0
	var worth := 0.0
	for place: Array in places:
		var got := takings(place[0], place[1], men, room)
		coin += got.coin
		food += got.food
		room = maxf(room - got.food * 1000.0, 0.0)
		for good: String in got.goods:
			worth += got.goods[good] * Goods.info(good).value
			room = maxf(room - got.goods[good] * Goods.info(good).kg_per_unit, 0.0)
	return {"coin": coin, "food": food, "worth": worth}

## An estimate of loot in words.
static func expected_words(guess: Dictionary) -> String:
	return "about %s drachmae, %s t of food and goods worth %s" % [Settlement.commas(int(guess.coin)),
		Settlement.commas(int(guess.food)), Settlement.commas(int(guess.worth))]

## Sends a raiding army round the fields and villages of its target.
static func start_raid(war: War, army: Dictionary, day: float, visits: int) -> void:
	var game := war._game
	var target := war.town(army.target)
	var home := war.town(army.home)
	var villages := _villages(war, target, home)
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
					and war.reaches(Vector2(army.at[0], army.at[1]), Vector2(spot)):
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
	var _p := Profiler.fn("Battles.raid_step")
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
		if village != target:
			_resent(war, army, village, "raid")
		sack(war, army, village, TAKEN, army.haul)
		var dead := village.population / 50
		war._game.manager.set_population(village, village.population - dead)
		where = village.title
	else:  # barns and farmsteads of the town's own country
		sack(war, army, target, FIELD_TAKEN, army.haul)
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

## Two hostile armies have found one another. First the scouts feel out the
## ground, then one side forces the fight or the other slips away, then they
## fight round by round until a side breaks, and the victors run down the rest.
static func meet(war: War, a: Dictionary, b: Dictionary, day: float) -> void:
	engage(war, a, day, SCOUT_DAYS, "field")
	engage(war, b, day, SCOUT_DAYS, "held")
	a.foe = int(b.id)
	b.foe = int(a.id)
	a.field = {"round": 0, "spirit": [1.0, 1.0], "lines": ["The scouts of both sides find one another."], "dead": [{}, {}],
		"men": [int(a.men), int(b.men)]}
	war._say(a if war._mine(a) else b, "The armies of %s and %s draw up against each other." % [war.town(a.home).title, war.town(b.home).title])

## Share of an army that can move fast: horse and skirmishers.
static func nimble(army: Dictionary) -> float:
	var kinds: Dictionary = army.get("kinds", {})
	var quick := 0.0
	for kind: String in ["Light cavalry", "Heavy cavalry", "Skirmishers"]:
		quick += float(kinds.get(kind, 0))
	return quick / maxf(army.men, 1.0)

## Share of an army that is mounted.
static func mounted(army: Dictionary) -> float:
	var kinds: Dictionary = army.get("kinds", {})
	return (float(kinds.get("Light cavalry", 0)) + float(kinds.get("Heavy cavalry", 0))) / maxf(army.men, 1.0)

## The next step of a battle in the open.
static func _end_field(war: War, a: Dictionary, day: float) -> void:
	var b := war.find(int(a.get("foe", -1)))
	if b.is_empty() or b.phase != "battle" or int(b.get("foe", -1)) != int(a.id):
		resume(war, a, day)
		return
	var state: Dictionary = a.get("field", {"round": 0, "spirit": [1.0, 1.0], "lines": [], "dead": [{}, {}],
		"men": [int(a.men), int(b.men)]})
	a.field = state
	var pair := [a, b]
	if int(state.round) == 0 and _slips_away(war, a, b, day):
		return
	if int(state.round) == 0 or not state.has("plans"):
		_draw_up(war, a, b, state)
	state.round = int(state.round) + 1
	var phase := "skirmish" if int(state.round) == 1 else "clash"
	var parts: Array = []
	var orders: Array = []
	for i in 2:
		var foe: Dictionary = pair[1 - i]
		var plans := [state.plans[i], state.plans[1 - i]]
		parts.append(Tactics.factors(war, pair[i], foe, plans, state.land, state.defending[i], phase, state.traits[i]))
		orders.append(Tactics.line(pair[i].get("kinds", {}), plans[0], foe.get("kinds", {}), plans[1], state.traits[i]))
		if state.committed[i] == false and state.plans[i].reserve:
			parts[i]["Reserve held back"] = 1.0 - Tactics.RESERVE
	state.why = parts
	var out := war._battle(Tactics.product(parts[0]) * state.spirit[0], Tactics.product(parts[1]) * state.spirit[1])
	var shares := [out.attacker_lost * 0.5, out.defender_lost * 0.5]
	var cost := SKIRMISH_COST if phase == "skirmish" else 1.0
	for i in 2:
		_add(state.dead[i], war._bury(pair[i], shares[i] * cost * orders[i].losses))
	var best := 0 if out.won else 1
	var falls := [0.0, 0.0]
	falls[best] = war._rng.randf_range(0.05, 0.15)
	falls[1 - best] = war._rng.randf_range(0.2, 0.4)
	for i in 2:
		state.spirit[i] -= falls[i] * cost / (Units.factor(pair[i].get("kinds", {}), "nerve") * orders[i].nerve)
	if phase == "skirmish":
		state.lines.append("Skirmish: the light troops of %s get the better of it." % war.town(pair[best].home).title)
	else:
		state.lines.append("Clash %d: the army of %s gets the better of it." % [int(state.round) - 1, war.town(pair[best].home).title])
		var worst := _giving_way(orders[1 - best])
		if worst != "":
			state.lines.append("The %s of %s is hard pressed." % [worst, war.town(pair[1 - best].home).title])
	for i in 2:
		if state.plans[i].reserve and not state.committed[i] and state.spirit[i] < Tactics.COMMIT_AT and state.spirit[i] > BREAKS:
			state.committed[i] = true
			state.spirit[i] += Tactics.COMMIT_LIFT
			state.lines.append("%s sends in its reserve." % war.town(pair[i].home).title)
	var broke: bool = minf(state.spirit[0], state.spirit[1]) <= BREAKS or a.men < 1 or b.men < 1
	if not broke and int(state.round) < ROUNDS:
		a.from = day
		a.until = day + ROUND_DAYS
		b.until = a.until
		return
	var w := 0 if state.spirit[0] >= state.spirit[1] else 1
	_field_over(war, pair[w], pair[1 - w], w, broke, state, day)

## Settles what holds for the whole battle: plans, ground, who stood to meet
## whom, and the commanders.
static func _draw_up(war: War, a: Dictionary, b: Dictionary, state: Dictionary) -> void:
	var still := [a.get("before", "hold") == "hold", b.get("before", "hold") == "hold"]
	state.plans = [Tactics.choose(war, a, b), Tactics.choose(war, b, a)]
	state.land = Tactics.ground(war._game, war.position_of(a, war._game.clock.day()))
	state.defending = [0, 0] if still[0] == still[1] else ([1, -1] if still[0] else [-1, 1])
	state.traits = [Tactics.traits_of(war._game, a.get("leader", "")), Tactics.traits_of(war._game, b.get("leader", ""))]
	state.committed = [false, false]
	state.lines.append("The ground is %s%s." % [state.land.name, ", with a river across it" if state.land.river else ""])
	for i in 2:
		var army: Dictionary = [a, b][i]
		state.lines.append("%s draws up: %s." % [war.town(army.home).title, Tactics.plan_words(state.plans[i])])

## The wing worst matched, if one is badly so.
static func _giving_way(order: Dictionary) -> String:
	var worst := ""
	var least := 0.8
	for wing: String in order.wings:
		if order.wings[wing] < least:
			least = order.wings[wing]
			worst = wing
	return worst

## After a fight some of the fallen get up again, some of the runaways are taken
## and ransomed, and the winners are the better for it.
static func _aftermath(war: War, winner: Dictionary, loser: Dictionary, dead: Array, ridden: Dictionary,
		found: Dictionary) -> void:
	var pair := [winner, loser]
	for i in 2:
		var back := war.recover(pair[i], dead[i], WOUNDED[i])
		if back > 0:
			found.lines.append("%d wounded of %s return to the ranks." % [back, war.town(pair[i].home).title])
	var taken := 0
	for kind: String in ridden:
		taken += int(ridden[kind] * TAKEN_ALIVE)
	if taken > 0:
		var home := war.town(loser.home)
		var coins := floorf(minf(taken * RANSOM, home.goods.get(Goods.MONEY, 0.0)))
		home.goods[Goods.MONEY] = home.goods.get(Goods.MONEY, 0.0) - coins
		winner.loot += int(coins)
		war._game.manager.set_population(home, home.population + taken)
		found.lines.append("%d prisoners are ransomed for %d drachmae." % [taken, coins])
	if int(winner.get("victories", 0)) < MOST_VICTORIES and winner.men > 0:
		winner.victories = int(winner.get("victories", 0)) + 1
		winner.edge *= 1.0 + VETERAN
		found.lines.append("The army of %s comes away the more seasoned." % war.town(winner.home).title)

## Before the lines meet, a much weaker side may get away. True if it did.
static func _slips_away(war: War, a: Dictionary, b: Dictionary, day: float) -> bool:
	var mine := war.fighting(a)
	var theirs := war.fighting(b)
	var weak := a if mine < theirs else b
	var strong := b if weak == a else a
	if minf(mine, theirs) >= maxf(mine, theirs) * SHY:
		a.field.lines.append("Neither side gives ground.")
		return false
	if war._rng.randf() >= clampf(0.3 + nimble(weak) - nimble(strong) * 0.5, 0.1, 0.75):
		a.field.lines.append("The army of %s is caught and made to fight." % war.town(weak.home).title)
		return false
	for army: Dictionary in [a, b]:
		army.erase("foe")
		army.erase("field")
		army.avoid = day + AVOID_DAYS
		war._say(army, "The army of %s slips away without a fight." % war.town(weak.home).title)
	weak.erase("before")
	weak.erase("fight")
	weak.erase("stops")
	weak.phase = "hold"
	war.recall(weak, day)
	resume(war, strong, day)
	return true

## One side has had enough.
static func _field_over(war: War, winner: Dictionary, loser: Dictionary, w: int, broke: bool,
		state: Dictionary, day: float) -> void:
	var mine := war._mine(winner) or war._mine(loser)
	var found := report(war, "field", "", winner)
	found.ids = [int(winner.id), int(loser.id)]
	found.mine = mine or war._concerns_me(loser) or war._concerns_me(winner)
	found.title = ("Victory in the field" if war._mine(winner) else "Defeat in the field") if mine else "Battle in the field"
	found.lines = state.lines
	var ridden := {}
	# Spartans do not chase a beaten enemy, unless their commander orders it.
	var spartan := holds_ranks(war.town(winner.home))
	var chase: bool = not spartan or winner.get("pursue", false)
	if broke and not chase:
		found.lines.append("The army of %s breaks. The Spartans keep their ranks and let it go." % war.town(loser.home).title)
	elif broke:
		var share := clampf(0.04 + mounted(winner) * 0.3 - mounted(loser) * 0.15, 0.02, 0.25)
		ridden = war._bury(loser, share)
		_add(state.dead[1 - w], ridden)
		found.lines.append("The army of %s breaks and is run down as it flees." % war.town(loser.home).title)
		if spartan:
			war._game.repute.deed(war.town(winner.home), "pursue", war.town(loser.home))
	else:
		found.lines.append("Night falls on an undecided field, and the army of %s draws off." % war.town(loser.home).title)
	if state.has("why"):
		found.lines.append(Tactics.why(state.why[w], state.why[1 - w]))
	_aftermath(war, winner, loser, [state.dead[w], state.dead[1 - w]], ridden, found)
	for i in [w, 1 - w]:
		var army: Dictionary = winner if i == w else loser
		side(found, "Army of %s" % war.town(army.home).title, int(state.men[i]), state.dead[i])
		_leader_falls(war, army, i == w, found, int(winner.home))
	if broke and (loser.loot > 0 or carried(loser) > 0.0):
		winner.loot += loser.loot
		winner.food = winner.get("food", 0.0) + loser.get("food", 0.0)
		var spoils: Dictionary = winner.get("spoils", {})
		_add(spoils, loser.get("spoils", {}))
		winner.spoils = spoils
		found.loot = {"coin": float(loser.loot), "food": loser.get("food", 0.0), "goods": loser.get("spoils", {}).duplicate()}
		found.lines.append("The baggage and plunder of the beaten are seized.")
		loser.loot = 0
		loser.food = 0.0
		loser.spoils = {}
	war.beaten(loser)
	war.field_won.emit(winner, loser, found)
	publish(war, found)
	war._say(winner, "%s has the better of the battle." % war.town(winner.home).title)
	for army: Dictionary in [winner, loser]:
		army.erase("foe")
		army.erase("fight")
		army.erase("field")
		army.avoid = day + 2.0
	loser.erase("before")
	loser.phase = "hold"
	loser.erase("stops")
	war.recall(loser, day)
	if not chase:
		let_go(war, winner, loser, day)
	else:
		resume(war, winner, day)

## Whether this town's armies stand fast after a victory instead of chasing.
static func holds_ranks(home: Settlement) -> bool:
	return home.class_system == ClassSystems.SPARTAN

## A victor who will not chase: it leaves the beaten army be while that army
## makes off, and drops any order to destroy it.
static func let_go(war: War, winner: Dictionary, loser: Dictionary, day: float) -> void:
	var spared: Dictionary = winner.get_or_add("let_go", {})
	spared[str(int(loser.id))] = day + SPARED_DAYS
	var told: Dictionary = winner.get("objective", {})
	var hunting: bool = told.get("kind", "") == "destroy" and int(told.get("army", -1)) == int(loser.id)
	if hunting:
		winner.objective = {"kind": "hold"}
		winner.erase("before")
	resume(war, winner, day)
	if hunting and not war._mine(winner):  # nothing left to do out there
		war._go_home(winner, day)

## Adds one tally to another.
static func _add(to: Dictionary, more: Dictionary) -> void:
	for kind: String in more:
		to[kind] = to.get(kind, 0) + more[kind]

# ---------- Sieges ----------

## Whether a besieger's engines are ready.
static func engines_ready(army: Dictionary, day: float) -> bool:
	return day - army.get("siege_start", day) >= ENGINE_DAYS

## Each week of a siege the captain of a computer-run army weighs his choices.
static func siege_council(war: War, army: Dictionary, day: float) -> void:
	var _p := Profiler.fn("Battles.siege_council")
	if war.commandable(army) and army.command != "auto":
		return  # waiting for your word
	var target := war.town(army.target)
	if Siege.storm_problem(war, army, day) == "":
		storm(war, army, day)
	elif day - army.get("siege_start", day) > Siege.TERMS_AFTER and day >= army.get("terms_after", 0.0) \
			and not (war._game.family != null and target == war._game.family.home):
		offer_terms(war, army, day)

## Goes over the walls.
static func storm(war: War, army: Dictionary, day: float) -> void:
	if Siege.storm_problem(war, army, day) != "":
		return
	engage(war, army, day, 1.0, "storm")
	war._say(army, "The men of %s storm the walls of %s." % [war.town(army.home).title, war.town(army.target).title])

## The end of an assault on a besieged town's walls.
static func _end_storm(war: War, army: Dictionary, day: float) -> void:
	var game := war._game
	var target := war.town(army.target)
	var wall := BREACHED if engines_ready(army, day) else War.WALLS
	var defence := Siege.defenders(war, target) * wall
	var out := war._battle(war.fighting(army, "assault"), defence)
	out.attacker_lost = maxf(out.attacker_lost, STORM_COST)  # walls are never cheap
	var fell := war._bury(army, out.attacker_lost * (1.0 if engines_ready(army, day) else 1.8))
	var spent: Dictionary = army.get("siege_dead", {})
	_add(spent, fell)
	army.siege_dead = spent
	var dead := mini(int(war.available(target) * War.DEFENDERS * out.defender_lost), target.population / 4)
	game.manager.set_population(target, target.population - dead)
	army.erase("fight")
	if out.won and army.men > 0:
		war.town_beaten(target)
		army.phase = "siege"
		siege_over(war, army, day, true)
		war._subdue(army)
		war._finish(army, day)
		return
	war.beaten(army)
	var found := report(war, "battle", "Assault on %s thrown back" % target.title, army)
	side(found, "Attackers from %s" % war.town(army.home).title, int(army.men), fell)
	found.lines.append("The walls hold%s." % ("" if engines_ready(army, day) else "; without rams and ladders it was slaughter"))
	_leader_falls(war, army, false, found, int(army.target))
	publish(war, found)
	resume(war, army, day)

## The chance a besieged town would yield if asked now.
static func terms_chance(war: War, army: Dictionary, day: float) -> float:
	return Siege.terms_chance(war, army, day)

## Asks a besieged town to yield: no sack, but tribute. True if it does.
static func offer_terms(war: War, army: Dictionary, day: float) -> bool:
	if army.phase != "siege" or day < army.get("terms_after", 0.0):
		return false
	var target := war.town(army.target)
	if war._rng.randf() >= terms_chance(war, army, day) and not Cheats.yes_man:
		army.terms_after = day + TERMS_WAIT
		war._say(army, "%s refuses terms." % target.title)
		return false
	var found := report(war, "siege", "%s yields on terms" % target.title, army)
	var coin := floorf(target.goods.get(Goods.MONEY, 0.0) * 0.2)
	target.goods[Goods.MONEY] = target.goods.get(Goods.MONEY, 0.0) - coin
	army.loot += int(coin)
	found.loot.coin = coin
	side(found, "Besiegers from %s (fever and hunger)" % war.town(army.home).title, int(army.men), army.get("siege_dead", {}))
	army.erase("siege_dead")
	found.lines.append("The gates are opened in return for the town being spared.")
	publish(war, found)
	war._subdue(army)
	war._finish(army, day)
	return true
