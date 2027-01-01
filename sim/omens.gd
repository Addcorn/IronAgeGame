class_name Omens
extends RefCounted
## Boons asked of the gods, and the signs they send: eclipses, earthquakes,
## sickness and ill answers, which can excuse you from a war. Also the quarrels
## over holy things. The sacrifices are from the research workbook; every
## figure and effect is the game's own.

const FAVOUR_COST := 15.0     ## favour a boon spends
const SACRIFICE_PRICE := 30   ## drachmae for the beasts
const QUAKE_CHANCE := 0.005   ## each week, that the earth shakes somewhere
const ECLIPSE_CHANCE := 0.006 ## each week, that the sun is darkened
const LAND_CHANCE := 0.008    ## each week, that a neighbour ploughs sacred land
const FELT_KM := 60.0         ## an earthquake damages this far
const SEEN_KM := 150.0        ## and is taken as a sign this far
const SPARTA_KM := 220.0      ## Spartans heed a shock this far from their towns
const SPARTA_STAY := 6        ## weeks Spartans will not campaign after one
const OTHER_STAY := 2         ## weeks computer cities nearby keep their men home
const OMEN_WEEKS := 8         ## how long a sign can excuse you
const DELAY_WEEKS := 6        ## how long a call can be put off
const DEMAND_REST := 52       ## weeks before the same town can be pressed again

## [word in the cult's name, god in the workbook, effect, amount, weeks, words]
const BOONS := [
	["Zeus", "Zeus", "honour", 0.5, 0, "Your oaths are upheld (honour +0.5)"],
	["Hera", "Hera", "mood", 6.0, 0, "Marriages are blessed and the city is glad"],
	["Athena", "Athena", "war", 1.1, 13, "Your city's men fight 10% better for a season"],
	["Apollo", "Apollo", "oracle", 1.0, 26, "Your next oracle within half a year will answer clearly"],
	["Artemis", "Artemis", "war", 1.15, 4, "Your city's men fight 15% better for a month"],
	["Poseidon", "Poseidon", "quake", 1.0, 52, "The earth will not shake your city for a year"],
	["Demeter", "Demeter and Kore", "harvest", 1.15, 52, "Your city's harvests are 15% richer for a year"],
	["Dionys", "Dionysus", "mood", 8.0, 0, "The people make merry"],
	["Aphrodite", "Aphrodite", "regard", 6.0, 0, "Your allies think the better of you"],
	["Hermes", "Hermes", "regard", 4.0, 0, "Your heralds are well received by allies"],
	["Ares", "Ares and Enyalios", "war", 1.08, 13, "Your city's men fight 8% better for a season"],
	["Hephaist", "Hephaestus", "war", 1.08, 26, "Good bronze: your men fight 8% better for half a year"],
	["Askle", "Asclepius", "health", 1.0, 0, "Sickness leaves your city"],
	["Herakles", "Heracles", "defence", 1.1, 26, "Your city is defended 10% better for half a year"],
	["Pan", "Pan", "war", 1.08, 4, "Panic takes your enemies for a month"],
	["Hades", "Hades and Persephone", "honour", 0.25, 0, "The dead are at rest (honour +0.25)"],
	["Heroes", "Heroes (local dead)", "defence", 1.15, 26, "The heroes guard the land: 15% better defence for half a year"],
]
## The boon of a god the workbook says nothing of.
const PLAIN := ["", "", "mood", 4.0, 0, "The city takes heart"]

## [{city (number), kind, amount, until (week)}]
var effects: Array = []
## City number -> the week until which its men will not march to attack.
var stayed := {}
## Calls to war put off: [{entry, due (week)}]
var waiting: Array = []
## City number -> the week it was last told to expel a house.
var demanded := {}
var _game: TerrainGame  ## the world
var _rng := RandomNumberGenerator.new()  ## for chance

## Ties the omens to a game.
func _init(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "omens"])

# ---------- Boons ----------

## What a cult gives.
static func boon_of(god: String) -> Array:
	for boon: Array in BOONS:
		if god.containsn(boon[0]):
			return boon
	return PLAIN

