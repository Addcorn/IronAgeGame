class_name Terms
extends RefCounted
## The price of lifting a siege. The besieger (the "taker") asks, the city (the
## "giver") may offer something else, and any number of things can be agreed at
## once. A deal is a list of {k: clause, pick: choice}. Every weight and figure
## here is the game's own.

## clause -> [words, what it is worth: a city gives up more the worse its plight]
const CLAUSES := {
	"end_war": ["The whole war ends", 4.0],
	"prisoners": ["Both sides free their prisoners", 1.0],
	"grain": ["A quarter of the city's grain is handed over", 3.0],
	"money_some": ["A quarter of the city's coin is paid", 3.0],
	"industry": ["An industry is pulled down", 3.0],
	"goods": ["Two fifths of the city's stores are handed over", 4.0],
	"hostages": ["Hostages are given", 4.0],
	"money_most": ["Three fifths of the city's coin is paid", 6.0],
	"harbour": ["The harbour works are pulled down", 6.0],
	"tribute_5": ["Tribute is paid each year for five years", 6.0],
	"release": ["A town under the city is set free", 6.0],
	"alliance": ["The city becomes the besieger's ally", 7.0],
	"fleet": ["The fleet is broken up, and none built for ten years", 8.0],
	"cede": ["A town under the city passes to the besieger", 8.0],
	"tribute_10": ["Tribute is paid each year for ten years", 9.0],
	"rulers": ["The city's rulers are replaced", 9.0],
	"walls": ["The walls come down, and stay down for ten years", 10.0],
	"occupy_war": ["The city is held until the war ends", 12.0],
	"vassal": ["The city becomes a vassal", 14.0],
	"occupy_ever": ["The city is held for good", 22.0],
	"leave_war": ["The city leaves the war", 7.0],
	"leave_league": ["The city quits its league", 9.0],
	"defect_vassal": ["The city breaks from its lord and becomes the besieger's vassal", 10.0],
	"defect_free": ["The city breaks from its lord and joins the besieger as a free city", 8.0],
	"alliances": ["An alliance is broken", 4.0],
	"bar": ["A house or a person is barred from office", 5.0],
	"law": ["A law is changed and may not be changed back", 4.0],
	"cede_region": ["Every town the city holds in a region passes to the besieger", 14.0],
	"enslave": ["The city is enslaved and made a serf town", 30.0],
	"destroy": ["The city is razed and its people scattered to the winds", 40.0],
}
## Clauses of which only one can be agreed.
const ONE_OF := [["money_some", "money_most"], ["tribute_5", "tribute_10"], ["vassal", "occupy_war", "occupy_ever"],
	["alliance", "occupy_ever"], ["defect_vassal", "defect_free", "vassal", "occupy_war", "occupy_ever", "enslave"],
	["enslave", "alliance"], ["cede", "cede_region"]]
const NO_BUILD_WEEKS := 520  ## how long walls or ships are forbidden
const ASK_AGAIN := 7.0       ## days before envoys will be heard again
const LOYAL_DEFECTION := 18.0  ## what it costs a loyal vassal to turn its coat
const WILLING := 3.0         ## and a disloyal one

## The towns under a city that a treaty can take from it.
static func under(war: War, giver: Settlement) -> Array:
	return war._game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and s != giver and s.type >= Config.VILLAGE_TYPE \
			and (s.suzerain == giver or s.holder == giver or s.deme_of == giver))

## What can be chosen within a clause: [[words, value]], or [] if it has no choice.
static func picks(war: War, giver: Settlement, clause: String) -> Array:
	match clause:
		"release", "cede":
			return under(war, giver).map(func(s: Settlement) -> Array: return [s.title, war._index(s)])
		"defect_vassal", "defect_free":
			return [["Rulers: its own people", "own"], ["Rulers: sent by the victor", "theirs"]]
		"alliances":
			var found: Array = [["Every alliance", -1]]
			for friend in Alliances.of(war._game, giver):
				found.append(["With " + friend.title, war._index(friend)])
			return found
		"bar":
			return _bar_subjects(war, giver)
		"law":
			return Laws.changes(war._game, giver)
		"cede_region":
			var lands := war._game.territories
			var regions := {}  # region -> towns of the city's there
			for s: Settlement in under(war, giver):
				var r := lands.region_of(s)
				if r >= 0:
					regions[r] = regions.get(r, 0) + 1
			return regions.keys().map(func(r: int) -> Array:
				return ["%s (%d towns)" % [lands.regions[r].name, regions[r]], r])
		"industry":
			return giver.buildings.keys().filter(func(n: String) -> bool: return giver.buildings[n] > 0).map(
				func(n: String) -> Array: return ["%s (%d)" % [n, giver.buildings[n]], n])
	return []

