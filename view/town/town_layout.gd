class_name TownLayout
extends RefCounted
## What is in a town and where: its shape taken from the world map, split into
## districts, with its buildings, works, damage and any besiegers. This is the
## data only; view/town/town_map.gd draws it. Positions are in coarse cells
## from the top left corner of the area shown.

## district -> [name, what it is]
const DISTRICTS := {
	"acropolis": ["Acropolis", "The high town and the city's chief temple."],
	"agora": ["Agora", "Market, meeting place and offices."],
	"sanctuary": ["Temple district", "The other temples and those who serve them."],
	"craft": ["Craft quarter", "Workshops and their people."],
	"great_houses": ["Great houses", "Where the leading families live."],
	"slums": ["The slums", "Crowded streets of the poorest."],
	"harbour": ["The docks", "The waterfront, its sheds and its crews."],
	"homes": ["Lower town", "Ordinary households."],
	"fields": ["Fields", "The farms round the town."],
}
## Order of the district numbers in the region grid (0 is none).
const ORDER := ["acropolis", "agora", "sanctuary", "craft", "great_houses", "slums", "harbour", "homes"]
const SMALLEST := 16         ## cells across shown for a tiny place
const PAD := 5               ## cells of country round the town
const SPAN := Vector2i(640, 470)  ## pixels the ground is worked out at
## Share of building plots filled, by district.
const DENSITY := {"acropolis": 0.08, "agora": 0.3, "sanctuary": 0.35, "craft": 0.75, "great_houses": 0.42,
	"slums": 0.96, "harbour": 0.55, "homes": 0.72}
const MOST_SHOWN := 12       ## warehouses and the like drawn one by one
const VILLAGE := 150         ## town cells below which there is no high town or rich and poor quarters

## What the last ground was worked out from.
static var _kept_key := ""
## The last ground worked out, kept because it is slow to make.
static var _kept: Dictionary = {}

## Everything the town map shows of a city.
static func build(game: TerrainGame, city: Settlement) -> Dictionary:
	var _p := Profiler.fn("TownLayout.build")
	var key := "%d|%d|%d|%s|%s|%s" % [game.settlements.find(city), hash(city.cells), hash(city.walled),
		city.harbour, "ditch" in city.defences, game.world_seed]
	if key != _kept_key:
		_kept_key = key
		_kept = _ground(game, city)
	var town: Dictionary = _kept.duplicate()
	town.style = TownStyle.of(TownStyle.key_of(city.main_culture()), city.race)
	town.landmarks = []
	_temples(city, town)
	_works(game, city, town)
	_state(game, city, town)
	return town

## The district at a point, or "".
static func district_at(town: Dictionary, at: Vector2) -> String:
	var p := Vector2i((at * float(town.scale)).floor())
	if p.x < 0 or p.y < 0 or p.x >= town.size_px.x or p.y >= town.size_px.y:
		return ""
	var n: int = town.region[p.y * town.size_px.x + p.x]
	return ORDER[n - 1] if n > 0 else ""

## Which district an institution or building belongs to in this town.
static func place(town: Dictionary, district: String) -> String:
	if district == "fields" or town.seeds.has(district):
		return district
	return "homes"

