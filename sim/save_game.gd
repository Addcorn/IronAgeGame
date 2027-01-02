class_name SaveGame
extends RefCounted
## Saves the seed, the map type and everything that changes during play. The
## land itself is rebuilt from the seed when loading.

## Save file -> [time written, the kept world it uses].
static var _worlds_of := {}
static var path := "user://savegame.json"  ## the quick save; tests point this elsewhere
static var folder := "user://saves"  ## numbered saves, autosaves and kept worlds
static var current := ""  ## the save last loaded, for "Continue"
## Numbered save slots offered to the player.
const SLOTS := 6
## Autosaves kept, oldest overwritten first.
const AUTOSAVES := 3
## Choices for how often to autosave: label and weeks between (0 is never).
const AUTOSAVE_CHOICES := [["Off", 0], ["Every month", 4], ["Every season", 13], ["Every year", 52]]
## Save file format number.
const VERSION := 1

## Whether there is any save.
static func exists() -> bool:
	return not all().is_empty()

## Where a numbered slot is kept.
static func slot_path(n: int) -> String:
	return folder.path_join("save%d.json" % n)

## Where an autosave is kept.
static func auto_path(n: int) -> String:
	return folder.path_join("autosave%d.json" % n)

## Weeks between autosaves, as the player has set it.
static func autosave_weeks() -> int:
	if PlayLog.test_mode:
		return 0  # a test never writes on its own
	return int(Settings.get_value("autosave", 13))

## Where the next marked moment's copy of the game goes: the oldest of three.
static func mark_path() -> String:
	var oldest := folder.path_join("mark1.json")
	for n in range(1, AUTOSAVES + 1):
		var file := folder.path_join("mark%d.json" % n)
		if not FileAccess.file_exists(file):
			return file
		if FileAccess.get_modified_time(file) < FileAccess.get_modified_time(oldest):
			oldest = file
	return oldest

## Where the world at the end of a long fast run is kept.
static func century_path() -> String:
	return folder.path_join("century.json")

## Where the game is kept as it was before the last fast forward.
static func before_forward_path() -> String:
	return folder.path_join("before_forward.json")

## Removes a saved game. Its kept world goes at the next save, if unused.
static func delete(file: String) -> void:
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)
		_worlds_of.erase(file)

## Writes over the oldest autosave.
static func autosave(game: TerrainGame) -> void:
	var oldest := auto_path(1)
	for n in range(1, AUTOSAVES + 1):
		if not FileAccess.file_exists(auto_path(n)):
			oldest = auto_path(n)
			break
		if FileAccess.get_modified_time(auto_path(n)) < FileAccess.get_modified_time(oldest):
			oldest = auto_path(n)
	var started := Time.get_ticks_usec()
	var done := save(game, oldest)
	GameLog.write("GAME", "Autosave %s (%.0f ms)" % ["written" if done else "FAILED",
		(Time.get_ticks_usec() - started) / 1000.0])
	if game.toolbar != null:
		game.toolbar.say("Autosaved." if done else "The autosave failed.")

## Every save there is, newest first: {path, name, about, time}.
static func all() -> Array:
	var places := [[path, "Quick save"]]
	for n in range(1, SLOTS + 1):
		places.append([slot_path(n), "Slot %d" % n])
	for n in range(1, AUTOSAVES + 1):
		places.append([auto_path(n), "Autosave %d" % n])
		places.append([folder.path_join("mark%d.json" % n), "Marked moment %d" % n])
	places.append([century_path(), "After fast forward"])
	places.append([before_forward_path(), "Before fast forward"])
	var found := []
	for place: Array in places:
		if FileAccess.file_exists(place[0]):
			found.append({"path": place[0], "name": place[1], "about": about(place[0]),
				"time": FileAccess.get_modified_time(place[0])})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time > b.time)
	return found

## A line saying whose game a save is, and how far along.
static func about(file: String) -> String:
	var data := read(file)
	if data.is_empty():
		return "(can't be read)"
	var meta: Dictionary = data.get("meta", {})
	var week := int(data.week)
	var when := "year %d, week %d" % [week / 52 + 1, week % 52 + 1]
	if meta.is_empty():
		return "An older save, %s" % when
	return "%s of %s, %s - %s" % [meta.family, meta.city, when, meta.map]

## Drops kept worlds that no save refers to any more.
static func _prune(keep: String) -> void:
	var worlds := folder.path_join("worlds")
	if not DirAccess.dir_exists_absolute(worlds):
		return
	var spare := Array(DirAccess.get_files_at(worlds)).filter(func(file: String) -> bool: return file.get_basename() != keep)
	if spare.is_empty():
		return  # the usual case, and no need to open any save
	var used := {keep: true}
	var files := [path, century_path(), before_forward_path()]
	for n in range(1, SLOTS + 1):
		files.append(slot_path(n))
	for n in range(1, AUTOSAVES + 1):
		files.append(auto_path(n))
		files.append(folder.path_join("mark%d.json" % n))
	for file: String in files:
		if FileAccess.file_exists(file):
			used[_world_of(file)] = true
	for name: String in spare:
		if not used.has(name.get_basename()):
			DirAccess.remove_absolute(worlds.path_join(name))

