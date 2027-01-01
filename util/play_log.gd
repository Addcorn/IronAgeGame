class_name PlayLog
extends RefCounted
## The fuller account kept for testing: the set-up of a game, every battle, a
## line on each great city once a year, and the "mark this" key. Button presses
## and the computer's reasons are only noted in debug mode or test mode.

const MARKS := 10       ## marked moments kept
const CITIES := 12      ## how many of the largest cities get a yearly line

static var test_mode := false  ## test saves kept apart, no autosave, full log
static var _held := []          ## the save paths to go back to after test mode

## Whether the finer detail is wanted.
static func detail() -> bool:
	return test_mode or Scenario.debug

## Turns test mode on or off. Test saves go in their own folder, so the
## player's own games are never written to.
static func set_test_mode(on: bool) -> void:
	if on == test_mode:
		return
	test_mode = on
	if on:
		_held = [SaveGame.path, SaveGame.folder]
		SaveGame.folder = "user://test_saves"
		SaveGame.path = "user://test_saves/quick.json"
		DirAccess.make_dir_recursive_absolute(SaveGame.folder)
	else:
		SaveGame.path = _held[0]
		SaveGame.folder = _held[1]
	GameLog.write("GAME", "Test mode %s" % ("on: separate saves, no autosave, full log" if on else "off"))

## What is being played, for the top of the story.
static func setup(game: TerrainGame) -> void:
	GameLog.write("SETUP", "version %s, %s%s, sprawl %s, shortages %s, debug %s, test mode %s" % [
		Version.NUMBER, Scenario.id if Scenario.active() else "sandbox",
		" (%s, %s, %s)" % ["434 BC" if Scenario.early else "431 BC", "fantasy" if Scenario.fantasy else "historical",
			"full map" if Scenario.full else "Greece"] if Scenario.active() else "",
		Config.sprawl, Hardship.NAMES[Hardship.severity], Scenario.debug, test_mode])
	GameLog.write("SETUP", "seed %d, house of %s, city %s (%d people)" % [game.world_seed,
		game.family.title(), game.family.home.title, game.family.home.population])

## One battle, raid or siege: who fought, how good they were and what it cost.
static func battle(game: TerrainGame, found: Dictionary) -> void:
	var parts := PackedStringArray()
	for one: Dictionary in found.sides:
		parts.append("%s lost %s" % [one.name, one.lost])
	GameLog.write("BATTLE", "week %d, %s: %s" % [game.clock.week, found.title, "; ".join(parts)])
	for id: int in found.ids:
		var army := game.war.find(id)
		if army.is_empty():
			continue
		var home := game.war.town(army.home)
		var tiers := PackedStringArray(army.get("kinds", {}).keys().map(
			func(kind: String) -> String: return "%s %d" % [kind, Tiers.of(home, kind)]))
		GameLog.write("BATTLE", "  %s: %d men left, edge %.2f, worth now %.0f%s; %s%s" % [home.title, army.men,
			army.edge, game.war.fighting(army), ", unbeaten" if Tiers.unbeaten(home) else "", ", ".join(tiers),
			", pursues" if army.get("pursue", false) else ""])
	for line: String in found.lines.slice(-2):
		GameLog.write("BATTLE", "  " + line)

## Why a computer-run city did, or did not do, something.
static func decision(city: Settlement, what: String) -> void:
	if detail():
		GameLog.write("AI", "%s: %s" % [city.title, what])

## Notes every press of a button made under this tree, when detail is wanted.
static func watch_buttons(tree: SceneTree) -> void:
	tree.node_added.connect(func(node: Node) -> void:
		var button := node as BaseButton
		if button != null and not button.has_meta("logged"):
			button.set_meta("logged", true)
			button.pressed.connect(_clicked.bind(button)))

## One press of a button, with the window it was in.
static func _clicked(button: BaseButton) -> void:
	if not detail() or not is_instance_valid(button):
		return
	var words: String = (button as Button).text if button is Button else ""
	if words == "":
		words = button.tooltip_text if button.tooltip_text != "" else str(button.name)
	var where := ""
	var up := button.get_parent()
	while up != null:
		if up is EventWindow:
			where = " (in %s)" % (up as EventWindow).kind
			break
		up = up.get_parent()
	GameLog.write("CLICK", words.replace("\n", " ") + where)

## The state of the world, once a year: the great cities and the game's weight.
static func year(game: TerrainGame, week_ms: PackedFloat32Array) -> void:
	var total := 0.0
	var worst := 0.0
	for ms in week_ms:
		total += ms
		worst = maxf(worst, ms)
	GameLog.write("YEAR", "%s: weeks took %.0f ms on average, %.0f ms at worst; %d MB, %d objects, %d nodes (%d orphaned)" % [
		Scenario.year_words(game.clock.year()), total / maxi(week_ms.size(), 1), worst,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	var people := 0
	var towns := 0
	for s: Settlement in game.settlements:
		if not s.gone:
			people += s.population
			towns += 1
	GameLog.write("YEAR", "  %d people in %d places; %d armies, %d fleets; your house has %d drachmae" % [people, towns,
		game.war.armies.size(), game.fleets.list.size(), game.household.treasury])
	GameLog.write("YEAR", "  coin %.2f a head; this year: %s" % [Bills.per_head(game), Purse.take()])
	var great := game.settlements.filter(func(s: Settlement) -> bool: return not s.gone and s.type >= 4)
	great.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	for s: Settlement in great.slice(0, CITIES):
		var held := game.settlements.filter(
			func(o: Settlement) -> bool: return not o.gone and (o.suzerain == s or o.holder == s)).size()
		GameLog.write("YEAR", "  %s: %d people, %d fighting men, %d coin, honour %.1f, %d enemies, holds %d%s" % [
			s.title, s.population, game.war.available(s), s.goods.get(Goods.MONEY, 0.0) + s.government.get("fund", 0.0),
			game.repute.honour(s), game.leagues.enemies(s).size(), held, ", unbeaten" if Tiers.unbeaten(s) else ""])

## "Mark this": a picture of the screen, a line in the log and a copy of the
## game, for something that looks wrong.
static func mark(game: TerrainGame) -> void:
	var dir := GameLog.folder().path_join("marks")
	DirAccess.make_dir_recursive_absolute(dir)
	if not FileAccess.file_exists(dir.path_join(".gdignore")):  # keep Godot from importing the pictures
		FileAccess.open(dir.path_join(".gdignore"), FileAccess.WRITE)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var picture := game.get_viewport().get_texture().get_image()
	if picture != null:
		picture.save_png(dir.path_join("mark_%s.png" % stamp))
	var old := Array(DirAccess.get_files_at(dir)).filter(func(file: String) -> bool: return file.ends_with(".png"))
	old.sort()
	while old.size() > MARKS:
		DirAccess.remove_absolute(dir.path_join(old.pop_front()))
	var saved := game.family != null and SaveGame.save(game, SaveGame.mark_path())
	GameLog.write("MARK", "week %d, picture logs/marks/mark_%s.png, game copy %s" % [game.clock.week, stamp,
		"kept" if saved else "not made"])
	if game.toolbar != null:
		game.toolbar.say("Marked: picture%s saved." % (" and a copy of the game" if saved else ""))
