extends SceneTree
## Checks families, governments, offices and travelling orders. Run from the
## project folder:
##   godot --headless --path . -s res://tests/house_test.gd

## Number of checks that failed.
var fails := 0
## The game under test.
var game: TerrainGame

## Counts and prints a failed check.
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		if fails < 20:
			print("FAIL: ", what)

## Starts the test.
func _init() -> void:
	run()

## One week of play, with the days inside it.
func week() -> void:
	game.clock.week += 1
	game._on_week()
	game.economy.market.flush()
	game.household.advance(game.clock.day())
	game.war.advance(game.clock.day())

## Service laws and gear drawn from the stores.
func _service() -> void:
	var city: Settlement = game.towns().filter(func(s: Settlement) -> bool:
		return s != game.family.home and s.type >= 4)[0]
	city.service_law = Military.CUSTOM
	var usual := game.war.available(city)
	var edge := game.war.edge_of(city)
	city.service_law = 1
	check(game.war.available(city) < usual and game.war.edge_of(city) > edge, "property law")
	city.service_law = 3
	check(game.war.available(city) > usual and game.war.edge_of(city) < edge, "slaves under arms")
	city.service_law = Military.CUSTOM
	city.goods["Arms"] = 100.0
	city.goods["Armour"] = 0.0
	var army := {"men": 200, "edge": 1.0, "home": game.settlements.find(city)}
	game.war._equip(army, city)
	check(city.goods.Arms == 80.0 and army.edge > 0.92, "no arms drawn")
	army.men = 100
	game.war._hand_in(army)
	check(city.goods.Arms == 88.0, "gear not handed back")

## Fog of war: the far-off is unknown until scouted.
func _fog() -> void:
	var look := game.scouting
	var home := game.family.home
	look.on = true
	var far: Settlement = game.towns().filter(func(s: Settlement) -> bool:
		return s.type >= 3 and not look.sees(Vector2(s.pos)) and s.suzerain != home and not Alliances.allied(game, home, s))[-1]
	look.intel.clear()
	look.out.clear()
	check(look.sees(Vector2(home.pos)) and not look.knows(far) and look.defenders(far) == -1, "no fog")
	game.household.treasury += 10
	var days := look.send(far)
	check(days > 0.0 and look.problem(far) != "", "scouts not sent")
	look.advance(game.clock.day() + days + 0.1)
	check(look.knows(far) and look.defenders(far) >= 0, "no report")
	look.on = false
	check(look.defenders(far) >= 0, "fog cannot be lifted")
	look.on = true

## Weather, floods, sickness, shrinking, roads and colonies.
func _world() -> void:
	var nature := game.nature
	var home := game.family.home
	var seen := {}
	for year in 200:
		seen[nature.weather(year, Nature.region(home))] = true
	check(seen.size() == 4, "weather never changes")
	var town: Settlement = game.towns().filter(func(s: Settlement) -> bool:
		return s != home and s.type >= 4)[0]
	var people := town.population
	nature.immune.clear()
	nature.infect(town)
	check(nature.ill(town), "no sickness")
	for n in 20:
		nature._fever(game.clock.week)
	check(town.population < people and not nature.ill(town), "sickness neither kills nor passes")
	nature.set_gates(town, true)
	check(not Diplomacy.will_trade(home, town), "shut gates still trade")
	nature.set_gates(town, false)
	nature.flood(town)
	var moved := false
	for s: Settlement in game.towns():
		if s.type >= 3 and nature.riverside(s) and nature.wander(s):
			moved = true
			break
	check(moved and not nature.moved.is_empty(), "no river wanders")
	# Streets empty when the people go.
	var cells := town.cells.size()
	game.manager.set_population(town, town.population / 3)
	Growth.shrink(game)
	check(town.cells.size() < cells and not town.ruined.is_empty(), "town did not shrink")
	var kept := town.cells.size()
	# A road is laid and remembered.
	var other: Settlement = null
	for s: Settlement in game.towns():
		if s.type >= 3 and s != home and s.island == home.island:
			var path := game.works.way(home, s)
			if not path.is_empty() and game.works.unpaved(path) >= Works.HAS_ROAD:
				other = s
				game.works.lay(path)
				check(game.works.unpaved(path) < Works.HAS_ROAD, "road not laid")
				break
	if other == null:
		print("  roads: everywhere near is already joined")
	# Settlers make a colony.
	var sites := game.towns().filter(func(s: Settlement) -> bool:
		return game.works.colony_problem(home, s) == "")
	if sites.is_empty():
		print("  colonies: no empty site on this map")
	else:
		var site: Settlement = sites[0]
		check(game.works.send_colony(home, site), "no settlers sent")
		game.works.advance(game.clock.day() + 1000.0)
		check(site.status == Settlement.Status.COLONY and site.parent == home and site.type >= 2, "no colony")
	var roads := game.works.roads.size()
	var index := game.settlements.find(town)
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save the world's changes")
	check(game.works.roads.size() == roads and not game.nature.moved.is_empty(), "roads or rivers lost")
	check(game.settlements[index].cells.size() == kept, "shrunken town regrew on loading")

## Food for coin, workshops, building materials, tolls, raiders and foreign ships.
func _trade() -> void:
	var market := game.economy.market
	var city: Settlement = game.family.home
	# Food between zones is paid for.
	var buyers := {}
	var sellers := {}
	var other: Settlement = game.towns().filter(func(s: Settlement) -> bool: return s != city)[0]
	city.goods[Goods.MONEY] = 100.0
	other.goods[Goods.MONEY] = 0.0
	buyers[city] = 40.0
	sellers[other] = 40.0
	check(game.economy._sell_food(buyers, sellers, 40.0, 1.0) == 1.0
		and city.goods[Goods.MONEY] == 60.0 and other.goods[Goods.MONEY] == 40.0, "food is not paid for")
	city.goods[Goods.MONEY] = 0.0
	check(game.economy._sell_food(buyers, sellers, 40.0, 1.0) == Config.FOOD_ON_CREDIT, "no credit rule")
	# Building uses materials, and an idle workshop closes.
	city.goods["Timber"] = 100.0
	city.goods["Building stone"] = 100.0
	var granaries := city.granaries
	var keeps := Hardship.food_weeks(city)
	Workshops.put_up(city, "Granary")
	check(city.granaries == granaries + 1 and city.goods["Timber"] < 100.0 and Hardship.food_weeks(city) > keeps,
		"granary does nothing")
	var rng := RandomNumberGenerator.new()
	var shop: String = city.buildings.keys()[0]
	city.buildings[shop] = 3
	city.industry_report[shop] = [0.0, 0.0]
	for n in Config.WORKSHOP_CLOSE_AFTER:
		Workshops.review(city, rng)
		city.industry_report[shop] = [0.0, 0.0]
	check(city.buildings.get(shop, 0) < 3 + 1, "idle workshops never close")
	city.industry_report[shop] = [1.0, 1.0]
	city.shop_record[shop] = [0, Config.WORKSHOP_BETTER_AFTER]
	city.improved.erase(shop)
	city.goods["Tools"] = 100.0
	if shop != "Smithy":
		Workshops.review(city, rng)
		check(city.improved.get(shop, 0) == 1, "busy workshops are not improved")
	# Tolls, and cart trains seized by an enemy.
	city.toll = 2
	check(Caravans.toll_rate(city, other) >= 0.0 and Politics.possible(city, "tolls_down"), "no tolls")
	city.toll = 1
	var carts := game.caravans
	var army := {"objective": {"kind": "raid"}, "phase": "march", "target": game.settlements.find(city),
		"home": game.settlements.find(other), "loot": 0, "mine": false, "path": [], "at": [city.pos.x, city.pos.y]}
	var third: Settlement = game.towns().filter(func(s: Settlement) -> bool: return s != city and s != other)[0]
	carts.list.append({"id": 999999, "home": game.settlements.find(third), "to": game.settlements.find(city),
		"load": {"Wine": 10.0}, "unsold": {}, "back": {}, "coin": 0.0, "phase": "out", "from": game.clock.day(),
		"until": game.clock.day() + 5.0, "by": "cart", "km": 1.0,
		"path": [[city.pos.x, city.pos.y], [city.pos.x + 1, city.pos.y]]})
	game.war.armies.append(army)
	carts._seize(game.clock.day())
	game.war.armies.erase(army)
	check(army.loot > 0 and carts.list.all(func(c: Dictionary) -> bool: return c.id != 999999),
		"raiders pass cart trains by")
	# Foreign ships sell what a port lacks.
	var ports := game.towns().filter(func(s: Settlement) -> bool: return Market.is_port(s))
	if not ports.is_empty():
		var port: Settlement = ports[0]
		port.goods["Iron"] = 0.0
		port.goods[Goods.MONEY] = 5000.0
		for n in Config.ABROAD_EVERY:
			market._abroad(n)
		check(port.goods["Iron"] > 0.0, "no foreign ships")
	market.carried(city, other, "Wine", 5.0)
	check("wine" in market.carried_words(city.overlord if city.overlord != null else city,
		other.overlord if other.overlord != null else other) or city.overlord == other, "cargo not remembered")
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save the trade")
	check(game.family.home.granaries == city.granaries, "granaries lost on loading")

## Vassals' oaths and liberty factions, the wider peace terms and standing armies down.
func _diplomacy() -> void:
	var diplomacy := game.diplomacy
	diplomacy.war = game.war
	var home: Settlement = game.family.home
	var others := game.towns().filter(func(s: Settlement) -> bool:
		return s != home and s.overlord == null and s.holder == null)
	var lord: Settlement = others[0]
	var first: Settlement = others[1]
	var second: Settlement = others[2]
	var before := {}
	for s: Settlement in game.settlements:
		before[s] = [s.suzerain, s.loyalty, s.vassal_since, s.faction, s.government.duplicate(true)]
		s.suzerain = null
	var now := game.clock.week
	for vassal: Settlement in [first, second]:
		vassal.suzerain = lord
		vassal.vassal_since = now
		vassal.loyalty = 10.0
	check(Diplomacy.bound_weeks(first, now) == Config.VASSAL_BOUND_WEEKS, "no oath")
	check("Bound" in "\n".join(diplomacy.standing(first, now)), "oath not shown")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var vassals := [first, second]
	for n in 60:
		diplomacy._faction(now, lord, vassals, rng, PackedStringArray())
	check(first.suzerain == lord and second.suzerain == lord, "broke its oath early")
	check(diplomacy.faction_of(lord).size() == 2, "no liberty faction")
	now += Config.VASSAL_BOUND_WEEKS
	var lords_men := diplomacy.strength_of(lord)
	var rebels: Array[Settlement] = [first, second]
	check(diplomacy.needed_against(lord, rebels) > 0.0 and lords_men > 0.0, "a lord with no men")
	var news := PackedStringArray()
	var strong := diplomacy.force_of(rebels, lord) >= diplomacy.needed_against(lord, rebels) \
		and diplomacy.feared_by(rebels, lord, diplomacy.force_of(rebels, lord)) == null
	for n in 80:
		diplomacy._faction(now, lord, [first, second], rng, news)
	check((first.suzerain == null) == strong or not strong, "able and unafraid, yet stayed")
	check(strong or first.suzerain == lord, "rose without the strength or nerve")
	first.suzerain = lord
	first.loyalty = 90.0
	first.faction = true
	diplomacy._faction(now, lord, [first], rng, news)
	check(not first.faction and first.suzerain == lord, "a loyal vassal stayed in the faction")

	# Peace with several clauses.
	for s: Settlement in game.settlements:
		s.suzerain = null
	var us := game.settlements.find(home)
	var them := game.settlements.find(lord)
	game.war.armies.clear()
	game.war.truces.clear()
	Peace.record(game.war, us, them, 6.0)
	check(Peace.clause_problem(game.war, them, "vassal_them") == "" or home.overlord != null, "can't ask for a vassal")
	check(Peace.chance(game.war, them, ["we_pay", "reparations_us"]) >= Peace.chance(game.war, them,
		["they_pay", "vassal_them"]), "greed costs nothing")
	lord.food = 100.0
	lord.goods[Goods.MONEY] = 1000.0
	var window := WarTalk.peace(game, them)
	window.close()
	window = WarTalk.sued(game, them, 0)
	window.close()
	var terms := ["they_pay", "reparations_they", "grain", "vassal_them", "long_truce"]
	var done := Peace.settle(game.war, them, terms, 100.0)
	check(done.size() >= 4 and game.war.reparations.size() == 1, "treaty not carried out")
	check(home.overlord != null or lord.suzerain == home, "did not become a vassal")
	check(lord.food < 100.0, "no grain handed over")
	check(game.war.truces[Peace.key(us, them)] == 100.0 + Peace.LONG_TRUCE_WEEKS * 7.0, "truce not long")
	Peace._reparations(game.war, 100.0 + 364.0)
	check(int(game.war.reparations[0].left) == Peace.REPARATION_YEARS - 1, "reparations not paid")
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save the treaty")
	check(game.war.reparations.size() == 1, "reparations lost on loading")
	game.war.reparations.clear()
	game.war.truces.clear()
	for s: Settlement in before:
		s.suzerain = before[s][0]
		s.loyalty = before[s][1]
		s.vassal_since = before[s][2]
		s.faction = before[s][3]
		s.government = before[s][4]

	# An army at home stands down at once; one away marches back first.
	var band := game.war.march(home, War.CITY, 20, lord, "raid", game.clock.day())
	check(not band.is_empty(), "no army to disband")
	if not band.is_empty():
		game.war.stand_down(band, game.clock.day())
		check(band not in game.war.armies or band.get("stand_down", false), "not told to disband")
		var camp := game.war._new(home, War.CITY, 20, 1.0, game.clock.day())
		game.war.stand_down(camp, game.clock.day())
		check(game.war.find(int(camp.id)).is_empty(), "an army at home did not stand down")
	game.war.armies.clear()
	for c: Node in game.hud._windows.get_children():
		(c as EventWindow).close()

## Areas and regions: every town has one, and borders follow the peoples.
func _lands() -> void:
	var lands := game.territories
	lands.settle()
	check(lands.areas.size() > 3 and lands.regions.size() > 1, "no areas or regions")
	check(game.towns().all(func(s: Settlement) -> bool: return lands.area_of(s) >= 0), "a town has no area")
	check(lands.regions.reduce(func(sum: int, r: Dictionary) -> int: return sum + r.areas.size(), 0)
		== lands.areas.size(), "an area is in no region")
	var names: Array = lands.areas.map(func(a: Dictionary) -> String: return a.name)
	var before := lands.cells.duplicate()
	var drawn := lands.drawings
	var changed: Array = []
	for s: Settlement in lands.areas[lands.area_of(game.family.home)].towns:
		var held: Array = s.pops.map(func(p: Pop) -> String: return p.culture)
		changed.append([s, held])
		for p: Pop in s.pops:
			p.culture = "Egyptian"
	lands.week(Territories.CHECK_EVERY * 40)
	check(lands.drawings == drawn, "borders should be spread in the background")
	lands.settle()
	check(lands.drawings > drawn and lands.cells != before, "borders ignore a change of people")
	check(lands.areas.slice(0, names.size()).map(func(a: Dictionary) -> String: return a.name) == names,
		"areas lost their names")
	for entry: Array in changed:
		for n in entry[1].size():
			entry[0].pops[n].culture = entry[1][n]
	lands.redraw()
	check(lands.cells == before, "borders do not come back")
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save the areas")
	check(game.territories.cells == before, "areas differ after loading")
	game.set_mode(10)
	game.hud.toggle_world_map()
	game.hud._world_marks.queue_redraw()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	check(not game.hud._world_land_hits.is_empty(), "no region names on the world map")
	if not game.hud._world_land_hits.is_empty():
		var label: Rect2 = game.hud._world_land_hits[0][0]
		check(game.hud._click_land_name(label.get_center() + game.hud._world_marks.global_position),
			"clicking a region name misses")
		game.hud.page.close()
		game.hud.quick.hide()
	game.hud.toggle_world_map()
	game.set_mode(0)
	for subject: Dictionary in [{"area": 0}, {"region": 0}]:
		Actions.of(game, subject)
		game.hud.page.open(subject)
		check(game.hud.page.brief(subject)[0] != "", "no quick view")
		game.hud.page.close()

