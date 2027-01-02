class_name Walls
extends RefCounted
## City walls and harbours. A wall encloses the streets as they stand, with a
## little spare ground. The town fills that ground first and only then builds
## outside; the wall stays where it is until a new one is built further out.

## Smallest size of place that can be walled.
const MIN_TYPE := 2
## Smallest size of place that can have a harbour.
const HARBOUR_TYPE := 3
## Places this big have walls (and a harbour, if on the sea) when the world is made.
const FOUNDED_TYPE := 4
## Ground inside a new wall, next to the streets it encloses.
const ROOM := 1.3
## Weeks a wall takes to build.
const BUILD_WEEKS := 26
## Weeks a harbour takes to build.
const HARBOUR_WEEKS := 20
## Share of a town outside its walls before it is worth building new ones.
const OUTGROWN := 0.15
## Water a wall never takes in. Rivers can run through a walled town.
const _OPEN_WATER := [TerrainData.DEEP_WATER, TerrainData.SHALLOW_WATER, TerrainData.LAKE]
## Terrain a wall never stands on: water guards that side by itself.
const _WATER := [TerrainData.DEEP_WATER, TerrainData.SHALLOW_WATER, TerrainData.LAKE, TerrainData.RIVER]
## The four neighbours of a cell.
const _SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

## Scenario cities that had no city wall in 433 BC. Computer governments never
## put one up of their own accord; a player still may. Sparta would have none,
## Elis was open in Xenophon's day, Samos pulled its wall down to Athens in 439,
## Miletus and Ephesus lay in an unwalled Ionia, and at Sardis only the
## acropolis was held.
const UNWALLED := ["Sparta", "Elis", "Samos", "Miletus", "Ephesus", "Sardis"]

## Whether history left this city open.
static func open_city(s: Settlement) -> bool:
	return Scenario.active() and s.title.trim_suffix(Scenario.MADE_UP) in UNWALLED

## Gives the larger places of a new world their walls and harbours.
static func establish(game: TerrainGame) -> void:
	for s: Settlement in game.settlements:
		if s.gone or s.type < FOUNDED_TYPE:
			continue
		if not open_city(s):
			s.walled = enclose(game, s)
		elif s.title.trim_suffix(Scenario.MADE_UP) == "Sardis":
			s.defences.append("citadel")
		s.harbour = s.coastal
	link(game)
	Siege.fortify_start(game)

## Walled towns this close, in cells, have their walls joined into one.
const JOIN_GAP := 4
## Pairs joined by walls even further apart (Athens's Long Walls to Piraeus).
const LONG_WALLS := [["Athens", "Piraeus"]]
## Where the other end of a town's long walls stands, or (-1, -1), in whatever
## units the towns' positions are held in.
static func long_wall_partner(s: Settlement, all: Array) -> Vector2:
	for pair: Array in LONG_WALLS:
		var k := pair.find(s.title.trim_suffix(Scenario.MADE_UP))
		if k < 0:
			continue
		for o: Settlement in all:
			if o.title.trim_suffix(Scenario.MADE_UP) == pair[1 - k]:
				return Vector2(o.pos)
	return Vector2(-1, -1)

## Whether a cell lies on the partner's side of the halfway line. Each end of a
## long wall builds only on its own side, so neither wraps round the other.
## "own", "partner" and "p" must be in the same units.
static func over_halfway(own: Vector2, partner: Vector2, p: Vector2) -> bool:
	if partner.x < 0.0:
		return false
	var apart := partner - own
	return (p - own).dot(apart) > apart.length_squared() * 0.5

## The furthest apart, in cells, that long walls will run.
const LONG_GAP := 24

