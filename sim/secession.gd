class_name Secession
extends RefCounted
## Walking away: from a war, from a league, or from an overlord to the enemy.
## Only a city that neither leads nor serves may leave a war or a league. A
## vassal can instead go over to its lord's enemy, as that enemy's vassal or as
## a free city, and its ruling family is replaced as it does so.

const DISLOYAL := 45.0    ## loyalty below which a vassal will defect of its own accord
const AI_CHANCE := 0.02   ## each week, that a disloyal computer vassal takes its chance

## Whether a place owes obedience to nobody.
static func free_agent(s: Settlement) -> bool:
	return s.suzerain == null and s.overlord == null

## Why this city can't leave the war, or "".
static func war_problem(game: TerrainGame, s: Settlement) -> String:
	if not free_agent(s):
		return "A vassal or deme can't make its own peace."
	var i := game.settlements.find(s)
	var found := false
	for war: Dictionary in game.leagues.wars:
		for side: String in ["attackers", "defenders"]:
			if i in war[side]:
				if int(war[side][0]) == i:
					return "It leads its side: it must make peace instead."
				found = true
	return "" if found else "It is in no war."

## The city drops out of every war it follows another into.
static func leave_war(game: TerrainGame, s: Settlement, forced := false) -> void:
	if war_problem(game, s) != "":
		return
	var leagues := game.leagues
	var i := game.settlements.find(s)
	var day := game.clock.day()
	for war: Dictionary in leagues.wars.duplicate():
		for pair: Array in [["attackers", "defenders"], ["defenders", "attackers"]]:
			if i not in war[pair[0]]:
				continue
			war[pair[0]].erase(i)
			var foe := int(war[pair[1]][0])
			var friend := int(war[pair[0]][0])
			leagues.version += 1
			Peace.make(game.war, i, foe, day)
			game.opinions.change(leagues.town(friend), s, -25.0)
	_tell(game, "%s leaves the war." % s.title, s)
	if not forced:  # no shame in what a siege wrings from you
		game.repute.deed(s, "leave")

## The leagues and pacts this city belongs to without leading them.
static func leagues_to_leave(game: TerrainGame, s: Settlement) -> Array:
	if not free_agent(s):
		return []
	var i := game.settlements.find(s)
	return game.leagues.entries_of(s).filter(func(e: Dictionary) -> bool: return int(e.leader) != i)

## The city quits every league and pact it does not lead.
static func leave_league(game: TerrainGame, s: Settlement, forced := false) -> void:
	for entry: Dictionary in leagues_to_leave(game, s):
		var others := game.leagues.members(entry)
		game.leagues.depart(entry, s)
		for other in others:
			if other != s:
				game.opinions.change(other, s, -15.0)
		_tell(game, "%s leaves the %s." % [s.title, entry.name], s)
		if not forced:
			game.repute.deed(s, "leave", game.leagues.town(entry.leader))

## Whether a vassal's heart has left its lord.
static func disloyal(s: Settlement) -> bool:
	return s.suzerain != null and s.loyalty < DISLOYAL

## Why a vassal can't go over to "to" of its own accord, or "".
static func defect_problem(game: TerrainGame, s: Settlement, to: Settlement) -> String:
	if s.suzerain == null or s.deme_of != null:
		return "Only a vassal can break free."
	if to == s.suzerain or not free_agent(to):
		return "They can't take you in."
	if not disloyal(s):
		return "The city is too loyal to do this willingly."
	var bound := Diplomacy.bound_weeks(s, game.clock.week)
	return "" if bound == 0 else "Its oath binds it for %d more weeks." % bound

## Powers at war with this vassal's lord, whom it could go over to.
static func enemies_of_lord(game: TerrainGame, s: Settlement) -> Array:
	if s.suzerain == null:
		return []
	return game.leagues.enemies(s.suzerain).filter(func(o: Settlement) -> bool: return free_agent(o) and o != s)

