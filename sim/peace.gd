class_name Peace
extends RefCounted
## How wars end: who is ahead between two towns, truces, peace treaties made up
## of clauses, and captives held for ransom. The state lives in War:
## scores and truces are keyed "a|b" by town number, lowest first.

## Weeks a truce holds.
const TRUCE_WEEKS := 104
## Share of the payer's coin that changes hands as tribute.
const TRIBUTE := 0.1
## How far ahead you must be before an enemy sues for peace.
const SUES_AT := 2.0
## Chance a fallen leader on the beaten side is taken alive instead.
const CAPTURE_CHANCE := 0.6
## Days before an unransomed captive is let go.
const HELD_DAYS := 728.0
## Weeks a long truce holds.
const LONG_TRUCE_WEEKS := 260
## Years that reparations are paid for.
const REPARATION_YEARS := 3
## Share of their grain handed over.
const GRAIN := 0.25
## How far ahead you must be to ask a town to become your vassal.
const VASSAL_AT := 3.0

## The clauses a treaty can hold: key -> [words, what it does to the chance of a yes].
const CLAUSES := {
	"they_pay": ["They pay tribute", -0.3],
	"reparations_they": ["They pay reparations each year", -0.25],
	"grain": ["They hand over grain", -0.2],
	"they_withdraw": ["They free the places they occupy", -0.2],
	"release": ["They release their vassals", -0.3],
	"vassal_them": ["They become your vassal", -0.5],
	"we_pay": ["You pay them to stop", 0.35],
	"reparations_us": ["You pay reparations each year", 0.3],
	"we_withdraw": ["You free the places you occupy", 0.2],
	"vassal_us": ["You become their vassal", 0.65],
	"captives": ["Both sides free their prisoners", 0.03],
	"long_truce": ["The truce lasts five years", 0.05],
	"alliance": ["The two cities become allies", -0.15],
}
## Clauses that cannot both be asked.
const CLASH := [["they_pay", "we_pay"], ["reparations_they", "reparations_us"], ["vassal_them", "vassal_us"],
	["vassal_us", "release"]]

## The key for a pair of towns.
static func key(a: int, b: int) -> String:
	return "%d|%d" % [mini(a, b), maxi(a, b)]

## How far town "a" is ahead of town "b"; negative if behind.
static func score(war: War, a: int, b: int) -> float:
	var value: float = war.scores.get(key(a, b), 0.0)
	return value if a < b else -value

## Notes that "winner" got the better of "loser".
static func record(war: War, winner: int, loser: int, weight: float) -> void:
	if winner == loser:
		return
	var k := key(winner, loser)
	war.scores[k] = war.scores.get(k, 0.0) + (weight if winner < loser else -weight)

## Whether a truce holds between two towns.
static func truce(war: War, a: int, b: int) -> bool:
	return war.truces.get(key(a, b), 0.0) > war._game.clock.day()

## Whether two towns are fighting, or have been and not made peace.
static func at_war(war: War, a: int, b: int) -> bool:
	if truce(war, a, b):
		return false
	return war._game.leagues.hostile(war.town(a), war.town(b)) or war.scores.has(key(a, b)) or war.armies.any(func(army: Dictionary) -> bool:
		return (int(army.home) == a and int(army.target) == b) or (int(army.home) == b and int(army.target) == a))

## Ends the fighting between two towns for a while.
static func make(war: War, a: int, b: int, day: float, weeks := TRUCE_WEEKS) -> void:
	war.truces[key(a, b)] = day + weeks * 7.0
	war.scores.erase(key(a, b))
	war._game.leagues.end_between(war.town(a), war.town(b))
	for pair: Array in [[a, b], [b, a]]:
		var town := war.town(pair[0])
		if int(town.government.get("grudge", -1)) == pair[1]:
			town.government.erase("grudge")
		var aim: Dictionary = town.government.get("aim", {})
		if int(aim.get("target", -1)) == pair[1]:
			town.government.erase("aim")
		for army: Dictionary in war.armies.duplicate():
			if int(army.home) == pair[0] and int(army.target) == pair[1] and army.phase not in ["return", "battle"]:
				war.recall(army, day)

## The coin that would change hands: "from" pays.
static func tribute(war: War, from: int) -> int:
	return int(war.town(from).goods.get(Goods.MONEY, 0.0) * TRIBUTE)

