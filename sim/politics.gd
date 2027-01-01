class_name Politics
extends RefCounted
## What rulers and senates do. A government puts a motion, weighs it for a few
## weeks, then carries or rejects it: by its factions where it has a senate or
## council of state, and by the ruler's own judgement where it has none. Kept in
## settlement.government so it saves with everything else:
##   motion: {kind, due (week), by ("rulers" or "house"), backing}
##   record: newest first, plain sentences

const DELIBERATE := 4    ## weeks a motion is weighed
const EVERY := 10        ## weeks between one place's motions
const SWAY_COST := 40    ## drachmae to lobby for or against
## Drachmae it costs your house to put a motion.
const PROPOSE_COST := 60
## Favour needed to put a motion.
const PROPOSE_FAVOUR := 15.0

## name, what it costs the city in coin per 1,000 people, how each faction leans
const MOTIONS := {
	"warehouse": {"name": "Build a warehouse", "cost": 8.0,
		"lean": {"Landowners": 0.05, "Merchants": 0.3, "Priesthoods": 0.0, "The commons": 0.1}},
	"granary": {"name": "Build a granary", "cost": 9.0,
		"lean": {"Landowners": 0.25, "Merchants": 0.0, "Priesthoods": 0.05, "The commons": 0.3}},
	"market": {"name": "Build a market hall", "cost": 11.0,
		"lean": {"Landowners": -0.1, "Merchants": 0.5, "Priesthoods": -0.05, "The commons": 0.1}},
	"tolls_up": {"name": "Raise the market tolls", "cost": 0.0,
		"lean": {"Landowners": 0.15, "Merchants": -0.45, "Priesthoods": 0.05, "The commons": 0.05}},
	"tolls_down": {"name": "Lower the market tolls", "cost": 0.0,
		"lean": {"Landowners": -0.05, "Merchants": 0.45, "Priesthoods": 0.0, "The commons": 0.05}},
	"walls": {"name": "Build city walls", "cost": 30.0,
		"lean": {"Landowners": 0.15, "Merchants": 0.1, "Priesthoods": 0.15, "The commons": 0.15}},
	"harbour": {"name": "Build a harbour", "cost": 18.0,
		"lean": {"Landowners": -0.1, "Merchants": 0.45, "Priesthoods": 0.0, "The commons": 0.15}},
	"workshop": {"name": "Set up a workshop", "cost": 8.0,
		"lean": {"Landowners": -0.05, "Merchants": 0.3, "Priesthoods": -0.05, "The commons": 0.15}},
	"relief": {"name": "Share out grain and coin", "cost": 12.0,
		"lean": {"Landowners": -0.3, "Merchants": -0.1, "Priesthoods": 0.1, "The commons": 0.45}},
	"festival": {"name": "Pay for a festival", "cost": 6.0,
		"lean": {"Landowners": -0.05, "Merchants": 0.05, "Priesthoods": 0.4, "The commons": 0.25}},
	"tax": {"name": "Raise a tax", "cost": 0.0,
		"lean": {"Landowners": 0.0, "Merchants": -0.25, "Priesthoods": 0.05, "The commons": -0.35}},
	"contribution": {"name": "Call on the great houses for money", "cost": 0.0,
		"lean": {"Landowners": -0.2, "Merchants": 0.0, "Priesthoods": 0.1, "The commons": 0.35}},
	"helot_arms": {"name": "Arm helots as light infantry", "cost": 6.0,
		"lean": {"Landowners": -0.3, "Merchants": 0.05, "Priesthoods": -0.1, "The commons": 0.1}},
}

## The motion a town's government is weighing, or empty.
static func motion(s: Settlement) -> Dictionary:
	var _p := Profiler.fn("Politics.motion")
	return s.government.get("motion", {})

## Name of the body that decides.
static func body(s: Settlement) -> String:
	var senate: Dictionary = s.government.senate
	return senate.name if not senate.is_empty() else "the rulers"

## A town's coin.
static func _coin(s: Settlement) -> float:
	return s.goods.get(Goods.MONEY, 0.0)

## Drachmae a motion of this kind costs the town.
static func price(s: Settlement, kind: String) -> float:
	return ceilf(s.population / 1000.0 * MOTIONS[kind].cost)

## Whether there is anything for a motion of this kind to do here.
static func possible(s: Settlement, kind: String) -> bool:
	var _p := Profiler.fn("Politics.possible")
	match kind:
		"walls": return Walls.wants_walls(s)
		"harbour": return Walls.can_harbour(s)
		"granary": return s.type >= 2 and s.granaries < Config.GRANARIES_MOST
		"market": return s.type >= 2 and not s.market_hall
		"tolls_up": return s.type >= Config.TOWN_TYPE and s.toll < Caravans.TOLLS.size() - 1 and not Laws.locked(s, "toll")
		"tolls_down": return s.type >= Config.TOWN_TYPE and s.toll > 0 and not Laws.locked(s, "toll")
		"helot_arms": return s.class_system == ClassSystems.SPARTAN and s.helot_arms < 2 and not Laws.locked(s, "helots")
	return true

