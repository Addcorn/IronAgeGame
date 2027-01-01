class_name Nature
extends RefCounted
## Weather, floods, sickness and wandering rivers. Each year every quarter of
## the map has its own weather; wet years can burst rivers, and crowded or
## hungry towns can fall sick and pass it along their trade.

## A year's weather -> [name, share of the harvest, chance].
const WEATHER := {"drought": ["a drought", 0.65, 0.06], "dry": ["a dry year", 0.88, 0.15],
	"wet": ["a wet year", 1.08, 0.16], "fair": ["fair weather", 1.02, 0.63]}
const REGIONS := 4                    ## regions across the map, each way
const SOFTEN := [0.5, 1.0, 1.3]       ## how hard it all hits, by severity setting
const FLOOD_WEEKS := [6, 40]          ## weeks of the year when rivers rise
const FLOOD_CHANCE := 0.12            ## for a river town in a wet year
const FLOOD_FOOD := 0.2               ## share of the stores spoilt
const FLOOD_DEATHS := 0.004           ## share of the people drowned
const WANDER_CHANCE := 0.4            ## that a flood moves the river
const OUTBREAK_CHANCE := 0.006        ## a week, somewhere, while no one is ill
const SECOND_CHANCE := 0.0015          ## and while someone already is
const SICK_DEATHS := 0.002            ## share of a sick town that dies each week
const SPREAD_CHANCE := 0.03           ## each week, to each place it trades with
const SHUT_SPREAD := 0.15             ## what shut gates leave of that
const MOST_SICK := 30                 ## towns ill at once
const IMMUNE_WEEKS := 260             ## before a town can catch it again

## The running game.
var _game: TerrainGame
## Chance in floods and sickness.
var _rng := RandomNumberGenerator.new()
## Town number (as text) -> {left, week}: weeks still to run, and weeks so far.
var sick := {}
## Town number (as text) -> the week it can catch it again.
var immune := {}
## Town number (as text) -> true while its gates are shut.
var shut := {}
## Ground the rivers have moved over: [coarse cell, terrain].
var moved: Array = []
## Town number -> whether it lies on a river, worked out as needed.
var _riverside := {}

## Remembers the game.
func _init(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "nature"])
	Diplomacy.closed = {}

# ---------- Weather ----------

## Which quarter of the map a town is in.
static func region(s: Settlement) -> int:
	var at := (s.pos * REGIONS / Config.MAP_SIZE).clampi(0, REGIONS - 1)
	return at.y * REGIONS + at.x

## The weather of a year in one region: the same every time it is asked.
func weather(year: int, at: int) -> String:
	# Half the time the whole land shares the year's weather.
	var shared := absi(hash([_game.world_seed, year, "sky"])) % 1000
	var own := absi(hash([_game.world_seed, year, at, "sky"])) % 1000
	var roll := (shared if own % 2 == 0 else own) / 1000.0
	for kind: String in WEATHER:
		roll -= WEATHER[kind][2]
		if roll < 0.0:
			return kind
	return "fair"

## What the year's weather does to a town's crop.
func harvest(s: Settlement, year: int) -> float:
	var share: float = WEATHER[weather(year, region(s))][1]
	return 1.0 + (share - 1.0) * SOFTEN[Hardship.severity]

# ---------- Floods and rivers ----------

## Whether a town stands against a river.
func riverside(s: Settlement) -> bool:
	var index := _game.settlements.find(s)
	if not _riverside.has(index):
		var w := Config.COARSE_SIZE.x
		var tiles := _game.overview.tiles
		var found := false
		for i in s.cells:
			for j: int in [i - 1, i + 1, i - w, i + w]:
				if j >= 0 and j < tiles.size() and (tiles[j] == TerrainData.RIVER or tiles[j] == TerrainData.BRIDGE):
					found = true
		_riverside[index] = found
	return _riverside[index]