## The kept world a save refers to. Remembered, as reading every save through on
## every save froze the game.
static func _world_of(file: String) -> String:
	var changed := FileAccess.get_modified_time(file)
	var known: Array = _worlds_of.get(file, [])
	if known.is_empty() or known[0] != changed:
		known = [changed, read(file).get("world", "")]
		_worlds_of[file] = known
	return known[1]

## Writes the game to the save file.
static func save(game: TerrainGame, to := "") -> bool:
	var file_path := to if to != "" else path
	game.finish_week()
	game.economy.market.flush()  # no half-finished week in the file
	var list := game.settlements
	var places := []
	for s in list:
		var pops := []
		for p in s.pops:
			pops.append([p.social_class, p.culture, p.race, p.religion, p.number, p.satisfaction, p.origin, p.order])
		places.append({
			"title": s.title, "type": s.type, "religion": s.religion, "status": s.status,
			"parent": list.find(s.parent), "holder": list.find(s.holder),
			"food": s.food, "materials": s.construction_materials, "luxury": s.luxury_goods,
			"animals": s.farm_animals, "growth": s.growth, "hunger": s.hunger, "pops": pops,
			"suzerain": list.find(s.suzerain), "loyalty": s.loyalty, "race": s.race, "goods": s.goods, "women_fight": s.women_fight,
			"service_law": s.service_law,
			"deme": list.find(s.deme_of), "appointed": s.deme_appointed, "classes": s.class_system, "helot_arms": s.helot_arms,
			"government": s.government,
			"granaries": s.granaries, "market_hall": s.market_hall, "improved": s.improved,
			"shop_record": s.shop_record, "toll": s.toll,
			"buildings": s.buildings, "warehouses": s.warehouses, "shortfall": s.shortfall, "blighted": s.blighted_until,
			"vassal_since": s.vassal_since, "free_after": s.free_after, "faction": s.faction,
		}.merged(Growth.save(game, s)))
	var data := {
		"version": VERSION, "map_type": game.map_type, "map_file": game.map_file, "seed": game.world_seed,
		"size": Config.world_side, "realism": Config.realism, "sprawl": Config.sprawl,
		"scenario": Scenario.id, "fantasy": Scenario.fantasy, "debug": Scenario.debug,
		"early": Scenario.early,
		"population": Config.population_scale, "folded": Config.fold_villages,
		"severity": Hardship.severity, "advice": game.director.advice, "week": game.clock.week, "settlements": places,
	}
	if game.family != null:
		data["families"] = game.families.map(func(f: Family) -> Dictionary: return f.to_data(list))
		data["player"] = game.families.find(game.family)
		if game.household != null:
			data["household"] = game.household.to_data()
			data["war"] = game.war.to_data()
			data["leagues"] = game.leagues.to_data()
			data["dispatches"] = game.dispatches.to_data()
			data["opinions"] = game.opinions.held
			data["nature"] = game.nature.to_data()
			data["works"] = game.works.to_data()
			data["war_story"] = game.war_story.to_data()
			data["repute"] = game.repute.to_data()
			data["omens"] = game.omens.to_data()
			data["institutions"] = game.institutions.to_data()
			data["objectives"] = game.objectives.to_data()
			data["territories"] = game.territories.to_data()
			data["fleets"] = game.fleets.to_data()
			data["caravans"] = game.caravans.to_data()
			data["chronicle"] = game.chronicle.entries
	data["world"] = WorldStore.keep(game.world_block)
	data["meta"] = {"map": game.hud.world_name, "family": "" if game.family == null else game.family.title(),
		"city": "" if game.family == null else game.family.home.title}
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	_worlds_of[file_path] = [FileAccess.get_modified_time(file_path), data.world]
	current = file_path
	game.saved_week = game.clock.week
	_prune(data.world)
	return true