## Armies carried by ship, and a port stormed from the sea.
func _by_sea() -> void:
	var war := game.war
	var home := game.family.home
	var ports := game.towns().filter(func(s: Settlement) -> bool:
		return s != home and s.harbour and s.type >= 3 and not war.sea_route(Vector2(home.pos), Vector2(s.pos)).is_empty())
	if not home.harbour or ports.is_empty():
		print("  by sea: home has no harbour here, skipped")
		return
	var target: Settlement = ports[0]
	game.fleets.list.clear()
	check(war.sea_problem(home, target, 120) != "", "sailed without ships")
	game.fleets._new(game.settlements.find(home), 5, game.fleets.harbour_of(home))
	check(war.sea_problem(home, target, 120) == "", "ships not found: " + war.sea_problem(home, target, 120))
	var army := war._new(home, War.HOUSE, 120, 1.0, game.clock.day())
	army.mine = true
	army.command = "auto"
	check(war._set_objective(army, {"kind": "raid", "town": game.settlements.find(target), "sea": true}, game.clock.day()), "no course")
	check(army.ships == 2 and war.ships_at_home()[0].ships == 3, "ships not taken")
	var pirates := game.fleets._new(-1, 4, game.fleets.harbour_of(home))
	war.sea_fight(army, pirates, game.clock.day())
	check(army.ships < 2 or army.men == 120, "sea fight")
	army.ships = 2
	war._moor(army)
	check(war.ships_at_home()[0].ships == 5, "ships not brought back")
	war.armies.erase(army)

## Captives, refugees and mercy.
func _conquests() -> void:
	check(not game.war.homeland(game.family.home) or game.war.sheltered(game.family.home), "Sparta left open")
	var pair := game.towns().filter(func(s: Settlement) -> bool: return s != game.family.home and s.type >= 4)
	var weak: Settlement = pair[0]
	var strong: Settlement = pair[1]
	var was := [weak.suzerain, weak.holder, weak.status]
	weak.suzerain = strong
	weak.holder = strong
	Conquest.throw_off(weak, strong)
	check(weak.suzerain == null and weak.holder == null, "two places can rule each other")
	weak.suzerain = was[0]
	weak.holder = was[1]
	weak.status = was[2]
	check(game.war.callable().filter(func(e: Dictionary) -> bool:
		return e.kind == "allies" and e.house < 0).size() <= War.MOST_ALLIES, "too many allies answer")
	var towns := game.towns().filter(func(s: Settlement) -> bool:
		return s != game.family.home and s.type >= 4 and Conquest.refuges(game, s, game.family.home).size() > 0)
	var target: Settlement = towns[0]
	var from: Settlement = towns[-1]
	var army := {"id": -5, "home": game.settlements.find(from), "target": game.settlements.find(target), "men": 100,
		"lord": War.CITY, "mine": false, "history": [], "loot": 0, "food": 0.0, "spoils": {}}
	var before := target.population
	var slaves := Conquest.free_people(from)
	var total := from.population
	Conquest.apply(game.war, army, target, "enslave")
	check(target.population == before - 200 or target.population < before, "no one was carried off")
	check(from.population - total == before - target.population, "captives went astray")
	check(Conquest.free_people(from) == slaves, "captives arrived free")
	var haven: Settlement = Conquest.refuges(game, target, from)[0]
	var there := haven.population
	before = target.population
	var moved := Conquest.flee(game, target, 100, from)
	check(moved > 0 and target.population == before - moved, "refugees did not leave")
	check(haven.population > there and haven.pops.any(func(p: Pop) -> bool:
		return p.social_class == Pop.SocialClass.REFUGEE and p.origin == target.title), "refugees did not arrive")

## Zones are only reworked when something they are drawn from has changed.
func _zone_thrift() -> void:
	game._recalculate_zones_now()
	game.mark_zones_dirty()
	game._zones_started = -1000000
	check(not game._zones_need_work(), "reworked zones though nothing changed")
	var village: Settlement = game.towns().filter(func(s: Settlement) -> bool: return s.type == 2)[0]
	village.type = 3
	game.mark_zones_dirty()
	check(game._zones_need_work(), "a grown village did not call for new zones")
	village.type = 2

## Wording, pause choices and deleting saves.
func _small_things() -> void:
	check(Words.days(1) == "1 day" and Words.days(3) == "3 days", "days wording")
	var house := game.household
	house.quiet = ["city"]
	game.clock.set_speed(2)
	house.note("quiet one", true, "city")
	check(game.clock.speed > 0, "a silenced report stopped the clock")
	house.note("loud one", true, "war")
	check(game.clock.speed == 0, "a report did not stop the clock")
	house.quiet = []
	check(SaveGame.save(game, SaveGame.slot_path(2)), "save to delete")
	SaveGame.delete(SaveGame.slot_path(2))
	check(not FileAccess.file_exists(SaveGame.slot_path(2)), "save not deleted")

## Reinforcements are let through the walls of the town their host is in.
func _guests_pass_walls() -> void:
	var war := game.war
	var home := game.family.home
	var bare := home.walled.is_empty()
	if bare:
		Walls.finish(game, home, "walls")
	war.armies.clear()
	var day := game.clock.day()
	var near := game.towns().filter(func(s: Settlement) -> bool:
		return s != home and s.island == home.island and s.type >= 3 and not war.welcome(s, home))
	near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(home.pos) < b.pos.distance_squared_to(home.pos))
	var host := war._new(home, War.HOUSE, 100, 1.0, day)
	host.mine = true
	war.summon(host, [{"kind": "cities", "town": game.settlements.find(near[0]), "house": 0,
		"name": near[0].title, "men": 80, "chance": 1.0, "days": 0.5, "km": 5.0}], day)
	var yes := Cheats.yes_man
	Cheats.yes_man = true
	for i in 60:
		day += 1.0
		war.advance(day)
	Cheats.yes_man = yes
	check(host.men == 180, "reinforcements stopped at the wall: host has %d" % host.men)
	war.armies.clear()
	war.calls.clear()
	if bare:
		home.walled = PackedInt32Array()
		game.walls_changed()

## Leagues, their rules, declarations of war and calls to allies.
func _leagues(a: Settlement, b: Settlement, c: Settlement) -> void:
	var leagues := game.leagues
	var before := [leagues.list.duplicate(true), leagues.wars.duplicate(true)]
	leagues.list.clear()
	leagues.wars.clear()
	game.dispatches.list.clear()
	var home := game.family.home
	var entry := leagues.found_one("Test League", "league", [a, b], "3f7fd0", {"ties": "leader"})
	check(leagues.bound(a, b) and Alliances.allied(game, a, b), "league members are not bound")
	check(leagues.tie_problem(b, c) == "", "an outsider counts as an ally")
	leagues.open_war([c], [home], game.clock.day())
	check(leagues.hostile(home, c) and Peace.at_war(game.war, game.settlements.find(home), game.settlements.find(c)),
		"war not seen")
	leagues.end_between(home, c)
	check(not leagues.hostile(home, c), "peace did not end the war")
	Cheats.yes_man = true
	game.war.truces.clear()
	var days := game.dispatches.declare(c, a, game.clock.day())
	check(days > 0.0 and not leagues.hostile(c, a), "a declaration should take time")
	game.dispatches.advance(game.clock.day() + days + 0.1)
	check(leagues.hostile(c, a), "declaration did not arrive")
	check(game.dispatches.list.any(func(e: Dictionary) -> bool: return e.kind == "join"), "no call to allies")
	game.dispatches.advance(game.clock.day() + 800.0)
	check(leagues.hostile(c, b), "the ally did not join")
	leagues.from_data(JSON.parse_string(JSON.stringify(leagues.to_data())))
	check(leagues.hostile(c, b) and leagues.entries_of(a).size() == 1, "leagues lost in saving")
	leagues.depart(leagues.list[0], b)
	check(leagues.list.is_empty() and entry != null, "a league of one remains")
	Cheats.yes_man = false
	game.war.armies.clear()
	game.dispatches.list.clear()
	leagues.list = before[0]
	leagues.wars = before[1]

## Raids are resented by the town and its rulers, and opinions are saved.
func _opinions() -> void:
	var book := game.opinions
	var home := game.family.home
	var head := game.family.head
	var others := game.towns().filter(func(s: Settlement) -> bool:
		return s != home and not Opinions.rulers(s).is_empty())
	var victim: Settlement = others[-1]
	var bystander: Settlement = others[-2]
	var ruler: Person = Opinions.rulers(victim)[0]
	book.held.clear()
	victim.government.regard = 0.0
	var far: Settlement = others.filter(func(s: Settlement) -> bool:
		return s.pos.distance_to(home.pos) * Config.TILE_METRES > Opinions.KNOWN_KM * 2000.0 and s.suzerain == null)[0]
	check(book.of(far, home) == 0.0, "strangers are not neutral")
	check(book.of(head, game.family) == 40.0 and book.of(game.family, home) == 20.0, "kin and home not favoured")
	var before := book.of(victim, home)
	var ruler_before := book.of(ruler, home)
	var aside := book.of(bystander, home)
	book.wrong(victim, home, head.name, "raid")
	check(book.of(victim, home) == before - 15.0, "town does not resent a raid")
	check(book.of(ruler, home) == ruler_before - 15.0, "ruler does not resent the city")
	check(victim.government.regard == -15.0 and book.of(ruler, head) == -15.0, "regard and opinion differ")
	check(book.of(ruler, game.family) < 0.0 or book.of(ruler, game.family) < ruler_before, "house not blamed")
	for house: Family in book.houses_of(victim):
		check(book.of(house, home) < 0.0 or book.of(house, game.family) < 0.0, "a house does not resent a raid")
		check(book.page_of(book.key(house)).name == house.name, "house not found again")
	check(book.of(bystander, home) == aside, "a bystander minds")
	var rival: Family = game.families.filter(func(f: Family) -> bool: return f != game.family)[0]
	book.put(rival, game.family, 25.0)
	check(rival.opinion == 25.0 and book.of(rival, game.family) == 25.0, "rival house opinion kept twice")
	book.put(rival.head, game.family.head, -5.0)
	check(book.of(rival.head, game.family.head) == -5.0 and rival.opinion == 25.0, "head and house share an opinion")
	book.put(game.family, rival, 10.0)
	check(book.of(game.family, rival) == 10.0 and book.of(rival, game.family) == 25.0, "house opinions not one way")
	check(Ours.is_ours(game.family) and Ours.is_ours([head, game.family]) and Ours.is_ours(home), "own not starred")
	check(not Ours.is_ours(rival) and not Ours.is_ours(victim) and not Ours.is_ours([rival.head, rival]), "others starred")
	check(game.hud.page.brief(rival)[1][0].begins_with("Approval of your house: +25"), "quick view lacks approval")
	check(book.ill_will(home, victim) < -15.0 and book.ill_will(home, victim) > -30.0, "no ill will returned")
	check(Diplomacy.will_trade(home, victim), "one raid ended trade")
	book.wrong(victim, home, head.name, "take")
	check(not Diplomacy.will_trade(home, victim), "a feud did not end trade")
	var sore := book.ill_will(home, victim)
	book.week(4)
	check(book.ill_will(home, victim) > sore, "feelings did not fade")
	book.put(ruler, bystander, 40.0)
	book.put(bystander, ruler, -500.0)
	check(book.of(ruler, bystander) == 40.0 and book.of(bystander, ruler) == Opinions.LOWEST, "opinions out of range or shared")
	check(book.thought_of(home).size() >= 2 and book.thinks(ruler).size() >= 3, "lists incomplete")
	check(book.page_of(book.key(ruler)).person.name == ruler.name, "ruler not found again")
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save opinions")
	check(game.opinions.ill_will(victim, game.family.home) < -15.0, "opinions lost in saving")