## A river bursts its banks at a town.
func flood(s: Settlement) -> void:
	s.food *= 1.0 - FLOOD_FOOD
	var dead := int(s.population * FLOOD_DEATHS * SOFTEN[Hardship.severity])
	_game.manager.set_population(s, s.population - dead)
	Events._cheer(s, -4.0)
	_tell(s, "The river floods %s: %d are drowned and stores are spoilt." % [s.title, dead])
	if _rng.randf() < WANDER_CHANCE and wander(s):
		_tell(s, "When the water falls, the river by %s has found itself a new bed." % s.title)

## Shifts a short stretch of river near a town one step sideways. False if no
## stretch there has room to move.
func wander(s: Settlement) -> bool:
	var w := Config.COARSE_SIZE.x
	var tiles := _game.overview.tiles
	var centre := s.pos / Config.DETAIL
	var reach := s.radius / Config.DETAIL + 30
	var open := [TerrainData.GRASSLAND, TerrainData.PLAINS, TerrainData.FARMLAND, TerrainData.SAVANNA]
	var free := func(i: int) -> bool:
		return tiles[i] in open and _game.manager.at(Vector2i(i % w, i / w) * Config.DETAIL) == null
	for attempt in 600:
		var p := centre + Vector2i(_rng.randi_range(-reach, reach), _rng.randi_range(-reach, reach))
		if p.x < 3 or p.y < 3 or p.x >= w - 3 or p.y >= Config.COARSE_SIZE.y - 3:
			continue
		var r := p.y * w + p.x
		if tiles[r] != TerrainData.RIVER:
			continue
		for along: int in [w, 1]:  # a stretch running down the map, or across it
			var side: int = (1 if along == w else w) * (1 if _rng.randf() < 0.5 else -1)
			if tiles[r - along] != TerrainData.RIVER or tiles[r + along] != TerrainData.RIVER \
					or tiles[r - side] == TerrainData.RIVER:
				continue
			var bed := [r + side - along, r + side, r + side + along]
			if not bed.all(free):
				continue
			for i: int in bed:
				_reshape(i, TerrainData.RIVER)
			_reshape(r, TerrainData.GRASSLAND)
			_game.renderer.built(PackedInt32Array(bed + [r]))
			return true
	return false

## Changes one coarse cell of ground, and the tiles within it.
func _reshape(i: int, terrain: int, record := true) -> void:
	var w := Config.COARSE_SIZE.x
	var corner := Vector2i(i % w, i / w) * Config.DETAIL
	_game.overview.tiles[i] = terrain
	for dy in Config.DETAIL:
		for dx in Config.DETAIL:
			_game.map.set_terrain(corner + Vector2i(dx, dy), terrain)
	if record:
		moved.append([i, terrain])

# ---------- Sickness ----------

## Whether a town is sick.
func ill(s: Settlement) -> bool:
	return sick.has(str(_game.settlements.find(s)))

## Whether a town's gates are shut against trade.
func gates_shut(s: Settlement) -> bool:
	return shut.has(str(_game.settlements.find(s)))

## Shuts or opens a town's gates.
func set_gates(s: Settlement, closed: bool) -> void:
	var key := str(_game.settlements.find(s))
	if closed:
		shut[key] = true
		Diplomacy.closed[s] = true
	else:
		shut.erase(key)
		Diplomacy.closed.erase(s)

## Ends a town's sickness at once.
func cure(s: Settlement) -> void:
	var key := str(_game.settlements.find(s))
	if sick.erase(key):
		immune[key] = _game.clock.week + IMMUNE_WEEKS

## Sickness takes hold of a town.
func infect(s: Settlement) -> void:
	var key := str(_game.settlements.find(s))
	if s.gone or sick.has(key) or sick.size() >= MOST_SICK or _game.clock.week < int(immune.get(key, 0)):
		return
	sick[key] = {"left": _rng.randi_range(7, 14), "week": 0}
	_tell(s, "Sickness breaks out in %s." % s.title)
	if _game.omens != null:
		_game.omens.plague(s)

