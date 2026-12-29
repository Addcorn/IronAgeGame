extends SceneTree
# Checks families, governments, offices and travelling orders. Run from the
# project folder:
#   godot --headless --path . -s res://tests/house_test.gd
var fails := 0
var game: TerrainGame

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		if fails < 20:
			print("FAIL: ", what)

func _init() -> void:
	run()

# One week of play, with the days inside it.
func week() -> void:
	game.clock.week += 1
	game._on_week()
	game.economy.market.flush()
	game.household.advance(game.clock.day())

func run() -> void:
	SaveGame.path = "user://test_save.json"  # never the player's own save
	await process_frame
	game = load("res://tile_map_layer.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for c in game.get_children():
		if c is MapMenu:
			c.queue_free()
	Config.set_world_side(Config.STANDARD_SIDE)
	game.start_game(0, 1001)
	game.choose_start()
	var city: Settlement = null
	for s: Settlement in game.settlements:
		if s.race == "Human" and s.type >= 5:
			city = s
			break
	game.start_as(FamilyGenerator.generate(city, game.settlements.find(city), game.world_seed), 0)
	game.clock.set_speed(0)
	var house := game.household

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
	house.treasury = 5000.0
	var regard: float = far.government.regard
	check(house.send("gift", {"to": far, "house": -1, "amount": 100}), "gift sent")
	check(house.treasury == 4900.0, "paid when sent")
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

	# Twenty years.
	for i in 52 * 20:
		week()
		check(house.treasury >= 0.0, "treasury below zero")
		check(game.family.head != null, "house without a head")
	for i in 30:
		week()
	check(house.orders.is_empty(), "orders all came home: %d left" % house.orders.size())
	check(city.buildings.get(industry, 0) >= before + 1, "workshop built")
	print("  after twenty years: %d in your house, %d drachmae, favour %d, offices %s" % [
		game.family.members().size(), house.treasury, house.favour, house.offices])
	for family: Family in game.families:
		print("  %s: head %s, %d, %d members" % [family.title(), family.head.name,
			family.head.age(game.clock.week), family.members().size()])
	for entry: Dictionary in house.log.slice(0, 8):
		print("    ", entry.text)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
