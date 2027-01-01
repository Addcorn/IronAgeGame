class_name Repute
extends RefCounted
## What the gods and men make of cities, houses, people and leagues: three
## scores and the justifications that excuse a hard deed. All figures are the
## game's own.
##
## Honour runs from 0 to 10 and starts at 5. Each dishonourable deed has a level:
## it costs honour only while the doer's honour is at that level or above, and
## never takes it below one under. So the worse a man already is, the less the
## smaller sins matter. Overreach (pleonexia, grasping for more) grows as land is
## taken and fades with time. Favour is held god by god.

const START := 5.0        ## the honour everyone begins with
const MOST := 10.0        ## and the highest there is
const GRIEVANCE_WEEKS := 104  ## how long a justification lasts
const FADE := 0.25        ## overreach lost each week
const ALLY_SHARE := 0.15  ## of another's overreach that falls on his allies
const HEARD_KM := 150.0   ## how far off a neutral town minds what you do

## deed -> [words, level, honour lost, regard lost with other towns]
const DEEDS := {
	"leave": ["Leaving a war or a league", 7, 1.0, 6.0],
	"alliance": ["Breaking an alliance", 6, 1.0, 6.0],
	"raid": ["Raiding and burning the countryside", 5, 0.5, 3.0],
	"truce": ["Breaking a truce", 4, 1.5, 20.0],
	"turncoat": ["Turning on your lord", 4, 1.0, 8.0],
	"slaves": ["Carrying off slaves or driving people out", 3, 1.0, 10.0],
	"usurp": ["Replacing a city's rulers", 3, 1.0, 8.0],
	"proscribe": ["Barring an innocent from office", 3, 1.0, 8.0],
	"enslave": ["Enslaving a whole city", 2, 2.0, 20.0],
	"sacrilege": ["Plundering a temple", 1, 2.0, 15.0],
	"raze": ["Razing a city", 1, 2.0, 30.0],
	"refuse": ["Refusing a call to war", 6, 1.0, 6.0],
	"festival": ["Marching on a town at its holy time", 5, 0.5, 5.0],
	"suppliants": ["Dragging suppliants from a sanctuary", 2, 2.0, 15.0],
	"pursue": ["Running down a beaten enemy, against Spartan custom", 3, 1.0, 3.0],
}
## deed -> [words, honour gained]
const GOOD := {
	"mercy": ["Sparing a city you have taken", 0.5],
	"aid": ["Marching to an ally's defence", 0.5],
	"release": ["Freeing a captive without ransom", 0.5],
	"grain": ["Opening your own stores to your besieged city", 0.5],
	"quiet": ["A year with nothing on your conscience (up to 5)", 0.25],
}
## strength -> how much of the blame it lifts, as allies, neutrals and enemies see it
const RELIEF := {
	"bare": {"ally": 0.6, "neutral": 0.0, "enemy": 0.0},
	"weak": {"ally": 0.6, "neutral": 0.25, "enemy": 0.25},
	"strong": {"ally": 0.9, "neutral": 0.9, "enemy": 0.9},
}
const RANK := {"bare": 1, "weak": 2, "strong": 3}  ## which is the better
## Wrong done to a city -> the justifications it gives against the wrongdoer.
const REDRESS := {
	"raid": {"raid": "strong", "alliance": "strong", "slaves": "weak"},
	"truce": {"truce": "strong", "alliance": "strong", "raid": "strong"},
	"turncoat": {"usurp": "strong", "proscribe": "strong", "alliance": "strong"},
	"slaves": {"slaves": "strong", "raid": "strong", "enslave": "weak"},
	"usurp": {"usurp": "weak", "truce": "bare"},
	"proscribe": {"proscribe": "weak"},
	"enslave": {"enslave": "strong", "raze": "weak", "truce": "weak"},
	"sacrilege": {"sacrilege": "strong", "truce": "strong", "raid": "strong"},
	"raze": {"raze": "strong", "enslave": "strong", "truce": "strong"},
	"festival": {"raid": "strong", "alliance": "weak"},
	"suppliants": {"sacrilege": "strong", "truce": "weak"},
}
## Crimes a person might be guilty of, which justify putting him out of office.
const CRIMES := ["taking bribes", "robbing the treasury", "murdering a rival", "selling the city's grain abroad",
	"profaning the mysteries"]