## A week of every outbreak.
func _fever(week_number: int) -> void:
	if _rng.randf() < (OUTBREAK_CHANCE if sick.is_empty() else SECOND_CHANCE):
		var towns := _game.towns().filter(func(s: Settlement) -> bool: return s.type >= 4)
		var total: float = towns.reduce(func(sum: float, s: Settlement) -> float:
			return sum + s.population * (1.0 + s.hunger * 3.0), 0.0)
		var roll := _rng.randf() * total
		for s: Settlement in towns:
			roll -= s.population * (1.0 + s.hunger * 3.0)
			if roll <= 0.0:
				infect(s)
				break
	var members := {}  # city -> the places that answer to it, gathered once
	if not sick.is_empty():
		for o: Settlement in _game.settlements:
			if not o.gone and o.type >= 3 and o.overlord != null:
				members.get_or_add(o.overlord, []).append(o)
	for key: String in sick.keys():
		var s: Settlement = _game.settlements[int(key)]
		var case: Dictionary = sick[key]
		if s.gone:
			sick.erase(key)
			continue
		var dead := int(s.population * SICK_DEATHS * SOFTEN[Hardship.severity])
		_game.manager.set_population(s, s.population - dead)
		Events._cheer(s, -2.0)
		case.week += 1
		case.left -= 1
		var centre := s.overlord if s.overlord != null else s
		var near: Array = members.get(centre, []).duplicate()
		near.append(centre)
		near.erase(s)
		for partner: Array in _game.network.partners_of(centre):
			near.append(partner[0])
		for other: Settlement in near:
			var odds := SPREAD_CHANCE * (SHUT_SPREAD if gates_shut(s) or gates_shut(other) else 1.0)
			if _rng.randf() < odds:
				infect(other)
		if case.left <= 0:
			sick.erase(key)
			immune[key] = week_number + IMMUNE_WEEKS
			_tell(s, "The sickness has passed from %s." % s.title)
	# Shut gates are hard on those inside.
	for key: String in shut:
		Events._cheer(_game.settlements[int(key)], -1.0)

# ---------- The week ----------

## Records something that has happened to a town, and tells you if it is near
## enough to matter.
func _tell(s: Settlement, text: String) -> void:
	if _game.chronicle != null:
		_game.chronicle.add("city", text, s)
	GameLog.write("NEWS", text)
	if _game.family == null:
		return
	var home := _game.family.home
	if s == home or s.overlord == home or s.suzerain == home or home.suzerain == s:
		_game.household.note(text, true, "city")

## Call once a week.
func week(week_number: int) -> void:
	var _p := Profiler.fn("Nature.week")
	var year := week_number / 52
	var of_year := week_number % 52
	if of_year == 10 and _game.family != null:
		var kind := weather(year, region(_game.family.home))
		if kind != "fair":
			_game.household.note("The signs are of %s around %s." % [WEATHER[kind][0], _game.family.home.title], true, "city", false)
	if of_year in FLOOD_WEEKS:
		for s: Settlement in _game.settlements:
			if not s.gone and s.type >= 3 and weather(year, region(s)) == "wet" and riverside(s) \
					and _rng.randf() < FLOOD_CHANCE:
				flood(s)
	_fever(week_number)

## As plain data for saving.
func to_data() -> Dictionary:
	return {"sick": sick, "immune": immune, "shut": shut, "moved": moved}

## Restores what was saved.
func from_data(data: Dictionary) -> void:
	sick = data.get("sick", {})
	immune = data.get("immune", {})
	shut = {}
	Diplomacy.closed = {}
	for key: String in data.get("shut", {}):
		set_gates(_game.settlements[int(key)], true)
	moved = []
	var cells := PackedInt32Array()
	for change: Array in data.get("moved", []):
		_reshape(int(change[0]), int(change[1]))
		cells.append(int(change[0]))
	if not cells.is_empty():
		_game.renderer.built(cells)