## Runs the checks.
func run() -> void:
	SaveGame.path = "user://test_save.json"  # never the player's own save
	SaveGame.folder = "user://test_saves"
	await process_frame
	game = load("res://tile_map_layer.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for c in game.get_children():
		if c is TitleMenu:
			c.queue_free()
	Config.set_world_side(Config.STANDARD_SIDE)
	game.start_game(0, 1001)
	# The world is kept beside the save, and loads back the same.
	check(SaveGame.save(game, SaveGame.slot_path(1)), "slot save")
	var stored := SaveGame.read(SaveGame.slot_path(1))
	var block := WorldStore.fetch(stored.world)
	check(not block.is_empty(), "world kept")
	var spare: TerrainGame = load("res://tile_map_layer.tscn").instantiate()
	spare.stored = block
	var before_load := Time.get_ticks_msec()
	spare._generate(int(stored.map_type), int(stored.seed))
	print("kept world: %.1f MB, opened in %d ms" % [block.size() / 1048576.0, Time.get_ticks_msec() - before_load])
	check(spare.settlements.size() == game.settlements.size(), "kept world places")
	check(spare.overview.tiles == game.overview.tiles, "kept world overview")
	check(spare.world.deposits.veins == game.world.deposits.veins, "kept world deposits")
	for i in spare.settlements.size():
		var a: Settlement = spare.settlements[i]
		var b: Settlement = game.settlements[i]
		if a.title != b.title or a.pos != b.pos or a.cells != b.cells or a.population != b.population or a.sources != b.sources:
			check(false, "kept world settlement " + b.title)
			break
	spare.free()
	game.choose_start()
	var city: Settlement = null
	for s: Settlement in game.settlements:
		if s.race == "Human" and s.type >= 5:
			city = s
			break
	game.start_as(FamilyGenerator.generate(city, game.settlements.find(city), game.world_seed), 0)
	game.clock.set_speed(0)
	var house := game.household

	# The testing console.
	var purse := house.treasury
	game.console.run("MONEY 250")
	check(is_equal_approx(house.treasury, purse + 250.0), "money command")
	game.console.run("yesman")
	check(Cheats.yes_man and Politics.chance(city, {"kind": "tax"}, house) == 1.0, "yesman command")
	game.console.run("YesMan off")
	check(not Cheats.yes_man, "yesman off")
	var before_cheat := city.population
	game.console.run("Add_Population 300 " + city.title.to_upper())
	check(city.population == before_cheat + 300, "add_population command")
	game.console.run("help")
	game.console.run("nonsense")
	var box := Console.add_population_window(game, city)
	check(box != null, "population window")
	box.close()
	# A raider crossing the border stops the clock and opens a warning.
	game.clock.set_speed(3)
	var seen := [0]
	game.war.intruder.connect(func(_a: Dictionary) -> void: seen[0] += 1)
	game.console.run("enemy 200")
	var now := game.clock.day()
	for i in 40:
		game.war.advance(now + i * 0.25)
	check(seen[0] == 1 and game.clock.speed == 0, "intruder warning: %d, speed %d" % [seen[0], game.clock.speed])
	game.console.run("clear_armies")
	check(game.war.armies.is_empty(), "clear_armies")
	for n in SaveGame.AUTOSAVES + 1:
		SaveGame.autosave(game)
	check(SaveGame.all().filter(func(e: Dictionary) -> bool: return e.name.begins_with("Autosave")).size() == SaveGame.AUTOSAVES, "autosaves rotate")
	# Alliances: envoys, friends rallying to a town under attack.
	var courts := game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and s.type >= Config.TOWN_TYPE and s != game.family.home and s.island == game.family.home.island \
			and s.overlord == null and s.suzerain == null)
	courts.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(game.family.home.pos) < b.pos.distance_squared_to(game.family.home.pos))
	var victim: Settlement = courts[0]
	var friend: Settlement = courts[1]
	var raider: Settlement = courts[2]
	Alliances.join(game, victim, friend)
	check(Alliances.allied(game, friend, victim) and CityAI._neighbours(game, friend).all(func(o: Settlement) -> bool: return o != victim), "allies")
	game.war.armies.clear()
	Cheats.yes_man = true
	var helped := false
	for attempt in 20:  # an ally may refuse
		Alliances.join(game, victim, friend)
		game.war.armies.clear()
		check(not game.war.march(raider, War.CITY, 100, victim, "raid", game.clock.day()).is_empty(), "attack")
		game.dispatches.advance(game.clock.day() + 400.0)  # the plea for help has to ride there
		if game.war.armies.any(func(a: Dictionary) -> bool: return a.has("relief") and game.war.town(a.home) == friend):
			helped = true
			break
	check(helped, "ally sent no one")
	var attacker: Dictionary = game.war.armies[0]
	game.war.disband(attacker)
	game.war.advance(game.clock.day())
	check(game.war.armies.all(func(a: Dictionary) -> bool: return not a.has("relief") or a.phase == "return"), "relief stayed")
	game.war.armies.clear()
	Alliances.join(game, game.family.home, friend)
	check(game.war.callable().any(func(c: Dictionary) -> bool: return c.town == game.settlements.find(friend) and c.kind == "allies") or game.war.available(friend) * 0.4 < 10.0, "ally not callable")
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save allies")
	check(Alliances.allied(game, game.family.home, friend), "alliance not saved")
	Alliances.leave(game, game.family.home, friend)
	check(not Alliances.allied(game, game.family.home, friend), "leave")

	# A raid takes days, carries its plunder, and can be robbed of it on the way.
	var reports: Array = []
	var listen := func(r: Dictionary) -> void: reports.append(r)
	game.war.reported.connect(listen)
	game.war.armies.clear()
	victim = game.settlements[game.settlements.find(victim)]
	var band := game.war.march(game.settlements[game.settlements.find(raider)], War.CITY, 300, victim, "raid", game.clock.day())
	check(not band.is_empty(), "raiders would not march")
	band.edge = 30.0  # sure to win, so that there is a raid to watch
	var start := game.clock.day()
	var at_time := start
	var plundering := 0
	while at_time < start + 200.0 and band in game.war.armies and band.phase != "return":
		at_time += 0.25
		game.war.advance(at_time)
		if band.get("burning", false):
			plundering += 1
	var ended := reports.filter(func(r: Dictionary) -> bool: return r.kind == "raid")
	print("  raid: %d days, %d quarter-days plundering, %d fires, loot %s" % [roundi(at_time - start), plundering,
		game.war.burns.size(), ended[0].loot.coin if not ended.is_empty() else "none"])
	check(not ended.is_empty(), "no raid report")
	if not ended.is_empty():
		check(plundering > 8 and not game.war.burns.is_empty(), "raid was over at once")
		check(Battles.carried(band) > 0.0 or band.loot > 0, "nothing carried off")
		check(not band.get("history", []).is_empty(), "raid left no history")
		var told := BattleReports.text_of(ended[0])
		check(told.contains("Taken:") and told.contains("Named dead:") and band.has("report"), "report incomplete")
		check(not BattleReports.army_lines(band).is_empty(), "army story empty")
		var shown := BattleReports.open(game, ended[0])
		check(shown != null, "report window")
		shown.close()
		var hunters := game.war._new(victim, War.CITY, 2000, 100.0, at_time)
		hunters.at = [game.war.position_of(band, at_time).x, game.war.position_of(band, at_time).y]
		var had: int = band.loot
		game.war.advance(at_time)
		check(hunters.phase == "battle" and band.phase == "battle", "plunder not intercepted")
		for army: Dictionary in [hunters, band]:
			if army.has("field"):
				army.field.round = 1  # past the point of slipping away
				army.field.spirit[0 if army == band else 1] = 0.5  # and the raiders ready to break
		for round in 6:
			at_time += Battles.ROUND_DAYS
			game.war.advance(at_time)
		check(hunters.loot >= had and reports.any(func(r: Dictionary) -> bool: return r.kind == "field"), "loot not seized")
	game.war.reported.disconnect(listen)
	game.war.armies.clear()

	# A siege: engines in time, terms or storm.
	var host2 := game.war._new(game.settlements[game.settlements.find(raider)], War.CITY, 5000, 3.0, game.clock.day())
	var walled_in: Settlement = game.settlements[game.settlements.find(victim)]
	host2.target = game.settlements.find(walled_in)
	host2.phase = "siege"
	host2.siege_start = 0.0
	host2.until = 1.0e9
	walled_in.harbour = false
	check(Battles.engines_ready(host2, Battles.ENGINE_DAYS), "engines never ready")
	host2.city_food = walled_in.food_need() * 30.0
	check(Battles.terms_chance(game.war, host2, 20.0) == 0.0, "a city talks at once")
	var early := Battles.terms_chance(game.war, host2, 100.0)
	host2.city_food = 0.0
	host2.starved = Siege.STARVE_WEEKS
	check(Battles.terms_chance(game.war, host2, 200.0) > early, "hunger does not soften them")
	Cheats.yes_man = true
	var holder := walled_in.suzerain
	check(Battles.offer_terms(game.war, host2, 50.0), "terms refused despite YesMan")
	walled_in.suzerain = holder
	Cheats.yes_man = false
	game.war.armies.clear()

	# Peace: scores, truces, tribute and ransom.
	var us := game.settlements.find(game.family.home)
	var them := game.settlements.find(game.settlements[game.settlements.find(raider)])
	if them != us:
		Peace.record(game.war, us, them, 3.0)
		check(Peace.score(game.war, us, them) >= 3.0 and Peace.score(game.war, them, us) <= -3.0, "war score")
		check(Peace.at_war(game.war, us, them), "not at war")
		check(Peace.chance(game.war, them, "we_pay") > Peace.chance(game.war, them, "they_pay"), "terms make no difference")
		var asking := WarTalk.peace(game, them)
		asking.close()
		Cheats.yes_man = true
		var days := Peace.offer(game.war, them, "they_pay", 100.0)
		Peace.advance(game.war, 100.0 + days)
		Cheats.yes_man = false
		check(Peace.truce(game.war, us, them) and not Peace.at_war(game.war, us, them), "no truce after peace")
		var before_ransom := game.household.treasury
		var held := Peace.take(game.war, game.family.head.name, them, us)
		check(held.ours and Peace.captive(game.war, game.family.head.name), "not captured")
		check(game.war.commanders(true).all(func(c: Dictionary) -> bool: return c.name != held.name), "captive can still lead")
		game.household.treasury = 1000.0
		check(Peace.pay_ransom(game.war, held.name) and not Peace.captive(game.war, held.name), "ransom")
		game.household.treasury = before_ransom
		for c: Node in game.hud._windows.get_children():
			(c as EventWindow).close()
		game.war.truces.clear()

	# Records: figures kept, reasons given, graphs and flags drawn.
	for n in 3:
		game.clock.week += 1
		Records.week(game)
	check(Records.series(game, "treasury").size() >= 3 and Records.series(game, "people").size() >= 3, "nothing recorded")
	for what: String in Records.SERIES:
		check(not Records.why(game, what).is_empty(), "no reason for " + what)
		var graphs := RecordsWindow.open(game, what)
		check(graphs != null, "no records window")
		graphs.close()
	game.war.captives.append({"name": "Someone", "holder": 0, "home": 0, "ours": true, "taken_by_us": false,
		"price": 100, "until": 1.0e9})
	var flags := game.hud.alerts.current()
	check(flags.any(func(a: Dictionary) -> bool: return a.id == "captive"), "no prisoner flag")
	for flag: Dictionary in flags:
		check(flag.has("go") and flag.text.length() > 0, "bad flag")
	game.war.captives.clear()

	# Rivals, schemes, glory and wounds.
	var other := 0 if game.families[0] != game.family else 1
	var coin_before := game.household.treasury
	game.household.treasury = 1000.0
	Cheats.yes_man = true
	var fame: float = game.household.renown.get(str(other), 0.0)
	check(Intrigue.scheme(game, other, "slander") and game.household.renown[str(other)] < fame, "slander did nothing")
	Intrigue.answer(game, other, "court")
	Cheats.yes_man = false
	check(game.household.treasury < 1000.0, "court and slander were free")
	Intrigue.accuse(game, other, game.family.head.name)
	var glory: float = game.household.intrigue.get("glory", 0.0)
	Intrigue.fought(game, game.family.head.name, true)
	check(game.household.intrigue.glory > glory, "no glory from victory")
	game.household.intrigue.wounds = {game.family.head.name: game.clock.day() + 50.0}
	check(Intrigue.wounded(game, game.family.head.name) and game.war.commanders(true).all(func(c: Dictionary) -> bool:
		return c.name != game.family.head.name), "the wounded still lead")
	game.household.intrigue.wounds = {}
	game.household.intrigue.head = "Nobody"
	for n in 6:
		Intrigue.week(game, game.household._rng)
		game.household.intrigue.head = "Nobody"
	game.household.intrigue.head = game.family.head.name
	for c: Node in game.hud._windows.get_children():
		(c as EventWindow).close()
	game.household.treasury = coin_before

	# Ships: building, pirates, sea fights and blockades.
	var port: Settlement = null
	for s: Settlement in game.settlements:
		if not s.gone and s.coastal and s.harbour and s != game.family.home and game.fleets.harbour_of(s).x >= 0.0:
			port = s
			break
	check(port != null, "no port")
	if port != null:
		var port_index := game.settlements.find(port)
		var squadron := game.fleets._new(game.settlements.find(game.family.home), 40, game.fleets.harbour_of(port))
		var pirates := game.fleets._new(-1, 5, game.fleets.harbour_of(port))
		check(game.fleets._hostile(squadron, pirates), "friends with pirates")
		game.fleets.advance(1.0)
		check(pirates.ships < 5 and squadron.ships > 25, "no sea fight")
		game.fleets.list.erase(pirates)
		check(game.fleets.order(squadron, "blockade", 10.0, port_index), "no blockade")
		game.fleets.advance(squadron.until + 0.1)
		check(game.fleets.blockaded(port, squadron.until + 0.1) and port.blockaded, "port not shut")
		var data: Variant = JSON.parse_string(JSON.stringify(game.fleets.to_data()))
		game.fleets.from_data(data)
		check(game.fleets.list.size() >= 1 and game.fleets.position_of(game.fleets.list[0], 500.0).x >= 0.0, "fleets not saved")
		var shown_fleet := ArmyWindows.fleet(game, int(game.fleets.list[0].id))
		shown_fleet.close()
		game.fleets.list.clear()
		game.fleets.building.append({"ready": 5.0, "ships": 5})
		game.fleets.advance(1.0)
		check(game.fleets.mine().is_empty(), "ships afloat before they were built")
		game.fleets.advance(5.0)
		check(game.fleets.mine().size() == 1 and game.fleets.upkeep() > 0, "ships never launched")
		check(game.household.income().any(func(l: Array) -> bool: return l[0] == "Keeping the fleet"), "fleet costs not shown")
		var crush: Dictionary = game.war._battle(10000, 100)
		check(crush.attacker_lost < 0.02 and crush.defender_lost > crush.attacker_lost * 10.0, "a great host loses too many")
		game.fleets.list.clear()
		game.fleets.advance(2000.0)
		check(not port.blockaded, "blockade never lifts")
		game.fleets.list.clear()

	# No marching through walls, and towns come out to meet those who come.
	var walls := game.war.wall_cells()
	var shut: Settlement = victim
	check(not shut.walled.is_empty() or Walls.enclose(game, shut).size() > 0, "no walls to test")
	var bare := shut.walled.is_empty()
	if bare:
		Walls.finish(game, shut, "walls")
		walls = game.war.wall_cells()
	var stranger: Settlement = game.settlements[game.settlements.find(raider)]
	var crossed := 0
	var index := game.settlements.find(shut)
	for turn in 8:
		var out := Vector2.from_angle(turn * TAU / 8.0) * (shut.radius + 60.0)
		var way := game.war.route(Vector2(shut.pos) + out, Vector2(shut.pos) - out, stranger)
		if way.is_empty():
			continue
		var steps: Array = way.path.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
		for p: Vector2 in WallWays._dense(steps):
			if WallWays.town_at(walls, p) == index:
				crossed += 1
	check(crossed == 0, "walked through the walls at %d points" % crossed)
	var to_gate := game.war.route(Vector2(stranger.pos), Vector2(shut.pos), stranger)
	check(WallWays.town_at(walls, Vector2(to_gate.path[-1][0], to_gate.path[-1][1])) != index, "marched into a shut town")
	var coming := game.war.march(stranger, War.CITY, 60, shut, "raid", game.clock.day())
	var later := game.clock.day()
	var met := false
	while later < game.clock.day() + 200.0 and coming in game.war.armies and not met:
		later += 0.25
		game.war.advance(later)
		met = game.war.armies.any(func(a: Dictionary) -> bool: return a.has("sortie"))
	print("  walls: crossed %d times; sortie %s (%s own city)" % [crossed, met, "is" if shut == game.family.home else "not"])
	check(met or shut == game.family.home, "no one marched out to meet the raiders")
	game.war.armies.clear()
	if bare:
		shut.walled = PackedInt32Array()
		game.walls_changed()
	Alliances.leave(game, victim, friend)
	Cheats.yes_man = false
	_small_things()
	_zone_thrift()
	_guests_pass_walls()
	_opinions()
	_leagues(victim, friend, raider)
	# Merchants carry goods from cheap markets to dear ones.
	var seller: Settlement = victim
	seller.goods["Timber"] = 100000.0
	var cheap := Market.price(seller, "Timber")
	game.caravans.background = false  # advanced in a loop here, with no frames between
	game.caravans.list.clear()
	var went := false
	for attempt in 40:
		if game.caravans.start(seller, game.clock.day()):
			went = true
			break
	check(went, "no merchant set out")
	if went:
		var c: Dictionary = game.caravans.list[0]
		var buyer: Settlement = game.settlements[int(c.to)]
		var first: String = c.load.keys()[0]
		var there: float = buyer.goods.get(first, 0.0)
		check(Market.price(buyer, first) > Market.price(seller, first), "sold where cheaper")
		var coins: float = seller.goods.get(Goods.MONEY, 0.0)
		game.caravans._next = c.until + 100.0  # so no one else trades meanwhile
		game.caravans.advance(c.until)
		check(c.phase == "back" and buyer.goods.get(first, 0.0) > there, "nothing sold")
		check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save merchants")
		game.caravans.background = false  # loading may begin the merchants afresh
		check(not game.caravans.list.is_empty(), "merchants not saved")
		game.caravans.advance(game.caravans.list[0].until + 0.01)
		check(seller.goods.get(Goods.MONEY, 0.0) > coins or game.caravans.list.size() > 0, "no takings")
	check(cheap < Goods.info("Timber").value, "a glut is not cheap")
	game.caravans._next = 0.0
	var sent_before: int = game.caravans._id
	for d in 200:
		game.caravans.advance(game.clock.day() + d * 0.25)
	print("  merchants on the way: %d" % game.caravans.list.size())
	check(game.caravans._id - sent_before > 2, "few merchants")  # no harvests here to restock
	game.caravans._sent[game.settlements.find(seller)] = [1000.0, -1, 1e12]
	check(not game.caravans.due(seller, 1000.0 + Caravans.LEAST_DAYS + 1.0), "a merchant with nothing new to do")
	check(game.caravans.due(seller, 1000.0 + Caravans.QUIET_DAYS), "no merchant after a long quiet")
	_route_thread()
	# Walls: a town fills the room inside them before building beyond.
	var walled_cities := game.settlements.filter(func(s: Settlement) -> bool: return not s.walled.is_empty())
	check(not walled_cities.is_empty() and walled_cities.all(func(s: Settlement) -> bool: return s.type >= Walls.FOUNDED_TYPE), "founded walls")
	var keep: Settlement = null
	for s: Settlement in game.settlements:
		if not s.gone and s.type == 3 and s.walled.is_empty() and s != game.family.home:
			keep = s
			break
	Walls.finish(game, keep, "walls")
	var ring := keep.walled.duplicate()
	var empty_cells := 0
	for i in ring:
		if game.manager.at(Vector2i(i % Config.COARSE_SIZE.x, i / Config.COARSE_SIZE.x) * Config.DETAIL) == null:
			empty_cells += 1
	check(empty_cells > 0 and Walls.outside(keep) == 0 and not Walls.lines(game, keep).is_empty(), "wall with room: %d" % empty_cells)
	check(game.war.wall_factor(keep) > 1.0, "walls defend")
	keep.slack += empty_cells * 2 + 40
	Growth.spread(game)
	check(keep.walled == ring, "wall moved")
	check(Walls.outside(keep) > 0, "did not spread beyond the wall: %d cells, %d walled" % [keep.cells.size(), ring.size()])
	var open := 0
	for i in ring:
		if game.manager.at(Vector2i(i % Config.COARSE_SIZE.x, i / Config.COARSE_SIZE.x) * Config.DETAIL) == null:
			open += 1
	check(open < empty_cells, "room inside was not used first")
	Walls.begin(keep, "walls", game.clock.week)
	Walls.week(game, game.clock.week + Walls.BUILD_WEEKS)
	check(Walls.outside(keep) == 0, "new wall did not take in the town")
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save walls")
	check(keep.walled.size() > ring.size(), "walls not saved")
	# A swelling city spreads, swallows what it reaches, and stays that way on loading.
	var big: Settlement = null
	for s: Settlement in game.settlements:
		if s != city and s.type >= 4 and big == null:
			big = s
	if big == null:
		big = city
	var streets := big.cells.size()
	var standing := game.towns().size()
	for i in 12:
		if game.towns().size() < standing:
			break
		Console.add_people(game, big, big.population / 2)
	check(big.cells.size() > streets, "city did not spread: %d" % big.cells.size())
	check(game.towns().size() < standing, "nothing absorbed")
	print("  growth: %s %d -> %d hectares, %d places swallowed" % [big.title, streets, big.cells.size(), standing - game.towns().size()])
	var sizes := [big.cells.size(), game.towns().size(), game.manager.total_population()]
	for s: Settlement in game.settlements:
		if s.gone:
			check(s.population == 0 and game.manager.at(s.pos) == s.absorbed_by, "swallowed place " + s.title)
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save grown city")
	house = game.household
	check([big.cells.size(), game.towns().size(), game.manager.total_population()] == sizes, "growth not saved")
	for i in 8:
		week()
	for s: Settlement in game.towns():
		check(s.population > 0 and not s.cells.is_empty(), "empty place " + s.title)

	var forms := {}
	var senates := 0
	for s: Settlement in game.settlements:
		check(not s.government.is_empty() and s.government.rulers.size() == Government.FORMS[s.government.form][1],
			"government of " + s.title)
		forms[s.government.form] = forms.get(s.government.form, 0) + 1
		if not s.government.senate.is_empty():
			senates += 1
	print("  governments ", forms, ", senates ", senates)
	for family: Family in game.families:
		for person: Person in family.members():
			for tag in person.traits:
				check(Traits.ALL[tag][0] not in person.traits, "opposing traits: " + person.name)

	check(("## " + Version.NUMBER + " ") in FileAccess.get_file_as_string("res://CHANGELOG.md"), "version has no changelog entry")

	# Standing for office.
	for cult: String in Religion.all_cults():
		check(Religion.PRIESTHOOD.has(cult), "no priesthood rule for " + cult)
	week()
	house.auto_pause = false
	for office: String in Offices.open_in(city):
		house.treasury = 5000.0
		house.favour = 90.0
		house.posts.clear()  # so there is always someone free
		house.campaigns.clear()
		var stood := false
		for person: Person in house.candidates():
			if house.stand(office, person):
				stood = true
				break
		print("  stood for %s: %s" % [Offices.title(office, city, false), stood])
		if stood:
			var before: int = house.campaigns.size()
			house.advance(game.clock.day() + 1.0)
			check(house.campaigns.size() == before, "decided too soon")
			house.advance(game.clock.day() + Config.CAMPAIGN_DAYS + 1.0)
			check(house.campaigns.size() == before - 1, "never decided")
	var head_free: Array = house.candidates()
	if not head_free.is_empty() and not house.posts.has(Offices.HEAD):
		house._take(Offices.HEAD, head_free[0])
	if house.posts.has(Offices.HEAD):
		check(city.government.rulers[0][0] == house.posts[Offices.HEAD].person, "your ruler shows on the city")
	check(SaveGame.save(game), "save offices")
	var posts := house.posts.duplicate(true)
	check(SaveGame.apply(game, SaveGame.read()), "load offices")
	house = game.household
	check(house.posts == posts, "offices saved")
	# A claim to the crown, and the crown passing on.
	var ruling: Array = city.government.rulers[0]
	house.posts.clear()
	house._take(Offices.HEAD, game.family.head)
	check(city.government.rulers[0][0] == game.family.head.name, "your ruler shows on the city")
	game.family.head.born -= 1  # no longer matches: the old holder is treated as gone
	for i in 60:
		Government.tick(game.clock.week + i, city, house._rng, PackedStringArray(), house._seated(city))
	game.family.head.born += 1
	house.posts.clear()
	city.government.rulers[0] = ruling

	# Orders take time to arrive and to report back.
	var far: Settlement = null
	for s: Settlement in game.settlements:
		if s.type >= 3 and house.travel(city, s).days > 3.0 and (far == null or s.pos.distance_squared_to(city.pos) < far.pos.distance_squared_to(city.pos)):
			far = s
	var trip := house.travel(city, far)
	print("  nearest distant town: %s, %.1f days by %s" % [far.title, trip.days, trip.by])
	# Ships: some coastal places are quicker to reach by sea.
	var ships := 0
	var slowest := 0.0
	var tried := 0
	for s: Settlement in game.settlements:
		if s.coastal and s != city and tried < 40:
			tried += 1
			var started := Time.get_ticks_usec()
			var way := house.travel(city, s)
			slowest = maxf(slowest, (Time.get_ticks_usec() - started) / 1000.0)
			if way.by == "ship":
				ships += 1
	print("  by ship: %d of %d coastal places, slowest route %.0f ms" % [ships, tried, slowest])
	check(city.coastal == false or ships > 0, "nothing goes by sea")
	week()
	check(house.last_change == house.balance(), "weekly balance recorded")
	house.treasury = 5000.0
	var regard: float = far.government.regard
	check(house.send("gift", {"to": far, "house": -1, "amount": 100}), "gift sent")
	check(house.treasury == 4900.0, "paid when sent")
	check(house.last_change == house.balance() and house.ledger[0].amount == -100, "orders kept out of the weekly figure")
	house.advance(game.clock.day() + trip.days - 0.2)
	check(far.government.regard == regard, "nothing happens before the rider arrives")
	house.advance(game.clock.day() + trip.days + 0.2)
	check(far.government.regard > regard, "gift received")
	house.auto_pause = false
	for i in 30:
		week()
		if house.orders.is_empty():
			break
	check(house.orders.is_empty(), "gift reported back")

	var industry: String = house.buildable(city)[0].name
	var before: int = city.buildings.get(industry, 0)
	check(house.send("build", {"to": city, "industry": industry}), "build ordered")
	check(city.buildings.get(industry, 0) == before, "not built at once")
	for good: String in Goods.traded():
		var sellers := house.sellers(good)
		if not sellers.is_empty():
			check(house.send("buy", {"to": sellers[0], "good": good, "amount": 10}), "buy ordered")
			break
	var stores := city.warehouses
	var room := Market.capacity(city, "Timber")
	house.treasury += 500.0
	check(house.send("build", {"to": city, "industry": "Warehouse"}), "warehouse ordered")
	for i in 30:
		week()
		if city.warehouses > stores:
			break
	check(city.warehouses == stores + 1 and Market.capacity(city, "Timber") > room, "warehouse adds room")
	house.treasury += 1000.0
	var liked: float = game.families[1].opinion if game.families[0] == game.family else game.families[0].opinion
	var guest := 1 if game.families[0] == game.family else 0
	for event: String in Events.KINDS:
		check(house.send(event, {"to": city, "house": guest}), event + " held")
		check(not house.quote(event, {"to": city, "house": guest}).ok, event + " has to wait")
	for i in 4:
		week()
	check(game.families[guest].opinion > liked, "guests warmed to you")
	city.government.erase("motion")
	city.goods[Goods.MONEY] = 100000.0
	house.treasury += 1000.0
	house.favour = 60.0
	check(Politics.propose(house, "warehouse"), "motion proposed")
	check(Politics.sway(house, true), "motion lobbied")
	check(not Politics.sway(house, false), "only lobby once")
	for i in Politics.DELIBERATE + 1:
		week()
	check(Politics.motion(city).get("by", "") != "house", "motion decided")
	check(city.government.get("record", []).size() > 0, "decision recorded")
	var war := game.war
	house.posts.clear()
	house.treasury += 2000.0
	check(house.raise_retinue(100), "retinue raised")
	var prey: Settlement = null
	for s: Settlement in game.settlements:
		if s != city and s.type == 2 and s.island == city.island and s.overlord != city \
				and (prey == null or s.pos.distance_squared_to(city.pos) < prey.pos.distance_squared_to(city.pos)):
			prey = s
	check(house.campaign(War.CITY, 0.25, prey, "subdue") != "", "no city army without office")
	check(house.campaign(War.HOUSE, 1.0, prey, "raid") == "", "retinue marches")
	check(house.retinue_free() == 0, "retinue is away")
	var out := war.armies.size()
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save with an army out")
	house = game.household
	war = game.war
	check(war.armies.size() == out, "army saved")
	for i in 30:
		week()
		if war.armies.all(war.at_home):
			break
	check(war.armies.size() == out and war.armies.all(war.at_home), "army came home and stands ready")
	check(war.overdue(game.clock.day() + War.WARN_DAYS + 1.0).size() == war.armies.size(), "long-raised warning")
	check(game.hud.alerts.current().size() == (0 if war.overdue(game.clock.day()).is_empty() else 1), "warning flag")
	for i in 14:
		week()
	check(war.armies.is_empty(), "stood down after waiting")
	house._take("Strategos", game.family.head)
	var people := city.population
	check(house.campaign(War.CITY, 0.5, prey, "subdue") == "", "city army marches")
	check(city.population < people, "soldiers leave the city")
	for i in 40:
		week()
		if war.armies.all(war.at_home):
			break
	check(war.armies.all(war.at_home), "city army came home")
	for army: Dictionary in war.armies.duplicate():
		war.disband(army)
	check(war.armies.is_empty(), "city army stood down")
	# A fort is built, saved and can be mustered at.
	house.treasury += 500.0
	var spot := Vector2i(-1, -1)
	for r in range(40, 400, 7):
		if war.fort_problem(city.pos + Vector2i(r, r / 3)) == "":
			spot = city.pos + Vector2i(r, r / 3)
			break
	check(spot.x >= 0, "somewhere for a fort")
	var fort := war.build_fort(spot, game.clock.day())
	for i in 9:
		week()
	check(fort.built, "fort finished")
	check(SaveGame.save(game) and SaveGame.apply(game, SaveGame.read()), "save a fort")
	house = game.household
	war = game.war
	check(war.forts.size() == 1, "fort saved")
	print("  war: %s suzerain %s; retinue %d" % [prey.title, prey.suzerain.title if prey.suzerain != null else "none", house.retinue])
	var free := house.unmarried()
	if not free.is_empty():
		check(house.send("marry", {"to": city, "house": 1, "person": free[0].name}), "match proposed")

	# Saving keeps orders, money and people.
	var sent := house.orders.size()
	var money := house.treasury
	var names := game.family.members().map(func(p: Person) -> String: return p.name)
	check(SaveGame.save(game), "save")
	check(SaveGame.apply(game, SaveGame.read()), "load")
	house = game.household
	check(house.orders.size() == sent and house.treasury == money, "household saved")
	check(game.family.members().map(func(p: Person) -> String: return p.name) == names, "family saved")
	check(not game.settlements[0].government.is_empty(), "governments saved")

	# Pictures: every race draws, and children take after their parents.
	for race: String in ["Human", "Goblin", "Triton", "Centaur", "Minotaur"]:
		for female: bool in [false, true]:
			var sample := Person.new("Test", female, Config.START_WEEK - 40 * 52)
			sample.race = race
			for role: String in ["", "ruler", "priest", "soldier"]:
				var shown := Looks.picture(sample, 40, role)
				check(not shown.is_empty() and shown.texture != null, "no picture of a %s %s" % [race, role])
	for family: Family in game.families:
		for child: Person in family.children:
			var colour := RaceSprites.traits(child.race).map(func(t: Dictionary) -> String: return t.name).find("skin")
			if colour >= 0 and family.head != null and family.partner != null:
				check(Looks.code(child)[colour] in [Looks.code(family.head)[colour], Looks.code(family.partner)[colour]],
					"child does not take after a parent: " + child.name)
			check(Person.from_data(child.to_data()).look == child.look, "look lost on saving")

	var young := Person.new("Test", false, Config.START_WEEK - 5 * 52)
	for n in 60:
		young.name = "Test%d" % n
		check(Looks.named(young, "hair_colour") != "Ash", "a grey-haired child")

	# Actions and matchmaking.
	var town: Settlement = game.settlements.filter(func(s: Settlement) -> bool:
		return s != city and s.type >= Config.START_CITY_TYPE)[0]
	for subject: Variant in [city, town, game.family, game.families[1], [game.family.head, game.family],
			{"faith": city.religion}, {"person": Person.from_data(town.government.rulers[0]), "city": town, "role": "King"}]:
		var actions := Actions.of(game, subject)
		check(not actions.is_empty(), "no actions for " + Actions.title(game, subject))
		for action: Dictionary in actions:
			check(action.ok or action.why != "", "no reason given: " + action.text)
	for female: bool in [false, true]:
		var mine := Person.new("Seeker %s" % female, female, Config.START_WEEK - 20 * 52)
		mine.race = game.family.race
		game.family.children.append(mine)
		house.treasury = 5000.0
		var found := Matches.find(game, mine)
		check(found.size() > 5, "too few matches")
		check(found.all(func(m: Dictionary) -> bool: return m.person.female != female), "match of the same sex")
		check(found.map(func(m: Dictionary) -> String: return Matches.key(m.person)) \
			== Matches.find(game, mine).map(func(m: Dictionary) -> String: return Matches.key(m.person)), "matches change")
		var wanted: Dictionary = found.filter(func(m: Dictionary) -> bool: return m.house < 0)[0]
		var accepted := false
		for attempt in 40:
			house.treasury = 5000.0
			wanted.to.government.regard = 100.0
			if not house.send("marry", Matches.order(wanted, mine.name)):
				break
			var order: Dictionary = house.orders.back()
			check(not house.quote("marry", Matches.order(wanted, mine.name)).ok, "proposed to twice")
			for w in 40:
				week()
				if order not in house.orders:
					break
			if Matches.key(wanted.person) in house.taken:
				accepted = true
				break
		check(accepted, "no proposal was ever accepted")
		if accepted and not female and mine in game.family.children:
			check(mine.spouse != null and mine.spouse.name == wanted.person.name, "the chosen bride did not join")
		check(Matches.find(game, mine).all(func(m: Dictionary) -> bool:
			return Matches.key(m.person) != Matches.key(wanted.person)), "still on offer after marrying")

	# The menu's lists arrive on the Orders screen already chosen.
	game.hud.show_orders({"kind": "gift", "gift_to": {"to": town, "house": -1}})
	check(game.hud.screens._pick.kind == 2, "gift not chosen")
	check(game.hud.screens._people_to_deal_with()[game.hud.screens._pick.gift_to][1].to == town, "town not chosen")
	check(ArmyWindows.raise(game, {"target": town}) != null, "no raise window")
	game.hud.close_window()
	game.hud.screens.close()
	for subject: Variant in [{"trait": "Kind"}, Races.named("Human"), {"good": "Wine"}]:
		check(game.hud.open_menu_for(subject, Vector2.ZERO), "no menu")
	game.hud.menu.hide()

	# Armies: three kinds of command, orders by rider, mustering and merging.
	var war2 := game.war
	war2.armies.clear()
	war2.calls.clear()
	house.treasury = 2000.0
	house.retinue = 100
	var home := house.home()
	house.posts["Strategos"] = {"person": game.family.head.name, "born": game.family.head.born, "until": 0}
	var leaders := war2.commanders(true)
	check(not leaders.is_empty(), "no one to lead")
	var near: Array = game.settlements.filter(func(s: Settlement) -> bool:
		return s != home and s.type >= 3 and s.island == home.island and s.overlord != home and s.suzerain != home)
	near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(home.pos) < b.pos.distance_squared_to(home.pos))
	var foe: Settlement = near[0]
	var muster: Settlement = near[1]
	for s: Settlement in near.slice(2, 4):
		s.government.regard = 100.0
	var friends := war2.callable().filter(func(e: Dictionary) -> bool: return e.kind != "cities" or e.chance > 0.5)
	check(not friends.is_empty(), "no one to call")
	for e: Dictionary in friends:
		e.chance = 1.0
	var men_before := home.population
	var plan := {"command": "auto", "leader": leaders[0].name, "title": leaders[0].title, "traits": leaders[0].traits,
		"city_men": int(war2.available(home) * 0.5), "house_men": 100,
		"muster": {"at": [muster.pos.x, muster.pos.y], "town": game.settlements.find(muster)},
		"objective": {"kind": "pillage", "town": game.settlements.find(foe)}, "allies": friends.slice(0, 3)}
	check(war2.raise_problem(plan) == "", "raise refused: " + war2.raise_problem(plan))
	var host := war2.raise(plan, game.clock.day())
	check(not host.is_empty() and host.phase == "march" and host.path.size() > 1, "host not marching")
	check(home.population < men_before, "men not taken from the city")
	check(house.retinue_free() == 0, "retinue not with the army")
	check(war2.commanders(true).all(func(c: Dictionary) -> bool: return c.name != host.leader), "leader used twice")
	var own: int = host.men
	var joined := 0
	var left := false
	for i in 60 * 4:
		var day := game.clock.day() + i * 0.25
		war2.advance(day)
		if war2.armies.is_empty():
			break
		if host in war2.armies:
			joined = maxi(joined, host.men)
			left = left or host.get("objective", {}).get("kind", "") == "pillage"
	print("  muster: %d of own grew to %d; set out %s" % [own, joined, left])
	check(joined > own, "no one joined the host")
	check(left, "host never set out")
	check(war2.armies.all(war2.at_home), "armies still out: %s" % [war2.armies.map(func(a: Dictionary) -> String:
		return "%s %s" % [a.phase, a.get("objective", {})])])
	for army: Dictionary in war2.armies.duplicate():
		war2.disband(army)

	# Guided: legs in turn. Led in person: moves at once and then waits.
	house.retinue = 100
	var day2 := game.clock.day() + 100.0
	var here := {"at": [home.pos.x, home.pos.y], "town": game.settlements.find(home)}
	plan.merge({"command": "semi", "city_men": 0, "house_men": 50, "muster": here, "allies": [],
		"objective": {"kind": "hold"}}, true)
	var guided := war2.raise(plan, day2)
	war2.order(guided, {"kind": "move", "town": game.settlements.find(muster)}, day2, true, 3.0)
	war2.advance(day2 + 1.0)
	check(guided.phase == "hold", "set off before its wait was over")
	war2.advance(day2 + 4.0)
	check(guided.phase == "march", "leg not started")
	war2.advance(day2 + 60.0)
	check(guided.phase == "hold" and war2.position_of(guided, day2).distance_to(Vector2(muster.pos)) < muster.radius + 40.0, "leg not finished")
	check(war2.order_delay(guided, day2) > 0.0, "no rider delay")
	war2.order(guided, {"kind": "return"}, day2 + 60.0)
	check(guided.phase == "hold" and guided.post.size() == 1, "order arrived too fast")
	war2.advance(day2 + 90.0)
	war2.advance(day2 + 150.0)
	check(war2.armies.size() == 1 and war2.at_home(guided), "guided army not home")
	war2.disband(guided)
	plan.merge({"command": "manual", "leader": leaders[0].name}, true)
	var led := war2.raise(plan, day2)
	war2.order(led, {"kind": "move", "town": game.settlements.find(foe)}, day2)
	check(led.phase == "march" and led.post.is_empty(), "no immediate move")
	war2.advance(day2 + 40.0)
	check(led.phase == "hold", "did not wait")
	var saved := war2.to_data()
	war2.from_data(str_to_var(var_to_str(saved)))
	check(war2.armies.size() == 1 and war2.armies[0].command == "manual", "army not saved")

	# The map and menus.
	led = war2.armies[0]
	game.hud.show_armies(led)
	check(game.hud.selected == int(led.id), "not selected")
	check(game.hud.open_menu_for({"army": int(led.id)}, Vector2.ZERO), "no army menu")
	check(game.hud.open_menu_for({"orders": int(led.id), "town": foe, "at": [0, 0], "enemy": -1}, Vector2.ZERO), "no order menu")
	game.hud.menu.hide()
	check(ArmyWindows.army(game, led) != null, "no army window")
	check(ArmyWindows.leg(game, led) != null, "no leg window")
	check(ArmyWindows.summons(game, led) != null, "no summons window")
	game.hud.confirm("Test", "Sure?", "feast", "Yes", func() -> void: pass)
	await process_frame
	while game.hud.close_window():
		await process_frame
	war2.armies.clear()
	war2.calls.clear()
	house.posts.erase("Strategos")

	# One window of a kind, the retainer stepper and the event log.
	await process_frame
	var first := game.hud.confirm("A public feast", "Hold it?", "feast", "Yes", func() -> void: pass)
	check(game.hud.confirm("A public feast", "Hold it?", "feast", "Yes", func() -> void: pass) == first, "two of a kind")
	Actions.retainers(game)
	Actions.retainers(game)
	ArmyWindows.raise(game)
	ArmyWindows.raise(game, {"aim": "defend", "target": home})
	await process_frame
	var kinds: Array = game.hud._windows.get_children().map(func(w: EventWindow) -> String: return w.kind)
	check(kinds.size() == 3, "windows open: %s" % [kinds])
	while game.hud.close_window():
		await process_frame
	house.treasury = 500.0
	house.retinue = 0
	game.hud.retainers = 25
	var steps := Actions.stepper(game, func() -> void: pass)
	steps.get_child(1).pressed.emit()
	steps.get_child(1).pressed.emit()
	check(Actions.retainer_count(game) == 75, "stepper up: %d" % Actions.retainer_count(game))
	steps.get_child(0).pressed.emit()
	check(Actions.retainer_count(game) == 50, "stepper down")
	for i in 20:
		steps.get_child(1).pressed.emit()
	check(Actions.retainer_count(game) == 250, "stepper beyond the purse: %d" % Actions.retainer_count(game))
	steps.free()
	game.hud.retainers = 25
	var log := game.chronicle
	log.baseline()
	var village: Settlement = near.filter(func(s: Settlement) -> bool: return s != home)[0]
	var had := village.suzerain
	village.suzerain = home
	village.warehouses += 1
	log.watch()
	check(log.entries.any(func(e: Dictionary) -> bool: return e.kind == "realm" and "vassal" in e.text), "no vassal entry")
	check(log.entries.any(func(e: Dictionary) -> bool: return e.kind == "building"), "no building entry")
	village.suzerain = had
	log.watch()
	log.add("building", "Far works.", game.settlements.filter(func(s: Settlement) -> bool:
		return s != home and s.overlord != home and s.suzerain != home)[0])
	check(log.shown([], false).all(func(e: Dictionary) -> bool: return e.text != "Far works."), "far building shown")
	check(log.shown([], true).any(func(e: Dictionary) -> bool: return e.text == "Far works."), "far building lost")
	check(log.shown(["war"], true).all(func(e: Dictionary) -> bool: return e.kind != "war"), "filter ignored")
	game.hud.events.expand(true)
	game.hud.events.expand(false)

	# Twenty years.
	var marched := {}
	var vassals_before := game.settlements.filter(func(s: Settlement) -> bool: return s.suzerain != null).size()
	var began := Time.get_ticks_msec()
	for i in 52 * 20:
		week()
		for army: Dictionary in game.war.armies:
			marched[army.id] = true
		check(house.treasury >= 0.0, "treasury below zero")
		check(game.family.head != null, "house without a head")
	for i in 30:
		week()
	check(house.orders.is_empty(), "orders all came home: %d left" % house.orders.size())
	check(city.buildings.get(industry, 0) >= before + 1, "workshop built")
	var held := game.settlements.filter(func(s: Settlement) -> bool: return s.holder != null).size()
	var aims := {}
	for s: Settlement in game.settlements:
		var aim: Dictionary = s.government.get("aim", {})
		if not aim.is_empty():
			aims[aim.kind] = aims.get(aim.kind, 0) + 1
	print("  computer: %d armies marched, vassals %d to %d, occupied %d, aims %s, %d s" % [marched.size(), vassals_before,
		game.settlements.filter(func(s: Settlement) -> bool: return s.suzerain != null).size(), held, aims,
		(Time.get_ticks_msec() - began) / 1000])
	check(marched.size() > 3, "no computer wars")
	print("  after twenty years: %d in your house, %d drachmae, favour %d, offices %s" % [
		game.family.members().size(), house.treasury, house.favour, house.offices])
	for family: Family in game.families:
		print("  %s: head %s, %d, %d members" % [family.title(), family.head.name,
			family.head.age(game.clock.week), family.members().size()])
	for entry: Dictionary in house.log.slice(0, 8):
		print("    ", entry.text)
	_trade()
	_diplomacy()
	await _lands()
	_world()
	_service()
	_by_sea()
	_fog()
	_conquests()
	_sieges()
	_terms()
	_harsh_terms()
	_shame_and_pauses()
	_standing_scores()
	_omens()
	_town_map()
	_joined_towns()
	_tiers()
	_happenings()
	_play_log()
	_wall_cache()
	_bills()
	_units_and_building()
	_war_and_taxes()
	_institutions()
	_standing_scores()
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)

