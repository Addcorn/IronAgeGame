## TerrainScript.gd - attach to a TileMapLayer node, then run the scene.
## WASD/arrows scroll, wheel zooms, left click moves, click or drag the minimap
## to jump around, M shows the world map, Esc quits.
## L lists every settlement and its population, F opens your family's screen.
## Right-click a name, town or army for what you can do with it. Left-click one
## of your armies to choose it, then left-click the map to send it.
## The bar along the top opens the family, city, holdings, finance and
## diplomacy screens.
## Space pauses or resumes time, + and - change its speed. ~ opens the testing console.
## F3 shows or hides the log console.
## F5 saves, F9 loads, F10 goes back to the start screen.
## P runs the performance test, U the unit test. Logs are written to the logs folder.
## Map modes: 1 terrain, 2 height, 3 temperature, 4 moisture, 5 movement cost,
## 6 zones of influence, 7 fertility, 8 raw materials.

class_name TerrainGame
extends TileMapLayer
# Ties the parts together and handles input.
# Settings are in config.gd.

## One entry per terrain kind, with its name and colour, indexed by terrain id.
var terrains: Array[TerrainType] = []
## The full-detail map: one terrain byte per tile.
var map := GridMap2D.new(Config.MAP_SIZE)
var overview := GridMap2D.new(Config.COARSE_SIZE)  ## coarse copy, for pictures
var world: WorldGenerator                   ## keeps the height and climate data
## Every settlement, in a fixed order. Swallowed ones stay, so numbers never shift (see towns()).
var settlements: Array[Settlement] = []
## Finds walking paths over the full-detail tiles.
var pathfinder: Pathfinder
## Plans long journeys between places, for the unit stress test.
var router: Router
## Makes changes to settlements during play.
var manager: SettlementManager
## The current zones of influence.
var influence: Influence
## Draws the map, its overview picture and the map modes.
var renderer := MapRenderer.new()
## The on-screen interface.
var hud := Hud.new()
## Game time and speed.
var clock := GameClock.new()
## Weekly food, growth and trade.
var economy: Economy
## Vassals, tribute and loyalty between zones.
var diplomacy: Diplomacy
## Land and sea trading partners.
var network: TradeNetwork
var director: Director      ## advice given to cities
## The advisor's window.
var advisor := AdvisorPanel.new()
## Sea routes and harbours.
var sea_lanes: SeaLanes
## The bar of time and game buttons along the bottom.
var toolbar: Toolbar
var families: Array[Family] = []  ## the notable houses of the player's city
var family: Family                ## the one the player leads
var household: Household           ## their coin, offices and orders
var war: War                       ## armies on the map
var opinions: Opinions             ## what characters and cities think of one another
var leagues: Leagues  ## leagues, pacts and the wars being fought
var dispatches: Dispatches  ## heralds of war on the road
var scouting: Scouting             ## what you can see of the world
var nature: Nature                 ## weather, floods and sickness
var works: Works                   ## roads and colonies built during play
var war_story: WarStory  ## forts in enemy country, helot risings and the like
var objectives: Objectives  ## the goals of nations and your house
var territories: Territories       ## the land's areas and regions
var fleets: Fleets                 ## ships of war and pirates
var caravans: Caravans             ## merchants carrying goods between towns
var chronicle: Chronicle          ## what has happened, for the event log
var repute: Repute                ## honour, overreach, the gods' favour and justifications
var omens: Omens  ## boons, signs and holy quarrels
var institutions: Institutions  ## bodies within the towns, and their patrons
var console: Console              ## testing commands, on the ~ key
## The screen for picking a home city and family.
var chooser: StartChooser
## Index of the chosen map type in MapTypes.LIST.
var map_type := 0
var map_file := ""  ## set instead of map_type for a map loaded from a file
## Seed the world was built from.
var world_seed := 0
## The world as first made, packed for saving (see sim/world_store.gd).
var world_block := PackedByteArray()
## A kept world to load instead of building one.
var stored := PackedByteArray()
## True once the world is built and can be played.
var ready_to_play := false
var testing := false  ## a test has the camera
## How long the last world took to build.
var load_seconds := 0.0
## Collects timings for the frame rate display.
var perf := PerfMonitor.new()
## Tile under the mouse, or (-1, -1) if none.
var hovered := Vector2i(-1, -1)
var _last_view := []                        ## what was on screen last redraw
## Layer on which the hovered tile is marked.
var _overlay := Node2D.new()
## The map camera.
var _camera := Camera2D.new()
var _islands := PackedInt32Array()          ## landmass of each coarse cell
## Works out new zones in the background.
var _zone_thread: Thread
## Zones produced by the background thread, waiting to be used.
var _next_zones: Influence
## Set when zones need working out again.
var _zones_dirty := false
## Builds the world in the background while the loading screen shows.
var _load_thread: Thread
## The loading screen.
var _loading: LoadingScreen
## What the loading screen says is being done.
var _stage := ""
## How far through loading, from 0 to 1.
var _share := 0.0
## When the current loading stage began, in milliseconds.
var _stage_start := 0
## When loading began, in microseconds.
var _load_start := 0
## When the zone thread started, in microseconds.
var _zone_start := 0

## A saved game waiting to be put back once the scene has restarted.
static var _pending: Dictionary = {}

## Starts logging, then shows the start menu or loads the pending saved game.
func _ready() -> void:
	GameLog.start()
	PlayLog.watch_buttons(get_tree())
	LogConsole.ensure(self)
	add_child(VersionLabel.new())
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	if GenerationTest.active():
		_build_test_world()
		return
	if not _pending.is_empty():
		var data := _pending
		_pending = {}
		map_file = data.get("map_file", "")
		begin_loading(int(data.map_type), int(data.seed), data)
		return
	_show_title()

## The first screen: sandbox, scenario or a saved game.
func _show_title() -> void:
	var title := TitleMenu.new()
	title.sandbox.connect(func() -> void:
		title.queue_free()
		_show_map_menu())
	title.scenario.connect(func(chosen_seed: int) -> void:
		title.queue_free()
		map_file = Scenario.info().map
		begin_loading(-1, chosen_seed))
	title.continue_saved.connect(func(file: String) -> void:
		var data := SaveGame.read(file)
		if data.is_empty():
			return
		var saved_map: String = data.get("map_file", "")
		if not _can_load(data):
			return  # the map file has gone or is broken
		SaveGame.current = file
		title.queue_free()
		map_file = saved_map
		begin_loading(int(data.map_type), int(data.seed), data))
	add_child(title)

