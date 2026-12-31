class_name TradeNetwork
extends RefCounted
## Which cities trade with which, and the way goods get there: overland between
## neighbouring towns, over the sea between ports, and by cart from each centre
## to the places in its zone. The economy moves food along the first of these
## as well as drawing them.

var land: Array = []    ## [centre, centre, km, points] - points are coarse cells
var sea: Array = []     ## [centre, centre, km, points]
var supply: Array = []  ## [centre, member, km, points]

## Path finder for overland trade.
var _astar := AStarGrid2D.new()
var _known := {}  ## [from tile, to tile] -> points, as places never move

## The grid is the zones' own: 200 m cells, with roads and hills already costed.
func _init(zones: Influence) -> void:
	_astar.region = Rect2i(0, 0, zones.width, zones.height)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	var effort := zones.ground_efforts()
	for i in effort.size():
		var p := Vector2i(i % zones.width, i / zones.width)
		if effort[i] < 0.0:
			_astar.set_point_solid(p)
		elif effort[i] != 1.0:
			_astar.set_point_weight_scale(p, effort[i])

## Reworks every trade link.
func update(groups: Dictionary, lanes: SeaLanes) -> void:
	_link_land(groups)
	_link_sea(groups, lanes)
	_link_supply(groups)

## Each town-sized centre reaches out to its nearest few on the same landmass.
func _link_land(groups: Dictionary) -> void:
	land.clear()
	var cities: Array = groups.keys().filter(func(c: Settlement) -> bool: return c.type >= Config.TOWN_TYPE)
	if cities.size() < 8:  # a land of villages: they are the markets there
		cities = groups.keys().filter(func(c: Settlement) -> bool: return c.type >= Config.VILLAGE_TYPE)
	var done := {}
	for city: Settlement in cities:
		var near := cities.filter(func(o: Settlement) -> bool:
			return o != city and o.island == city.island and _km(city, o) <= Config.LAND_TRADE_KM)
		near = nearest_first(city, near)
		var linked := 0
		for other: Settlement in near:
			if linked >= Config.LAND_TRADE_PARTNERS:
				break
			if done.has([other, city]):
				linked += 1
				continue
			var points := _way(city.pos, other.pos)
			if points.is_empty():
				continue
			done[[city, other]] = true
			land.append([city, other, _length(points), points])
			linked += 1

## The places in order of distance from one. Sorting packed numbers is many
## times faster than sorting with a comparison of our own, which made the game
## stall each time the borders moved.
static func nearest_first(from: Settlement, places: Array) -> Array:
	var keys := PackedInt64Array()
	keys.resize(places.size())
	for i in places.size():
		keys[i] = (places[i].pos - from.pos).length_squared() * 8192 + i
	keys.sort()
	var out := []
	out.resize(keys.size())
	for i in keys.size():
		out[i] = places[keys[i] % 8192]
	return out

## Links port towns by sea.
func _link_sea(groups: Dictionary, lanes: SeaLanes) -> void:
	sea.clear()
	var ports := lanes.ports_of(groups)
	var done := {}
	for centre: Settlement in ports:
		if centre.type < Config.VILLAGE_TYPE:
			continue
		# Only the nearest few worth the name, or the sea is all lines.
		var partners := lanes.partners(centre, ports).filter(func(p: Array) -> bool:
			return p[0].type >= Config.VILLAGE_TYPE)
		partners.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
		for partner: Array in partners.slice(0, Config.SEA_ROUTES_SHOWN):
			var other: Settlement = partner[0]
			if done.has([other, centre]):
				continue
			done[[centre, other]] = true
			var key := [ports[centre], ports[other]]
			if not _known.has(key):
				var points := PackedVector2Array()
				for cell in lanes.route(ports[centre], ports[other]):
					points.append(Vector2(lanes.tile_of(cell)) / Config.DETAIL)
				_known[key] = points
			# Out from the town itself to the first water, and in at the far end.
			var whole := PackedVector2Array([Vector2(centre.pos) / Config.DETAIL])
			whole.append_array(_known[key])
			whole.append(Vector2(other.pos) / Config.DETAIL)
			sea.append([centre, other, partner[1], whole])

## Links each centre to the places it supplies.
func _link_supply(groups: Dictionary) -> void:
	supply.clear()
	for centre: Settlement in groups:
		for s: Settlement in groups[centre]:
			if s != centre and s.type >= Config.VILLAGE_TYPE and s.island == centre.island:
				var points := _way(centre.pos, s.pos)
				if not points.is_empty():
					supply.append([centre, s, _length(points), points])

## The overland route between two points, remembered once found.
func _way(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	var key := [from, to]
	if not _known.has(key):
		var limit := _astar.region.size - Vector2i.ONE
		var step := Config.DETAIL * Influence.CELL
		var cells := _astar.get_id_path((from / step).clamp(Vector2i.ZERO, limit),
			(to / step).clamp(Vector2i.ZERO, limit))
		var points := PackedVector2Array()
		for cell in cells:
			points.append((Vector2(cell) + Vector2(0.5, 0.5)) * Influence.CELL)
		_known[key] = points
	return _known[key]

## Length of a route in km.
static func _length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total * Config.DETAIL * Config.TILE_METRES / 1000.0

## Straight-line distance between two places in km.
static func _km(a: Settlement, b: Settlement) -> float:
	return Vector2(a.pos - b.pos).length() * Config.TILE_METRES / 1000.0

## The routes a settlement's zone takes part in, as [other centre, "road"/"sea", km].
func partners_of(centre: Settlement) -> Array:
	var found := []
	for set_of: Array in [[land, "road"], [sea, "sea"]]:
		for link: Array in set_of[0]:
			if link[0] == centre or link[1] == centre:
				found.append([link[1] if link[0] == centre else link[0], set_of[1], link[2]])
	return found

# ---------- The map ----------

## Draws every route over a dim picture of the land, one pixel per coarse cell.
func paint(land_picture: Image) -> Image:
	var image := land_picture.duplicate() as Image
	image.adjust_bcs(0.45, 0.9, 0.25)
	for link: Array in supply:
		_stroke(image, link[3], Color("b89a6a"), 1, 0)
	for link: Array in land:
		_stroke(image, link[3], Color("ffb02e"), 3, 0)
	for link: Array in sea:
		_stroke(image, link[3], Color("6ff5ff"), 2, 9)
	for set_of: Array in [land, sea]:
		for link: Array in set_of:
			for s: Settlement in [link[0], link[1]]:
				var at := s.pos / Config.DETAIL
				image.fill_rect(Rect2i(at - Vector2i(5, 5), Vector2i(11, 11)), Color.BLACK)
				image.fill_rect(Rect2i(at - Vector2i(3, 3), Vector2i(7, 7)), Color.WHITE)
	return image

## A thick line through the points; dash > 0 leaves gaps of a third as much.
static func _stroke(image: Image, points: PackedVector2Array, colour: Color, width: int, dash: int) -> void:
	var travelled := 0
	var box := Vector2i(width, width)
	for i in range(1, points.size()):
		var steps := maxi(int(points[i - 1].distance_to(points[i])), 1)
		for k in steps:
			travelled += 1
			if dash > 0 and travelled % (dash + dash / 3) >= dash:
				continue
			var p := Vector2i(points[i - 1].lerp(points[i], float(k) / steps))
			image.fill_rect(Rect2i(p - box / 2, box), colour)