## The part that changes only with the town's shape: ground, districts, houses.
static func _ground(game: TerrainGame, city: Settlement) -> Dictionary:
	var w := Config.COARSE_SIZE.x
	var inside := {}
	for list: PackedInt32Array in [city.cells, city.walled]:
		for i in list:
			inside[i] = Vector2i(i % w, i / w)
	var box := Rect2i(city.pos / Config.DETAIL, Vector2i.ONE)
	for c: Vector2i in inside.values():
		box = box.expand(c).expand(c + Vector2i.ONE)
	box = box.grow(PAD)
	# Widen to the shape of the picture.
	var aspect := float(SPAN.x) / SPAN.y
	var size := Vector2(maxf(box.size.x, SMALLEST), maxf(box.size.y, SMALLEST / aspect))
	if size.x / size.y < aspect:
		size.x = size.y * aspect
	else:
		size.y = size.x / aspect
	var origin := Vector2(box.position) + Vector2(box.size) / 2.0 - size / 2.0
	var scale := SPAN.x / size.x

	var rng := RandomNumberGenerator.new()
	rng.seed = hash([game.world_seed, city.pos])
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.45

	var centre := Vector2.ZERO
	for c: Vector2i in inside.values():
		centre += Vector2(c) + Vector2(0.5, 0.5)
	centre = centre / maxi(inside.size(), 1) - origin
	var radius := maxf(sqrt(inside.size() / PI), 1.5)
	var seeds := _seeds(game, city, inside, origin, centre, radius)

	var image := Image.create(SPAN.x, SPAN.y, false, Image.FORMAT_RGB8)
	var region := PackedByteArray()
	region.resize(SPAN.x * SPAN.y)
	var solid := PackedByteArray()  # 0 country, 1 town, 2 water
	solid.resize(SPAN.x * SPAN.y)
	var ids: Array = seeds.keys()
	var ground_colour := Color(TownStyle.of(TownStyle.key_of(city.main_culture()), city.race).ground)
	for y in SPAN.y:
		for x in SPAN.x:
			var at := Vector2(x, y) / scale
			var bend := Vector2(noise.get_noise_2d(at.x * 2.0, at.y * 2.0),
				noise.get_noise_2d(at.x * 2.0 + 71.0, at.y * 2.0 - 13.0)) * 0.9
			var cell := Vector2i((origin + at + bend).floor())
			var n := y * SPAN.x + x
			var land: int = game.overview.tiles[cell.y * w + cell.x] if game.overview.has_cell(cell) else 0
			var colour: Color
			if land <= TerrainData.SHALLOW_WATER or land == TerrainData.LAKE or land == TerrainData.RIVER:
				solid[n] = 2
				colour = Color("3a74a4")
			elif inside.has(cell.y * w + cell.x):
				solid[n] = 1
				colour = ground_colour
				var best := INF
				var chosen := 0
				var slow := at * (3.2 / radius)  # a gentle wander, the same for any size
				var warped := at + Vector2(noise.get_noise_2d(slow.x + 5.0, slow.y),
					noise.get_noise_2d(slow.x, slow.y + 91.0)) * radius * 0.4
				for k in ids.size():
					var d: float = warped.distance_to(seeds[ids[k]][0]) * float(seeds[ids[k]][1])
					if d < best:
						best = d
						chosen = ORDER.find(ids[k]) + 1
				region[n] = chosen
			elif land in [TerrainData.HILLS, TerrainData.WOODED_HILLS, TerrainData.CLIFF, TerrainData.ROCK,
					TerrainData.MOUNTAIN_PASTURE]:
				colour = Color("8a8058")
			elif land in [TerrainData.DENSE_FOREST, TerrainData.TAIGA, TerrainData.RAINFOREST]:
				colour = Color("55713f")
			elif land == TerrainData.BEACH or land == TerrainData.DESERT:
				colour = Color("d8c68c")
			else:
				colour = Color("92a05c")
			image.set_pixel(x, y, colour.darkened(0.03 * float((x / 3 + y / 3 * 7) % 3)))

	# Edges: surf on the shore, borders between districts.
	for y in range(1, SPAN.y - 1):
		for x in range(1, SPAN.x - 1):
			var n := y * SPAN.x + x
			if solid[n] == 2 and (solid[n - 1] != 2 or solid[n + 1] != 2 or solid[n - SPAN.x] != 2 or solid[n + SPAN.x] != 2):
				image.set_pixel(x, y, Color("8fc3d2"))
			elif region[n] > 0 and ((region[n + 1] > 0 and region[n + 1] != region[n]) \
					or (region[n + SPAN.x] > 0 and region[n + SPAN.x] != region[n])):
				image.set_pixel(x, y, Color("7a5c3c"))
				image.set_pixel(x + 1, y, Color("7a5c3c"))

	var town := {"size": size, "size_px": SPAN, "scale": scale, "origin": origin, "centre": centre,
		"radius": radius, "seeds": seeds, "region": region, "solid": solid, "image": image}
	town.centres = _centres(region, SPAN, scale, seeds)
	town.walls = _walls(game, city, origin)
	town.streets = _streets(rng, town)
	town.houses = _houses(rng, town)
	town.fields = _fields(rng, town)
	return town