const CRIME_CHANCE := 0.02   ## each week, that a crime in your city comes to light
const ORACLE_PRICE := 80     ## drachmae to consult an oracle
const DECREE_PRICE := 50     ## drachmae to have the council vote a decree
const FORGE_PRICE := 60      ## drachmae to forge a pretext
const FOUND_OUT := 0.3       ## chance a forgery is seen through
const GIFTS := {50: 2.0, 200: 8.0}  ## temple gift in drachmae -> favour
const TEMPLE_PRICE := 300    ## drachmae to raise a temple
const PLUNDER_PER_HEAD := 0.02  ## drachmae from temples per townsman

## key -> {honour, overreach, favour: {god: amount}, last (week of the last ill deed)}
var held := {}
## [{holder (city number), deed, target (text), strength, source, until (week)}]
var grounds: Array = []
## What has lately changed a score: [[week, text]], newest first.
var log: Array = []
## The world.
var _game: TerrainGame
## For chance.
var _rng := RandomNumberGenerator.new()

## Ties the scores to a game.
func _init(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "repute"])

# ---------- Asking ----------

## The name a city, house, person or league is kept under.
func key(who: Variant) -> String:
	if who is Settlement:
		return "c%d" % _game.settlements.find(who)
	if who is Family:
		return "f%s|%d" % [who.name, _game.settlements.find(who.home)]
	if who is Person:
		return "p%s|%d" % [who.name, who.born]
	return "l%d" % int(who.id)

## A subject's record, made on first asking.
func _sheet(who: Variant) -> Dictionary:
	var k := key(who)
	if not held.has(k):
		held[k] = {"honour": START, "overreach": 0.0, "favour": {}, "last": 0}
	return held[k]

## Honour, 0 to 10.
func honour(who: Variant) -> float:
	return float(held.get(key(who), {}).get("honour", START))

## Overreach, 0 to 100.
func overreach(who: Variant) -> float:
	return float(held.get(key(who), {}).get("overreach", 0.0))

## Favour of all the gods together.
func favour(who: Variant) -> float:
	var total := 0.0
	for amount: float in gods(who).values():
		total += amount
	return total

## Favour god by god.
func gods(who: Variant) -> Dictionary:
	return held.get(key(who), {}).get("favour", {})

## What a degree of overreach is called.
static func overreach_words(value: float) -> String:
	if value < 20.0:
		return "unremarked"
	if value < 45.0:
		return "watched"
	return "feared" if value < 70.0 else "hated"

## The three scores in a line.
func words(who: Variant) -> String:
	return "Honour %s/10, favour of the gods %d, overreach %d (%s)" % [String.num(honour(who), 2),
		roundi(favour(who)), roundi(overreach(who)), overreach_words(overreach(who))]

## Who answers for what a city does: the city, whoever leads it, your house if
## it commands, and any league the city heads.
func actors(city: Settlement) -> Array:
	var found: Array = [city]
	var family := _game.family
	if family != null and city == family.home and _game.household.commands_city():
		found.append_array([family, family.head])
	elif not city.government.get("rulers", []).is_empty():
		found.append(Person.from_data(city.government.rulers[0]))
	var i := _game.settlements.find(city)
	for entry: Dictionary in _game.leagues.entries_of(city):
		if int(entry.leader) == i:
			found.append(entry)
	return found

## Whether you answer for this city's deeds.
func _yours(city: Settlement) -> bool:
	return _game.family != null and city == _game.family.home

## Notes a change, and tells you if it is yours.
func _tell(city: Settlement, text: String, loud := true) -> void:
	log.push_front([_game.clock.week, "%s: %s" % [city.title, text]])
	log.resize(mini(log.size(), 60))
	if loud and _yours(city):
		_game.household.note(text, false, "city")

# ---------- Deeds ----------

## A dishonourable deed by a city against "victim". "about" narrows it to a
## person or house named.
func deed(city: Settlement, id: String, victim: Settlement = null, about := "") -> void:
	var what: Array = DEEDS[id]
	var target := about if about != "" else (key(victim) if victim != null else "")
	var excuse := use(city, id, target)
	var relief: Dictionary = RELIEF.get(excuse, {"ally": 0.0, "neutral": 0.0, "enemy": 0.0})
	var lost := 0.0
	for who: Variant in actors(city):
		var sheet := _sheet(who)
		sheet.last = _game.clock.week
		var now: float = sheet.honour
		if now >= float(what[1]):  # beneath a man this low, it changes nothing
			var after := maxf(now - what[2] * (1.0 - relief.neutral), float(what[1]) - 1.0)
			sheet.honour = after
			if who is Settlement:
				lost = now - after
	_judged(city, victim, what[3], relief)
	var excused := ", with %s justification" % excuse if excuse != "" else ""
	var cost := "honour -%s" % String.num(lost, 2) if lost > 0.005 else "no honour lost"
	_tell(city, "%s%s (%s)." % [what[0], excused, cost])
	GameLog.write("HONOUR", "%s: %s%s, %s, now %.1f" % [city.title, what[0], excused, cost, honour(city)])
	if victim != null and victim != city and not victim.gone:
		for other: String in REDRESS.get(id, {}):
			justify(victim, other, key(city), REDRESS[id][other], "earned")