## Closes the gap between walled towns that all but touch, so that their walls
## run together as one circuit. The joining ground goes to the first of each pair.
static func link(game: TerrainGame) -> void:
	var _p := Profiler.fn("Walls.link")
	var w := Config.COARSE_SIZE.x
	var towns: Array = game.settlements.filter(func(s: Settlement) -> bool: return not s.gone and not s.walled.is_empty())
	var holder := {}  # cell -> the walled town holding it
	for s: Settlement in towns:
		for i in s.walled:
			holder[i] = s
	var boxes := {}  # town -> the box round its wall
	for s: Settlement in towns:
		boxes[s] = _box(s.walled, w)
	for a: Settlement in towns:
		var reach := JOIN_GAP
		var partner := ""
		for pair: Array in LONG_WALLS:
			if a.title == pair[0]:
				partner = pair[1]
				reach = LONG_GAP
		# Looking step by step is slow, and no use with no other wall that near.
		var near: Rect2i = (boxes[a] as Rect2i).grow(reach)
		if not towns.any(func(b: Settlement) -> bool: return b != a and near.intersects(boxes[b])):
			continue
		var from := {}
		var edge: Array = Array(a.walled)
		for i: int in edge:
			from[i] = -1
		var joined := {}
		var added := {}
		for step in reach:
			var next := []
			for i: int in edge:
				for side in _SIDES:
					var p := Vector2i(i % w, i / w) + side
					var n := p.y * w + p.x
					if from.has(n) or not game.overview.has_cell(p) or game.overview.tiles[n] in _OPEN_WATER:
						continue
					from[n] = i
					var other: Settlement = holder.get(n)
					if other == null:
						next.append(n)
					elif other != a and not joined.has(other) and (step < JOIN_GAP or other.title == partner):
						joined[other] = true
						if step == 0:
							continue  # already touching
						var back: int = i
						while back >= 0 and holder.get(back) != a:
							for wide: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]:
								var q := Vector2i(back % w, back / w) + wide
								var m := q.y * w + q.x
								if game.overview.has_cell(q) and not holder.has(m) and not game.overview.tiles[m] in _OPEN_WATER:
									added[m] = true
							back = from[back]
			edge = next
		if added.is_empty():
			continue
		var all := Array(a.walled) + added.keys()
		all.sort()
		a.walled = PackedInt32Array(all)
		boxes[a] = _box(a.walled, w)
		for n: int in added:
			holder[n] = a

## The smallest box holding these cells of a map this many cells wide.
static func _box(cells: PackedInt32Array, w: int) -> Rect2i:
	var low := Vector2i(w, 1 << 20)
	var high := Vector2i.ZERO
	for i in cells:
		low = low.min(Vector2i(i % w, i / w))
		high = high.max(Vector2i(i % w, i / w))
	return Rect2i(low, high - low + Vector2i.ONE)

## Every cell inside any town's wall.
static func all_walled(game: TerrainGame) -> Dictionary:
	var found := {}
	for s: Settlement in game.settlements:
		if not s.gone:
			for i in s.walled:
				found[i] = true
	return found

## The cells a wall built now would enclose: the streets and some room beyond.
static func enclose(game: TerrainGame, s: Settlement) -> PackedInt32Array:
	var _p := Profiler.fn("Walls.enclose")
	var w := Config.COARSE_SIZE.x
	var inside := {}
	for i in s.cells:
		inside[i] = true
	var edge: Array = inside.keys()
	var wanted := int(inside.size() * ROOM)
	var rings := 0
	while (rings < 1 or inside.size() < wanted) and not edge.is_empty() and rings < 6:
		rings += 1
		var next := []
		for i: int in edge:
			var here := Vector2i(i % w, i / w)
			for side in _SIDES:
				var p := here + side
				var n := p.y * w + p.x
				if inside.has(n) or not _can_enclose(game, s, p):
					continue
				inside[n] = true
				next.append(n)
		edge = next
	_fill(game, s, inside)
	var found := PackedInt32Array(inside.keys())
	found.sort()
	return found

## How deep a bay in the outline the wall goes straight across, in cells.
const BRIDGED := 3

## Grows the set outwards this many cells, all eight ways counted as four steps.
static func _spread(from: Dictionary, steps: int, w: int) -> Dictionary:
	var all := from.duplicate()
	var edge: Array = all.keys()
	for k in steps:
		var next := []
		for i: int in edge:
			for side in _SIDES:
				var n: int = i + side.y * w + side.x
				if not all.has(n):
					all[n] = true
					next.append(n)
		edge = next
	return all

## Takes in the pockets and notches of open ground, so that no stretch of wall
## runs about inside the town.
static func _fill(game: TerrainGame, s: Settlement, inside: Dictionary) -> void:
	var w := Config.COARSE_SIZE.x
	# Swell the outline and shrink it again: narrow bays close up.
	var swollen := _spread(inside, BRIDGED, w)
	var beyond := {}
	for i: int in _spread(swollen, 1, w):
		if not swollen.has(i):
			beyond[i] = true
	var shrunk := _spread(beyond, BRIDGED, w)
	for i: int in swollen:
		if not shrunk.has(i) and not inside.has(i) and _can_enclose(game, s, Vector2i(i % w, i / w)):
			inside[i] = true
	var box := Rect2i()
	for i: int in inside:
		var here := Rect2i(i % w, i / w, 1, 1)
		box = here if box.size == Vector2i.ZERO else box.merge(here)
	box = box.grow(1)
	# Everything that can be reached from the edge of the box is outside.
	var outer := {}
	var queue: Array[Vector2i] = [box.position]
	outer[box.position] = true
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		for side in _SIDES:
			var p := at + side
			if box.has_point(p) and not outer.has(p) and not inside.has(p.y * w + p.x):
				outer[p] = true
				queue.append(p)
	for y in range(box.position.y + 1, box.end.y - 1):
		for x in range(box.position.x + 1, box.end.x - 1):
			var p := Vector2i(x, y)
			if not outer.has(p) and _can_enclose(game, s, p):
				inside[y * w + x] = true
	# Square off notches and close necks one cell wide.
	for pass_number in 3:
		for i: int in inside.keys():
			for side in _SIDES:
				var p := Vector2i(i % w, i / w) + side
				if inside.has(p.y * w + p.x) or not _can_enclose(game, s, p):
					continue
				var n := p.y * w + p.x
				var across := inside.has(n - 1) and inside.has(n + 1)
				var down := inside.has(n - w) and inside.has(n + w)
				var around := int(inside.has(n - 1)) + int(inside.has(n + 1)) + int(inside.has(n - w)) + int(inside.has(n + w))
				if across or down or around >= 3:
					inside[n] = true