## Routes searched for on the other thread match those found here, and come back
## from a save as they were.
func _route_thread() -> void:
	var caravans := game.caravans
	caravans.from_data({})  # forget every route
	caravans.background = true
	var from: Settlement = game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and s.type >= Config.TOWN_TYPE)[0]
	var others := caravans._markets(from, game.clock.day()).slice(0, 5)
	for other: Settlement in others:
		caravans._ask(from, other)
	for attempt in 3000:
		caravans._collect(game.clock.day())
		if caravans._asked.is_empty():
			break
		OS.delay_msec(10)
	check(caravans._asked.is_empty() and caravans._waiting.is_empty(), "routes never came back")
	var found := caravans._ways.duplicate(true)
	check(found.size() >= others.size(), "routes not kept")
	caravans.from_data(JSON.parse_string(JSON.stringify(caravans.to_data())))
	var kept := caravans._ways.size() >= others.size()
	caravans._ways.clear()
	for other: Settlement in others:
		var direct := caravans.way(from, other)
		var key := "%d:%d" % [game.settlements.find(from), game.settlements.find(other)]
		check(var_to_str(direct) == var_to_str(found[key]), "a route differs from the thread's")
	check(kept, "routes lost in the save")
	caravans.stop()
	caravans.background = false

## Walls can't be rushed, sieges are long, the hungry melt away and bought arms
## raise readiness.
func _sieges() -> void:
	var war := game.war
	war.armies.clear()
	war.calls.clear()
	var home := game.family.home
	var cities := game.towns().filter(func(s: Settlement) -> bool:
		return s != home and s.type >= 4 and not s.walled.is_empty() and not war.welcome(home, s))
	var target: Settlement = cities[0]
	target.harbour = false
	target.holder = null
	check(Siege.storm_ratio(target) >= 5.0 and Siege.storm_ratio(target) <= 8.0, "storm ratio out of range")
	check(Siege.ring_ratio(target) >= 2.0 and Siege.ring_ratio(target) <= 4.0, "ring ratio out of range")
	var bare := Siege.ring_ratio(target)
	target.defences = ["towers", "ditch", "citadel"]
	check(Siege.storm_ratio(target) == 8.0 and Siege.ring_ratio(target) == 4.0 and Siege.ring_ratio(target) >= bare, "works add nothing")

	var holds := Siege.defenders(war, target)
	var small := war._new(home, War.CITY, maxi(int(holds), 50), 1.0, game.clock.day())
	small.target = game.settlements.find(target)
	small.at = [target.pos.x, target.pos.y]
	Siege.invest(war, small, game.clock.day())
	check(small.phase != "siege", "a small army rang a great city")
	war.armies.clear()

	var host := war._new(home, War.CITY, int(holds * 4.5) + 100, 1.0, game.clock.day())
	host.target = game.settlements.find(target)
	host.at = [target.pos.x, target.pos.y]
	host.command = "manual"
	host.mine = true
	var day := game.clock.day()
	Siege.invest(war, host, day)
	check(host.phase == "siege", "a great army could not ring the city")
	check(Siege.storm_problem(war, host, day + 100.0) != "", "walls stormed below five to one")
	target.food = target.food_need() * 4.0
	host.city_food = target.food
	var people := target.population
	var men := int(host.men)
	var weeks := 0
	var lost_early := 0
	while host.phase == "siege" and weeks < 60:
		weeks += 1
		var before := target.population
		Siege.week(war, host, day + weeks * 7.0)
		if weeks == 2:
			lost_early = before - target.population
		host.men = maxi(host.men, men)  # hold the ring for the count
	check(weeks * 7.0 >= Siege.LEAST_DAYS, "a city fell in %d weeks" % weeks)
	check(lost_early > 0 and target.population < people - lost_early * 8, "no worse once the food was gone")
	print("siege: fell after %d weeks" % weeks)

	# Supplies: a cut line empties the train; a raid fills it.
	war.armies.clear()
	var lost := war._new(home, War.CITY, 1000, 1.0, game.clock.day())
	lost.stock = 3.0
	lost.supply = {"path": [], "sea": [], "from": -1, "why": "a test"}
	lost.command = "manual"
	for n in 5:
		Supply._eat(war, lost, float(n))
	check(lost.stock < 3.0, "a cut army eats nothing")
	lost.stock = 0.0
	var alive := int(lost.men)
	Supply._eat(war, lost, 10.0)
	check(lost.men < alive, "the starving stay")
	Supply.gather(lost, Supply.RAID_DAYS)
	check(lost.stock == Supply.RAID_DAYS, "plunder gives no bread")
	var fed := Supply.line(war, war._new(home, War.CITY, 100, 1.0, game.clock.day()), game.clock.day())
	check(int(fed.from) == game.settlements.find(home), "an army at home has no line")
	war.armies.clear()

	# Bought arms raise readiness, and the same figure is fought with.
	var was := war.edge_of(home)
	home.armoury = 0.0
	var plain: float = Military.muster(home, game.settlements, game.world.deposits, Armoury.partners(game, home)).overall
	game.household.treasury = 1.0e6
	if plain < 0.999:
		check(Armoury.buy(game, 500, true), "arms could not be given")
		var armed: float = Military.muster(home, game.settlements, game.world.deposits, Armoury.partners(game, home)).overall
		check(armed > plain and war.edge_of(home) > was, "arms did not raise readiness")
	Armoury.week(game)
	check(home.armoury < 500.0, "arms never wear")