## The number of your city.
static func _here(war: War) -> int:
	return war._game.settlements.find(war._game.family.home)

## The places a town holds by force.
static func _held_by(war: War, holder: Settlement) -> Array[Settlement]:
	var found: Array[Settlement] = []
	for s: Settlement in war._game.settlements:
		if s.holder == holder and not s.gone:
			found.append(s)
	return found

## The prisoners either side holds from the other.
static func _between(war: War, a: int, b: int) -> Array:
	return war.captives.filter(func(c: Dictionary) -> bool:
		return (int(c.holder) == a and int(c.home) == b) or (int(c.holder) == b and int(c.home) == a))

## Why a clause can't be part of a treaty with town "to", or "".
static func clause_problem(war: War, to: int, clause: String) -> String:
	var here := _here(war)
	var home := war.town(here)
	var them := war.town(to)
	var lead := score(war, here, to)
	var diplomacy := war._game.diplomacy
	match clause:
		"they_pay", "reparations_they":
			if tribute(war, to) < 1:
				return "They have no coin to give."
		"we_pay", "reparations_us":
			if tribute(war, here) < 1:
				return "Your city has no coin to give."
		"vassal_them":
			if them.suzerain == home:
				return "They are your vassal already."
			if home.overlord != null or home.suzerain != null:
				return "Your city answers to another, and can take no vassals."
			if them.overlord != null:
				return "They are part of a greater city's lands."
			if lead < VASSAL_AT:
				return "You are not far enough ahead to ask it."
		"vassal_us":
			if home.overlord != null or home.suzerain != null:
				return "Your city already answers to another."
			if them.overlord != null or them.suzerain != null:
				return "They answer to another themselves."
		"release":
			if diplomacy.vassals_of(them).filter(func(v: Settlement) -> bool: return v != home).is_empty():
				return "They have no vassals."
		"they_withdraw":
			if _held_by(war, them).is_empty():
				return "They occupy nothing."
		"we_withdraw":
			if _held_by(war, home).is_empty():
				return "You occupy nothing."
		"captives":
			if _between(war, here, to).is_empty():
				return "There are no prisoners on either side."
		"alliance":
			if Alliances.allied(war._game, home, them):
				return "You are allies already."
			if Alliances.of(war._game, home).size() >= Alliances.MOST \
					or Alliances.of(war._game, them).size() >= Alliances.MOST:
				return "One of you has as many allies as it can keep."
	return ""

## A clause in words, with what it comes to.
static func clause_words(war: War, to: int, clause: String) -> String:
	var words: String = CLAUSES[clause][0]
	match clause:
		"they_pay":
			words += " (%d drachmae)" % tribute(war, to)
		"we_pay":
			words += " (%d drachmae)" % tribute(war, _here(war))
		"reparations_they":
			words += " (%d for %d years)" % [tribute(war, to), REPARATION_YEARS]
		"reparations_us":
			words += " (%d for %d years)" % [tribute(war, _here(war)), REPARATION_YEARS]
		"grain":
			words += " (%d tonnes)" % roundi(war.town(to).food * GRAIN)
	return words

## Turns terms into a list of clauses; "even" is a peace with none.
static func _clauses(terms: Variant) -> Array:
	if terms is Array:
		return terms
	return [] if terms == "even" else [terms]

## The chance town "to" accepts peace from your city on these terms: a list of
## clauses, or a single one, or "even".
static func chance(war: War, to: int, terms: Variant) -> float:
	if Cheats.yes_man:
		return 1.0
	var home := _here(war)
	var lead := score(war, home, to)
	var might := float(war.available(war.town(home))) / maxf(war.available(war.town(to)), 1.0)
	var found := 0.45 + lead * 0.1 + clampf(might - 1.0, -0.5, 1.0) * 0.2
	for clause: String in _clauses(terms):
		var weight: float = CLAUSES[clause][1]
		if clause == "long_truce" and lead <= 0.0:
			weight = -weight  # the stronger side would rather not be tied so long
		if clause == "alliance":
			weight += war._game.opinions.of(war.town(to), war.town(home)) / 400.0
		found += weight
	return clampf(found, 0.02, 0.95)

## Sends envoys; the answer takes the ride there and back. Returns the days.
static func offer(war: War, to: int, terms: Variant, day: float) -> float:
	var home := war._game.family.home
	var days := Household._km(Vector2(home.pos), Vector2(war.town(to).pos)) * Config.ROAD_DETOUR \
		/ Config.RIDER_KM_PER_DAY * 2.0
	war.talks = war.talks.filter(func(t: Dictionary) -> bool: return int(t.to) != to)
	war.talks.append({"to": to, "terms": terms, "due": day + days})
	return days