## The honour a city would lose by these deeds, each [id, target, ignore
## grounds]. The most that any of those answering for it would lose.
func honour_cost(city: Settlement, deeds: Array) -> float:
	var most := 0.0
	for who: Variant in actors(city):
		var now := honour(who)
		var spent := {}  # grounds already counted
		for d: Array in deeds:
			var what: Array = DEEDS[d[0]]
			if now < float(what[1]):
				continue
			var excuse := "" if d.size() > 2 and d[2] else grounds_for(city, d[0], d[1])
			if spent.has(d[0] + d[1]):
				excuse = ""
			spent[d[0] + d[1]] = true
			var relief: float = RELIEF[excuse].neutral if excuse != "" else 0.0
			now = maxf(now - what[2] * (1.0 - relief), float(what[1]) - 1.0)
		most = maxf(most, honour(who) - now)
	return most

## The dishonour of sending an army against a town: "kind" is "take", "raid" or
## "pillage".
func march_deeds(home: Settlement, target: Settlement, kind: String) -> Array:
	var found: Array = []
	if home == null or target == null or target == home or kind not in ["take", "raid", "pillage"]:
		return found
	var them := key(target)
	if Peace.truce(_game.war, _game.settlements.find(home), _game.settlements.find(target)):
		found.append(["truce", them])
	if Alliances.allied(_game, home, target):
		found.append(["alliance", them])
	if kind in ["raid", "pillage"]:
		found.append(["raid", them])
	if not _game.war.welcome(home, target) \
			and Lore.next_festival(target.title, _game.clock.week).get("weeks", -1) == 0:
		found.append(["festival", them])
	return found

## An honourable deed.
func good(city: Settlement, id: String) -> void:
	for who: Variant in actors(city):
		var sheet := _sheet(who)
		sheet.honour = minf(sheet.honour + GOOD[id][1], MOST)
	if id != "quiet":
		_tell(city, "%s (honour +%s)." % [GOOD[id][0], String.num(GOOD[id][1], 2)])

## How other towns take it: less ill of it the better the excuse, and that
## depends on whether they are your friends.
func _judged(city: Settlement, victim: Settlement, regard: float, relief: Dictionary) -> void:
	for other: Settlement in _game.settlements:
		if other.gone or other == city or other == victim or other.type < Config.TOWN_TYPE:
			continue
		var as_what := relation(city, other)
		if as_what == "neutral" and Household._km(Vector2(city.pos), Vector2(other.pos)) > HEARD_KM:
			continue
		_game.opinions.change(other, city, -regard * (1.0 - relief[as_what]))

## How another town stands to this one: "ally", "enemy" or "neutral".
func relation(city: Settlement, other: Settlement) -> String:
	if _game.leagues.hostile(city, other):
		return "enemy"
	if other.suzerain == city or city.suzerain == other or Alliances.allied(_game, city, other):
		return "ally"
	return "neutral"

# ---------- Justifications ----------

## Gives a city grounds for a deed against a target. A better one replaces a
## poorer.
func justify(city: Settlement, id: String, target: String, strength: String, source: String) -> void:
	var holder := _game.settlements.find(city)
	for g: Dictionary in grounds:
		if int(g.holder) == holder and g.deed == id and g.target == target:
			if RANK[strength] >= RANK[g.strength]:
				g.strength = strength
				g.source = source
				g.until = _game.clock.week + GRIEVANCE_WEEKS
			return
	grounds.append({"holder": holder, "deed": id, "target": target, "strength": strength, "source": source,
		"until": _game.clock.week + GRIEVANCE_WEEKS})

## The strength of the grounds a city has, or "".
func grounds_for(city: Settlement, id: String, target: String) -> String:
	var found := _find(city, id, target)
	return "" if found.is_empty() else found.strength

## The justification itself, or {}.
func _find(city: Settlement, id: String, target: String) -> Dictionary:
	var holder := _game.settlements.find(city)
	for g: Dictionary in grounds:
		if int(g.holder) == holder and g.deed == id and (g.target == target or g.target == "any"):
			return g
	return {}

