extends SceneTree
func _initialize() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false
	PlayLog.set_test_mode(true)
	SaveGame.folder = "/tmp/athens/saves"
	var game: TerrainGame = load("res://tile_map_layer.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for c in game.get_children():
		if c is TitleMenu:
			c.queue_free()
	Scenario.id = "peloponnesian_war"
	Scenario.full = false
	Scenario.fantasy = false
	Scenario.early = true
	Config.set_world_side(Config.STANDARD_SIDE)
	Config.population_scale = Scenario.FILL
	game.map_file = Scenario.info().map
	game.start_game(-1, 1001)
	var me := SeaWar._named(game, "Athens")
	game.start_as(FamilyGenerator.generate(me, game.settlements.find(me), game.world_seed), 0)
	game.clock.set_speed(0)
	game.set_process(false)
	Profiler.start()
	var began := Time.get_ticks_msec()
	for w in 780:
		game.clock.week += 1
		game._on_week()
		game.economy.market.flush()
		var day := game.clock.day()
		game.household.advance(day)
		game.war.advance(day)
		game.works.advance(day)
		game.caravans.advance(day)
		game.fleets.advance(day)
		for c in game.hud._windows.get_children():
			c.close()
		if w % 4 == 0:
			await process_frame
	var people := 0
	for s: Settlement in game.settlements:
		people += s.population
	print("TOOK %d s, people %d" % [(Time.get_ticks_msec() - began) / 1000, people])
	var f: Dictionary = Profiler.funcs
	var keys := f.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return f[a][3] > f[b][3])
	for k: String in keys.slice(0, 22):
		print("PROF %-32s calls %8d own %7d ms worst %6.1f" % [k, f[k][0], f[k][3] / 1000, f[k][2] / 1000.0])
	quit()