## Where each district is centred, and how hard it is to reach into: id ->
## [position, weight].
static func _seeds(game: TerrainGame, city: Settlement, inside: Dictionary, origin: Vector2, centre: Vector2,
		radius: float) -> Dictionary:
	var spots: Array = inside.values().map(func(c: Vector2i) -> Vector2: return Vector2(c) + Vector2(0.5, 0.5) - origin)
	if spots.is_empty():
		spots = [centre]
	var snap := func(wanted: Vector2) -> Vector2:
		var best: Vector2 = spots[0]
		for p: Vector2 in spots:
			if p.distance_squared_to(wanted) < best.distance_squared_to(wanted):
				best = p
		return best
	var seeds := {}
	seeds.acropolis = [snap.call(centre + Vector2(0.05, -0.02) * radius), 2.1]
	seeds.agora = [snap.call(centre + Vector2(-0.34, 0.02) * radius), 1.45]
	seeds.sanctuary = [snap.call(centre + Vector2(0.55, 0.22) * radius), 1.0]
	seeds.craft = [snap.call(centre + Vector2(-0.45, -0.62) * radius), 1.0]
	seeds.great_houses = [snap.call(centre + Vector2(0.4, -0.7) * radius), 1.05]
	var village := inside.size() < VILLAGE
	seeds.homes = [snap.call(centre + Vector2(0.2, 0.75) * radius), 1.0]
	var w := Config.COARSE_SIZE.x
	var dock := Vector2(-1, -1)
	if city.coastal or city.harbour:
		var best := -INF
		for c: Vector2i in inside.values():
			for side: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var p: Vector2i = c + side
				if game.overview.has_cell(p) and game.overview.tiles[p.y * w + p.x] <= TerrainData.SHALLOW_WATER:
					var at := Vector2(c) + Vector2(0.5, 0.5) - origin
					var score := at.distance_to(centre) + (at.y - at.x) * 0.25  # the south-west by choice
					if score > best:
						best = score
						dock = at
	if dock.x >= 0.0:
		seeds.harbour = [dock, 1.1]
		seeds.slums = [snap.call(dock.lerp(centre, 0.45)), 1.15]
	else:
		seeds.slums = [snap.call(centre + Vector2(-0.6, 0.55) * radius), 1.1]
	if village:
		for id: String in ["acropolis", "great_houses", "slums", "craft"]:
			seeds.erase(id)
	return seeds

## The middle of what each district covers, for its label.
static func _centres(region: PackedByteArray, size: Vector2i, scale: float, seeds: Dictionary) -> Dictionary:
	var sums := {}
	for y in range(0, size.y, 3):
		for x in range(0, size.x, 3):
			var n: int = region[y * size.x + x]
			if n > 0:
				var s: Array = sums.get(n, [Vector2.ZERO, 0])
				sums[n] = [s[0] + Vector2(x, y), s[1] + 1]
	var found := {}
	for id: String in seeds:
		var s: Array = sums.get(ORDER.find(id) + 1, [])
		found[id] = seeds[id][0] if s.is_empty() else s[0] / float(s[1]) / scale
	return found