## The beasts the workbook says a god is given, or "".
static func offering(god: String) -> String:
	var sheet_god: String = boon_of(god)[1]
	for g: Dictionary in Lore._file("gods", []):
		if g.name == sheet_god:
			return g.offering
	return ""

## Why you can't ask a god for a boon, or "".
func boon_problem(god: String) -> String:
	var house := _game.household
	if float(_game.repute.gods(_game.family).get(god, 0.0)) < FAVOUR_COST:
		return "It asks %d favour with %s." % [int(FAVOUR_COST), god]
	if house.treasury < SACRIFICE_PRICE:
		return "The beasts cost %d drachmae." % SACRIFICE_PRICE
	return ""

## The button's words for a god's boon.
static func boon_words(god: String) -> String:
	var beasts := offering(god)
	return "Sacrifice %sto %s: %s" % [beasts.to_lower().get_slice(";", 0) + " " if beasts != "" else "",
		god, boon_of(god)[5]]

## Spends favour and beasts on a god's boon. Returns what happened.
func ask(god: String) -> String:
	if boon_problem(god) != "":
		return boon_problem(god)
	var boon := boon_of(god)
	var home := _game.family.home
	_game.household._spend(-SACRIFICE_PRICE, "a sacrifice to %s" % god)
	_game.repute.bless_house(god, -FAVOUR_COST)
	match boon[2]:
		"honour":
			for who: Variant in _game.repute.actors(home):
				var sheet := _game.repute._sheet(who)
				sheet.honour = minf(sheet.honour + boon[3], Repute.MOST)
		"mood":
			Events._cheer(home, boon[3])
		"regard":
			for ally: Settlement in Alliances.of(_game, home):
				_game.opinions.change(ally, home, boon[3])
		"health":
			_game.nature.cure(home)
		_:
			_add(home, boon[2], boon[3], boon[4])
	var said := "%s: %s." % [god, boon[5]]
	_game.household.note(said, false, "city")
	return said

## Starts a lasting effect on a city, replacing one of the same kind and size.
func _add(city: Settlement, kind: String, amount: float, weeks: int) -> void:
	var i := _game.settlements.find(city)
	effects = effects.filter(func(e: Dictionary) -> bool:
		return not (int(e.city) == i and e.kind == kind and is_equal_approx(e.amount, amount)))
	effects.append({"city": i, "kind": kind, "amount": amount, "until": _game.clock.week + weeks})

## What a city's effects of a kind multiply to.
func factor(city: Settlement, kind: String) -> float:
	if effects.is_empty():
		return 1.0
	var i := _game.settlements.find(city)
	var total := 1.0
	for e: Dictionary in effects:
		if int(e.city) == i and e.kind == kind:
			total *= float(e.amount)
	return total

## Whether a city has an effect of this kind, which is then used up.
func take(city: Settlement, kind: String) -> bool:
	var i := _game.settlements.find(city)
	for e: Dictionary in effects:
		if int(e.city) == i and e.kind == kind:
			effects.erase(e)
			return true
	return false

# ---------- Signs ----------

## Your city has been sent a sign, which can excuse or put off a war.
func omen(strength: String, source: String) -> void:
	var home := _game.family.home
	_game.repute.justify(home, "refuse", "any", strength, source)
	for g: Dictionary in _game.repute.grounds:
		if g.deed == "refuse" and g.source == source:
			g.until = _game.clock.week + OMEN_WEEKS

## The omen your city holds, or "".
func held() -> String:
	return _game.repute.grounds_for(_game.family.home, "refuse", "any")

## The town whose rules a place goes by.
static func _head(s: Settlement) -> Settlement:
	return s.deme_of if s.deme_of != null else (s.overlord if s.overlord != null else s)

## Whether a town is one of Sparta's.
static func spartan(s: Settlement) -> bool:
	return Scenario.active() and _head(s).title.trim_suffix(Scenario.MADE_UP) == "Sparta"

## Why a city's men will not march to attack just now, or "".
func forbidden(home: Settlement) -> String:
	if home == null:
		return ""
	if Sacred.holy_month(home, _game.clock.week):
		return "It is the month of the Karneia: no Spartan marches to attack."
	if _game.clock.week < int(stayed.get(str(_game.settlements.find(home)), 0)):
		return "The earth has shaken: the men of %s will not march to attack for %d more weeks." % [home.title,
			int(stayed[str(_game.settlements.find(home))]) - _game.clock.week]
	return ""