## The sandbox choices: a kind of world or a map file.
func _show_map_menu() -> void:
	var menu := MapMenu.new()
	menu.chosen.connect(func(index: int, chosen_seed: int) -> void:
		menu.queue_free()
		begin_loading(index, chosen_seed))
	menu.chosen_file.connect(func(path_to_map: String, chosen_seed: int) -> void:
		menu.queue_free()
		map_file = path_to_map
		begin_loading(-1, chosen_seed))
	menu.go_back.connect(func() -> void:
		menu.queue_free()
		_show_title())
	menu.run_generation_test.connect(func() -> void: GenerationTest.begin(get_tree()))
	add_child(menu)

## Whether the world behind a save can still be had.
static func _can_load(data: Dictionary) -> bool:
	var saved_map: String = data.get("map_file", "")
	return saved_map == "" or CustomMap.read(saved_map).error == "" \
		or FileAccess.file_exists(WorldStore.file_of(data.get("world", "")))

## One world of the generation test.
func _build_test_world() -> void:
	var case := GenerationTest.current()
	var test := GenerationTest.new()
	add_child(test)
	MapMenu.side = case[1]
	Config.realism = case[3]
	if case[0] is String:
		map_file = case[0]
	await begin_loading(-1 if case[0] is String else case[0], case[2])
	test.measure(self)

