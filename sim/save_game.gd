class_name SaveGame
extends RefCounted
## Saves the seed, the map type and everything that changes during play. The
## land itself is rebuilt from the seed when loading.

static var path := "user://savegame.json"  ## tests point this elsewhere
## Save file format number.
const VERSION := 1

## Whether there is a save file.
static func exists() -> bool:
	return FileAccess.file_exists(path)

## Writes the game to the save file.
static func save(game: TerrainGame) -> bool:
	game.economy.market.flush()  # no half-finished week in the file
	var list := game.settlements
	var places := []
	for s in list:
		var pops := []
		for p in s.pops:
			pops.append([p.social_class, p.culture, p.race, p.religion, p.number, p.satisfaction, p.origin])
		places.append({
			"title": s.title, "type": s.type, "religion": s.religion, "status": s.status,
			"parent": list.find(s.parent), "holder": list.find(s.holder),
			"food": s.food, "materials": s.construction_materials, "luxury": s.luxury_goods,
			"animals": s.farm_animals, "growth": s.growth, "hunger": s.hunger, "pops": pops,
			"suzerain": list.find(s.suzerain), "loyalty": s.loyalty, "race": s.race, "goods": s.goods, "women_fight": s.women_fight,
			"government": s.government,
			"buildings": s.buildings, "warehouses": s.warehouses, "shortfall": s.shortfall, "blighted": s.blighted_until,
			"vassal_since": s.vassal_since, "free_after": s.free_after,
		}.merged(Growth.save(game, s)))
	var data := {
		"version": VERSION, "map_type": game.map_type, "map_file": game.map_file, "seed": game.world_seed,
		"size": Config.COARSE_SIZE.x, "realism": Config.realism,
		"population": Config.population_scale, "folded": Config.fold_villages,
		"severity": Hardship.severity, "advice": game.director.advice, "week": game.clock.week, "unit": [game.unit.pos.x, game.unit.pos.y], "settlements": places,
	}
	if game.family != null:
		data["families"] = game.families.map(func(f: Family) -> Dictionary: return f.to_data(list))
		data["player"] = game.families.find(game.family)
		if game.household != null:
			data["household"] = game.household.to_data()
			data["war"] = game.war.to_data()
			data["chronicle"] = game.chronicle.entries
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	return true

## The saved data, or an empty dictionary if there is none or it can't be read.
static func read() -> Dictionary:
	if not exists():
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and int(data.get("version", 0)) == VERSION:
		return data
	return {}

## Puts saved changes back onto a freshly built world. False if it doesn't fit,
## for example because the generator has changed since the game was saved.
static func apply(game: TerrainGame, data: Dictionary) -> bool:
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
		s.pops.clear()
		for p in d.pops:
			s.pops.append(Pop.new(int(p[0]) as Pop.SocialClass, p[1], p[2], p[3], int(p[4]), p[5],
				p[6] if p.size() > 6 else ""))
		s.warehouses = int(d.get("warehouses", s.warehouses))
		s.shortfall = d.get("shortfall", 0.0)
		s.blighted_until = int(d.get("blighted", 0))
		s.race = d.get("race", "Human")
		s.women_fight = d.get("women_fight", false)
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
	Hardship.severity = int(data.get("severity", Hardship.severity))
	var advice: Variant = data.get("advice")  # older saves have none
	game.director.advice = advice if advice is Dictionary else {}
	game.families.clear()
	game.family = null
	for f in data.get("families", []):  # older saves have none
		game.families.append(Family.from_data(f, list))
	if not game.families.is_empty():
		game.family = game.families[int(data.player)]
		game.unit.speed = Races.named(game.family.race).movement_speed
		game.start_household()
		if data.has("household"):
			game.household.from_data(data.household)
		game.war.from_data(data.get("war", {}))
		game.chronicle.from_data(data.get("chronicle", []))
	game.move_unit(Vector2i(int(data.unit[0]), int(data.unit[1])))
	return true