## The earth shakes under a town.
func quake(at: Settlement) -> void:
	var now := _game.clock.week
	var shaken := false  ## whether Spartans take notice
	for s: Settlement in _game.settlements:
		if s.gone or s.type < Config.TOWN_TYPE:
			continue
		if spartan(s) and Household._km(Vector2(s.pos), Vector2(at.pos)) <= SPARTA_KM:
			shaken = true
	for i in _game.settlements.size():
		var s := _game.settlements[i]
		if s.gone:
			continue
		var km := Household._km(Vector2(s.pos), Vector2(at.pos))
		var safe := factor(s, "quake") > 0.5 and _has(s, "quake")
		if km <= FELT_KM and not safe:
			_game.manager.set_population(s, s.population - int(s.population * 0.005))
			if s.type >= Config.TOWN_TYPE:  # fallen houses, rebuilt in time
				s.government["damage"] = minf(float(s.government.get("damage", 0.0)) + 0.12 * (1.0 - km / FELT_KM), 1.0)
			Events._cheer(s, -5.0)
		var weeks := 0
		if shaken and spartan(s):
			weeks = SPARTA_STAY
		elif km <= FELT_KM and (_game.family == null or s != _game.family.home):
			weeks = OTHER_STAY
		if weeks > 0:
			stayed[str(i)] = now + weeks
	_turn_back()
	_game.chronicle.add("war", "The earth shakes at %s." % at.title, at)
	if _game.family == null:
		return
	var home := _game.family.home
	if Household._km(Vector2(home.pos), Vector2(at.pos)) <= SEEN_KM or (shaken and spartan(home)):
		omen("strong", "an earthquake")
		_game.household.note("The earth shakes at %s. It is a sign: you may refuse or put off a call to war." % at.title,
			true, "city")

## Whether a city has an effect of a kind at all.
func _has(city: Settlement, kind: String) -> bool:
	var i := _game.settlements.find(city)
	return effects.any(func(e: Dictionary) -> bool: return int(e.city) == i and e.kind == kind)

## Armies on their way to attack, from cities that will not now march, go home.
func _turn_back() -> void:
	var war := _game.war
	for army: Dictionary in war.armies.duplicate():
		var objective: Dictionary = army.get("objective", {})
		if army.get("phase", "") != "march" or objective.get("kind", "") not in ["take", "raid", "pillage"]:
			continue
		if forbidden(war.town(army.home)) != "":
			war.recall(army, _game.clock.day())

## The sun is darkened. The head of your house may be too learned to mind.
func eclipse() -> void:
	if _game.family == null:
		return
	var home := _game.family.home
	var head := _game.family.head
	omen("weak", "an eclipse")
	if head.has_trait("Sceptical"):
		_game.household.note("The sun is darkened, but %s calms the people and makes little of it." % head.name,
			true, "city")
		return
	var pious := head.has_trait("Pious")
	Events._cheer(home, -10.0 if pious else -5.0)
	_add(home, "war", 0.85 if pious else 0.9, 4)
	_game.household.note("The sun is darkened. Men in %s lose heart." % home.title, true, "city", false)

## Sickness in your city is read as the anger of heaven.
func plague(city: Settlement) -> void:
	if _game.family == null or city != _game.family.home:
		return
	_game.repute.offend(city, 5.0)
	omen("weak", "a plague")

# ---------- Holy quarrels ----------

## A neighbour ploughs land sacred to your city's god.
func sacred_land(other: Settlement) -> void:
	var home := _game.family.home
	_game.repute.justify(home, "raid", _game.repute.key(other), "weak", "the ploughing of sacred land")
	_game.household.note("Farmers of %s are ploughing land sacred to %s. You have grounds to raid them." % [
		other.title, home.religion], true, "city", false)