## Builds the world on another thread, so the progress bar can move.
func begin_loading(type: int, chosen_seed: int, saved := {}) -> void:
	# A save keeps its size; saves from before there was a choice are Standard.
	var side: int = MapMenu.side
	if not saved.is_empty():
		side = int(saved.get("size", Config.STANDARD_SIDE))
	if not saved.is_empty():
		Scenario.id = saved.get("scenario", "")
		Scenario.fantasy = saved.get("fantasy", false)
		Scenario.debug = saved.get("debug", false)
		Scenario.early = saved.get("early", false)
		Scenario.full = Scenario.LIST.any(func(entry: Dictionary) -> bool: return entry.full_map == map_file)
	Config.set_world_side(Config.STANDARD_SIDE if map_file != "" and not Scenario.active() else side,
		CustomMap.read(map_file).data.get("frame", {}) if map_file != "" else {})
	if not saved.is_empty():
		Config.realism = saved.get("realism", false)
	elif not GenerationTest.active():
		Config.realism = Settings.get_value("realism", false)
	GameLog.write("GAME", "%s: %s, seed %d, %d x %d tiles, %s style" % ["New world" if saved.is_empty() else "Loading a save",
		map_file if map_file != "" else MapTypes.LIST[type].name, chosen_seed, Config.MAP_SIZE.x, Config.MAP_SIZE.y,
		Config.style_name()])
	# A save keeps the world it was made with; older ones had neither setting.
	Config.fold_villages = saved.get("folded", false) if not saved.is_empty() else true
	Config.population_scale = saved.get("population", 1.0) if not saved.is_empty() \
		else (1.0 if GenerationTest.active() else float(Settings.get_value("population", 1.0)))
	if Scenario.active():  # the added villages fill in round the listed cities
		Config.population_scale = Scenario.FILL
	if not saved.is_empty():
		Config.sprawl = saved.get("sprawl", "full")
	else:
		var wide: bool = Config.scenario_sprawl if Scenario.active() \
			else (GenerationTest.active() or Settings.get_value("sprawl", true))
		Config.sprawl = "wide" if wide else "compact"
	Races.reload()  # pick up edited race files without restarting
	stored = WorldStore.fetch(saved.get("world", ""))
	var began := Time.get_ticks_msec()
	_loading = LoadingScreen.new()
	add_child(_loading)
	_load_thread = Thread.new()
	_load_thread.start(_generate.bind(type, chosen_seed))
	while _load_thread.is_alive():
		_loading.show_progress(_stage, _share)
		await get_tree().process_frame
	_load_thread.wait_to_finish()
	_load_thread = null
	_finish_setup()
	GameLog.write("LOAD", "World ready after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	if not saved.is_empty():
		if SaveGame.apply(self, saved):
			_recalculate_zones_now()
			if chronicle != null:
				chronicle.baseline()
			hud.panel.refresh_if_open(clock.week)
			toolbar.say("Game loaded.")
			GameLog.write("GAME", "Save loaded at week %d, %.1f s in all" % [clock.week, (Time.get_ticks_msec() - began) / 1000.0])
		else:
			GameLog.write("GAME", "The save did not match this world")
			toolbar.say("That save doesn't match this version, so a fresh world was made.")
		focus_camera(_start_tile())
	_loading.queue_free()
	if GenerationTest.active():
		_set_playing(true)
	elif family == null:  # a new game, or a save from before there were families
		choose_start()

# ---------- Your family ----------

## Stops the game until a home city and a family have been picked.
func choose_start() -> void:
	_set_playing(false)
	chooser = StartChooser.new()
	add_child(chooser)
	chooser.setup(self)
	chooser.chosen.connect(start_as)
	chooser.back_to_menu.connect(open_menu)

## Where the camera first looks: your city, or else the first settlement.
func _start_tile() -> Vector2i:
	if family != null:
		return family.home.pos
	return settlements[0].pos if not settlements.is_empty() else _find_start()

## Makes houses[index] the player's family and starts play in their city.
func start_as(houses: Array[Family], index: int) -> void:
	families = houses
	family = houses[index]
	start_household()
	if not family.children.is_empty():
		household.heir = family.children[0].name
	household.last_change = household.balance()
	GameLog.write("GAME", "Playing the %s of %s" % [family.name, family.home.title])
	if chooser != null:
		chooser.queue_free()
		chooser = null
	_set_playing(true)
	PlayLog.setup(self)
	chronicle.baseline()
	focus_on(family.home)
	hud.panel.hide()  # start on a clear map
	toolbar.say("You lead the %s of %s. Press F1 to learn how to play." % [family.name, family.home.title])
	if Scenario.active() and clock.week == Config.START_WEEK and leagues.list.is_empty():
		Scenario.found_leagues(self)
		household.start_in_power()
	objectives.baseline()
	if Scenario.active() and clock.week == Config.START_WEEK:
		Scenario.opening(self)

## Creates the household, chronicle and war for a new or loaded game.
func start_household() -> void:
	household = Household.new()
	household.setup(self)
	chronicle = Chronicle.new(self)
	opinions = Opinions.new(self)
	Diplomacy.book = opinions
	leagues = Leagues.new(self)
	repute = Repute.new(self)
	omens = Omens.new(self)
	institutions = Institutions.new(self)
	economy.omens = omens
	dispatches = Dispatches.new(self)
	dispatches.warned.connect(func(entry: Dictionary) -> void: WarTalk.warned(self, entry))
	dispatches.called.connect(func(entry: Dictionary) -> void: WarTalk.called(self, entry))
	scouting = Scouting.new(self)
	nature = Nature.new(self)
	works = Works.new(self)
	war_story = WarStory.new(self)
	objectives = Objectives.new(self)
	economy.nature = nature
	territories = Territories.new(self, territories)
	territories.redraw()
	renderer.territories = territories
	war = War.new()
	war.setup(self)
	war.prepare()
	war.news.connect(func(text: String, mine: bool) -> void:
		if mine:
			household.note(text, true, "war")
		else:
			GameLog.write("WAR", text))
	war.mentioned.connect(func(text: String) -> void:
		household.note(text, false, "war")
		if toolbar != null:
			toolbar.say(text))
	war.terms_asked.connect(func(army: Dictionary) -> void:
		household.stop("%s demands terms of %s." % [war.town(army.home).title, war.town(army.target).title], "war")
		TermsWindow.demanded(self, army))
	war.intruder.connect(_on_intruder)
	war.conquered.connect(func(army: Dictionary) -> void: WarTalk.conquered(self, army))
	war.peace_offered.connect(func(from: int, coin: int) -> void: WarTalk.sued(self, from, coin))
	war.captured.connect(func(captive: Dictionary) -> void: WarTalk.captive(self, captive))
	war.reported.connect(func(found: Dictionary) -> void: PlayLog.battle(self, found))
	war.reported.connect(func(found: Dictionary) -> void:
		if hud.visible and BattleReports.wanted(self, found):
			BattleReports.open(self, found))
	fleets = Fleets.new()
	fleets.setup(self)
	if caravans != null:
		caravans.stop()
	caravans = Caravans.new()
	caravans.setup(self)
	Cheats.yes_man = false
	household.reported.connect(func(text: String) -> void:
		if toolbar != null:
			toolbar.say(text))

## Stops the clock and says who has crossed into your lands.
func _on_intruder(army: Dictionary) -> void:
	var from := war.town(army.home)
	household.stop("An army of %s has entered your lands." % from.title, "war")
	var aim := war.town(army.target)
	var window := EventWindow.new("Enemy in your lands", "war")
	window.kind = "intruder"
	window.key = str(army.id)
	window.text("%s men of %s have entered the zone of %s%s. Time is paused." % [Settlement.commas(int(army.men)),
		from.title, family.home.title, ", marching on %s" % aim.title if army.phase == "march" else ""])
	var id := int(army.id)
	window.choice("Show me", func() -> void: hud.army_list.go_to(id))
	window.choice("Raise an army against them...", func() -> void: ArmyWindows.raise(self, {"aim": "destroy", "army": id}))
	window.choice("Close", Callable())
	hud.popup(window)
	chronicle.add("war", "%s men of %s have entered your lands." % [Settlement.commas(int(army.men)), from.title], family.home)

## Shows or hides the game interface and turns processing on or off.
func _set_playing(playing: bool) -> void:
	hud.visible = playing
	toolbar.visible = playing
	set_process(playing)
	set_process_input(playing)
	set_process_unhandled_input(playing)

## Builds everything at once. (The loading screen uses begin_loading instead.)
func start_game(type: int, chosen_seed: int) -> void:
	drop_week()
	_generate(type, chosen_seed)
	_finish_setup()

## Moves the loading screen on to its next stage.
func _report(stage: String, share: float) -> void:
	_end_stage()
	_stage = stage
	_share = share

## Notes how long the stage of loading just finished took.
func _end_stage() -> void:
	var now := Time.get_ticks_usec()
	if _stage_start > 0:
		GameLog.write("LOAD", "%-34s %6.2f s" % [_stage, (now - _stage_start) / 1000000.0])
	else:
		_load_start = now
	_stage_start = now

## All the slow work. Touches nothing on screen.
func _generate(type: int, chosen_seed: int) -> void:
	map_type = type
	world_seed = chosen_seed
	Config.km_scale = Scenario.km_scale(CustomMap.read(map_file).data, Config.COARSE_SIZE) if map_file != "" else 1.0
	if map.size != Config.MAP_SIZE:
		map = GridMap2D.new(Config.MAP_SIZE)
		overview = GridMap2D.new(Config.COARSE_SIZE)
	for id in TerrainData.TERRAIN_DATA.size():
		terrains.append(TerrainType.new(id, TerrainData.TERRAIN_DATA[id][0], Color(TerrainData.TERRAIN_DATA[id][1])))
	if not stored.is_empty():
		_report("Opening the saved world...", 0.2)
		world = WorldGenerator.new(Config.COARSE_SIZE, chosen_seed, maxi(type, 0), {})
		var kept := WorldStore.unpack(self, stored)
		if not kept.is_empty():
			world_block = stored
			_assemble(chosen_seed, kept.under, false)
			return
		GameLog.write("WARNING", "The kept copy of this world is damaged, so it is being built again")
	_report("Raising the land...", 0.02)
	var custom: Dictionary = {} if map_file == "" else CustomMap.read(map_file).data
	if Scenario.active():
		Scenario.prepare(custom)
	world = WorldGenerator.new(Config.COARSE_SIZE, chosen_seed, maxi(type, 0), custom)
	overview.tiles = world.generate()
	world.fertility = Fertility.survey(world, overview.tiles)
	var mark := Time.get_ticks_usec()
	world.deposits.survey(world, overview.tiles.duplicate())
	GameLog.write("LOAD", "  %-32s %6.2f s" % ["raw materials", (Time.get_ticks_usec() - mark) / 1000000.0])
	_report("Founding settlements and roads...", 0.3)
	var builder := SettlementBuilder.new(overview, world.rng, world.settings.all_islands)
	settlements = builder.build(custom)
	_islands = builder.islands
	if Scenario.active():
		Scenario.people(settlements)
	_report("Laying out towns and fields...", 0.6)
	Townscape.lay_out(overview, builder, world.elevation, world.river_barrier)
	if Config.fold_villages:
		var folded := builder.fold_swallowed()
		GameLog.write("LOAD", "  %d places folded into the cities that had grown round them" % folded)
	Farmland.lay_out(overview, builder, world.river_barrier, world.fertility)
	_report("Filling in the detail...", 0.72)
	Expander.expand(overview, builder, map, world.rng)
	_assemble(chosen_seed, builder.under, true)

## The rest of the work, the same for a new world and a kept one.
func _assemble(chosen_seed: int, under: Dictionary, new_world: bool) -> void:
	_report("Working out zones of influence...", 0.84)
	var ground := overview.tiles.duplicate()  # before the towns are painted on
	Influence.ties = Scenario.ties(settlements) if Scenario.active() else {}
	influence = Influence.new(overview, under, world, settlements)
	for s in settlements:  # show the town shapes in the zoomed-out picture
		for i in s.cells:
			overview.tiles[i] = TerrainData.BUILDING
	world.deposits.clear_felled(overview.tiles)
	_report("Peopling the world...", 0.9)
	manager = SettlementManager.new(settlements)
	if new_world:
		var stores := RandomNumberGenerator.new()
		stores.seed = world.rng.seed
		manager.fill_starting_values(stores, overview if map_file == "" else null)
		if Scenario.active():
			Scenario.cultures(settlements, CustomMap.read(map_file).data)
		Scenario.subcultures(settlements, chosen_seed)
		Lore.faiths(settlements)
	Growth.baseline(self)
	if new_world:
		world_block = WorldStore.capture(self, ground, under)
	sea_lanes = SeaLanes.new(overview)
	economy = Economy.new(manager, chosen_seed, sea_lanes)
	diplomacy = Diplomacy.new(manager, chosen_seed)
	_report("Opening trade routes...", 0.92)
	influence.apply(settlements)
	network = TradeNetwork.new(influence)
	network.update(economy.trade_groups(), sea_lanes)
	economy.network = network
	_report("Stocking the markets...", 0.94)
	economy.market = Market.new(settlements, world.deposits)
	economy.spread_work = true
	economy.market.prepare(chosen_seed, sea_lanes)
	Walls.establish(self)  # after the market, which knows who is on the sea
	for n in settlements.size():
		Government.found(settlements[n], n, chosen_seed)
	if Scenario.active():
		ScenarioHouses.apply_rulers(settlements)
		if new_world:
			Demes.establish(self)
	pathfinder = Pathfinder.new(map, terrains)
	router = Router.new(self)
	_report("Drawing the map...", 0.95)
	renderer.prepare(map, overview, world, terrains)
	_end_stage()

## Connects the built world to the screen, ready to play.
func _finish_setup() -> void:
	renderer.setup(self, _camera)
	renderer.influence = influence
	renderer.settlements = settlements
	renderer.network = network
	map.cell_changed.connect(renderer.on_cell_changed)
	walls.setup(self)
	add_child(walls)
	_overlay.z_index = 2
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_camera.position = map_to_local(_start_tile())
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = Config.MAP_SIZE.x * Config.TILE
	_camera.limit_bottom = Config.MAP_SIZE.y * Config.TILE
	add_child(_camera)
	_camera.make_current()
	add_child(hud)
	hud.world_name = "%s, seed %d" % [world.settings.name, world_seed]
	director = Director.new(self)
	hud.setup(self, renderer.overview_texture)
	hud.add_child(advisor)
	advisor.setup(self)
	toolbar = Toolbar.new()
	toolbar.layer = 2
	add_child(toolbar)
	toolbar.setup(self)
	clock.week_passed.connect(_on_week)
	hud.panel.refresh_if_open(clock.week)
	console = Console.new()
	add_child(console)
	console.setup(self)
	ready_to_play = true
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	perf.setup(self)
	add_child(perf)
	load_seconds = (Time.get_ticks_usec() - _load_start) / 1000000.0
	GameLog.write("LOAD", "Ready after %.2f s, %d settlements" % [load_seconds, settlements.size()])
	for line in MapReport.lines(self):
		GameLog.write("MAP", line)

# ---------- Time ----------

## Draws city walls and harbours.
var walls := WallLayer.new()

## Call when any wall or harbour changes.
func walls_changed() -> void:
	walls.refresh()
	if war != null:
		war.walls_changed()

## Set when the week just run calls for an autosave.
var _autosave_due := false

## Time a frame gives to the weekly work before leaving the rest for later.
const WEEK_BUDGET_MS := 8.0
## The parts of the current week still to be run: [name for the timings, job].
var _week_jobs: Array = []
## Milliseconds spent on the current week so far.
var _week_ms := 0.0
## Watches for what "Run until" is waiting on.
var run_until := RunUntil.new(self)

## Runs everything that happens once a week. While the game is playing it is
## done a part a frame, so no single frame carries the whole week; paused, in a
## fast test run or called by hand, it is all done at once.
func _on_week() -> void:
	finish_week()  # the last one, if a slow machine has not got through it
	_queue_week()
	if not (is_processing() and clock.speed > 0 and clock.fast <= 0.0):
		finish_week()

## Runs whatever is left of the week. Saving calls this.
func finish_week() -> void:
	while not _week_jobs.is_empty():
		_run_week_job()

## Forgets what is left of the week, when the world it belongs to is replaced.
func drop_week() -> void:
	_week_jobs.clear()

## One frame's share of the weekly work: the week's parts first, then the
## market's. It keeps going while there is time left, and does more than that
## when the next week is close, so no week is left to be finished in a rush.
func _work_on_week() -> void:
	var market := economy.market if economy != null else null
	var waiting := _week_jobs.size() + (market.pending() if market != null else 0)
	if waiting == 0:
		return
	var must := 1
	if clock.speed > 0:
		var seconds: float = (Config.SECONDS_PER_WEEK - clock._timer) / float(GameClock.SPEEDS[clock.speed])
		var frames := maxf(1.0, 0.8 * seconds / maxf(get_process_delta_time(), 0.001))
		must = maxi(1, ceili(waiting / frames))
	var until := Time.get_ticks_usec() + int(WEEK_BUDGET_MS * 1000.0)
	var done := 0
	while done < must or Time.get_ticks_usec() < until:
		if not _week_jobs.is_empty():
			_run_week_job()
		elif market != null and market.pending() > 0:
			market.step()
		else:
			return
		done += 1

## Runs the next part of the week.
func _run_week_job() -> void:
	var next: Array = _week_jobs.pop_front()
	var started := Time.get_ticks_usec()
	(next[1] as Callable).call()
	var ms := (Time.get_ticks_usec() - started) / 1000.0
	_week_ms += ms
	perf.add_time(next[0], ms)

## Lines up the parts of a week, in the order they must happen.
func _queue_week() -> void:
	var week := clock.week
	var news: Array = []
	_week_ms = 0.0
	Profiler.count("Weeks passed")
	for job in economy.jobs(week):
		_week_jobs.append(["Weekly economy", job])
	_week_jobs.append(["Weekly diplomacy", func() -> void:
		diplomacy.war = war
		news.append_array(diplomacy.tick(week, influence))
		director.review(week)])
	_week_jobs.append(["  leagues and objectives", func() -> void:
		if household != null:
			leagues.week(week)
			war_story.week(week)
			repute.week()
			omens.week()
			institutions.week()
			objectives.week(week)
			Taxes.week(self, week)])
	_week_jobs.append(["  walls and sieges", func() -> void:
		Walls.week(self, week)
		Armoury.week(self)
		Siege.build_week(self, week)])
	if household != null:
		for job in household.jobs(week):
			_week_jobs.append(["  households, rulers, AI", job])
	_week_jobs.append(["  news and records", _tell_week.bind(week, news)])
	_week_jobs.append(["  city bills", func() -> void:
		if war != null and fleets != null:
			Bills.week(self, week)
			Mercenaries.week(self)])
	_week_jobs.append(["  opinions", func() -> void:
		if opinions != null:
			opinions.week(week)])
	if nature != null:
		_week_jobs.append(["  plague and weather", func() -> void: nature.week(week)])
		_week_jobs.append(["  roads and colonies", func() -> void: works.week(week)])
		_week_jobs.append(["  regions", func() -> void: territories.week(week)])
	# Once a month, see whether any place has changed size.
	if week % 4 == 0:
		_week_jobs.append(["  town sizes", func() -> void:
			if economy.reclassify():
				_zones_dirty = true])
		_week_jobs.append(["  towns shrinking", func() -> void: Growth.shrink(self)])
	# Streets are laid out once a season.
	if week % 13 == 0:
		_week_jobs.append(["  towns spreading", func() -> void: Growth.spread(self)])
	_week_jobs.append(["  screen updates", _end_week.bind(week)])

## Passes the week's news on to you and the record.
func _tell_week(week: int, news: Array) -> void:
	if household != null:
		for item in economy.news:
			household.note(item, family.home in economy.blighted, "city")
		for item: Array in economy.shop_news:
			var place: Settlement = item[0]
			if place == family.home or place.overlord == family.home or place.suzerain == family.home:
				household.note(item[1], false, "city")
		for item: Array in economy.riots:
			var s: Settlement = item[0]
			if s == family.home or s.overlord == family.home or s.suzerain == family.home:
				household.note(item[1], true, "city")
	if chronicle != null and household != null:
		chronicle.watch()
	for item: String in news:
		GameLog.write("NEWS", "week %d: %s" % [week, item])
	if not news.is_empty():
		var more := "" if news.size() == 1 else "  (and %d more)" % (news.size() - 1)
		toolbar.say(news[0] + more)
		_vassals_changed()
		_zones_dirty = true  # gaps between allies may open or close

## Redraws what shows the week's changes, and closes the books on it.
func _end_week(week: int) -> void:
	if clock.fast <= 0.0:  # nobody is looking during a fast forward
		paint_blocs()
		hud.panel.refresh_if_open(week)
		hud.screens.refresh()
		if hud.page.visible:
			hud.page.refresh()
	_last_view = []  # names and numbers on the map may have changed
	SeasonSummary.week(self, week)
	var ms := _week_ms
	perf.add_time("Whole weekly update", ms)
	_week_costs.append(ms)
	if clock.week % 52 == 0 and family != null:
		PlayLog.year(self, _week_costs)
		_week_costs.clear()
	if ms > Config.SLOW_WEEK_MS:
		GameLog.write("WARNING", "Week %d took %.0f ms to work out" % [clock.week, ms])
	if clock.week % 4 == 0:
		_log_status()
	var every := SaveGame.autosave_weeks()
	if every > 0 and clock.week % every == 0 and family != null and not testing \
			and Time.get_ticks_msec() - _last_autosave >= AUTOSAVE_GAP_MS:
		_last_autosave = Time.get_ticks_msec()
		_autosave_due = true

## What each week of this year took to work out, ms, for the yearly log.
var _week_costs := PackedFloat32Array()

## Real milliseconds at least between autosaves: at speed a season passes in
## seconds, and writing a large world each time stalled the game.
const AUTOSAVE_GAP_MS := 120000

## When the last autosave was asked for, in milliseconds since starting.
var _last_autosave := -AUTOSAVE_GAP_MS

## A monthly line on how the world is doing.
func _log_status() -> void:
	var hungry := 0
	var food := 0.0
	var vassals := 0
	for s in towns():
		food += s.food
		if s.hunger > 0.01:
			hungry += 1
		if s.suzerain != null:
			vassals += 1
	GameLog.write("STATUS", "week %d: %s people, %d hungry places, %s t of food stored, %d places in vassal zones" % [
		clock.week, Settlement.commas(manager.total_population()), hungry, Settlement.commas(roundi(food)), vassals])

## Recolours the zones after a vassal tie changes.
func _vassals_changed() -> void:
	renderer.recolour_zones()
	hud.redraw()

## Every place still standing on its own (the list also keeps swallowed ones).
func towns() -> Array:
	return settlements.filter(func(s: Settlement) -> bool: return not s.gone)

## Real milliseconds between one reworking of the zones and the next.
const ZONE_GAP_MS := 12000

## Real milliseconds before a change of vassals alone is worth reworking for.
const ZONE_TIES_GAP_MS := 120000

## When the zones were last reworked, in milliseconds since starting.
var _zones_started := -ZONE_GAP_MS

## Whether the zones are being reworked in the background just now.
func zones_reworking() -> bool:
	return _zone_thread != null

## Call after changing roads or settlement sizes; zones follow shortly.
func mark_zones_dirty() -> void:
	_zones_dirty = true

## Starts or collects the background reworking of zones.
func _update_zones() -> void:
	if _zone_thread != null:
		if _zone_thread.is_alive():
			return
		_zone_thread.wait_to_finish()
		_zone_thread = null
		var loaded := Time.get_ticks_usec()
		_use_zones(_next_zones)
		GameLog.write("TIME", "Zones reworked: %.2f s in the background, then %.0f ms to show them" % [
			(loaded - _zone_start) / 1000000.0, (Time.get_ticks_usec() - loaded) / 1000.0])
	elif _zones_dirty and Time.get_ticks_msec() - _zones_started >= ZONE_GAP_MS and _zones_need_work():
		_zones_started = Time.get_ticks_msec()
		_zones_dirty = false
		_zone_thread = Thread.new()
		_zone_start = Time.get_ticks_usec()
		var repaint := renderer.zones_painted()
		_zone_thread.start(func() -> void:
			var next := influence.recalculated(settlements)
			if repaint:  # paint it here too, so the game doesn't stall
				next.paint(settlements, renderer.land_picture())
			_next_zones = next, Thread.PRIORITY_LOW)

## Whether anything the zones are drawn from has changed. The reworking slows
## the whole game while it runs, so news that can't move a border is ignored,
## and new vassal ties (which only fill gaps) wait their turn.
func _zones_need_work() -> bool:
	if Influence.sizes_of(settlements) != influence.sizes:
		return true
	if Influence.lords_of(settlements) == influence.lords:
		_zones_dirty = false
		return false
	return Time.get_ticks_msec() - _zones_started >= ZONE_TIES_GAP_MS

## Reworks the zones immediately, on this thread.
func _recalculate_zones_now() -> void:
	_use_zones(influence.recalculated(settlements))

## Switches to new zones and updates everything that depends on them.
func _use_zones(zones: Influence) -> void:
	var steps: PackedStringArray = []
	var last := [Time.get_ticks_usec()]
	var mark := func(what: String) -> void:
		var now := Time.get_ticks_usec()
		if now - last[0] > 5000:
			steps.append("%s %.0f ms" % [what, (now - last[0]) / 1000.0])
		last[0] = now
	influence = zones
	influence.apply(settlements)
	mark.call("apply")
	diplomacy.prune()
	sea_lanes.forget_partners()
	mark.call("diplomacy")
	network.update(economy.trade_groups(), sea_lanes)
	mark.call("trade routes")
	renderer.refresh_zones(influence)
	hud.world_map.texture = renderer.set_mode(renderer.mode)
	mark.call("map picture (mode %d)" % renderer.mode)
	hud.panel.use_zones(influence)
	hud.redraw()
	mark.call("panels")
	if not steps.is_empty():
		GameLog.write("TIME", "Showing zones: " + ", ".join(steps))

## Waits for background threads before the scene is closed.
func _exit_tree() -> void:
	renderer.finish_drawing()
	if caravans != null:
		caravans.stop()
	if router != null:
		router.finish()
	for thread in [_load_thread, _zone_thread]:
		if thread != null and thread.is_started():
			thread.wait_to_finish()

# ---------- Saving and the start screen ----------

## The week the game was last saved or loaded, or -1 if never.
var saved_week := -1

## Saves the game (to the quick save unless told otherwise) and reports on it.
func save_game(to := "") -> void:
	var started := Time.get_ticks_usec()
	var done := SaveGame.save(self, to)
	GameLog.write("GAME", "%s at week %d (%.0f ms)" % ["Saved" if done else "Save FAILED", clock.week,
		(Time.get_ticks_usec() - started) / 1000.0])
	toolbar.say("Game saved." if done else "The game could not be saved.")

## Reloads the scene with a save queued up (the quick save unless told otherwise).
func load_game(from := "", sure := false) -> void:
	var data := SaveGame.read(from)
	if data.is_empty():
		toolbar.say("There is no saved game yet.")
		return
	if not _can_load(data):
		toolbar.say("That save's map file has gone.")
		return
	if not sure and _confirm_leaving("Load a saved game?", "Load it", load_game.bind(from, true)):
		return
	if from != "":
		SaveGame.current = from
	_pending = data
	get_tree().reload_current_scene()

## Returns to the start screen.
func open_menu(sure := false) -> void:
	if not sure and _confirm_leaving("Leave for the main menu?", "Leave", open_menu.bind(true)):
		return
	get_tree().reload_current_scene()

## If a game is under way, asks before it is thrown away. True if it asked.
func _confirm_leaving(title: String, word: String, go: Callable) -> bool:
	if family == null or hud == null:
		return false
	var saved := "This game has not been saved."
	if saved_week >= 0:
		var ago := clock.week - saved_week
		saved = "Last saved this week." if ago == 0 else "Last saved %d week%s ago." % [ago, "" if ago == 1 else "s"]
	hud.confirm(title, saved + "\nAnything since then will be lost.", "scroll", word, go)
	return true

## Starts the frame rate test.
func run_performance_test() -> void:
	_run_test(PerfTest.new())

## Starts the many-units test.
func run_unit_test() -> void:
	_run_test(UnitTest.new())

## Watches the world run for this many weeks, measuring as it goes.
func run_observer(weeks: int, forward := false) -> void:
	var test := ObserverTest.new()
	test.weeks = weeks
	test.forward = forward
	_run_test(test)

## Adds a test and lets it run, unless one is already running.
func _run_test(test: GameTest) -> void:
	if testing or not is_processing():
		test.free()
		return
	add_child(test)
	test.setup(self)

# ---------- The sea ----------

## Whether this tile is sea.
func is_sea(tile: Vector2i) -> bool:
	return map.get_terrain(tile) <= TerrainData.SHALLOW_WATER

## Number of the landmass under this tile.
func island_at(tile: Vector2i) -> int:
	var cell := tile / Config.DETAIL
	return _islands[cell.y * Config.COARSE_SIZE.x + cell.x]

## The land tile nearest the middle of the map.
func _find_start() -> Vector2i:
	var centre := Config.MAP_SIZE / 2
	for r in maxi(Config.MAP_SIZE.x, Config.MAP_SIZE.y) / 2:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := centre + Vector2i(dx, dy)
				var id := map.get_terrain(p)
				if id > TerrainData.SHALLOW_WATER and id != TerrainData.RIVER and id != TerrainData.LAKE:
					return p
	return centre

## Opens or closes the advisor, closing other windows first.
func toggle_advisor() -> void:
	hud.screens.close()
	hud.page.close()
	hud.panel.hide()
	advisor.toggle()

## Whose view the leagues and war maps take; null is the whole world on the
## leagues map and your own city on the war map.
var viewpoint: Settlement
var _painted := ""  ## what the leagues or war map was last drawn for

## Redraws the leagues or war map if it is showing and anything has changed.
func paint_blocs(force := false) -> void:
	if renderer.mode == MapRenderer.CULTURES:
		var stamp := "cultures %d" % (clock.week / 13)
		if stamp != _painted or force:
			_painted = stamp
			var peoples := PackedColorArray()
			for s: Settlement in settlements:
				peoples.append(Cultures.colour(s.main_culture()))
			hud.world_map.texture = renderer.recolour_country(peoples)
		return
	if leagues == null or family == null or renderer.mode not in [MapRenderer.LEAGUES, MapRenderer.WAR]:
		return
	if viewpoint != null and viewpoint.gone:
		viewpoint = null
	var seen := viewpoint
	if renderer.mode == MapRenderer.WAR and seen == null:
		seen = family.home
	var wanted := "%d %d %d %d" % [renderer.mode, leagues.version, clock.week / 4,
		-1 if seen == null else settlements.find(seen)]
	if wanted == _painted and not force:
		return
	_painted = wanted
	var colours := leagues.war_colours(seen) if renderer.mode == MapRenderer.WAR \
		else leagues.alliance_colours(seen)
	hud.world_map.texture = renderer.recolour_country(colours)

## Takes a place's point of view on the leagues or war map (null: back to all).
func look_from(place: Settlement) -> void:
	viewpoint = place
	paint_blocs()

## Changes the map mode.
func set_mode(new_mode: int) -> void:
	if new_mode != renderer.mode and not testing:
		GameLog.write("ACTION", "Map mode: " + MapRenderer.MODE_NAMES[new_mode])
	viewpoint = null
	var blocs := new_mode in [MapRenderer.LEAGUES, MapRenderer.WAR, MapRenderer.CULTURES]
	if blocs and leagues != null and family != null:
		renderer.mode = new_mode  # drawn once, with its own colours
		paint_blocs(true)
	else:
		hud.world_map.texture = renderer.set_mode(new_mode)  # the minimap uses this too
		paint_blocs(true)
	_overlay.queue_redraw()

## Keyboard shortcuts, map zoom and clicks that no window has taken.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		hud.toggle_world_map()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F and event.ctrl_pressed:
		FindWindow.open(self)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 \
			and event.physical_keycode <= KEY_9 and (event.ctrl_pressed or event.alt_pressed):
		if event.ctrl_pressed:
			FindWindow.mark(self, event.physical_keycode - KEY_0)
		else:
			FindWindow.recall(self, event.physical_keycode - KEY_0)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_H, KEY_HOME]:
		FindWindow.go_home(self)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_L:
		hud.toggle_list()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		hud.toggle_screen(Screens.FAMILY)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_0 and event.physical_keycode <= KEY_9:
		# The keys run 1 to 9, then 0.
		var mode: int = MapModes.bound()[posmod(event.physical_keycode - KEY_1, 10)]
		if mode >= 0:
			set_mode(mode)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		set_mode(10)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		clock.toggle_pause()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_EQUAL, KEY_KP_ADD]:
		clock.set_speed(clock.speed + 1)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		clock.set_speed(clock.speed - 1)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1:
		Tutorial.open(self)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		PlayLog.mark(self)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		LogConsole.toggle()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F5:
		save_game()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_I:
		toggle_advisor()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B:
		QuickBuild.open(self)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P:
		run_performance_test()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_U:
		run_unit_test()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F9:
		load_game()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F10:
		open_menu()
	elif event is InputEventMouseMotion:
		hovered = local_to_map(get_local_mouse_position())
		_overlay.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			# A menu under the mouse keeps the wheel, even at the end of its list.
			if get_viewport().gui_get_hovered_control() == null:
				_zoom_camera(1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if hud.covered():
				return
			# A click opens a settlement's full page. With Ctrl held it opens the
			# small panel over the map instead.
			var quick: bool = event.ctrl_pressed or event.meta_pressed
			var clicked := hud.settlement_at_screen(event.position)
			if clicked != null:
				if quick:
					hud.show_settlement(clicked)
				else:
					hud.show_page(clicked)
				return
			if hud.world_map.visible:
				return
			var target := local_to_map(get_local_mouse_position())
			# Its buildings count as the settlement too.
			var town := manager.at(target)
			if town != null:
				if not quick:
					hud.show_page(town)
					return
				hud.show_settlement(town)

## Handles Esc: closes whatever is on top, and quits when nothing is.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):  # Esc closes the panel, then quits
		if hud.picking():
			hud.cancel_pick()
		elif hud.close_window():
			pass
		elif hud.build_what != "":
			hud.stop_building()
		elif hud.selected >= 0 and not hud.covered():
			hud.select_army(-1)
		elif hud.quick.visible:
			hud.quick.hide()
		elif hud.matches.visible:
			hud.matches.hide()
		elif hud.page.visible:
			hud.page.go_back()
		elif hud.screens.current >= 0:
			hud.screens.close()
		elif hud.panel.visible:
			hud.panel.hide()
		else:
			get_tree().quit()

## Centres the camera on a tile.
func focus_camera(tile: Vector2i) -> void:
	move_camera(map_to_local(tile))

## Takes the camera to a settlement and shows its information.
func focus_on(s: Settlement) -> void:
	hud.world_map.hide()
	# Close enough to see the streets, far enough to fit a bigger town.
	var fit := get_viewport_rect().size.y / (s.radius * 2.5 * Config.TILE)
	var z := clampf(fit, Config.TILE_ZOOM, 1.0)
	_camera.zoom = Vector2(z, z)
	move_camera(map_to_local(hud.middle_of(s)))
	hud.show_settlement(s)

## Keeps the view inside the map.
func move_camera(target: Vector2) -> void:
	var half := get_viewport_rect().size / (2.0 * _camera.zoom.x)
	_camera.position = target.clamp(half, Vector2(Config.MAP_SIZE * Config.TILE) - half)

## Where on the map the view is centred.
func camera_spot() -> Vector2:
	return _camera.position

## Moves the camera with the arrow or WASD keys, faster with Shift held.
func _pan_camera(delta: float) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return  # typing, not steering
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	dir.x += int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	dir.y += int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	if dir == Vector2.ZERO:
		return
	var speed := Config.PAN_SPEED * (Config.PAN_FAST if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	move_camera(_camera.position + dir.limit_length() * speed * delta / _camera.zoom.x)
	hovered = local_to_map(get_local_mouse_position())
	_overlay.queue_redraw()

## Zooms the camera by a factor, within limits.
func _zoom_camera(factor: float) -> void:
	var z := clampf(_camera.zoom.x * factor, Config.MIN_ZOOM, Config.MAX_ZOOM)
	_camera.zoom = Vector2(z, z)
	move_camera(_camera.position)

## Advances time, movement and background work each frame.
func _process(delta: float) -> void:
	if _autosave_due and _week_jobs.is_empty():
		_autosave_due = false
		SaveGame.autosave(self)
	_pan_camera(delta)
	# At the fast speeds a frame can cover several days, so it is cut into steps
	# of about a day each, and armies and messengers don't skip any.
	var steps := clampi(ceili(delta * GameClock.SPEEDS[clock.speed] * 7.0 / Config.SECONDS_PER_WEEK), 1, MOST_STEPS)
	var t := Time.get_ticks_usec()  # each part is timed, to explain stutters
	for step in steps:
		clock.advance(delta / steps)
		t = _advance_world(perf)
	if household != null:
		var merchants_seen: bool = not caravans.list.is_empty() and _camera.zoom.x >= Caravans.SEEN_ZOOM and clock.speed > 0
		if not household.orders.is_empty() or not war.armies.is_empty() or not fleets.list.is_empty() or merchants_seen:
			hud.redraw()  # messengers and armies on the move
	_work_on_week()
	t = perf.lap("Market", Time.get_ticks_usec())
	_update_zones()
	t = perf.lap("Zones", t)
	if territories != null and territories.poll() and renderer.mode == 10:
		set_mode(10)  # borders spread in the background are now in place
	t = perf.lap("Regions", t)
	run_until.check()
	toolbar.refresh(delta)
	renderer.update_chunks()
	t = perf.lap("Map chunks", t)
	hud.refresh()
	t = perf.lap("Screen panels", t)
	var state := [_camera.position, _camera.zoom, get_viewport_rect().size]
	if state != _last_view:  # only redraw these when something has changed
		_last_view = state
		hud.redraw()
		_overlay.queue_redraw()
	elif renderer.mode == MapRenderer.SUPPLY and clock.speed > 0 \
			and Time.get_ticks_msec() - _supply_drawn >= SupplyView.REDRAW_MS:
		_supply_drawn = Time.get_ticks_msec()
		_overlay.queue_redraw()  # the armies are moving
	router.update()
	perf.lap("Routes", t)

## Most steps one frame's time is cut into.
const MOST_STEPS := 4

## Moves messengers, armies, builders, merchants and fleets on to the present
## moment. Returns the time the last part finished, for the timings.
func _advance_world(monitor: PerfMonitor) -> int:
	var t := Time.get_ticks_usec()
	if household == null:
		return t
	household.advance(clock.day())
	t = monitor.lap("Household", t)
	war.advance(clock.day())
	t = monitor.lap("War", t)
	works.advance(clock.day())
	caravans.advance(clock.day())
	t = monitor.lap("Merchants", t)
	fleets.advance(clock.day())
	return monitor.lap("Fleets", t)

## Runs one whole week there and then, a day at a time, drawing nothing. The
## fast forward uses this, with the game's own frame work switched off.
func run_week_unseen() -> void:
	for d in 7:
		clock.set_part(d / 7.0)
		_advance_world(perf)
	clock.set_part(0.0)
	clock.step()  # with clock.fast set, the whole week's work is done at once
	economy.market.flush()

## The zones, regions and routes that are otherwise kept up frame by frame.
func catch_up_unseen() -> void:
	_autosave_due = false
	_update_zones()
	if territories != null:
		territories.poll()
	router.update()

## When the supply lines were last redrawn for moving armies.
var _supply_drawn := 0

## Marks the tile under the mouse.
func _draw_overlay() -> void:
	if renderer.mode == MapRenderer.SUPPLY and war != null and family != null:
		SupplyView.draw(self, _overlay)
	if map.has_cell(hovered):
		var corner := map_to_local(hovered) - Vector2(Config.TILE, Config.TILE) / 2.0
		_overlay.draw_rect(Rect2(corner, Vector2(Config.TILE, Config.TILE)), Color.WHITE, false, 3.0)