## Who could be shut out of office: [[words, {name, house}]].
static func _bar_subjects(war: War, giver: Settlement) -> Array:
	var game := war._game
	var found: Array = []
	var houses: Array = []
	var people: Array = []
	if game.family != null and giver == game.family.home:
		found.append(["Your house, the " + game.family.name, {"name": game.family.name, "house": true}])
		houses.append(game.family.name)
		for p: Person in game.family.members():
			people.append(p.name)
	for data: Array in giver.government.get("rulers", []):
		var ruler := Person.from_data(data)
		if not ruler.parents.is_empty() and ruler.parents[0] not in houses:
			houses.append(ruler.parents[0])
			found.append(["The house of " + ruler.parents[0], {"name": ruler.parents[0], "house": true}])
		if ruler.name not in people:
			people.append(ruler.name)
	for name: String in people:
		found.append([name, {"name": name, "house": false}])
	return found

## The posts someone can be barred from: [[words, office or ""]].
static func posts(giver: Settlement) -> Array:
	var found: Array = [["from every office", ""]]
	for office: String in Offices.open_in(giver):
		found.append(["from " + Offices.title(office, giver, false), office])
	return found

## Whether a member of a house may not hold this office in a city.
static func barred(city: Settlement, person: String, house: String, office: String) -> bool:
	for ban: Dictionary in city.government.get("barred", []):
		if ban.post != "" and ban.post != office:
			continue
		if ban.name == (house if ban.house else person):
			return true
	return false

## Why a clause can't be part of this deal, or "".
static func problem(war: War, taker: Settlement, giver: Settlement, clause: String) -> String:
	var game := war._game
	match clause:
		"end_war":
			if leading_war(war, taker, giver).is_empty():
				return "Only the two leaders of a war can end it."
		"prisoners":
			if Peace._between(war, war._index(taker), war._index(giver)).is_empty():
				return "There are no prisoners."
		"money_some", "money_most":
			if giver.goods.get(Goods.MONEY, 0.0) < 20.0:
				return "The city has no coin."
		"release", "cede":
			if under(war, giver).is_empty():
				return "No town answers to the city."
		"industry":
			if picks(war, giver, clause).is_empty():
				return "It has no industry."
		"harbour":
			if not giver.harbour:
				return "It has no harbour."
		"fleet":
			if SeaWar.ships(game, giver.title) <= 0:
				return "It has no ships."
		"walls":
			if giver.walled.is_empty():
				return "It has no walls."
		"alliance":
			if Alliances.allied(game, taker, giver):
				return "They are allies already."
		"leave_war":
			return Secession.war_problem(game, giver)
		"leave_league":
			if Secession.leagues_to_leave(game, giver).is_empty():
				return "It is in no league it could leave."
		"defect_vassal", "defect_free":
			if giver.suzerain == null or giver.suzerain == taker or giver.deme_of != null \
					or not Secession.free_agent(taker):
				return "Only a vassal of another can break free."
		"alliances":
			if Alliances.of(game, giver).is_empty():
				return "It has no alliances."
		"bar":
			if picks(war, giver, clause).is_empty():
				return "There is no one to bar."
		"law":
			if picks(war, giver, clause).is_empty():
				return "There is no law to change."
		"cede_region":
			if picks(war, giver, clause).is_empty():
				return "It holds no towns elsewhere."
		"enslave":
			if giver.class_system in [ClassSystems.SERF, ClassSystems.BOUND]:
				return "It is a serf town already."
		"destroy":
			if game.family != null and giver == game.family.home:
				return "Your house's own city can't be razed."
		"vassal":
			if giver.suzerain != null:
				return "A vassal must first break from its lord."
			if giver.suzerain == taker or giver.overlord != null or taker.overlord != null or taker.suzerain != null:
				return "That tie can't be made."
		"occupy_war":
			if game.leagues.enemies(taker).all(func(s: Settlement) -> bool: return s == game.leagues.nation(giver)):
				return "There is no wider war for it to last."
	return ""