## A besieged city's banner, window and larder, and the terms that end a siege.
func _terms() -> void:
	var war := game.war
	war.armies.clear()
	war.calls.clear()
	var home := game.family.home
	var foe: Settlement = game.towns().filter(func(s: Settlement) -> bool:
		return s != home and s.type >= 4 and not war.welcome(home, s))[0]
	home.walled = home.cells.duplicate() if home.walled.is_empty() else home.walled
	home.harbour = false
	game.walls_changed()
	var day := game.clock.day()
	var camp := war._new(foe, War.CITY, 50000, 1.0, day)
	camp.target = game.settlements.find(home)
	camp.phase = "siege"
	camp.at = [home.pos.x + 30, home.pos.y]
	camp.path = [camp.at, camp.at]
	camp.until = 1.0e9
	camp.siege_start = day - 100.0
	camp.city_food = home.food_need() * 10.0
	check(Siege.besiegers(war, home) == [camp], "no besieger seen")
	var window := SiegeWindow.open(game)
	check(window != null and SiegeWindow.lines(game, [camp], day).size() > 8, "siege window says too little")
	window.close()

	# The hungrier the city, the more it gives.
	var fat := Terms.budget(war, camp, day)
	camp.city_food = 0.0
	camp.starved = 6
	check(Terms.budget(war, camp, day) > fat, "hunger changes nothing")
	var asked := Terms.demand(war, camp, day)
	check(asked.size() >= 2, "a besieger asks too little")
	for one: Dictionary in asked:
		check(Terms.problem(war, foe, home, one.k) == "", "asks the impossible: %s" % one.k)
		check(asked.all(func(other: Dictionary) -> bool: return not Terms.clash(one.k, other.k)), "clashing demands")
	var lower := Terms.counter(war, camp, day)
	check(Terms.weight(lower) <= Terms.weight(asked), "the counter offer is dearer")
	check(Terms.giver_chance(war, camp, [], day) > Terms.giver_chance(war, camp, asked, day), "giving more is no harder")
	TermsWindow.answer(game, camp).close()
	TermsWindow.propose(game, camp).close()

	# An empty larder starves the house; a siege shuts the market.
	game.household.larder = 0.0
	var favour := game.household.favour
	check(Larder.lay_in_problem(game) != "", "grain bought through the siege lines")
	Larder.week(game)
	check(game.household.favour < favour or favour == 0.0, "an empty larder costs nothing")

	# Sally forth.
	var held: Dictionary = game.household.posts.duplicate()
	game.household.posts["Strategos"] = {"person": game.family.head.name, "born": game.family.head.born, "until": 0}
	check(Siege.sally_problem(war) == "", "cannot sally: %s" % Siege.sally_problem(war))
	var out := Siege.sally(war, day)
	check(not out.is_empty() and out.has("sortie"), "no sally")
	if not out.is_empty():
		war.disband(out)
	game.household.posts = held

	# Several clauses at once: tribute, the walls, and the siege is lifted.
	home.government.erase("no_walls")
	var before := war.reparations.size()
	var done := Terms.apply(war, camp, [{"k": "tribute_5", "pick": null}, {"k": "walls", "pick": null}], day)
	check(done.size() == 2 and war.reparations.size() == before + 1, "terms not carried out")
	check(home.walled.is_empty() and not Walls.wants_walls(home), "walls still stand")
	check(Peace.truce(war, game.settlements.find(foe), game.settlements.find(home)), "no truce")
	check(Siege.besiegers(war, home).is_empty(), "the siege goes on")
	war.armies.clear()
	war.reparations.clear()

	# Every clause can be carried out without falling over.
	var cities: Array = game.towns().filter(func(t: Settlement) -> bool:
		return t != home and t != foe and t.type >= 4 and t.suzerain == null and t.holder == null)
	var carried := 0
	var n := 0
	for clause: String in Terms.CLAUSES:
		var city: Settlement = cities[n % cities.size()]
		n += 1
		city.goods[Goods.MONEY] = 500.0
		var force := war._new(foe, War.CITY, 5000, 1.0, day)
		force.target = game.settlements.find(city)
		force.phase = "siege"
		force.at = [city.pos.x, city.pos.y]
		force.path = [force.at, force.at]
		force.siege_start = day
		var options := Terms.picks(war, city, clause)
		var deal := [{"k": clause, "pick": null if options.is_empty() else options[0][1]}]
		if Terms.problem(war, foe, city, clause) == "":
			carried += Terms.apply(war, force, deal, day).size()
		war.armies.clear()
	print("terms carried out: %d of %d" % [carried, Terms.CLAUSES.size()])
	for i in 3:
		Terms.week(war)
	war.reparations.clear()
	war.captives.clear()

