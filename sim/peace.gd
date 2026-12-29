class_name Peace
extends RefCounted
## How wars end: who is ahead between two towns, truces, offers of peace with or
## without tribute, and captives held for ransom. The state lives in War:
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
	return war.scores.has(key(a, b)) or war.armies.any(func(army: Dictionary) -> bool:
		return (int(army.home) == a and int(army.target) == b) or (int(army.home) == b and int(army.target) == a))

## Ends the fighting between two towns for a while.
static func make(war: War, a: int, b: int, day: float) -> void:
	war.truces[key(a, b)] = day + TRUCE_WEEKS * 7.0
	war.scores.erase(key(a, b))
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

## The chance town "to" accepts peace from your city on these terms: "even",
## "they_pay" or "we_pay".
static func chance(war: War, to: int, terms: String) -> float:
	if Cheats.yes_man:
		return 1.0
	var home := war._game.settlements.find(war._game.family.home)
	var might := float(war.available(war.town(home))) / maxf(war.available(war.town(to)), 1.0)
	var found := 0.45 + score(war, home, to) * 0.1 + clampf(might - 1.0, -0.5, 1.0) * 0.2
	found += {"even": 0.0, "they_pay": -0.3, "we_pay": 0.35}[terms]
	return clampf(found, 0.05, 0.95)

## Sends envoys; the answer takes the ride there and back. Returns the days.
static func offer(war: War, to: int, terms: String, day: float) -> float:
	var home := war._game.family.home
	var days := Household._km(Vector2(home.pos), Vector2(war.town(to).pos)) * Config.ROAD_DETOUR \
		/ Config.RIDER_KM_PER_DAY * 2.0
	war.talks = war.talks.filter(func(t: Dictionary) -> bool: return int(t.to) != to)
	war.talks.append({"to": to, "terms": terms, "due": day + days})
	return days

## Moves tribute between two towns' treasuries.
static func _pay(war: War, from: int, to: int, coin: int) -> void:
	var payer := war.town(from)
	var paid := minf(coin, payer.goods.get(Goods.MONEY, 0.0))
	payer.goods[Goods.MONEY] = payer.goods.get(Goods.MONEY, 0.0) - paid
	var taker := war.town(to)
	taker.goods[Goods.MONEY] = taker.goods.get(Goods.MONEY, 0.0) + paid

## An enemy's offer of tribute for peace has been taken up.
static func accept(war: War, from: int, coin: int, day: float) -> void:
	var home := war._game.settlements.find(war._game.family.home)
	_pay(war, from, home, coin)
	make(war, home, from, day)
	war.news.emit("Peace is made with %s, which pays %d drachmae into the city treasury." % [war.town(from).title, coin], true)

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
		var coin := 0
		if talk.terms == "they_pay":
			coin = tribute(war, to)
			_pay(war, to, home, coin)
		elif talk.terms == "we_pay":
			coin = tribute(war, home)
			_pay(war, home, to, coin)
		make(war, home, to, day)
		war.news.emit("Peace is made with %s%s." % [war.town(to).title,
			"" if coin == 0 else ", with %d drachmae paid in tribute" % coin], true)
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
static func pay_ransom(war: War, name: String) -> bool:
	var house := war._game.household
	for c: Dictionary in war.captives:
		if c.name == name and c.ours and house.treasury >= int(c.price):
			house._spend(-int(c.price), "ransom for %s" % name)
			war.captives.erase(c)
			war.news.emit("%s is ransomed and comes home." % name, true)
			return true
	return false

## Lets a prisoner of yours go: for their price, or freely to earn goodwill.
static func release(war: War, name: String, for_ransom: bool) -> void:
	for c: Dictionary in war.captives:
		if c.name != name or not c.taken_by_us:
			continue
		war.captives.erase(c)
		var theirs := war.town(c.home)
		if for_ransom:
			war._game.household._spend(int(c.price), "ransom paid for %s" % name)
			war.news.emit("%s of %s is ransomed for %d drachmae." % [name, theirs.title, int(c.price)], true)
		else:
			if theirs.government.has("regard"):
				theirs.government.regard = minf(theirs.government.regard + 25.0, 100.0)
			war.news.emit("%s of %s is sent home unharmed." % [name, theirs.title], true)
		return