## The war these two lead against each other, or {}.
static func leading_war(war: War, a: Settlement, b: Settlement) -> Dictionary:
	var leagues := war._game.leagues
	var x := war._index(leagues.nation(a))
	var y := war._index(leagues.nation(b))
	for found: Dictionary in leagues.wars:
		var heads := [int(found.attackers[0]), int(found.defenders[0])]
		if x != y and x in heads and y in heads:
			return found
	return {}

## A clause in words, with what it comes to.
static func words(war: War, giver: Settlement, term: Dictionary) -> String:
	var text: String = CLAUSES[term.k][0]
	match term.k:
		"money_some", "money_most":
			text += " (%d drachmae)" % _coin(giver, term.k)
		"grain":
			text += " (%d tonnes)" % roundi(giver.food * 0.25)
		"tribute_5", "tribute_10":
			text += " (%d drachmae a year)" % yearly(giver)
		"release", "cede":
			text += " (%s)" % war.town(term.pick).title
		"defect_vassal", "defect_free":
			text += " (new rulers %s)" % ("from its own people" if term.pick == "own" else "sent by the besieger")
		"alliances":
			text = "Every alliance is broken" if int(term.pick) < 0 \
				else "The alliance with %s is broken" % war.town(term.pick).title
		"bar":
			var who: String = "The house of " + term.pick.name if term.pick.house else term.pick.name
			var where: String = posts(giver).filter(func(p: Array) -> bool: return p[1] == term.get("post", ""))[0][0]
			text = "%s is barred %s for ten years" % [who, where]
		"law":
			text = "By treaty: " + Laws.words(war._game, term.pick)
		"cede_region":
			text += " (%s)" % war._game.territories.regions[int(term.pick)].name
		"industry":
			text += " (%s)" % str(term.pick).to_lower()
	return text

## The coin a money clause takes.
static func _coin(giver: Settlement, clause: String) -> int:
	return int(giver.goods.get(Goods.MONEY, 0.0) * (0.25 if clause == "money_some" else 0.6))

## A year's tribute from a city.
static func yearly(giver: Settlement) -> int:
	return maxi(giver.population / 200, 20)

## What one term costs. The same for everyone for now; later it can depend on
## the city and the war.
static func price(term: Dictionary) -> int:
	return int(CLAUSES[term.k][1])

## Why this term can't be added to a list that already holds "deal", or "".
static func add_problem(war: War, _giver: Settlement, deal: Array, term: Dictionary) -> String:
	for other: Dictionary in deal:
		if clash(term.k, other.k):
			return "It can't stand beside: %s." % CLAUSES[other.k][0].to_lower()
		var same: bool = other.k == term.k
		match term.k:
			"industry", "release", "cede_region":
				if same and str(other.pick) == str(term.pick):
					return "That is on the list."
			"alliances":
				if same and (int(other.pick) < 0 or int(term.pick) < 0 or int(other.pick) == int(term.pick)):
					return "That is on the list."
			"bar":
				if same and other.pick.name == term.pick.name \
						and (other.post == "" or term.post == "" or other.post == term.post):
					return "That ban is on the list."
			"law":
				if same and str(other.pick).rsplit(":", true, 1)[0] == str(term.pick).rsplit(":", true, 1)[0]:
					return "That law is already being changed."
			"cede":
				pass
			_:
				if same:
					return "That is on the list."
		# One town can only go one way.
		if term.k in ["release", "cede"] and other.k in ["release", "cede"] and int(term.pick) == int(other.pick):
			return "That town is on the list."
		for pair: Array in [[term, other], [other, term]]:
			if pair[0].k == "release" and pair[1].k == "cede_region" \
					and war._game.territories.region_of(war.town(pair[0].pick)) == int(pair[1].pick):
				return "That town lies in a region on the list."
	return ""

## What a deal is worth.
static func weight(deal: Array) -> float:
	var total := 0.0
	for term: Dictionary in deal:
		total += CLAUSES[term.k][1]
	return total

## How badly the city needs this siege to end, 0 to 1.
static func plight(war: War, army: Dictionary, day: float) -> float:
	var city := war.town(army.target)
	var fed := Siege.sea_fed(war, city)
	var hunger := 0.0 if fed else clampf(1.0 - Siege.weeks_left(war, army) / 20.0, 0.0, 1.0) * 0.4 \
		+ clampf(int(army.get("starved", 0)) / float(Siege.STARVE_WEEKS), 0.0, 1.0) * 0.4
	var press := clampf(Siege.ratio(war, army) / Siege.ring_ratio(city) - 1.0, 0.0, 1.0) * 0.15
	var found := 0.1 + hunger + press + float(city.government.get("breach", 0.0)) * 0.2
	if not Siege.relief(war, city, day).is_empty():
		found -= 0.15
	if fed:
		found -= 0.1
	return clampf(found, 0.0, 1.0)