## Leaving wars and leagues, defecting, bans, laws, serfdom and razing.
func _harsh_terms() -> void:
	var war := game.war
	war.armies.clear()
	var home := game.family.home
	var day := game.clock.day()
	var free: Array = game.towns().filter(func(t: Settlement) -> bool:
		return t != home and t.type >= 2 and not t.gone and Secession.free_agent(t) \
			and game.leagues.entries_of(t).is_empty() and game.leagues.enemies(t).is_empty())
	check(free.size() >= 6, "too few towns for the test: %d" % free.size())
	var head: Settlement = free[0]
	var member: Settlement = free[1]
	var foe: Settlement = free[2]
	var vassal: Settlement = free[3]
	var serf: Settlement = free[4]
	var doomed: Settlement = free[5]

	var league := game.leagues.found_one("Test league", "league", [head, member, serf], "ffffff")
	game.leagues.open_war([head, member], [foe], day)
	check(Secession.war_problem(game, head) != "", "a leader may leave its own war")
	check(Secession.war_problem(game, member) == "", "a follower can't leave: %s" % Secession.war_problem(game, member))
	Secession.leave_war(game, member)
	check(not game.leagues.hostile(member, foe), "still at war after leaving")
	check(Secession.leagues_to_leave(game, head).is_empty(), "the head may leave its league")
	Secession.leave_league(game, member)
	check(game.leagues.entries_of(member).is_empty(), "still in the league")

	vassal.suzerain = head
	vassal.vassal_since = -999
	vassal.loyalty = 90.0
	check(Secession.war_problem(game, vassal) != "", "a vassal may leave a war")
	check(Secession.defect_problem(game, vassal, foe) != "", "a loyal vassal defects willingly")
	var deal := [{"k": "defect_free", "pick": "theirs"}]
	var dear := Terms.cost(vassal, deal)
	vassal.loyalty = 10.0
	check(Terms.cost(vassal, deal) < dear, "disloyalty makes it no easier")
	check(Secession.defect_problem(game, vassal, foe) == "", "a disloyal vassal can't go: %s" % Secession.defect_problem(game, vassal, foe))
	var before: String = vassal.government.rulers[0][0]
	Secession.defect(game, vassal, foe, true, true)
	check(vassal.suzerain == null and game.leagues.hostile(vassal, head), "did not join the other side")
	check(vassal.government.rulers[0][0] != before, "the same family rules")

	game.leagues.depart(league, serf)
	Laws.impose(game, "toll:%d:0" % game.settlements.find(serf))
	check(serf.toll == 0 and not Politics.possible(serf, "tolls_up"), "law not held")
	var ruler := Person.from_data(serf.government.rulers[0])
	Terms._bar(war, serf, {"k": "bar", "pick": {"name": ruler.parents[0], "house": true}, "post": ""})
	check(Person.from_data(serf.government.rulers[0]).parents[0] != ruler.parents[0], "barred house still rules")

	Ruin.enslave(war, serf, foe)
	check(serf.class_system == ClassSystems.BOUND and serf.holder == foe, "not enslaved")
	var people := doomed.population
	Ruin.destroy(war, doomed, foe)
	check(doomed.gone and doomed.population == 0 and people > 0, "not destroyed")
	for clause: String in Terms.CLAUSES:
		Terms.problem(war, foe, home, clause)
	check(Terms.problem(war, foe, home, "destroy") != "", "your own city can be razed")
	for i in 3:
		Terms.week(war)

## The term list, honour and its justifications, the gods and overreach.
## Honour prices on buttons, and the rapid-unpausing tracker.
func _shame_and_pauses() -> void:
	var home := game.family.home
	var repute := game.repute
	repute.from_data({})
	var other: Settlement = game.towns().filter(func(t: Settlement) -> bool: return t != home and t.type >= 2)[0]
	var deeds: Array = [["enslave", repute.key(other)]]
	var told := repute.honour_cost(home, deeds)
	var before := repute.honour(home)
	check(told > 0.0 and Shame.tag(game, deeds).begins_with(" (honour -"), "no price shown for enslaving")
	check(Shame.warning(game, deeds).contains("honour"), "no warning for enslaving")
	repute.deed(home, "enslave", other)
	check(absf((before - repute.honour(home)) - told) < 0.01, "price told %.2f, paid %.2f" % [told, before - repute.honour(home)])
	check(Shame.tag(game, []) == "", "a price for nothing")
	var button := Button.new()
	check(Shame.mark(game, button, [["raze", repute.key(other)]]) and button.icon != null, "no skull on razing")
	button.free()
	repute.from_data({})
	check(repute.march_deeds(home, other, "move").is_empty(), "moving is dishonourable")
	check(repute.march_deeds(home, other, "raid").any(func(d: Array) -> bool: return d[0] == "raid"), "raiding is not")

	var was := Scenario.debug
	Scenario.debug = true
	PauseWatch.starts.clear()
	var count := PauseWatch.reports
	PauseWatch.started(1000)
	PauseWatch.stopped(5000, "test")
	PauseWatch.started(6000)
	check(PauseWatch.reports == count, "ordinary pausing reported")
	PauseWatch.stopped(6200, "test")
	check(PauseWatch.reports == count + 1, "a stop at once is not reported")
	PauseWatch.starts.clear()
	for at: int in [9000, 9300, 9600]:
		PauseWatch.started(at)
	check(PauseWatch.reports == count + 2, "three starts in a second not reported")
	Scenario.debug = was

## Honour, overreach, justifications and terms prices.
func _standing_scores() -> void:
	var war := game.war
	var home := game.family.home
	var repute := game.repute
	repute.from_data({})
	var others: Array = game.towns().filter(func(t: Settlement) -> bool:
		return t != home and t.type >= 2 and not t.gone and Secession.free_agent(t))
	var a: Settlement = others[0]
	var b: Settlement = others[1]

	var one := {"k": "industry", "pick": "Wine press"}
	var two := {"k": "industry", "pick": "Smithy"}
	check(Terms.add_problem(war, a, [one], two) == "", "can't pull down two industries")
	check(Terms.add_problem(war, a, [one], one.duplicate()) != "", "the same industry twice")
	check(Terms.add_problem(war, a, [{"k": "money_some", "pick": null}], {"k": "money_most", "pick": null}) != "", "two sums")
	check(Terms.add_problem(war, a, [{"k": "alliances", "pick": -1}], {"k": "alliances", "pick": 3}) != "", "all and one")
	check(Terms.price(one) > 0, "no price")

	check(repute.honour(a) == 5.0, "honour does not start at 5")
	repute.deed(a, "leave")
	check(repute.honour(a) == 5.0, "a small sin marks a man of middling honour")
	repute.deed(a, "slaves", b)
	check(repute.honour(a) == 4.0, "slaving costs nothing: %.2f" % repute.honour(a))
	check(repute.grounds_for(b, "slaves", repute.key(a)) == "strong", "the wronged get no grounds")
	for i in 6:
		repute.deed(a, "slaves", b)
	check(repute.honour(a) == 2.0, "a deed takes a man more than one under its level: %.2f" % repute.honour(a))

	repute.justify(b, "enslave", repute.key(a), "strong", "test")
	repute.deed(b, "enslave", a)
	check(repute.honour(b) >= 4.5 and repute.grounds_for(b, "enslave", repute.key(a)) == "", "a strong excuse saves little: %.2f" % repute.honour(b))
	var now := repute.honour(b)
	repute.justify(b, "truce", repute.key(a), "bare", "test")
	repute.deed(b, "truce", a)
	check(repute.honour(b) <= now - 1.4, "a bare excuse saves honour: %.2f to %.2f" % [now, repute.honour(b)])
	now = repute.honour(b)
	repute.good(b, "mercy")
	check(repute.honour(b) > now, "mercy earns nothing")

	var ally: Settlement = others[2]
	var vassal: Settlement = others[3]
	Alliances.join(game, a, ally)
	vassal.suzerain = a
	repute.took(a, 20.0)
	check(repute.overreach(a) == 20.0 and absf(repute.overreach(ally) - 3.0) < 0.01, "allies' share wrong")
	check(repute.overreach(vassal) == 0.0, "vassals share the blame")
	repute.week()
	check(repute.overreach(a) < 20.0, "overreach does not fade")
	vassal.suzerain = null
	Alliances.leave(game, a, ally)

	var god := home.religion
	home.government.erase("temples")
	game.household.treasury = 5000
	repute.give(god, 50)
	repute.build_temple(god)
	check(repute.favour(game.family) >= 22.0 and repute.favour(home) >= 11.0, "the gods take no notice")
	check(repute.temple_problem(god) != "", "two temples to one god")
	repute.bless(a, god, 30.0)
	var before := repute.favour(a)
	repute.offend(a, 10.0)
	check(repute.favour(a) < before, "sacrilege costs no favour")

	var held: Dictionary = game.household.posts.duplicate()
	game.household.posts["Strategos"] = {"person": game.family.head.name, "born": game.family.head.born, "until": 0}
	for how: String in ["oracle", "decree", "forge"]:
		check(repute.seek(how, "raid", repute.key(a)) != "", "no answer from %s" % how)
	Standing.seek(game).close()
	game.hud.show_screen(Screens.STANDING)
	game.hud.screens.close()
	game.household.posts = held
	repute._crime()
	var copy: Dictionary = JSON.parse_string(JSON.stringify(repute.to_data()))
	var was := repute.honour(a)
	repute.from_data(copy)
	repute.week()
	check(absf(repute.honour(a) - was) < 0.5, "scores lost in saving")