## The wall's pieces: pairs of points.
static func _walls(game: TerrainGame, city: Settlement, origin: Vector2) -> PackedVector2Array:
	var found := PackedVector2Array()
	if city.walled.is_empty():
		return found
	for p in Walls.lines(game, city):
		found.append(p / float(Config.DETAIL) - origin)
	return _smooth(found, 4)

## Rounds the steps out of a wall drawn along square tiles: each corner is
## drawn towards the ones it joins, so the pieces stay connected.
static func _smooth(pairs: PackedVector2Array, times: int) -> PackedVector2Array:
	var joins := {}  # corner -> corners it joins
	for i in range(0, pairs.size(), 2):
		for k in 2:
			var from := pairs[i + k]
			if not joins.has(from):
				joins[from] = []
			joins[from].append(pairs[i + 1 - k])
	var moved := {}
	for p: Vector2 in joins:
		moved[p] = p
	for again in times:
		var next := {}
		for p: Vector2 in joins:
			var sum: Vector2 = moved[p] * 2.0
			for q: Vector2 in joins[p]:
				sum += moved[q]
			next[p] = sum / (2.0 + joins[p].size()) if joins[p].size() > 1 else moved[p]
		moved = next
	var found := PackedVector2Array()
	for p in pairs:
		found.append(moved[p])
	return found

## Streets from the market to every district and out into the country.
static func _streets(rng: RandomNumberGenerator, town: Dictionary) -> Array:
	var from: Vector2 = town.seeds.agora[0]
	var ends: Array = town.seeds.keys().filter(func(id: String) -> bool: return id != "agora").map(
		func(id: String) -> Vector2: return town.seeds[id][0])
	for turn: float in [-2.9, -1.4, 0.4]:
		ends.append(from + Vector2.from_angle(turn + rng.randf_range(-0.3, 0.3)) * town.radius * 2.0)
	var streets: Array = []
	for end: Vector2 in ends:
		var line := PackedVector2Array([from])
		for i in range(1, 7):
			var p: Vector2 = from.lerp(end, i / 7.0) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * town.radius * 0.07
			if _solid(town, p) == 2:
				break
			line.append(p)
		if line.size() > 1:
			streets.append(line)
	return streets

## 0 country, 1 town or 2 water at a point.
static func _solid(town: Dictionary, at: Vector2) -> int:
	var p := Vector2i((at * float(town.scale)).floor())
	if p.x < 0 or p.y < 0 or p.x >= town.size_px.x or p.y >= town.size_px.y:
		return 2
	return town.solid[p.y * town.size_px.x + p.x]

## How far apart buildings stand, in cells.
static func plot(town: Dictionary) -> float:
	return clampf(11.0 / float(town.scale), 0.45, 1.4)

## The ordinary houses: [position, district, a number 0-1 for variety].
static func _houses(rng: RandomNumberGenerator, town: Dictionary) -> Array:
	var step := plot(town)
	var found: Array = []
	var y := 0.0
	while y < town.size.y:
		var x := 0.0
		while x < town.size.x:
			var at := Vector2(x, y) + Vector2(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.15, 0.15)) * step
			x += step
			var district := district_at(town, at)
			if district == "" or rng.randf() > DENSITY[district]:
				continue
			if district_at(town, at + Vector2(step * 0.5, 0)) == "" or district_at(town, at - Vector2(step * 0.5, 0)) == "":
				continue
			if town.seeds.has("acropolis") and at.distance_to(town.seeds.acropolis[0]) < maxf(town.radius * 0.17, step * 3.0):
				continue
			if town.streets.any(func(line: PackedVector2Array) -> bool: return _near(line, at, step * 0.55)):
				continue
			found.append([at, district, rng.randf()])
		y += step
	return found

## Whether a point is close to a line.
static func _near(line: PackedVector2Array, at: Vector2, reach: float) -> bool:
	for i in line.size() - 1:
		if Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1]).distance_to(at) < reach:
			return true
	return false