## What an enemy who is losing is ready to give.
static func their_offer(war: War, from: int) -> Array:
	var lead := score(war, _here(war), from)
	var found := []
	var more := ["they_pay", "captives"]
	if lead >= VASSAL_AT:
		more.append_array(["they_withdraw", "grain"])
	if lead >= 4.0:
		more.append("reparations_they")
	if lead >= 5.0:
		more.append("vassal_them")
	for clause: String in more:
		if clause_problem(war, from, clause) == "":
			found.append(clause)
	return found

## Carries out a treaty between your city and town "to", and ends the war.
## Returns what was done, in words.
static func settle(war: War, to: int, terms: Variant, day: float) -> PackedStringArray:
	var here := _here(war)
	var home := war.town(here)
	var them := war.town(to)
	var clauses := _clauses(terms).filter(func(c: String) -> bool: return clause_problem(war, to, c) == "")
	var done := PackedStringArray()
	for clause: String in clauses:
		done.append(clause_words(war, to, clause))
		match clause:
			"they_pay":
				_pay(war, to, here, tribute(war, to))
			"we_pay":
				_pay(war, here, to, tribute(war, here))
			"reparations_they":
				war.reparations.append({"from": to, "to": here, "coin": tribute(war, to),
					"left": REPARATION_YEARS, "due": day + 364.0})
			"reparations_us":
				war.reparations.append({"from": here, "to": to, "coin": tribute(war, here),
					"left": REPARATION_YEARS, "due": day + 364.0})
			"grain":
				var sent := them.food * GRAIN
				them.food -= sent
				home.food += sent
			"they_withdraw":
				for s in _held_by(war, them):
					_free(s)
			"we_withdraw":
				for s in _held_by(war, home):
					_free(s)
			"release":
				for s in war._game.diplomacy.vassals_of(them):
					if s != home:
						s.suzerain = null
						s.faction = false
						s.free_after = war._game.clock.week + Config.REVOLT_PEACE_WEEKS
			"vassal_them":
				_bend(war, them, home)
			"vassal_us":
				_bend(war, home, them)
			"captives":
				for held: Dictionary in _between(war, here, to):
					war.captives.erase(held)
			"alliance":
				Alliances.join(war._game, home, them)
	make(war, here, to, day, LONG_TRUCE_WEEKS if "long_truce" in clauses else TRUCE_WEEKS)
	return done

## An occupied place goes back to running itself.
static func _free(s: Settlement) -> void:
	s.holder = null
	s.parent = null
	s.status = Settlement.Status.CITY_STATE if s.type >= Config.CITY_STATE_TYPE else Settlement.Status.INDEPENDENT

## One town becomes another's vassal by treaty. It can keep none of its own.
static func _bend(war: War, small: Settlement, big: Settlement) -> void:
	Conquest.throw_off(big, small)
	if small.suzerain != big:
		war._game.repute.took(big, Repute.size_of(small))
	for s: Settlement in war._game.settlements:
		if s.suzerain == small or (s == big and big.suzerain != null):
			s.suzerain = null
			s.faction = false
	small.suzerain = big
	small.faction = false
	small.vassal_since = war._game.clock.week
	Diplomacy.forced_under(small, war._game.settlements.find(big), war._game.clock.week)
	small.loyalty = 30.0

## Takes the yearly payments that have fallen due. A new war ends them.
static func _reparations(war: War, day: float) -> void:
	for owed: Dictionary in war.reparations.duplicate():
		var from := int(owed.from)
		var to := int(owed.to)
		if war.town(from).gone or war.town(to).gone or at_war(war, from, to):
			war.reparations.erase(owed)
			continue
		if day < owed.due:
			continue
		_pay(war, from, to, int(owed.coin))
		owed.left = int(owed.left) - 1
		owed.due = float(owed.due) + 364.0
		war.news.emit("%s pays %s %d drachmae in reparations." % [war.town(from).title, war.town(to).title, int(owed.coin)],
			false)
		if int(owed.left) <= 0:
			war.reparations.erase(owed)