## What the government would think of putting forward now.
static func choose(s: Settlement, rng: RandomNumberGenerator) -> String:
	var wants := {"festival": 0.4, "contribution": 0.15}
	if s.warehouses < Hardship.usual_warehouses(s.population, s.type) or (s.type >= Config.TOWN_TYPE and s.warehouses == 0):
		wants["warehouse"] = 1.5
	if not s.lacking.is_empty():
		wants["workshop"] = 1.0
		wants["warehouse"] = wants.get("warehouse", 0.0) + 0.5
	if s.satisfaction() < 45.0 or s.hunger > 0.01:
		wants["relief"] = 2.0
	if _coin(s) < s.population * Config.STARTING_MONEY * 0.5:
		wants["tax"] = 1.5
	if Walls.wants_walls(s) and not Walls.open_city(s) and s.type >= Config.TOWN_TYPE:
		wants["walls"] = 1.5 if s.government.has("grudge") else 0.3
	if Walls.can_harbour(s):
		wants["harbour"] = 0.5
	if possible(s, "granary") and s.food < s.food_need() * 16.0:
		wants["granary"] = 0.8
	if possible(s, "market") and s.type >= Config.TOWN_TYPE:
		wants["market"] = 0.4
	if possible(s, "tolls_up") and _coin(s) < s.population * Config.STARTING_MONEY * 0.5:
		wants["tolls_up"] = 0.5
	if possible(s, "tolls_down") and not s.lacking.is_empty():
		wants["tolls_down"] = 0.3
	var total := 0.0
	for kind: String in wants:
		if price(s, kind) <= _coin(s):
			total += wants[kind]
		else:
			wants[kind] = 0.0
	var roll := rng.randf() * total
	for kind: String in wants:
		roll -= wants[kind]
		if roll < 0.0 and wants[kind] > 0.0:
			return kind
	return "tax"

## The chance a motion carries as things stand, 0 to 1.
static func chance(s: Settlement, m: Dictionary, house: Household = null) -> float:
	if Cheats.yes_man and house != null:
		return 1.0
	var kind: String = m.kind
	var support := 0.0
	var senate: Dictionary = s.government.senate
	if not senate.is_empty():
		var weight := 0.0
		for faction: String in senate.factions:
			support += senate.factions[faction] * MOTIONS[kind].lean.get(faction, 0.0)
			weight += senate.factions[faction]
		support /= maxf(weight, 1.0)
	else:
		var ruler := Person.from_data(s.government.rulers[0])
		support = 0.05
		if ruler.has_trait("Greedy"):
			support += 0.3 if kind in ["tax", "contribution"] else -0.2
		if ruler.has_trait("Kind") and kind in ["relief", "festival"]:
			support += 0.25
	if kind == "relief" and s.satisfaction() < 45.0:
		support += 0.2
	if kind == "warehouse" and s.warehouses < Hardship.usual_warehouses(s.population, s.type):
		support += 0.2
	support += float(m.get("backing", 0.0))
	if house != null and m.by == "house":
		support += (house.favour - 40.0) / 200.0 + float(s.government.regard) / 500.0
		for other: Family in house._game.families:
			if other != house._game.family:
				support += 0.08 if other.allied or other.opinion > 40.0 else (-0.08 if other.opinion < -30.0 else 0.0)
	return clampf(0.5 + support, 0.05, 0.95)

## Carries out a motion that has passed.
static func _carry(s: Settlement, m: Dictionary, house: Household, week_number: int) -> String:
	var kind: String = m.kind
	var coin := _coin(s) - minf(price(s, kind), _coin(s))
	Purse.note("motions carried out", coin - _coin(s))
	match kind:
		"walls", "harbour":
			Walls.begin(s, kind, week_number)
		"warehouse":
			Workshops.put_up(s, "Warehouse")
		"granary":
			Workshops.put_up(s, "Granary")
		"market":
			Workshops.put_up(s, "Market")
		"tolls_up":
			s.toll = mini(s.toll + 1, Caravans.TOLLS.size() - 1)
		"tolls_down":
			s.toll = maxi(s.toll - 1, 0)
		"workshop":
			add_workshop(s)
		"relief":
			Events._cheer(s, 8.0)
		"festival":
			Events._cheer(s, 5.0)
		"tax":
			coin += ceilf(s.population / 1000.0 * 15.0)
			Purse.note("city taxes", ceilf(s.population / 1000.0 * 15.0))
			Events._cheer(s, -5.0)
		"helot_arms":
			s.helot_arms = 2
		"contribution":
			if house != null and s == house.home() and not house.posts.has(Offices.HEAD):
				var share := roundi(house.treasury * 0.1)
				house._spend(-share, "the city's call on the great houses")
				coin += share
				house.favour = minf(house.favour + 3.0, 100.0)
	s.goods[Goods.MONEY] = coin
	return MOTIONS[kind].name.to_lower()

