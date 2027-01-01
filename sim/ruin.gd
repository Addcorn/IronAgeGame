class_name Ruin
extends RefCounted
## The two harshest fates: a city made into a serf town under masters from the
## victor, and a city razed with its people scattered far and wide.

const CARRIED_OFF := 0.2   ## share of the free sold as slaves when a city is razed
const HAVENS := 14         ## how many towns the rest are scattered among
const EVERYWHERE := 5      ## the fewest free people worth recording as arriving

## The city becomes a serf town: its people are bound to the land and a few
## masters sent by the victor rule them.
static func enslave(war: War, s: Settlement, master: Settlement) -> void:
	var game := war._game
	game.repute.deed(master, "enslave", s)
	for entry: Dictionary in game.leagues.entries_of(s):
		game.leagues.depart(entry, s)
	for friend in Alliances.of(game, s):
		Alliances.leave(game, s, friend)
	var own := s.main_culture()
	var system := ClassSystems.BOUND
	if master.class_system == ClassSystems.SPARTAN:
		system = ClassSystems.SERF  # another helot town
		own = s.populace_culture()
	Secession.new_rulers(game, s, master)
	ClassSystems.set_system(s, system, own, master.citizen_culture())
	s.government["form"] = "Overseer"
	s.government["rulers"] = s.government.rulers.slice(0, 1)
	s.government["senate"] = {}
	s.government.erase("motion")
	Terms._loosen(war, s)
	Terms._hold(war, s, master)
	game.opinions.change(s, master, -80.0)
	if game.family != null and s == game.family.home:
		game.household.posts.clear()
		game.household.offices.clear()
		game.household.campaigns.clear()
		game.household.favour = 0.0
	game.chronicle.add("war", "%s is enslaved by %s." % [s.title, master.title], s)

## The city is razed: some are carried off, the rest scattered, and it is gone.
static func destroy(war: War, s: Settlement, victor: Settlement) -> void:
	var game := war._game
	game.economy.market.flush()
	game.repute.deed(victor, "raze", s)
	game.repute.took(victor, Repute.size_of(s))
	game.repute.offend(victor, 10.0)  # her temples burn with her
	var sold := Conquest.take_free(game, s, int(Conquest.free_people(s) * CARRIED_OFF))
	Conquest.settle(game, victor, sold, s.title, Pop.SocialClass.SLAVE)
	var havens: Array = game.settlements.filter(func(o: Settlement) -> bool:
		return not o.gone and o != s and o != victor and o.type >= 4 and o.suzerain != victor and o.overlord != victor)
	havens.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(s.pos) < b.pos.distance_squared_to(s.pos))
	if havens.size() > HAVENS:  # some near, and some very far away
		var near := havens.slice(0, HAVENS / 2)
		for n in range(HAVENS - near.size()):
			near.append(havens[havens.size() - 1 - n * 3] if havens.size() > n * 3 + HAVENS / 2 else havens[-1])
		havens = near
	var count := s.population
	for p: Pop in s.pops.duplicate():
		if havens.is_empty():
			break
		var share := p.number / havens.size()
		for n in havens.size():
			var these := share if n < havens.size() - 1 else p.number - share * (havens.size() - 1)
			if these >= EVERYWHERE:
				Conquest.settle(game, havens[n], [[p.culture, p.race, p.religion, these]], s.title,
					Pop.SocialClass.REFUGEE)
	s.pops.clear()
	s.recount()
	_level(game, s)
	for entry: Dictionary in game.leagues.entries_of(s):
		game.leagues.depart(entry, s)
	var i := war._index(s)
	for front: Dictionary in game.leagues.wars.duplicate():
		front.attackers.erase(i)
		front.defenders.erase(i)
		if front.attackers.is_empty() or front.defenders.is_empty():
			game.leagues.wars.erase(front)
	for army: Dictionary in war.armies.duplicate():
		if int(army.home) == i:
			war.armies.erase(army)  # there is no home to go back to
	s.food = 0.0
	s.goods = {}
	s.buildings = {}
	s.harbour = false
	s.government.erase("allies")
	s.gone = true
	s.absorbed_by = victor
	Growth._cut_ties(game, victor, s)
	game.leagues.version += 1
	game.hud.towns_changed()
	game.walls_changed()
	game.mark_zones_dirty()
	var text := "%s is razed by %s, and %s of its people are scattered to the winds." % [s.title, victor.title,
		Settlement.commas(count)]
	game.chronicle.add("war", text, victor)
	war.news.emit(text, true)

## Its streets and walls go back to fields, all but the ground it stood on.
static func _level(game: TerrainGame, s: Settlement) -> void:
	var razed := PackedInt32Array()
	for n in range(s.cells.size() - 1, 0, -1):
		var i := s.cells[n]
		s.ruined.append(i)
		game.manager.release(i)
		Growth._raze(game, i)
		razed.append(i)
	if not s.cells.is_empty():
		s.cells = s.cells.slice(0, 1)
		Growth._raze(game, s.cells[0])
		razed.append(s.cells[0])
	s.walled = PackedInt32Array()
	s.defences = []
	game.renderer.built(razed)