## The most the city will give up.
static func budget(war: War, army: Dictionary, day: float) -> float:
	return 3.0 + 30.0 * plight(war, army, day)

## The least the besieger will take.
static func floor_price(war: War, army: Dictionary, day: float) -> float:
	return budget(war, army, day) * 0.6

## Chance the city agrees to give this.
static func giver_chance(war: War, army: Dictionary, deal: Array, day: float) -> float:
	if Cheats.yes_man:
		return 1.0
	var most := budget(war, army, day)
	return clampf(0.5 + (most - cost(war.town(army.target), deal)) / maxf(most, 4.0) * 1.2, 0.02, 0.97)

## What a deal costs the city. A disloyal vassal is glad of the chance to turn;
## a loyal one hates it.
static func cost(giver: Settlement, deal: Array) -> float:
	var total := weight(deal)
	for term: Dictionary in deal:
		if term.k.begins_with("defect"):
			total += (WILLING if Secession.disloyal(giver) else LOYAL_DEFECTION) - CLAUSES[term.k][1]
	return total

## Chance the besieger agrees to take this.
static func taker_chance(war: War, army: Dictionary, deal: Array, day: float) -> float:
	if Cheats.yes_man:
		return 1.0
	if deal.is_empty():
		return 0.0
	var least := floor_price(war, army, day)
	return clampf(0.5 + (weight(deal) - least) / maxf(least, 4.0) * 1.2, 0.02, 0.97)

## Whether two clauses can't both stand.
static func clash(a: String, b: String) -> bool:
	if a != b and "destroy" in [a, b]:
		return true  # nothing is left to agree
	return a != b and ONE_OF.any(func(group: Array) -> bool: return a in group and b in group)

## A clause with the first of its choices.
static func first(war: War, giver: Settlement, clause: String) -> Dictionary:
	var choice := picks(war, giver, clause)
	var term := {"k": clause, "pick": null if choice.is_empty() else choice[0][1]}
	if clause == "bar":
		term.post = ""
	return term

## Builds a deal from clauses in a given order until it is worth enough.
static func _fill(war: War, army: Dictionary, order: Array, enough: float, most: float) -> Array:
	var taker := war.town(army.home)
	var giver := war.town(army.target)
	var deal: Array = []
	for clause: String in order:
		if weight(deal) >= enough:
			break
		if weight(deal) + CLAUSES[clause][1] > most or problem(war, taker, giver, clause) != "" \
				or deal.any(func(t: Dictionary) -> bool: return clash(t.k, clause)):
			continue
		deal.append(first(war, giver, clause))
	return deal

## What a computer besieger asks: a little more than the city will bear.
static func demand(war: War, army: Dictionary, day: float) -> Array:
	var most := budget(war, army, day)
	var order := ["occupy_ever", "vassal", "defect_vassal", "walls", "cede_region", "fleet", "leave_league",
		"tribute_10", "leave_war", "money_most", "tribute_5", "bar", "hostages", "alliances", "law", "grain",
		"money_some", "goods", "industry", "prisoners"]
	var rulers := Opinions.rulers(war.town(army.home))
	if not rulers.is_empty() and rulers[0].has_trait("Cruel"):
		order = ["destroy", "enslave"] + order
	var deal := _fill(war, army, order, most * 1.25, most * 1.4)
	return deal if not deal.is_empty() else [{"k": "money_some", "pick": null}]

## What a computer city offers instead: the cheapest deal the besieger might take.
static func counter(war: War, army: Dictionary, day: float) -> Array:
	var order: Array = CLAUSES.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return CLAUSES[a][1] < CLAUSES[b][1])
	for never: String in ["end_war", "enslave", "destroy"]:
		order.erase(never)
	if not Secession.disloyal(war.town(army.target)):
		order.erase("defect_vassal")
		order.erase("defect_free")
	return _fill(war, army, order, floor_price(war, army, day), budget(war, army, day))