## One more workshop making something the town is short of.
static func add_workshop(s: Settlement) -> void:
	for industry: Dictionary in Goods.industries():
		if industry.makes in s.lacking and s.type >= industry.min_type and s.type <= industry.max_type:
			Workshops.put_up(s, industry.name)
			return

## Carries or rejects a town's motion.
static func decide(s: Settlement, rng: RandomNumberGenerator, house: Household, week_number: int) -> void:
	var _p := Profiler.fn("Politics.decide")
	var m := motion(s)
	var home := house != null and s == house.home()
	var passed := rng.randf() < chance(s, m, house)
	Profiler.count("Motion " + ("carried" if passed else "thrown out"))
	if passed:
		_carry(s, m, house, week_number)
	var text := "%s %s a motion to %s." % [body(s).capitalize() if s.government.senate.is_empty() else "The " + body(s),
		"carried" if passed else "threw out", MOTIONS[m.kind].name.to_lower()]
	var record: Array = s.government.get("record", [])
	record.push_front(text)
	if record.size() > 6:
		record.pop_back()
	s.government["record"] = record
	s.government.erase("motion")
	if home:
		if m.by == "house":
			house.favour = clampf(house.favour + (5.0 if passed else -3.0), 0.0, 100.0)
		elif float(m.get("backing", 0.0)) != 0.0:  # how the rulers take your lobbying
			var for_it: bool = m.backing > 0.0
			s.government.regard = clampf(float(s.government.regard) + (6.0 if for_it else -8.0), -100.0, 100.0)
		house.note(text, m.by == "house" or float(m.get("backing", 0.0)) != 0.0, "politics")

## Moves every government's business on by a week.
static func week(game: TerrainGame, week_number: int, rng: RandomNumberGenerator) -> void:
	var _p := Profiler.fn("Politics.week")
	var house := game.household
	for n in game.settlements.size():
		var s: Settlement = game.settlements[n]
		if s.gone or s.type == 0 or s.government.is_empty() or s.deme_of != null:  # a deme's business is its city's
			continue
		var m := motion(s)
		if not m.is_empty():
			if week_number >= int(m.due):
				decide(s, rng, house, week_number)
		elif (week_number + n) % EVERY == 0:
			var kind := choose(s, rng)
			s.government["motion"] = {"kind": kind, "due": week_number + DELIBERATE, "by": "rulers", "backing": 0.0}
			if house != null and s == house.home():
				house.note("Before %s: a motion to %s." % [("the " + body(s)) if not s.government.senate.is_empty() else body(s),
					MOTIONS[kind].name.to_lower()])

# ---------- Your house ----------

## Pays to lobby for or against the home city's motion.
static func sway(house: Household, for_it: bool) -> bool:
	var s := house.home()
	var m := motion(s)
	if m.is_empty() or m.get("swayed", false) or house.treasury < SWAY_COST:
		return false
	var weight := 0.12 + house.favour / 500.0 + (0.1 if house.posts.has(Offices.SEAT) else 0.0) \
		+ (0.25 if house.posts.has(Offices.HEAD) else 0.0)
	m.backing = weight if for_it else -weight
	m["swayed"] = true
	house._spend(-SWAY_COST, "lobbying %s the motion to %s" % ["for" if for_it else "against",
		MOTIONS[m.kind].name.to_lower()])
	return true

## Why you can't put a motion now, or "".
static func why_not_propose(house: Household) -> String:
	if house.home().deme_of != null:
		return "Motions are put in the assembly of %s." % house.home().deme_of.title
	if not motion(house.home()).is_empty():
		return "Another motion is being weighed."
	if house.favour < PROPOSE_FAVOUR:
		return "Your house needs more standing (%d favour)." % PROPOSE_FAVOUR
	if house.treasury < PROPOSE_COST:
		return "Your house cannot afford it."
	return ""

## Puts a motion before the city's government.
static func propose(house: Household, kind: String) -> bool:
	var s := house.home()
	if why_not_propose(house) != "" or price(s, kind) > _coin(s):
		return false
	s.government["motion"] = {"kind": kind, "due": house._game.clock.week + DELIBERATE, "by": "house", "backing": 0.0}
	house._spend(-PROPOSE_COST, "putting a motion to " + MOTIONS[kind].name.to_lower())
	house.note("Your house has moved to %s." % MOTIONS[kind].name.to_lower(), false, "politics")
	return true