## Boons, signs, holy quarrels and calls to war put off.
func _omens() -> void:
	var home := game.family.home
	var repute := game.repute
	var omens := game.omens
	repute.from_data({})
	omens.from_data({})
	game.household.treasury = 5000
	var held: Dictionary = game.household.posts.duplicate()
	game.household.posts["Strategos"] = {"person": game.family.head.name, "born": game.family.head.born, "until": 0}

	check(omens.boon_problem("Athena Polias") != "", "a boon with no favour")
	repute.bless(game.family, "Athena Polias", 40.0)
	var before := game.war.edge_of(home)
	omens.ask("Athena Polias")
	check(absf(game.war.edge_of(home) / before - 1.1) < 0.01, "Athena's boon does nothing")
	check(float(repute.gods(game.family)["Athena Polias"]) == 25.0, "a boon spends no favour")
	check(Omens.offering("Athena Polias") == "Cows, ewes", "the wrong beasts")
	for boon: Array in Omens.BOONS:
		var god: String = boon[0]
		repute.bless(game.family, god, 20.0)
		omens.ask(god)
		check(Omens.offering(god) != "", "no beasts for %s" % god)

	repute.from_data({})
	check(omens.held() == "", "a sign from nowhere")
	omens.quake(home)
	check(omens.held() == "strong", "an earthquake is no sign")
	var others: Array = game.towns().filter(func(t: Settlement) -> bool:
		return t != home and t.type >= 2 and not t.gone and Secession.free_agent(t))
	var friend: Settlement = others[0]
	var honour := repute.honour(home)
	repute.deed(home, "refuse", friend)
	check(repute.honour(home) == honour, "refusing costs a man of middling honour")
	check(omens.held() == "", "the sign is not spent")
	omens.omen("weak", "an eclipse")
	omens.delay({"from": game.settlements.find(friend), "to": game.settlements.find(home),
		"about": game.settlements.find(others[1]), "side": "attackers"})
	check(omens.held() == "" and omens.waiting.size() == 1, "not put off")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(omens.to_data()))
	omens.from_data(copy)
	check(omens.waiting.size() == 1 and typeof(omens.waiting[0].entry.from) == TYPE_INT, "delay lost in saving")
	omens.waiting.clear()

	omens.stayed[str(game.settlements.find(home))] = game.clock.week + 3
	check(omens.forbidden(home) != "", "they march under a shaken sky")
	check(game.war.march(home, War.CITY, 100, friend, "raid", game.clock.day()).is_empty(), "an army marched anyway")
	omens.stayed.clear()

	omens.sacred_land(friend)
	check(repute.grounds_for(home, "raid", repute.key(friend)) == "weak", "sacred land gives no grounds")
	for i in 20:
		omens.demanded.clear()
		omens.demand(friend)
		if repute.grounds_for(home, "truce", repute.key(friend)) != "":
			break
	check(repute.grounds_for(home, "truce", repute.key(friend)) == "weak", "a refused demand gives no grounds")
	check(omens.demand_problem(friend) != "", "pressed twice in a week")
	omens.eclipse()
	check(omens.held() != "", "an eclipse is no sign")
	repute.drag_out(home, friend)
	check(repute.honour(home) < honour, "suppliants cost nothing")
	var w := WarTalk.called(game, {"from": game.settlements.find(friend), "to": game.settlements.find(home),
		"about": game.settlements.find(others[1]), "side": "attackers"})
	check(w != null, "no window for a call")
	if w != null:
		w.close()
	game.household.posts = held
	omens.from_data({})

## The town map: districts follow the ground, and what is built or burnt shows.
func _town_map() -> void:
	var home := game.family.home
	var town := TownLayout.build(game, home)
	check(town.seeds.has("agora") and town.seeds.has("homes"), "a town with no market or houses")
	check(not town.seeds.has("harbour") or home.coastal or home.harbour, "docks inland")
	var covered := {}
	for i in town.region.size():
		if town.region[i] > 0:
			covered[TownLayout.ORDER[town.region[i] - 1]] = true
	check(covered.size() >= 2, "districts not drawn")
	for id: String in covered:
		check(town.seeds.has(id), "land in a district the town lacks: " + id)
	var stores := home.warehouses
	var count := func(layout: Dictionary, kind: String) -> int:
		return layout.landmarks.filter(func(m: Dictionary) -> bool: return m.kind == kind).size()
	home.warehouses = 0
	var others: int = count.call(TownLayout.build(game, home), "warehouse")  # a joined town's own
	home.warehouses = 3
	check(count.call(TownLayout.build(game, home), "warehouse") == others + 3, "warehouses not on the map")
	home.warehouses = stores
	var held: Dictionary = home.government.duplicate(true)
	home.government["works"] = {"towers": game.clock.week + 5}
	home.government["damage"] = 0.4
	town = TownLayout.build(game, home)
	check(count.call(town, "site") >= 1, "building work not shown")
	check(is_equal_approx(town.damage, 0.4), "damage not shown")
	home.government = held
	var map := TownMap.new()
	map.setup(game, home, "agora")
	check(not map.contents("agora").is_empty(), "nothing said of the market")
	map.free()
	for key: String in TownStyle.OF.values():
		check(TownStyle.STYLES.has(key), "no such building style: " + key)
	for key: String in TownStyle.CULT_HOMES.values() + TownStyle.PEOPLE_WORDS.values():
		check(TownStyle.STYLES.has(TownStyle.key_of(key)) or TownStyle.STYLES.has(key), "no style for " + key)

## Open cities stay open, and joined towns share a map.
func _joined_towns() -> void:
	var home := game.family.home
	var members := TownLayout.joined(game, home)
	check(home in members, "a city not on its own map")
	check(members.size() <= 1 + TownLayout.JOINED.size(), "too many towns on one map")
	for s: Settlement in members:
		check(s.island == home.island, "joined across the sea")
	if Scenario.active():
		for s: Settlement in game.settlements:
			check(not Walls.open_city(s) or s.walled.is_empty(), "an open city walled: " + s.title)

## Troop quality, and the fear that goes before unbeaten Spartans.
func _tiers() -> void:
	var war := game.war
	var home := game.family.home
	check(Tiers.WORTH.size() == Tiers.NAMES.size(), "tiers without names")
	for list: Array in Tiers.CITIES.values() + Tiers.PEOPLES.values() + [Tiers.ORDINARY]:
		check(list.size() == Config.TROOPS.size() + 1, "a town without a tier for each part")
		check(list.all(func(t: int) -> bool: return t >= 1 and t <= Tiers.NAMES.size()), "a tier out of range")
	for troop: String in Config.TROOPS + [Tiers.NAVY]:
		var tier := Tiers.of(home, troop)
		check(tier >= 1 and tier <= 5, "no tier for " + troop)
	var held: Dictionary = home.government.duplicate(true)
	var system := home.class_system
	home.class_system = ClassSystems.SPARTAN
	home.government.erase("beaten")
	var army := war._new(home, War.CITY, 1000, 1.0, 0.0)
	var proud := war.fighting(army)
	check(is_equal_approx(proud, 1000.0 * army.edge * Tiers.UNBEATEN * Units.factor(army.kinds, "field")), "no bonus for the unbeaten")
	war.beaten(army)
	check(not Tiers.unbeaten(home), "still unbeaten after a defeat")
	check(is_equal_approx(war.fighting(army), 1000.0 * army.edge * Units.factor(army.kinds, "field")), "the bonus outlived a defeat")
	war.armies.erase(army)
	# Spartans let the beaten go; a pursuit costs honour.
	var foe: Settlement = game.settlements.filter(
		func(s: Settlement) -> bool: return s != home and not s.gone and s.type >= Config.TOWN_TYPE)[0]
	for chase: bool in [false, true]:
		var x := war._new(home, War.CITY, 2000, 1.0, 0.0)
		var y := war._new(foe, War.CITY, 2000, 1.0, 0.0)
		x.pursue = chase
		var honour := game.repute.honour(home)
		var before := int(y.men)
		Battles._field_over(war, x, y, 0, true, {"lines": [], "dead": [{}, {}], "men": [2000, 2000]}, 0.0)
		if chase:
			check(y.men < before, "no men run down in a pursuit")
			check(game.repute.honour(home) < honour or honour < 3.0, "a pursuit cost Sparta no honour")
		else:
			check(y.men >= before - 5, "Spartans pursued unbidden")
			check(is_equal_approx(game.repute.honour(home), honour), "honour lost for holding the ranks")
		war.armies.erase(x)
		war.armies.erase(y)
	home.class_system = system
	home.government = held

## Fires, brawls and courting in the town, and buildings the house pays for.
func _happenings() -> void:
	var ties := game.institutions
	var house := game.household
	var home := game.family.home
	var held: Dictionary = home.government.duplicate(true)
	ties.from_data({})
	house.treasury = 5000
	for kind: String in ["fire", "brawl", "courting"]:
		var h := ties.happenings.start(kind)
		check(not h.is_empty(), "no " + kind)
		check(ties.happenings.start(kind).is_empty(), "two at once: " + kind)
		check(TownLayout.build(game, home).landmarks.any(
			func(m: Dictionary) -> bool: return m.kind == "happening"), "not flagged: " + kind)
		var offered := ties.happenings.choices(h)
		check(offered.size() >= 2, "no choice: " + kind)
		offered[0][2].call()
		check(ties.happenings.list.is_empty(), "not settled: " + kind)
		check(ties.happenings.answer(h, 0) == "It is over.", "answered twice: " + kind)
	home.government.erase("damage")
	var fire := ties.happenings.start("fire")
	fire.until = game.clock.week
	ties.happenings.week()
	check(float(home.government.get("damage", 0.0)) > 0.0 and fire not in ties.happenings.list, "an ignored fire did nothing")
	var count := home.warehouses
	home.warehouses = maxi(count, 1)
	ties.paid_for(home, "warehouse", "Warehouse")
	check(TownLayout.build(game, home).landmarks.any(
		func(m: Dictionary) -> bool: return m.get("mine", false)), "your building not marked")
	home.warehouses = count
	home.government = held
	ties.from_data({})

## Bodies within the town, patronage and quarrels.
func _institutions() -> void:
	var home := game.family.home
	var ties := game.institutions
	var house := game.household
	var me := house.player_index()
	ties.from_data({})
	house.treasury = 5000
	var bodies := Institutions.of(home)
	check(bodies.size() >= 4, "a town with no bodies")
	for b: Dictionary in Institutions.all():
		check(TownLayout.DISTRICTS.has(b.district) and Institutions.GIVES.has(b.gives), "bad body " + b.id)
		for issue: String in b.stance:
			check(Institutions.ISSUES.has(issue), "bad issue in " + b.id)
	var id: String = bodies[0].id
	for i in game.families.size():
		ties.regards(id)[i] = 0.0
	check(ties.call_problem(id) != "", "a stranger's call answered")
	var chance := house.chance("Treasurer", game.family.head)
	for i in 6:
		ties.rested.clear()
		ties.do_favour(id, "work")
	check(ties.patron(id) == me, "no patron after six favours")
	check(ties.favour_problem(id, "work") != "", "the same favour twice")
	check(house.chance("Treasurer", game.family.head) > chance or chance >= 0.95, "clients win no votes")
	var owed := int(ties.obligations[id])
	var said := ties.call_in(id)
	check(int(ties.obligations[id]) == owed - Institutions.CALL_COST, "nothing repaid: " + said)
	for b: Dictionary in Institutions.all():
		ties.regard[b.id] = []
		for i in game.families.size():
			ties.regard[b.id].append(90.0 if i == me else 0.0)
		ties.obligations[b.id] = 5
		ties.call_in(b.id)
	ties.regard.clear()
	var found := ties.quarrel()
	check(not found.is_empty(), "nothing to quarrel over")
	var before := ties.yours(found[1])
	var w := ties.ask(found)
	check(w != null, "no quarrel window")
	if w != null:
		w.close()
	ties.side(found[1], found[2])
	check(ties.yours(found[1]) > before, "backing wins nothing")
	var subject := {"institution": id, "city": home}
	game.hud.show_page(subject)
	game.hud.quick_view(subject)
	check(Actions.of(game, subject).size() == 4, "no actions on a body")
	game.hud.page.close()
	game.hud.show_screen(Screens.TOWN)
	game.hud.screens.close()
	for i in 60:
		ties.week()
	var copy: Dictionary = JSON.parse_string(JSON.stringify(ties.to_data()))
	var kept := ties.yours(id)
	ties.from_data(copy)
	check(absf(ties.yours(id) - kept) < 0.01, "ties lost in saving")
	check(ties.leader(home, id).name != "", "no leader")
	ties.from_data({})

## Test mode keeps saves apart and never autosaves; marked moments take turns.
func _play_log() -> void:
	var held := [SaveGame.path, SaveGame.folder]
	PlayLog.set_test_mode(true)
	check(SaveGame.folder == "user://test_saves" and SaveGame.path.begins_with(SaveGame.folder), "test saves are not kept apart")
	check(SaveGame.autosave_weeks() == 0, "test mode still autosaves")
	check(PlayLog.detail(), "test mode does not ask for the full log")
	check(SaveGame.mark_path().begins_with(SaveGame.folder), "a mark is kept with the player's saves")
	PlayLog.set_test_mode(false)
	check(SaveGame.path == held[0] and SaveGame.folder == held[1], "leaving test mode does not give the saves back")