## Fields in the open country: [position, a number 0-1].
static func _fields(rng: RandomNumberGenerator, town: Dictionary) -> Array:
	var step := plot(town) * 3.0
	var found: Array = []
	var y := step * 0.3
	while y < town.size.y - step:
		var x := step * 0.3
		while x < town.size.x - step:
			var at := Vector2(x, y)
			var clear := true
			for corner: Vector2 in [Vector2.ZERO, Vector2(step, 0), Vector2(0, step), Vector2(step, step) ]:
				clear = clear and _solid(town, at + corner * 0.9) == 0
			if clear and rng.randf() < 0.45:
				found.append([at, rng.randf()])
			x += step * 1.15
		y += step * 1.15
	return found

## A free spot in a district, near its middle, clear of other landmarks.
static func _spot(town: Dictionary, district: String, room: float) -> Vector2:
	var at_home := place(town, district)
	var from: Vector2 = town.centres.get(at_home, town.centre)
	var step := plot(town)
	for i in 400:
		var at := from + Vector2.from_angle(i * 2.4) * step * 0.55 * sqrt(float(i))
		if district_at(town, at) != at_home:
			continue
		if town.landmarks.all(func(m: Dictionary) -> bool: return m.at.distance_to(at) > (room + m.room)):
			return at
	return from

## Adds a landmark: kind, district, what hovering it says.
static func _add(town: Dictionary, kind: String, district: String, words: String, room: float,
		extra := {}) -> Dictionary:
	var mark := {"kind": kind, "district": place(town, district), "words": words, "room": room * plot(town)}
	mark.at = extra.at if extra.has("at") else _spot(town, district, mark.room)
	mark.merge(extra)
	town.landmarks.append(mark)
	return mark

## The chief temple on the acropolis, and every other holy place.
static func _temples(city: Settlement, town: Dictionary) -> void:
	var here: String = town.style.key
	var built: Array = city.government.get("temples", [])
	for temple: Dictionary in Religion.temples(city):
		var style := TownStyle.temple_key(temple.cult, here)
		var words := "%s%s" % [temple.name, ". Raised by a great house" if temple.cult in built else ""]
		if style != here:
			words += ". Built in the %s manner" % Scenario.made_up(TownStyle.STYLES[style].name)
		var extra := {"cult": temple.cult, "style": style, "foreign": style != here, "rank": temple.rank}
		if temple.official and town.seeds.has("acropolis"):
			extra.at = town.seeds.acropolis[0]
			_add(town, "temple", "acropolis", words, 3.2, extra)
		else:
			_add(town, "temple", "sanctuary", words, 2.2, extra)
	var known := PackedStringArray()
	for shrine: Dictionary in Lore.foreign_temples(city.title.trim_suffix(Scenario.MADE_UP)):
		var style := here
		for word: String in TownStyle.PEOPLE_WORDS:
			if word in str(shrine.people):
				style = TownStyle.PEOPLE_WORDS[word]
				break
		if shrine.god in known or str(shrine.temple).begins_with("No temple"):
			continue
		known.append(shrine.god)
		_add(town, "temple", "sanctuary", "%s, of the %s: %s" % [shrine.god, shrine.people, shrine.temple], 2.0,
			{"cult": shrine.god, "style": style, "foreign": true, "rank": "Shrine"})