## Carries out an agreed deal, lifts the siege and makes a truce. Returns what
## was done, in words.
static func apply(war: War, army: Dictionary, deal: Array, day: float) -> PackedStringArray:
	var game := war._game
	var taker := war.town(army.home)
	var giver := war.town(army.target)
	var t := war._index(taker)
	var g := war._index(giver)
	var done := PackedStringArray()
	var general := {}  # the war to be ended, if that was agreed
	var razed := false
	for term: Dictionary in deal:
		if problem(war, taker, giver, term.k) != "":
			continue
		done.append(words(war, giver, term))
		match term.k:
			"end_war":
				general = leading_war(war, taker, giver)
			"prisoners":
				for held: Dictionary in Peace._between(war, t, g):
					war.captives.erase(held)
			"grain":
				var sent := giver.food * 0.25
				giver.food -= sent
				taker.food += sent
			"money_some", "money_most":
				Peace._pay(war, g, t, _coin(giver, term.k))
			"industry":
				giver.buildings[term.pick] = 0
			"goods":
				for good: String in giver.goods.keys():
					if good != Goods.MONEY:
						var moved := floorf(giver.goods[good] * 0.4)
						giver.goods[good] -= moved
						taker.goods[good] = taker.goods.get(good, 0.0) + moved
			"hostages":
				_hostage(war, giver, t, g)
			"harbour":
				giver.harbour = false
			"tribute_5", "tribute_10":
				war.reparations.append({"from": g, "to": t, "coin": yearly(giver),
					"left": 5 if term.k == "tribute_5" else 10, "due": day + 364.0})
			"release":
				_loosen(war, war.town(term.pick))
			"cede":
				var town := war.town(term.pick)
				_loosen(war, town)
				_hold(war, town, taker)
			"alliance":
				Alliances.join(game, taker, giver)
			"fleet":
				for f: Dictionary in game.fleets.list.duplicate():
					if int(f.home) == g:
						game.fleets.list.erase(f)
				giver.government["no_fleet"] = NO_BUILD_WEEKS
			"rulers":
				_replace_rulers(war, giver, taker)
				game.repute.deed(taker, "usurp", giver)
			"walls":
				giver.walled = PackedInt32Array()
				giver.defences = []
				giver.government["no_walls"] = NO_BUILD_WEEKS
				giver.government.erase("breach")
				game.walls_changed()
			"occupy_war":
				_hold(war, giver, taker)
				giver.government["wartime"] = t
			"occupy_ever":
				_hold(war, giver, taker)
			"vassal":
				Peace._bend(war, giver, taker)
			"leave_war":
				Secession.leave_war(game, giver, true)
			"leave_league":
				Secession.leave_league(game, giver, true)
			"defect_vassal", "defect_free":
				Secession.defect(game, giver, taker, term.k == "defect_free", term.pick == "theirs", true)
				if term.pick == "theirs":
					game.repute.deed(taker, "usurp", giver)
			"alliances":
				for friend in Alliances.of(game, giver):
					if int(term.pick) < 0 or war._index(friend) == int(term.pick):
						Alliances.leave(game, giver, friend)
			"bar":
				_bar(war, giver, term)
				game.repute.deed(taker, "proscribe", giver, "n" + str(term.pick.name))
			"law":
				Laws.impose(game, term.pick)
			"cede_region":
				for town: Settlement in under(war, giver):
					if game.territories.region_of(town) == int(term.pick):
						_loosen(war, town)
						_hold(war, town, taker)
			"enslave":
				Ruin.enslave(war, giver, taker)
			"destroy":
				razed = true
	_end_siege(war, army, t, g, day)
	if razed:
		Ruin.destroy(war, giver, taker)
	if not general.is_empty():
		_end_war(war, general, day)
	war.news.emit("Terms are agreed at %s: %s." % [giver.title, "; ".join(done) if not done.is_empty()
		else "the siege is lifted"], true)
	return done