## Spends a justification on the deed it covers. Returns its strength, or "".
func use(city: Settlement, id: String, target: String) -> String:
	var found := _find(city, id, target)
	if found.is_empty():
		return ""
	grounds.erase(found)
	return found.strength

## A target in words.
func target_words(target: String) -> String:
	if target.begins_with("c"):
		return _game.settlements[int(target.substr(1))].title
	return "any call" if target == "any" else target.trim_prefix("n")

## Why your city can't seek a justification this way, or "". "how" is "oracle",
## "decree" or "forge".
func seek_problem(how: String) -> String:
	var house := _game.household
	if not house.commands_city():
		return "Only the city's leader or general can."
	var price: int = {"oracle": ORACLE_PRICE, "decree": DECREE_PRICE, "forge": FORGE_PRICE}[how]
	return "" if house.treasury >= price else "It costs %d drachmae." % price

## Your city looks for grounds: from the gods, the council or a forger.
## Returns what happened, in words.
func seek(how: String, id: String, target: String) -> String:
	if seek_problem(how) != "":
		return seek_problem(how)
	var house := _game.household
	var home := _game.family.home
	var for_what := "%s against %s" % [DEEDS[id][0].to_lower(), target_words(target)]
	match how:
		"oracle":
			house._spend(-ORACLE_PRICE, "consulting an oracle")
			var pleased := favour(_game.family)
			var clear := _game.omens.take(home, "oracle")
			if not clear and not Cheats.yes_man and _rng.randf() >= 0.35 + pleased / 200.0:
				if _rng.randf() < 0.5:
					return "The oracle's answer can be read either way."
				_game.omens.omen("weak", "an ill answer at the oracle")
				Events._cheer(home, -2.0)
				return "The oracle's answer is dark. It would excuse you from a war."
			var strength := "strong" if pleased >= 60.0 and _rng.randf() < 0.5 else "weak"
			justify(home, id, target, strength, "the gods")
			return "The oracle gives %s grounds for %s." % [strength, for_what]
		"decree":
			house._spend(-DECREE_PRICE, "carrying a decree")
			if not Cheats.yes_man and _rng.randf() >= 0.3 + house.favour / 150.0:
				return "The council will not vote it."
			var grade := "weak" if house.holds(Offices.HEAD) else "bare"
			justify(home, id, target, grade, "the council")
			return "The council's decree gives %s grounds for %s." % [grade, for_what]
	house._spend(-FORGE_PRICE, "a forger's fee")
	if _rng.randf() < FOUND_OUT and not Cheats.yes_man:
		for who: Variant in actors(home):
			_sheet(who).honour = maxf(_sheet(who).honour - 1.0, 0.0)
		house.favour = maxf(house.favour - 10.0, 0.0)
		_tell(home, "Your forgery is seen through (honour -1).")
		return "The forgery is seen through, and it is remembered."
	justify(home, id, target, "weak", "forged")
	return "A forged letter gives weak grounds for %s." % for_what

# ---------- The gods ----------

## Raises or lowers a god's favour towards someone.
func bless(who: Variant, god: String, amount: float) -> void:
	var favour_held: Dictionary = _sheet(who).favour
	favour_held[god] = clampf(float(favour_held.get(god, 0.0)) + amount, 0.0, 100.0)

## Favour for your house and its head, and half as much for your city.
func bless_house(god: String, amount: float) -> void:
	if _game.family == null:
		return
	bless(_game.family, god, amount)
	bless(_game.family.head, god, amount)
	bless(_game.family.home, god, amount / 2.0)

## Takes a god's favour, or some of every god's if none is named.
func offend(city: Settlement, amount: float) -> void:
	for who: Variant in actors(city):
		var favour_held: Dictionary = _sheet(who).favour
		for god: String in favour_held.keys():
			favour_held[god] = maxf(float(favour_held[god]) - amount, 0.0)

## Why you can't give this to a temple, or "".
func gift_problem(drachmae: int) -> String:
	return "" if _game.household.treasury >= drachmae else "Your house does not have %d drachmae." % drachmae

## A gift from your house to a god's temple.
func give(god: String, drachmae: int) -> void:
	if gift_problem(drachmae) != "":
		return
	_game.household._spend(-drachmae, "a gift to %s" % god)
	bless_house(god, GIFTS[drachmae])
	_game.household.note("Your gift is laid up in the temple of %s (favour +%d)." % [god, int(GIFTS[drachmae])],
		false, "city")

## Why you can't raise a temple to this god in your city, or "".
func temple_problem(god: String) -> String:
	var home := _game.family.home
	if god in home.government.get("temples", []):
		return "Your city has one already."
	return "" if _game.household.treasury >= TEMPLE_PRICE else "It costs %d drachmae." % TEMPLE_PRICE