## Whether a wall may take this cell in: dry ground that is not another town's.
static func _can_enclose(game: TerrainGame, s: Settlement, p: Vector2i) -> bool:
	if not game.overview.has_cell(p) or game.overview.tiles[p.y * Config.COARSE_SIZE.x + p.x] in _OPEN_WATER:
		return false
	var owner := game.manager.at(p * Config.DETAIL)
	return owner == null or owner == s

## The lines of a town's wall, as pairs of points in tiles. Cell edges between
## walled and open ground, leaving gaps where water or a road passes.
static func lines(game: TerrainGame, s: Settlement, others := {}) -> PackedVector2Array:
	var _p := Profiler.fn("Walls.lines")
	var w := Config.COARSE_SIZE.x
	var inside := {}
	for i in s.walled:
		inside[i] = true
	var found := PackedVector2Array()
	var size := float(Config.DETAIL)
	for i: int in inside:
		var here := Vector2i(i % w, i / w)
		for k in 4:
			var p := here + _SIDES[k]
			if not game.overview.has_cell(p) or inside.has(p.y * w + p.x) or others.has(p.y * w + p.x):
				continue  # no wall between two walled towns
			var ground: int = game.overview.tiles[p.y * w + p.x]
			if ground in _WATER or ground == TerrainData.ROAD or ground == TerrainData.BRIDGE:
				continue  # open water, or a gate where the road runs through
			var corner := Vector2(here) * size
			match k:
				0: found.append_array([corner + Vector2(size, 0), corner + Vector2(size, size)])
				1: found.append_array([corner + Vector2(0, size), corner + Vector2(size, size)])
				2: found.append_array([corner, corner + Vector2(0, size)])
				3: found.append_array([corner, corner + Vector2(size, 0)])
	return found

## How many of a town's cells lie outside its walls.
static func outside(s: Settlement) -> int:
	var inside := {}
	for i in s.walled:
		inside[i] = true
	var count := 0
	for i in s.cells:
		if not inside.has(i):
			count += 1
	return count

## Whether building walls (again) would be worth it.
static func wants_walls(s: Settlement) -> bool:
	if s.type < MIN_TYPE or _building(s, "walls") or s.government.has("no_walls"):
		return false
	return s.walled.is_empty() or outside(s) > s.cells.size() * OUTGROWN

## Whether a harbour could be built here.
static func can_harbour(s: Settlement) -> bool:
	return s.coastal and not s.harbour and s.type >= HARBOUR_TYPE and not _building(s, "harbour")

## Whether this work is already under way.
static func _building(s: Settlement, kind: String) -> bool:
	return s.government.get("works", {}).has(kind)

## Starts work on walls or a harbour; it is finished some weeks later.
static func begin(s: Settlement, kind: String, now: int) -> void:
	var works: Dictionary = s.government.get("works", {})
	works[kind] = now + (BUILD_WEEKS if kind == "walls" else (HARBOUR_WEEKS if kind == "harbour" else Siege.WORKS[kind].weeks))
	s.government["works"] = works

## Finishes a town's wall or harbour at once.
static func finish(game: TerrainGame, s: Settlement, kind: String) -> void:
	if kind == "walls":
		s.walled = enclose(game, s)
		link(game)
	elif kind == "harbour":
		s.harbour = true
	elif not kind in s.defences:
		s.defences.append(kind)
	var works: Dictionary = s.government.get("works", {})
	works.erase(kind)
	game.walls_changed()
	var text := "%s has finished its walls." % s.title if kind == "walls" else ("%s has opened its harbour." % s.title
		if kind == "harbour" else "%s has raised %s." % [s.title, Siege.WORKS[kind].name])
	GameLog.write("NEWS", text)
	if game.chronicle != null:
		game.chronicle.add("city", text, s)

## Finishes whatever is due this week.
static func week(game: TerrainGame, week_number: int) -> void:
	var _p := Profiler.fn("Walls.week")
	for s: Settlement in game.settlements:
		var works: Dictionary = s.government.get("works", {})
		for kind: String in works.keys():
			if week_number >= int(works[kind]):
				if s.gone:
					works.erase(kind)
				else:
					finish(game, s, kind)