## Shuts someone out of office, and turns them out if they hold it.
static func _bar(war: War, giver: Settlement, term: Dictionary) -> void:
	var game := war._game
	var ban := {"name": term.pick.name, "house": term.pick.house, "post": term.get("post", ""),
		"weeks": NO_BUILD_WEEKS}
	var bans: Array = giver.government.get("barred", [])
	bans.append(ban)
	giver.government["barred"] = bans
	if game.family != null and giver == game.family.home:
		var house := game.household
		for office: String in house.posts.keys():
			if barred(giver, house.posts[office].person, game.family.name, office):
				house.posts.erase(office)
				house.offices.erase(office)
		house.campaigns = house.campaigns.filter(func(bid: Dictionary) -> bool:
			return not barred(giver, bid.person, game.family.name, bid.office))
	if ban.post != "" and ban.post != Offices.HEAD:
		return
	var rulers: Array = giver.government.get("rulers", [])
	for n in rulers.size():
		var ruler := Person.from_data(rulers[n])
		var family: String = "" if ruler.parents.is_empty() else ruler.parents[0]
		if not barred(giver, ruler.name, family, Offices.HEAD):
			continue
		var chosen := Government._someone(giver, war._rng, game.clock.week, "", [ruler.name])
		while barred(giver, chosen.name, chosen.parents[0], Offices.HEAD):
			chosen = Government._someone(giver, war._rng, game.clock.week, "", [ruler.name, chosen.name])
		rulers[n] = chosen.to_data()

## A town is taken out from under whoever held it.
static func _loosen(war: War, s: Settlement) -> void:
	s.suzerain = null
	s.faction = false
	s.deme_of = null
	s.overlord = null
	Influence.ties.erase(war._index(s))
	Peace._free(s)

## One town takes another into its hand.
static func _hold(war: War, town: Settlement, by: Settlement) -> void:
	if town.holder != by:
		war._game.repute.took(by, Repute.size_of(town))
	Conquest.throw_off(by, town)
	town.holder = by
	town.status = Settlement.Status.OCCUPIED_COLONY if town.parent != null \
		else Settlement.Status.OCCUPIED_CITY_STATE

## Someone of standing goes with the besieger as surety.
static func _hostage(war: War, giver: Settlement, taker: int, home: int) -> void:
	var game := war._game
	var name := ""
	if game.family != null and giver == game.family.home:
		var ours := game.family.members().filter(func(p: Person) -> bool:
			return p != game.family.head and not Peace.captive(war, p.name))
		if not ours.is_empty():
			name = ours[-1].name
	if name == "" and not giver.government.get("rulers", []).is_empty():
		name = Person.from_data(giver.government.rulers[0]).name
	if name != "":
		Peace.take(war, name, taker, home)

## New rulers, who owe their seats to the besieger.
static func _replace_rulers(war: War, giver: Settlement, taker: Settlement) -> void:
	var game := war._game
	Secession.new_rulers(game, giver, giver)
	game.opinions.change(giver, taker, 40.0)
	if game.family != null and giver == game.family.home:
		game.household.posts.clear()  # the new men are the besieger's, not yours
		game.household.offices.clear()

## The siege breaks up, and the two cities stop fighting.
static func _end_siege(war: War, army: Dictionary, taker: int, giver: int, day: float) -> void:
	for other: Dictionary in war.armies.duplicate():
		var besieging: bool = int(other.target) == giver and other.phase == "siege"
		var sallied: bool = int(other.home) == giver and other.has("sortie")
		if (besieging or sallied) and other.phase != "battle":
			other.erase("siege_dead")
			war.recall(other, day)
	Peace.make(war, taker, giver, day)
	if army in war.armies and army.phase == "siege":
		war.recall(army, day)

## The leaders make peace for everyone.
static func _end_war(war: War, found: Dictionary, day: float) -> void:
	var leagues := war._game.leagues
	var sides := [found.attackers.duplicate(), found.defenders.duplicate()]
	leagues.wars.erase(found)
	leagues.version += 1
	for a: Variant in sides[0]:
		for b: Variant in sides[1]:
			Peace.make(war, int(a), int(b), day)

## Weekly: bans run down, and cities held "for the war" go free when it is over.
static func week(war: War) -> void:
	var game := war._game
	Secession.week(game)
	Laws.week(game)
	for s: Settlement in game.settlements:
		if s.government.has("barred"):
			for ban: Dictionary in s.government.barred:
				ban.weeks = int(ban.weeks) - 1
			s.government.barred = s.government.barred.filter(func(b: Dictionary) -> bool: return b.weeks > 0)
		for ban: String in ["no_walls", "no_fleet"]:
			if s.government.has(ban):
				s.government[ban] = int(s.government[ban]) - 1
				if int(s.government[ban]) <= 0:
					s.government.erase(ban)
		if s.government.has("wartime"):
			var by := war.town(s.government.wartime)
			if s.holder != by:
				s.government.erase("wartime")
			elif game.leagues.enemies(by).is_empty():
				s.government.erase("wartime")
				Peace._free(s)
				war.news.emit("The war is over: %s is free again." % s.title,
					game.family != null and s == game.family.home)