## Stores, workshops, defences and whatever is still being built.
static func _works(game: TerrainGame, city: Settlement, town: Dictionary) -> void:
	var water := "harbour" if town.seeds.has("harbour") else "agora"
	_add(town, "stoa", "agora", "The stoa, where business is done.", 2.5)
	if city.market_hall:
		_add(town, "market", "agora", "Market hall", 2.2)
	for i in mini(city.warehouses, MOST_SHOWN):
		_add(town, "warehouse", water, "Warehouse (%d in all)" % city.warehouses, 1.6)
	for i in mini(city.granaries, MOST_SHOWN):
		_add(town, "granary", "agora" if i % 2 == 0 else water, "Granary (%d in all)" % city.granaries, 1.3)
	for industry: String in city.buildings:
		for i in mini(city.buildings[industry], 3):
			_add(town, "workshop", "craft", "%s (%d in the city)" % [industry, city.buildings[industry]], 1.3)
	if "citadel" in city.defences and town.seeds.has("acropolis"):
		_add(town, "citadel", "acropolis", "Citadel", 0.0, {"at": town.seeds.acropolis[0]})
	if game.family != null and city == game.family.home:
		_add(town, "home", "great_houses", "The house of the %s" % game.family.name, 1.8)

	# Under construction: the city's great works, and what your house has ordered.
	var now := game.clock.week
	var works: Dictionary = city.government.get("works", {})
	for kind: String in works:
		var weeks := maxi(int(works[kind]) - now, 0)
		var label: String = {"walls": "New walls", "harbour": "The harbour"}.get(kind,
			str(Siege.WORKS.get(kind, {"name": kind}).name).capitalize())
		var district: String = {"walls": "craft", "harbour": "harbour", "citadel": "acropolis"}.get(kind, "homes")
		_add(town, "site", district, "%s: under construction, %d weeks to go" % [label, weeks], 2.0, {"work": kind})
	if game.household != null:
		for order: Dictionary in game.household.orders:
			if order.kind != "build" or game.settlements[int(order.to)] != city:
				continue
			var at: String = {"Warehouse": water, "Granary": "agora", "Market": "agora"}.get(order.industry, "craft")
			var when := "on the way" if int(order.phase) == 0 else "%s to go" % Words.days(
				maxi(ceili(order.until - game.clock.day()), 0))
			_add(town, "site", at, "%s: under construction, %s" % [order.industry, when], 1.8, {"work": order.industry})

## Damage, fire and besiegers.
static func _state(game: TerrainGame, city: Settlement, town: Dictionary) -> void:
	var war := game.war
	var day := game.clock.day()
	var w := Config.COARSE_SIZE.x
	town.damage = clampf(float(city.government.get("damage", 0.0)), 0.0, 1.0)
	town.breach = clampf(float(city.government.get("breach", 0.0)), 0.0, 1.0)
	town.ditch = "ditch" in city.defences
	town.towers = "towers" in city.defences
	town.building_walls = city.government.get("works", {}).has("walls")
	town.harbour = city.harbour
	town.blockaded = city.blockaded
	town.fires = []
	town.ruins = []
	var index := game.settlements.find(city)
	for b: Dictionary in war.burns:
		if int(b.town) != index or b.until <= day:
			continue
		for spot: Array in b.get("spots", []):
			town.fires.append(Vector2(spot[0], spot[1]) / float(Config.DETAIL) - town.origin)
	for i in city.ruined:
		town.ruins.append(Vector2(i % w, i / w) + Vector2(0.5, 0.5) - town.origin)
	town.camps = []
	var reach: float = town.radius * 1.35 + 2.0
	for army: Dictionary in Siege.besiegers(war, city):
		var from: Vector2 = war.position_of(army, day) / float(Config.DETAIL) - town.origin - town.centre
		var turn := from.angle() if from.length() > 0.5 else -2.4
		# The nearest dry ground to where they came from, just outside the town.
		var at: Vector2 = town.centre + Vector2.from_angle(turn) * reach
		for k in 24:
			var tried: Vector2 = town.centre + Vector2.from_angle(turn + (k + 1) / 2 * 0.27 * (1 if k % 2 == 0 else -1)) * reach
			tried = tried.clamp(Vector2.ONE * 1.5, town.size - Vector2.ONE * 1.5)
			if _solid(town, tried) == 0 and town.camps.all(func(c: Dictionary) -> bool: return c.at.distance_to(tried) > 4.0):
				at = tried
				break
		town.camps.append({"at": at, "men": int(army.men), "name": war.town(army.home).title})