## Raises a temple to a god in your city at your house's expense.
func build_temple(god: String) -> void:
	if temple_problem(god) != "":
		return
	var home := _game.family.home
	var built: Array = home.government.get("temples", [])
	built.append(god)
	home.government["temples"] = built
	_game.institutions.paid_for(home, "temple", god)
	_game.household._spend(-TEMPLE_PRICE, "a temple to %s" % god)
	bless_house(god, 20.0)
	_game.household.favour = minf(_game.household.favour + 5.0, 100.0)
	_game.household.note("A new temple to %s rises in %s, at your house's charge." % [god, home.title], true, "city")

## The conqueror drags out those who fled to a taken city's sanctuaries and
## holds them to ransom. Returns the drachmae.
func drag_out(city: Settlement, victim: Settlement) -> int:
	var coin := int(victim.population * PLUNDER_PER_HEAD / 2.0)
	city.goods[Goods.MONEY] = city.goods.get(Goods.MONEY, 0.0) + coin
	Purse.note("ransoms", coin)
	offend(city, 10.0)
	deed(city, "suppliants", victim)
	return coin

## The conqueror strips a taken city's temples.
func plunder(city: Settlement, victim: Settlement) -> int:
	var coin := int(victim.population * PLUNDER_PER_HEAD)
	city.goods[Goods.MONEY] = city.goods.get(Goods.MONEY, 0.0) + coin
	Purse.note("temples stripped", coin)
	victim.government.erase("temples")
	offend(city, 15.0)
	deed(city, "sacrilege", victim)
	return coin

# ---------- Land ----------

## A city has taken land: its overreach grows, and a little of it falls on its
## allies. Its vassals bear none.
func took(city: Settlement, amount: float) -> void:
	var blamed := actors(city)
	for who: Variant in blamed:
		_add_overreach(who, amount)
	var allies := Alliances.of(_game, city)
	for entry: Dictionary in _game.leagues.entries_of(city):
		for member in _game.leagues.members(entry):
			if member not in allies:
				allies.append(member)
	for ally: Settlement in allies:
		if ally != city and ally.suzerain != city and ally.overlord != city:
			_add_overreach(ally, amount * ALLY_SHARE)

## What taking a town of this size is worth in overreach.
static func size_of(town: Settlement) -> float:
	return clampf(6.0 + town.population / 10000.0, 6.0, 25.0)

## Adds overreach, up to 100.
func _add_overreach(who: Variant, amount: float) -> void:
	var sheet := _sheet(who)
	sheet.overreach = minf(sheet.overreach + amount, 100.0)

# ---------- Time ----------

## Weekly: overreach fades, old grounds lapse, crimes come to light and a quiet
## year mends a poor name.
func week() -> void:
	var now := _game.clock.week
	for k: String in held:
		var sheet: Dictionary = held[k]
		sheet.overreach = maxf(float(sheet.overreach) - FADE, 0.0)
		if now % 52 == 0 and float(sheet.honour) < START and now - int(sheet.last) >= 52:
			sheet.honour = minf(float(sheet.honour) + GOOD.quiet[1], START)
	grounds = grounds.filter(func(g: Dictionary) -> bool: return int(g.until) > now)
	if _game.family != null and _rng.randf() < CRIME_CHANCE:
		_crime()

## One of the rulers or great men of your city is found out, which gives grounds
## to put him and his house out of office.
func _crime() -> void:
	var home := _game.family.home
	var suspects: Array = home.government.get("rulers", []).map(func(d: Array) -> Person: return Person.from_data(d))
	suspects = suspects.filter(func(p: Person) -> bool:
		return not p.parents.is_empty() and p.parents[0] != _game.family.name)
	if suspects.is_empty():
		return
	var who: Person = suspects[_rng.randi() % suspects.size()]
	var crime: String = CRIMES[_rng.randi() % CRIMES.size()]
	justify(home, "proscribe", "n" + who.name, "strong", "his own crimes")
	justify(home, "proscribe", "n" + who.parents[0], "bare", "his own crimes")
	_tell(home, "%s is found to have been %s. There are grounds to bar him from office." % [who.name, crime])

# ---------- Saving ----------

## Everything to be saved.
func to_data() -> Dictionary:
	return {"held": held, "grounds": grounds, "log": log}

## Restores saved scores.
func from_data(data: Dictionary) -> void:
	held = data.get("held", {})
	grounds = data.get("grounds", [])
	log = data.get("log", [])