## Moves tribute between two towns' treasuries.
static func _pay(war: War, from: int, to: int, coin: int) -> void:
	var payer := war.town(from)
	var paid := minf(coin, payer.goods.get(Goods.MONEY, 0.0))
	payer.goods[Goods.MONEY] = payer.goods.get(Goods.MONEY, 0.0) - paid
	var taker := war.town(to)
	taker.goods[Goods.MONEY] = taker.goods.get(Goods.MONEY, 0.0) + paid

## An enemy's offer for peace has been taken up.
static func accept(war: War, from: int, day: float, terms: Array = []) -> void:
	if terms.is_empty():
		terms = their_offer(war, from)
	var done := settle(war, from, terms, day)
	war.news.emit("Peace is made with %s. %s." % [war.town(from).title, "; ".join(done)], true)

## Answers envoys, lets old captives go and, once a week, lets the losing side
## ask you for peace.
static func advance(war: War, day: float) -> void:
	var game := war._game
	if game.family == null:
		return
	var home := game.settlements.find(game.family.home)
	for talk: Dictionary in war.talks.duplicate():
		if day < talk.due:
			continue
		war.talks.erase(talk)
		var to := int(talk.to)
		if war.town(to).gone:
			continue
		if war._rng.randf() >= chance(war, to, talk.terms):
			war.news.emit("%s turns your envoys away: the war goes on." % war.town(to).title, true)
			continue
		var done := settle(war, to, talk.terms, day)
		war.news.emit("Peace is made with %s%s." % [war.town(to).title,
			"" if done.is_empty() else ": " + "; ".join(done)], true)
	_reparations(war, day)
	war.captives = war.captives.filter(func(c: Dictionary) -> bool: return c.until > day)
	if int(day) % 7 != 0 or int(day) == war.sued_day:
		return
	war.sued_day = int(day)
	for k: String in war.scores.keys():
		var pair := k.split("|")
		if int(pair[0]) != home and int(pair[1]) != home:
			continue
		var other := int(pair[1]) if int(pair[0]) == home else int(pair[0])
		if score(war, home, other) >= SUES_AT and not war.town(other).gone and game.household.commands_city() \
				and war._rng.randf() < 0.15:
			war.peace_offered.emit(other, tribute(war, other))

# ---------- Captives ----------

## Whether someone is held prisoner.
static func captive(war: War, name: String) -> bool:
	return war.captives.any(func(c: Dictionary) -> bool: return c.name == name)

## A leader is taken alive by the town "holder". "home" is whom they led for.
static func take(war: War, name: String, holder: int, home: int) -> Dictionary:
	var game := war._game
	var day := game.clock.day()
	var here := game.settlements.find(game.family.home) if game.family != null else -1
	var ours := game.family != null and game.family.members().any(func(p: Person) -> bool: return p.name == name)
	var found := {"name": name, "holder": holder, "home": home, "ours": ours, "taken_by_us": holder == here,
		"price": war._rng.randi_range(10, 30) * 10, "until": day + HELD_DAYS}
	war.captives.append(found)
	if found.ours or found.taken_by_us:
		war.captured.emit(found)
	return found

## Buys back one of your own. False if you can't pay.
static func pay_ransom(war: War, name: String, stops := true) -> bool:
	var house := war._game.household
	for c: Dictionary in war.captives:
		if c.name == name and c.ours and house.treasury >= int(c.price):
			house._spend(-int(c.price), "ransom for %s" % name)
			war.captives.erase(c)
			if stops:
				war.news.emit("%s is ransomed and comes home." % name, true)
			else:
				war.mentioned.emit("%s is ransomed and comes home." % name)
			return true
	return false

## Lets a prisoner of yours go: for their price, or freely to earn goodwill.
static func release(war: War, name: String, for_ransom: bool) -> void:
	for c: Dictionary in war.captives:
		if c.name != name or not c.taken_by_us:
			continue
		war.captives.erase(c)
		var theirs := war.town(c.home)
		if not for_ransom and war._game.family != null:
			war._game.repute.good(war._game.family.home, "release")
		if for_ransom:
			war._game.household._spend(int(c.price), "ransom paid for %s" % name)
			war.news.emit("%s of %s is ransomed for %d drachmae." % [name, theirs.title, int(c.price)], true)
		else:
			if theirs.government.has("regard"):
				theirs.government.regard = minf(theirs.government.regard + 25.0, 100.0)
			war.news.emit("%s of %s is sent home unharmed." % [name, theirs.title], true)
		return
