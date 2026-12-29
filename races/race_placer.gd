class_name RacePlacer
extends RefCounted
## Decides which race each settlement belongs to. A place that leads its own
## zone takes the race whose homeland it lies in (humans otherwise), and every
## place tied to it takes the same, so realms are mostly of one people.

const WINDOW := 14        ## coarse cells each way looked at to judge the country
const GOOD_ENOUGH := 0.15 ## least share of the right country for a homeland
## Terrain that counts as plains homeland.
const PLAINS := [TerrainData.PLAINS, TerrainData.GRASSLAND, TerrainData.SAVANNA, TerrainData.FARMLAND]
## Terrain that counts as hill homeland.
const HILLS := [TerrainData.HILLS, TerrainData.WOODED_HILLS, TerrainData.ROCK,
	TerrainData.MOUNTAIN_PASTURE, TerrainData.SNOW_PEAK]
## Terrain that counts as forest homeland.
const FOREST := [TerrainData.DENSE_FOREST, TerrainData.RAINFOREST, TerrainData.TAIGA]
## Terrain that counts as sea.
const SEA := [TerrainData.SHALLOW_WATER, TerrainData.DEEP_WATER]

## Gives every settlement its race.
static func place(list: Array[Settlement], land: GridMap2D, rng: RandomNumberGenerator) -> void:
	var roots := {}  # settlement that decides -> the people who follow it
	var root_of := {}
	for s in list:
		var root := _root(s)
		root_of[s] = root
		roots[root] = roots.get(root, 0) + s.population
	var total := 0
	for root: Settlement in roots:
		total += roots[root]

	var free := roots.keys()
	var chosen := {}
	var races := Races.all().filter(func(r: Race) -> bool:
		return r.share_of_world > 0.0 and not r.homeland.is_empty() and r.can_form_households())
	# The fussiest choose first, so those at home in more kinds of country don't
	# crowd them out.
	races.sort_custom(func(a: Race, b: Race) -> bool:
		return a.homeland.size() < b.homeland.size() or (a.homeland.size() == b.homeland.size() and a.name < b.name))
	for race: Race in races:
		var scores := {}
		for root: Settlement in free:
			var score := suitability(land, root, race.homeland)
			if score >= GOOD_ENOUGH:
				scores[root] = score
		if scores.is_empty():
			continue
		var target := int(total * race.share_of_world)
		# The heart of the homeland: good country with plenty of people.
		var heart: Settlement = null
		var best := 0.0
		for root: Settlement in scores:
			if roots[root] > target * 2:
				continue
			var worth: float = scores[root] * log(roots[root] + 10.0) * rng.randf_range(0.6, 1.0)
			if worth > best:
				best = worth
				heart = root
		if heart == null:
			continue
		var near := scores.keys()
		near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
			return Vector2(a.pos - heart.pos).length_squared() < Vector2(b.pos - heart.pos).length_squared())
		var taken := 0
		for root: Settlement in near:
			if taken >= target:
				break
			if taken > 0 and taken + roots[root] > target * 1.5:
				continue
			chosen[root] = race.name
			free.erase(root)
			taken += roots[root]

	for s in list:
		if s.set_race == "":
			s.race = chosen.get(root_of[s], "Human")

## Follows the ties that decide who a place belongs to.
static func _root(s: Settlement) -> Settlement:
	var at := s
	for step in 8:  # ties are short; this only guards against a loop
		var next: Settlement = at.overlord
		if next == null and at.parent != null:
			next = at.parent
		if next == null or next == at:
			break
		at = next
	return at

## Share of the country around a place that is of the kinds asked for.
static func suitability(land: GridMap2D, s: Settlement, wanted: Array) -> float:
	var centre := s.pos / Config.DETAIL
	var seen := 0
	var sea := 0
	var counts := {"plains": 0, "hills": 0, "forest": 0}
	for y in range(centre.y - WINDOW, centre.y + WINDOW + 1, 2):
		for x in range(centre.x - WINDOW, centre.x + WINDOW + 1, 2):
			var at := Vector2i(x, y)
			if not land.has_cell(at):
				continue
			var t := land.get_terrain(at)
			seen += 1
			if t in SEA:
				sea += 1
			elif t in PLAINS:
				counts.plains += 1
			elif t in HILLS:
				counts.hills += 1
			elif t in FOREST:
				counts.forest += 1
	if seen == 0:
		return 0.0
	var dry := maxi(seen - sea, 1)
	var best := 0.0
	for kind: String in wanted:
		match kind:
			"coast": best = maxf(best, minf(sea * 2.5 / seen, 1.0))
			"island": best = maxf(best, 1.0 if sea > seen / 2 else 0.0)
			_: best = maxf(best, float(counts[kind]) / dry)
	return best