## A vassal throws off its lord and joins "to". "free" makes it a city of its
## own, otherwise it serves "to". "from_attacker" sends it rulers from there.
static func defect(game: TerrainGame, s: Settlement, to: Settlement, free: bool, from_attacker: bool,
		forced := false) -> void:
	var lord := s.suzerain
	if lord == null:
		return
	var leagues := game.leagues
	var i := game.settlements.find(s)
	for entry: Dictionary in leagues.entries_of(s):
		leagues.depart(entry, s)
	for war: Dictionary in leagues.wars.duplicate():
		war.attackers.erase(i)
		war.defenders.erase(i)
		if war.attackers.is_empty() or war.defenders.is_empty():
			leagues.wars.erase(war)
	s.suzerain = null
	if not s.government.is_empty():
		s.government.broke_from = game.settlements.find(lord)
		s.government.erase("held_until")
	s.faction = false
	s.tribute = 0.0
	s.loyalty = 0.0
	s.free_after = game.clock.week + Config.REVOLT_PEACE_WEEKS
	new_rulers(game, s, to if from_attacker else s)
	if free:
		Alliances.join(game, s, to)
		var x := game.settlements.find(leagues.nation(to))
		var y := game.settlements.find(leagues.nation(lord))
		for war: Dictionary in leagues.wars:
			if x in war.attackers and y in war.defenders:
				leagues.enlist(war, "attackers", s)
			elif x in war.defenders and y in war.attackers:
				leagues.enlist(war, "defenders", s)
	else:
		s.suzerain = to
		s.loyalty = 55.0
		s.vassal_since = game.clock.week
	leagues.version += 1
	game.opinions.change(lord, s, -50.0)
	lord.government["grudge"] = i
	game.mark_zones_dirty()
	if not forced:
		game.repute.deed(s, "turncoat", lord)
	_tell(game, "%s breaks from %s and goes over to %s as %s." % [s.title, lord.title, to.title,
		"a free city" if free else "its vassal"], s)

## Throws out a city's rulers for others, drawn from "from" (itself or another).
## Where it is your own city your house loses its posts, or takes the head of
## the city if the new rulers are local and you did not rule before.
static func new_rulers(game: TerrainGame, s: Settlement, from: Settlement) -> void:
	var used: Array = []
	var rulers: Array = s.government.get("rulers", [])
	for n in rulers.size():
		var old := Person.from_data(rulers[n])
		used.append(old.name)
		var chosen := Government._someone(from, game.war._rng, game.clock.week, "", used)
		while not old.parents.is_empty() and not chosen.parents.is_empty() and chosen.parents[0] == old.parents[0]:
			chosen = Government._someone(from, game.war._rng, game.clock.week, "", used)
		used.append(chosen.name)
		rulers[n] = chosen.to_data()
	s.government.erase("grudge")
	s.government.erase("aim")
	if game.family == null or s != game.family.home:
		return
	var house := game.household
	var ruled := house.posts.has(Offices.HEAD)
	house.posts.clear()
	house.offices.clear()
	if from == s and not ruled and Offices.HEAD in Offices.open_in(s):
		house._take(Offices.HEAD, game.family.head)
		house.note("Your house is raised to rule %s." % s.title, true, "politics")
	else:
		house.favour = maxf(house.favour - 20.0, 0.0)

## Puts a change in the record, and tells you if it is your city's.
static func _tell(game: TerrainGame, text: String, s: Settlement) -> void:
	GameLog.write("NEWS", text)
	game.chronicle.add("diplomacy", text, s)
	if game.family != null and s == game.family.home:
		game.war.news.emit(text, true)

## Whether a vassal, with "to" behind it, is strong enough to stand up to its
## lord and afraid of no one else nearby: what a plain revolt asks too.
static func dares(game: TerrainGame, s: Settlement, to: Settlement) -> bool:
	var diplomacy := game.diplomacy
	var alone: Array[Settlement] = [s]
	var force := diplomacy.force_of(alone, s.suzerain) + diplomacy.strength_of(to) * Alliances.CONTINGENT
	return force >= diplomacy.needed_against(s.suzerain, alone) \
		and diplomacy.feared_by(alone, s.suzerain, force, to) == null

## Weekly: a disloyal computer vassal may go over while its lord is at war.
static func week(game: TerrainGame) -> void:
	for s: Settlement in game.settlements:
		if s.gone or s.type < Config.TOWN_TYPE or not disloyal(s) or s.deme_of != null \
				or (game.family != null and s == game.family.home) \
				or Diplomacy.bound_weeks(s, game.clock.week) > 0:
			continue
		var takers := enemies_of_lord(game, s)
		if takers.is_empty() or game.war._rng.randf() >= AI_CHANCE:
			continue
		var to: Settlement = null
		for taker: Settlement in takers:
			if dares(game, s, taker):
				to = taker
				break
		if to == null:
			continue
		var free := s.loyalty < Config.REVOLT_BELOW
		defect(game, s, to, free, game.war._rng.randf() < 0.3)