## The nearest town that is no friend of yours, or null.
func _neighbour() -> Settlement:
	var home := _game.family.home
	var best: Settlement = null
	for s: Settlement in _game.towns():
		if s != home and s.type >= Config.TOWN_TYPE and not s.gone and _game.repute.relation(home, s) != "ally" \
				and (best == null or s.pos.distance_squared_to(home.pos) < best.pos.distance_squared_to(home.pos)):
			best = s
	return best

## Why you can't demand that a town expel a cursed house, or "".
func demand_problem(to: Settlement) -> String:
	if not _game.household.commands_city():
		return "Only the city's leader or general can."
	if to.government.get("rulers", []).is_empty():
		return "It has no great houses to name."
	if _game.clock.week < int(demanded.get(str(_game.settlements.find(to)), 0)):
		return "You pressed them lately: wait %d more weeks." % (int(demanded[str(_game.settlements.find(to))]) - _game.clock.week)
	return ""

## The chance a town gives way and expels the house.
func demand_chance(to: Settlement) -> float:
	if Cheats.yes_man:
		return 1.0
	var home := _game.family.home
	var might := _game.war.available(home) / maxf(_game.war.available(to), 1.0)
	return clampf(0.1 + (might - 1.0) * 0.25 + _game.opinions.of(to, home) / 200.0, 0.02, 0.8)

## Tells a town to drive out a house said to lie under a curse. Refusing gives
## you a pretext against them. Returns what happened.
func demand(to: Settlement) -> String:
	if demand_problem(to) != "":
		return demand_problem(to)
	var home := _game.family.home
	var repute := _game.repute
	var rulers: Array = to.government.rulers
	var man := Person.from_data(rulers[0])
	var house: String = man.parents[0] if not man.parents.is_empty() else man.name
	demanded[str(_game.settlements.find(to))] = _game.clock.week + DEMAND_REST
	_game.opinions.change(to, home, -10.0)
	var said: String
	if _rng.randf() < demand_chance(to):
		var used: Array = rulers.map(func(d: Array) -> String: return d[0])
		rulers[0] = Government._someone(to, _rng, _game.clock.week, "", used).to_data()
		said = "%s gives way and drives out the house of %s." % [to.title, house]
	else:
		for id: String in ["raid", "truce"]:
			repute.justify(home, id, repute.key(to), "weak", "their sheltering the cursed")
		said = "%s will not drive out the house of %s. You have grounds against them." % [to.title, house]
	_game.household.note(said, true, "city")
	return said

# ---------- Calls to war ----------

## Puts off a call to war, on the strength of an omen.
func delay(entry: Dictionary) -> void:
	_game.repute.use(_game.family.home, "refuse", "any")
	waiting.append({"entry": entry, "due": _game.clock.week + DELAY_WEEKS})
	_game.household.note("You answer that the signs forbid it for now. They will ask again.", false, "war")

## Weekly: signs, quarrels, old effects lapsing and calls falling due again.
func week() -> void:
	var now := _game.clock.week
	effects = effects.filter(func(e: Dictionary) -> bool: return int(e.until) > now)
	for later: Dictionary in waiting.duplicate():
		if now >= int(later.due):
			waiting.erase(later)
			_game.dispatches.called.emit(later.entry)
	if _rng.randf() < QUAKE_CHANCE:
		var towns := _game.towns().filter(func(s: Settlement) -> bool: return s.type >= 4 and not s.gone)
		if not towns.is_empty():
			quake(towns[_rng.randi() % towns.size()])
	if _game.family == null:
		return
	if _rng.randf() < ECLIPSE_CHANCE:
		eclipse()
	if _rng.randf() < LAND_CHANCE:
		var other := _neighbour()
		if other != null:
			sacred_land(other)

# ---------- Saving ----------

## Everything to be saved.
func to_data() -> Dictionary:
	return {"effects": effects, "stayed": stayed, "waiting": waiting, "demanded": demanded}

## Restores saved signs; JSON gives numbers back as fractions.
func from_data(data: Dictionary) -> void:
	effects = data.get("effects", [])
	stayed = data.get("stayed", {})
	waiting = data.get("waiting", [])
	demanded = data.get("demanded", {})
	for later: Dictionary in waiting:
		for key: String in ["from", "to", "about"]:
			later.entry[key] = int(later.entry[key])