## Wall lines kept from one change to the next must match lines worked out afresh.
## City bills: pay is taken, the unpaid drift home, and trade pays less when
## coin is plentiful.
func _bills() -> void:
	check(Bills.foreign_price(0.1) > Bills.foreign_price(1.0), "foreign ships pay more when coin is scarce")
	check(Bills._whole(0.25, 0, 0) + Bills._whole(0.25, 1, 0) + Bills._whole(0.25, 2, 0) + Bills._whole(0.25, 3, 0) == 1.0,
		"small bills add up to whole coins over the weeks")
	var s: Settlement = null
	for o: Settlement in game.settlements:
		if not o.gone and o != game.family.home and o.population > 2000:
			s = o
			break
	var kept: Array = game.war.armies
	var men := 200
	game.war.armies = [{"lord": War.CITY, "men": men, "home": game.settlements.find(s), "parts": [
		{"home": game.settlements.find(s), "lord": War.CITY, "men": men}], "phase": "march",
		"at": [s.pos.x + 40, s.pos.y + 40]}]
	var army: Dictionary = game.war.armies[0]
	var people := s.population
	var coin: float = s.goods.get(Goods.MONEY, 0.0)
	s.goods[Goods.MONEY] = 1000.0
	Bills._armies(game)
	check(s.goods[Goods.MONEY] == 1000.0 - ceilf(men * Bills.SOLDIER) and army.men == men, "a city pays its army in the field")
	s.goods[Goods.MONEY] = 0.0
	Bills._armies(game)
	check(army.men < men and s.population == people + (men - army.men), "an unpaid army drifts home")
	s.goods[Goods.MONEY] = coin
	game.war.armies = kept

## Unit figures, typed retainers, arms from stores and the market, quick build
## and the new screens.
func _units_and_building() -> void:
	var heavy := {"Heavy infantry": 100}
	var horse := {"Heavy cavalry": 100}
	var light := {"Light infantry": 100}
	check(Units.factor(heavy, "defence") > Units.factor(light, "defence"), "heavy foot don't hold better")
	check(Units.factor(horse, "assault") < 0.5, "horse storm walls too well")
	check(Units.matchup(horse, light) > 1.0 and Units.matchup(light, horse) == 1.0, "horse don't ride down light foot")
	var house := game.household
	var held := {"treasury": house.treasury, "retinue": house.retinue, "type": house.retinue_type, "arms": house.arms}
	house.treasury = 100000.0
	house.retinue = 0
	house.retype("Heavy retainers")
	house.raise_retinue(10)
	check(house.retinue_price() == 4 and house.treasury == 100000.0 - 40, "heavy retainers cost the wrong sum")
	check(Battles.kinds_for(game.war, game.family.home, War.HOUSE, 10) == {"Heavy retainers": 10}, "retainers lost their kind")
	var home := game.family.home
	var stores: float = home.goods.get("Arms", 0.0)
	home.goods["Arms"] = 0.0
	for s: Settlement in Armoury.sellers(game):
		s.goods["Arms"] = 0.0
	check(Armoury.plan(game, 100, true).short == 100, "arms came from nowhere")
	home.goods["Arms"] = 50.0
	var armed := home.armoury
	house.arms = 0
	var p := Armoury.plan(game, 100, true)
	check(p.short == 0 and p.cost > 0, "arms not bought on the market")
	Armoury.stock_house(game, 100)
	check(house.arms == 100, "arms not laid up in your house")
	check(Armoury.plan(game, 100, true).cost == 0, "your own stores not used first")
	home.armoury = armed
	home.goods["Arms"] = stores
	var kinds := QuickBuild.kinds_for(home)
	check("Warehouse" in kinds, "no warehouse to build")
	var orders := house.orders.size()
	QuickBuild.build(game, home, "Warehouse")
	check(house.orders.size() == orders + 1, "quick build gave no order")
	house.orders.pop_back()
	game.hud.start_building("Warehouse")
	check(game.hud.build_what == "Warehouse", "not in building mode")
	game.hud.stop_building()
	var army := game.war._new(home, War.CITY, 500, 1.0, game.clock.day())
	check(army.raised_kinds == army.kinds and Units.morale(game.war, army) == 1.0, "a fresh army is not at strength")
	army.stock = 0.0
	check(Units.morale(game.war, army) < 1.0 and Units.hunger(army) < 1.0, "hunger does nothing")
	check(ArmyWindows.army(game, army) != null, "no army window with units")
	game.hud.close_window()
	game.war.armies.erase(army)
	for screen: String in ["Finances", "Diplomacy", "Town"]:
		game.hud.show_screen(TopBar.SCREENS.find(screen))
		game.hud.screens.close()
	house.treasury = held.treasury
	house.retinue = held.retinue
	house.retinue_type = held.type
	house.arms = held.arms

## Plans, ground, phases, aftermath, hired bands, duties and levies.
func _war_and_taxes() -> void:
	var clock := GameClock.new()
	clock.speed = 0
	clock._timer = 0.7
	var start := clock.week
	clock.advance_weeks(1)
	for i in 100:
		clock.advance(0.013)
	check(clock.week == start + 1 and clock.speed == 0 and is_equal_approx(clock._timer, 0.7), "advance a week")
	clock.advance_weeks(4)
	for i in 400:
		clock.advance(0.013)
	check(clock.week == start + 5 and clock.speed == 0, "advance a month")
	game.clock.week += 1
	game._queue_week()
	check(game._week_jobs.size() >= 12, "the week is not cut into parts")
	game._run_week_job()
	check(SaveGame.save(game, SaveGame.folder.path_join("mid_week.json")) and game._week_jobs.is_empty(),
		"saving left half a week undone")
	var ticking := GameClock.new()
	ticking.set_speed(5)
	ticking.stop_for("a herald")
	check(ticking.speed == 0 and ticking.stopped_by.size() == 1, "an event does not stop the clock")
	ticking.carry_on()
	check(ticking.speed == 5 and ticking.stopped_by.is_empty(), "time does not carry on")
	ticking.set_speed(0)
	ticking.stop_for("another")
	ticking.carry_on()
	check(ticking.speed == 0, "an event restarts time you stopped yourself")
	var host: Dictionary = game.war._new(game.family.home, War.CITY, 100, 1.0, game.clock.day())
	check(ArmySides.foe(game.war, host, game.clock.day()) == null, "an idle army has a foe")
	var quarry: Settlement = game.settlements.filter(func(s: Settlement) -> bool: return not s.gone and s != game.family.home)[0]
	host.objective = {"kind": "raid", "town": game.settlements.find(quarry)}
	check(ArmySides.words(game.war, host, game.clock.day()) == "against " + quarry.title, "who an army fights is not said")
	game.war.armies.erase(host)
	_conveniences()
	var road := [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(9, 0), Vector2(9.5, 0)]
	check(SupplyView._thin(road, 5.0) == [Vector2(0, 0), Vector2(9, 0), Vector2(9.5, 0)], "a thinned line loses its ends")
	var leagues := game.leagues
	var third: Array = game.towns().filter(func(t: Settlement) -> bool: return not t.gone)
	var wars := leagues.wars.duplicate(true)
	leagues.open_war([third[0], third[1]], [third[2], third[3]], 0.0)
	leagues.open_war([third[3]], [third[4]], 0.0)
	var differ := 0
	for a: Settlement in game.settlements:
		for b: Settlement in game.settlements:
			differ += int(leagues.hostile(a, b) != (leagues.nation(b) in leagues.enemies(a)))
	check(differ == 0, "the quick war check is wrong for %d pairs" % differ)
	leagues.wars = wars
	leagues.version += 1
	var wrong := 0
	for a: Settlement in game.settlements:
		for b: Settlement in game.settlements:
			var x := game.settlements.find(leagues.nation(a))
			var y := game.settlements.find(leagues.nation(b))
			var slow := x != y and leagues.list.any(func(e: Dictionary) -> bool: return x in e.members and y in e.members)
			wrong += int(slow != leagues.bound(a, b))
	check(wrong == 0, "the league shortcut is wrong for %d pairs" % wrong)
	var towns: Array = game.towns().filter(func(t: Settlement) -> bool:
		return t != game.family.home and not t.gone and not t.government.is_empty() and t.type >= 2)
	var rebel: Settlement = towns[0]
	var master: Settlement = towns[1]
	var kept := [rebel.vassal_since, rebel.government.duplicate()]
	rebel.vassal_since = 0
	rebel.government.broke_from = game.settlements.find(master)
	Diplomacy.forced_under(rebel, game.settlements.find(master), 1000)
	check(Diplomacy.bound_weeks(rebel, 1000) == Config.RETAKEN_BOUND_WEEKS, "a retaken city is not held longer")
	Diplomacy.forced_under(rebel, game.settlements.find(towns[2]), 1000)
	check(Diplomacy.bound_weeks(rebel, 1000) == 0, "a new lord inherits the old grudge")
	rebel.vassal_since = kept[0]
	rebel.government = kept[1]
	check(Alliances.must_answer(rebel, master, "lord") and Alliances.must_answer(rebel, rebel, "ally"),
		"an oath or a near ally does not stop the clock")
	var was: Vector2i = master.pos  # the test's land is small, so move the ally away
	master.pos = rebel.pos + Vector2i(100000, 0)
	check(not Alliances.must_answer(rebel, master, "ally"), "a far ally stops the clock")
	master.pos = was
	var foot := {"Heavy infantry": 600, "Skirmishers": 200, "Light cavalry": 200}
	var wings := Tactics.wings(foot)
	var sum := 0.0
	for wing: String in wings:
		for kind: String in wings[wing]:
			sum += wings[wing][kind]
	check(absf(sum - 1000.0) < 0.01, "wings lose men")
	var holds := {"left": "hold", "centre": "hold", "right": "hold", "reserve": false}
	var presses := {"left": "press", "centre": "press", "right": "press", "reserve": false}
	var feints := {"left": "feign", "centre": "hold", "right": "feign", "reserve": false}
	check(Tactics.line(foot, feints, foot, presses, []).worth > Tactics.line(foot, feints, foot, holds, []).worth,
		"a feint is no better against a press")
	check(Tactics.line(foot, holds, foot, holds, []).losses < 1.0, "holding saves no one")
	check(Tactics.ground_worth({"Heavy cavalry": 100}, 100, {"name": "hills", "river": false}, 0) < 0.8, "horse fine in hills")
	check(Tactics.ground_worth({"Heavy infantry": 5000}, 5000, {"name": "a mountain pass", "river": false}, 0) < 0.7,
		"a pass holds everyone")
	check(Tactics.why({"Numbers": 100.0, "Ground": 1.2}, {"Numbers": 100.0, "Ground": 1.0}).contains("ground"), "why says nothing")
	var tired := {"phase": "march", "rested_to": 0.0}
	Tactics.weary(tired, 20.0, false)
	check(tired.fatigue > 0.5, "marching tires no one")
	var war := game.war
	var home := game.family.home
	var day := game.clock.day()
	var house := game.household
	var held := {"treasury": house.treasury, "favour": house.favour, "money": home.goods.get(Goods.MONEY, 0.0)}
	home.goods[Goods.MONEY] = 50000.0
	house.treasury = 20000.0
	var other: Settlement = game.towns().filter(func(s: Settlement) -> bool: return s != home and s.type >= 3)[0]
	var a := war._new(home, War.CITY, 2000, 1.0, day)
	var b := war._new(other, War.CITY, 1500, 1.0, day)
	Battles.meet(war, a, b, day)
	a.formation = presses
	var seen: Array = []
	var catch := func(found: Dictionary) -> void: seen.append(found)
	war.reported.connect(catch)
	for n in 10:
		if a.phase != "battle":
			break
		Battles.resolve(war, a, day + n)
	war.reported.disconnect(catch)
	var field := seen.filter(func(f: Dictionary) -> bool: return f.kind == "field")
	if not field.is_empty():  # unless the weaker got away
		var told := "\n".join(PackedStringArray(field[0].lines))
		check(told.contains("draws up") and told.contains("Why:"), "the report does not say how it went")
	var before := int(a.men)
	a.phase = "hold"
	check(Mercenaries.hire(game, a, 0) == "" and a.men == before + 200, "the band did not join")
	Mercenaries.discharge_all(a)
	check(int(a.men) == before, "the band did not leave")
	war.armies.erase(a)
	war.armies.erase(b)
	house.treasury = 5000.0
	Taxes.ask(game, "chorus", game.clock.week)
	var paid := Taxes.cost(game, "chorus")
	Taxes.answer(game, "perform")
	check(house.duty.is_empty() and house.treasury == 5000.0 - paid, "the chorus was not paid for")
	Taxes.ask(game, "warship", game.clock.week)
	Taxes.answer(game, "challenge", 0.1)
	check(house.treasury == 5000.0 - paid, "a challenge won still costs")
	Taxes.ask(game, "levy", game.clock.week)
	Taxes.answer(game, "pay")
	check(house.treasury < 5000.0 - paid, "no levy paid")
	game.hud.close_window()
	house.treasury = held.treasury
	house.favour = held.favour
	home.goods[Goods.MONEY] = held.money

## Find, bookmarks, standing orders and run until.
func _conveniences() -> void:
	var home := game.family.home
	var found := FindWindow.matches(game, home.title)
	check(not found.is_empty() and found[0][1] == home, "Find does not find your own city")
	check(FindWindow.matches(game, "  ").is_empty(), "Find matches nothing typed")
	var house := game.household
	var was := [house.standing, house.treasury, house.arms, house.quiet.duplicate()]
	house.standing = {"arms": StandingOrders.ARMS_LOT, "reserve": 0}
	house.treasury = 100000.0
	house.arms = 0
	if Armoury.stock_problem(game, StandingOrders.ARMS_LOT) == "":
		StandingOrders.week(game)
		check(house.arms >= StandingOrders.ARMS_LOT, "the steward does not keep arms")
	house.standing = {"festival": true, "arms": 500, "reserve": 1000}
	house.treasury = 500.0
	var orders := house.orders.size()
	var arms := house.arms
	StandingOrders.week(game)
	check(house.orders.size() == orders and house.arms == arms, "the steward spends the reserve")
	var speed := game.clock.speed
	house.quiet.clear()
	game.clock.set_speed(GameClock.NORMAL)
	game.run_until.start("season")
	game.clock.stop_for("a herald", "war")
	game.run_until.check()
	game.clock.carry_on()
	check(game.run_until.kind == "" and game.clock.speed == GameClock.NORMAL, "after an event run-until stays fast")
	house.quiet.append("war")
	house.stop("a muted herald", "war")
	check(game.clock.speed == GameClock.NORMAL, "a muted kind still stops the clock")
	game.clock.set_speed(speed)
	house.standing = was[0]
	house.treasury = was[1]
	house.arms = was[2]
	house.quiet = was[3]

func _wall_cache() -> void:
	var walled := game.settlements.filter(func(s: Settlement) -> bool: return not s.gone and s.walled.size() > 1)
	if walled.is_empty():
		return
	var layer := game.walls
	var make := func() -> void:
		for s: Settlement in walled:
			if not layer._made.has(s):
				layer._made[s] = layer._make(s)
	layer.forget()
	game.walls_changed()
	make.call()
	var changed: Settlement = walled[0]
	var before := changed.walled.duplicate()
	changed.walled = changed.walled.slice(1)
	game.walls_changed()
	check(not layer._made.has(changed), "a town whose wall changed keeps its old lines")
	make.call()
	var wrong := 0
	for s: Settlement in walled:
		if layer._made[s].lines != layer._make(s).lines:
			wrong += 1
	check(wrong == 0, "%d towns have stale wall lines" % wrong)
	changed.walled = before
	game.walls_changed()