## The saved data (the quick save unless told otherwise), or an empty dictionary
## if there is none or it can't be read.
static func read(from := "") -> Dictionary:
	var file_path := from if from != "" else path
	if not FileAccess.file_exists(file_path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	if data is Dictionary and int(data.get("version", 0)) == VERSION:
		return data
	return {}

## Puts saved changes back onto a freshly built world. False if it doesn't fit,
## for example because the generator has changed since the game was saved.
static func apply(game: TerrainGame, data: Dictionary) -> bool:
	game.drop_week()
	game.economy.market.flush()
	var list := game.settlements
	var places: Array = data.settlements
	if places.size() != list.size():
		return false
	for n in list.size():
		if places[n].title != list[n].title:
			return false
	for n in list.size():
		var s := list[n]
		var d: Dictionary = places[n]
		s.type = int(d.type)
		s.religion = d.religion
		s.status = int(d.status) as Settlement.Status
		s.parent = null if int(d.parent) < 0 else list[int(d.parent)]
		s.holder = null if int(d.holder) < 0 else list[int(d.holder)]
		s.food = d.food
		s.construction_materials = int(d.materials)
		s.luxury_goods = int(d.luxury)
		for kind in d.animals:
			s.farm_animals[kind] = int(d.animals[kind])
		s.growth = d.growth
		s.hunger = d.hunger
		var lord := int(d.get("suzerain", -1))  # older saves have no vassals
		s.suzerain = null if lord < 0 else list[lord]
		s.loyalty = d.get("loyalty", 0.0)
		s.vassal_since = int(d.get("vassal_since", 0))
		s.free_after = int(d.get("free_after", 0))
		s.faction = d.get("faction", false)
		s.pops.clear()
		for p in d.pops:
			s.pops.append(Pop.new(int(p[0]) as Pop.SocialClass, p[1], p[2], p[3], int(p[4]), p[5],
				p[6] if p.size() > 6 else ""))
			s.pops[-1].order = p[7] if p.size() > 7 else ""
		var city := int(d.get("deme", -1))  # older saves have no demes
		s.deme_of = null if city < 0 else list[city]
		s.deme_appointed = d.get("appointed", false)
		s.class_system = d.get("classes", "")
		for p in s.pops:  # helots as saves before 0.4002A named them
			var bound := p.social_class == Pop.SocialClass.SLAVE
			if p.culture == "Laconian":
				p.culture = "Achaean Helot" if bound else "Spartan"
			elif p.culture == "Messenian" and bound and ClassSystems.has_helots(s):
				p.culture = "Messenian Helot"
		s.helot_arms = int(d.get("helot_arms", 1))
		if city >= 0:
			s.overlord = list[city]
			Influence.ties[n] = city
		s.warehouses = int(d.get("warehouses", s.warehouses))
		s.shortfall = d.get("shortfall", 0.0)
		s.granaries = int(d.get("granaries", s.granaries))
		s.market_hall = d.get("market_hall", s.market_hall)
		s.toll = int(d.get("toll", 1))
		s.shop_record = d.get("shop_record", {})
		s.improved = {}
		for name in d.get("improved", {}):
			s.improved[name] = int(d.improved[name])
		s.blighted_until = int(d.get("blighted", 0))
		s.race = d.get("race", "Human")
		s.women_fight = d.get("women_fight", false)
		s.service_law = int(d.get("service_law", 0))
		s.deals.clear()
		s.government = d.get("government", s.government)
		s.tribute_log.clear()
		if d.has("buildings"):
			s.buildings = {}
			for name in d.buildings:
				s.buildings[name] = int(d.buildings[name])
		for name in d.get("goods", {}):  # older saves keep the new world's stocks
			s.goods[name] = float(d.goods[name])
		s.recount()
	Growth.restore(game, places)
	game.clock.week = int(data.week)
	game.saved_week = game.clock.week
	Hardship.severity = int(data.get("severity", Hardship.severity))
	var advice: Variant = data.get("advice")  # older saves have none
	game.director.advice = advice if advice is Dictionary else {}
	game.families.clear()
	game.family = null
	for f in data.get("families", []):  # older saves have none
		game.families.append(Family.from_data(f, list))
	if not game.families.is_empty():
		game.family = game.families[int(data.player)]
		game.start_household()
		if data.has("household"):
			game.household.from_data(data.household)
		game.war.from_data(data.get("war", {}))
		game.leagues.from_data(data.get("leagues", {}))  # older saves have none
		game.dispatches.from_data(data.get("dispatches", []))
		game.opinions.held = data.get("opinions", {})  # older saves have none
		game.opinions.forget()
		game.nature.from_data(data.get("nature", {}))
		game.works.from_data(data.get("works", {}))
		game.war_story.from_data(data.get("war_story", {}))
		game.repute.from_data(data.get("repute", {}))
		game.omens.from_data(data.get("omens", {}))
		game.institutions.from_data(data.get("institutions", {}))
		if data.has("objectives"):
			game.objectives.from_data(data.objectives)
		else:  # an older save: what is so already earns nothing
			game.objectives.baseline()
		game.territories.from_data(data.get("territories", {}))
		game.fleets.from_data(data.get("fleets", {}))
		game.caravans.from_data(data.get("caravans", {}))
		game.chronicle.from_data(data.get("chronicle", []))
	return true
