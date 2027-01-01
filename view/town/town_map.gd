class_name TownMap
extends Control
## Your city drawn as it stands: a painted plan with its buildings standing up
## from it. Districts light up under the mouse and can be clicked, and buildings
## say what they are. What is in the town comes from TownLayout; the look of it
## is all here and in TownStyle.

## A district was pressed ("" for the country outside).
signal picked(district: String)

const WIDTH := 960.0                ## pixels across
const INK := Color("3c2a1c")        ## outlines
const GOLD := Color("ffd65a")       ## what the mouse is on
const FOREIGN := Color("8a4fa8")    ## marks a temple built another people's way
const LINE := 22.0                  ## height of a line in the hover card

var _game: TerrainGame           ## the world
var _city: Settlement            ## the city shown
var _town: Dictionary            ## what is in it (see TownLayout)
var _scale := 1.0                ## pixels to a cell
var _u := 16.0                   ## the size of a building, in pixels
var _ground: ImageTexture        ## the painted land
var _over := Control.new()       ## highlight and hover card, drawn apart
var _hover := ""                 ## district under the mouse
var _mark: Dictionary = {}       ## building under the mouse
var _mouse := Vector2.ZERO       ## where the mouse is
var chosen := ""                 ## district picked
var target := "":                ## district a building is being placed in, ringed out
	set(value):
		target = value
		_over.queue_redraw()
var _ships: Array = []           ## [position in pixels, whether an enemy]

## Tinted shapes of districts, made when first wanted: "texture id:district".
static var _tints := {}

## Draws a city.
func setup(game: TerrainGame, city: Settlement, picked_district: String) -> void:
	_game = game
	_city = city
	chosen = picked_district
	_town = TownLayout.build(game, city)
	_scale = WIDTH / _town.size.x
	_u = TownLayout.plot(_town) * _scale
	custom_minimum_size = _town.size * _scale
	size = custom_minimum_size
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ground = ImageTexture.create_from_image(_town.image)
	_find_ships()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.size = custom_minimum_size
	_over.draw.connect(_draw_over)
	add_child(_over)
	mouse_exited.connect(func() -> void:
		_hover = ""
		_mark = {}
		_over.queue_redraw())

## Finds the district and building under the mouse, and takes clicks.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		var at: Vector2 = event.position / _scale
		_hover = TownLayout.district_at(_town, at)
		_mark = {}
		for mark: Dictionary in _town.landmarks:
			if mark.at.distance_to(at) < maxf(mark.room * 0.65, _u * 0.9 / _scale):
				_mark = mark
		_over.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(TownLayout.district_at(_town, event.position / _scale))

## Where ships lie: by the docks if there is a harbour, and any blockade.
func _find_ships() -> void:
	_ships.clear()
	if not _town.seeds.has("harbour") or not (_town.harbour or _town.blockaded):
		return
	var dock: Vector2 = _town.seeds.harbour[0]
	var ours := 4 if _town.harbour else 0
	var theirs := 5 if _town.blockaded else 0
	for i in range(1, 900):
		if ours + theirs == 0:
			break
		var at := dock + Vector2.from_angle(i * 2.4) * 0.16 * sqrt(float(i)) * maxf(_town.radius * 0.35, 2.0)
		if TownLayout._solid(_town, at) != 2 or at.x < 0.5 or at.y < 0.5 or at.x > _town.size.x - 0.5 or at.y > _town.size.y - 0.5:
			continue
		var p := at * _scale
		if _ships.any(func(s: Array) -> bool: return s[0].distance_to(p) < _u * 3.0):
			continue
		if ours > 0:
			ours -= 1
			_ships.append([p, false])
		elif p.distance_to(dock * _scale) > _u * 7.0:
			theirs -= 1
			_ships.append([p, true])

# ---------- The picture ----------

## Draws the land, then everything standing on it from back to front.
func _draw() -> void:
	var s := _scale
	var style: Dictionary = _town.style
	draw_texture_rect(_ground, Rect2(Vector2.ZERO, custom_minimum_size), false)
	for field: Array in _town.fields:
		var box := Rect2(field[0] * s, Vector2.ONE * _u * 2.5)
		var crop := Color("c2ab55") if field[1] < 0.4 else (Color("a48c46") if field[1] < 0.6 else Color("7c9048"))
		if _city.blighted_until > _game.clock.week:
			crop = Color("77644a")
		draw_rect(box, crop)
		for i in range(1, 5):
			draw_line(box.position + Vector2(1, i * box.size.y / 5), box.position + Vector2(box.size.x - 1, i * box.size.y / 5),
				crop.darkened(0.25), 1.0)
	for line: PackedVector2Array in _town.streets:
		var points := PackedVector2Array()
		for p in line:
			points.append(p * s)
		draw_polyline(points, Color("ecdcb4"), maxf(_u * 0.35, 2.0), true)
	_draw_walls()

	var things: Array = []  # [depth, what]
	for house: Array in _town.houses:
		things.append([house[0].y, house])
	for mark: Dictionary in _town.landmarks:
		things.append([mark.at.y, mark])
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for thing: Array in things:
		if thing[1] is Array:
			_draw_house(thing[1], style)
		else:
			_draw_mark(thing[1])

	for ruin: Vector2 in _town.ruins:
		_draw_rubble(ruin * s)
	for ship: Array in _ships:
		_draw_ship(ship[0], ship[1])
	for camp: Dictionary in _town.camps:
		_draw_camp(camp)
	for fire: Vector2 in _town.fires:
		_draw_fire(fire * s)
	_draw_labels()

## The walls, their towers, ditch and any breaches.
func _draw_walls() -> void:
	var s := _scale
	var walls: PackedVector2Array = _town.walls
	var stone := Color(_town.style.stone)
	var timber: bool = _town.style.temple == "hut"
	var broken := {}  # pieces knocked down
	var count := int(walls.size() / 2)
	if count > 0 and _town.breach > 0.02:
		var facing: Vector2 = _town.camps[0].at if not _town.camps.is_empty() else _town.centre + Vector2(-9, 4)
		var order := range(count)
		order.sort_custom(func(a: int, b: int) -> bool:
			return walls[a * 2].distance_squared_to(facing) < walls[b * 2].distance_squared_to(facing))
		for i in order.slice(0, ceili(_town.breach * minf(count * 0.15, 40.0))):
			broken[i] = true
	var width := clampf(s * 0.38, 3.0, 9.0)
	if _town.ditch:
		for i in count:
			var out: Vector2 = ((walls[i * 2] + walls[i * 2 + 1]) / 2.0 - _town.centre).normalized() * 0.55
			draw_line((walls[i * 2] + out) * s, (walls[i * 2 + 1] + out) * s, Color("5d4a30"), width * 0.9)
	for i in count:
		var a := walls[i * 2] * s
		var b := walls[i * 2 + 1] * s
		if broken.has(i):
			_draw_rubble((a + b) / 2.0)
			continue
		draw_line(a, b, INK, width + 3.0)
		draw_line(a, b, stone, width)
	var taken: Array[Vector2] = []
	var gap := _u * (2.6 if _town.towers else 4.5)
	for i in count:
		var p := walls[i * 2] * s
		if broken.has(i) or taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < gap):
			continue
		taken.append(p)
		var half := width * (1.15 if _town.towers else 0.85)
		var tall := half * (2.6 if _town.towers else 1.7)
		draw_rect(Rect2(p.x - half, p.y - tall, half * 2, tall + half * 0.6), stone.darkened(0.12))
		draw_rect(Rect2(p.x - half, p.y - tall, half * 2, tall + half * 0.6), INK, false, 1.0)
		if timber:
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - half - 1, p.y - tall), Vector2(p.x, p.y - tall - half * 1.4),
				Vector2(p.x + half + 1, p.y - tall)]), stone.lightened(0.25))
		else:
			draw_rect(Rect2(p.x - half - 1, p.y - tall - 3, half * 2 + 2, 4), stone.lightened(0.2))

## An ordinary house in the city's manner.
func _draw_house(house: Array, style: Dictionary) -> void:
	var p: Vector2 = house[0] * _scale
	var district: String = house[1]
	var chance: float = house[2]
	var wide := _u * 0.36
	var tall := _u * 0.46
	var wall := Color(style.wall)
	var roofs: Array = style.roofs
	var roof := Color(roofs[int(chance * 97.0) % roofs.size()])
	match district:
		"slums":
			wide *= 0.75
			tall *= 0.7
			wall = wall.darkened(0.25)
			roof = roof.darkened(0.3)
		"great_houses":
			wide *= 1.45
			tall *= 1.35
			wall = wall.lightened(0.25)
		"craft":
			roof = roof.darkened(0.1)
	# A share of the houses stands burnt or fallen while the damage lasts.
	if fmod(chance * 31.7, 1.0) < float(_town.damage_in.get(district, _town.damage)) * 0.65:
		draw_rect(Rect2(p.x - wide, p.y - tall * 0.35, wide * 2, tall * 0.6), Color("55463a"))
		draw_line(Vector2(p.x - wide, p.y - tall), Vector2(p.x - wide, p.y), Color("3a2d24"), 2.0)
		draw_line(Vector2(p.x - wide * 0.4, p.y - tall * 0.2), Vector2(p.x + wide, p.y - tall * 0.8), Color("2c211a"), 2.0)
		return
	draw_rect(Rect2(p.x - wide * 0.6, p.y - tall * 0.2, wide * 2.1, tall * 0.5), Color(0, 0, 0, 0.18))
	if style.roof == "thatch":
		draw_rect(Rect2(p.x - wide * 0.85, p.y - tall * 0.55, wide * 1.7, tall * 0.75), wall)
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - wide * 1.15, p.y - tall * 0.5),
			Vector2(p.x, p.y - tall * 1.75), Vector2(p.x + wide * 1.15, p.y - tall * 0.5)]), roof)
		return
	draw_rect(Rect2(p.x - wide, p.y - tall * 0.7, wide * 2, tall), wall)
	draw_rect(Rect2(p.x - wide, p.y - tall * 0.7, wide * 2, tall), INK, false, 1.0)
	if style.roof == "gable":
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - wide - 1, p.y - tall * 0.65), Vector2(p.x - wide * 0.65, p.y - tall * 1.45),
			Vector2(p.x + wide * 0.65, p.y - tall * 1.45), Vector2(p.x + wide + 1, p.y - tall * 0.65)]), roof)
		draw_line(Vector2(p.x - wide * 0.65, p.y - tall * 1.45), Vector2(p.x + wide * 0.65, p.y - tall * 1.45), roof.lightened(0.3), 1.0)
	else:  # flat, sometimes with a dome
		draw_rect(Rect2(p.x - wide, p.y - tall * 1.25, wide * 2, tall * 0.55), roof)
		draw_rect(Rect2(p.x - wide, p.y - tall * 1.25, wide * 2, tall * 0.55), INK, false, 1.0)
		if style.roof == "dome" and chance < 0.3:
			draw_circle(Vector2(p.x, p.y - tall * 1.2), wide * 0.55, roof.lightened(0.1))
	draw_rect(Rect2(p.x - wide * 0.16, p.y - tall * 0.15, wide * 0.32, tall * 0.45), INK)

## A temple, in the manner of the people who raised it.
func _draw_temple(p: Vector2, w: float, style_key: String) -> void:
	var style: Dictionary = TownStyle.STYLES[style_key]
	var stone := Color(style.stone).lightened(0.35)
	var roof := Color(style.roofs[0])
	var h := w * 0.62
	var box := func(r: Rect2, colour: Color) -> void:
		draw_rect(r, colour)
		draw_rect(r, INK, false, 1.0)
	var shape := func(points: PackedVector2Array, colour: Color) -> void:
		draw_colored_polygon(points, colour)
		points.append(points[0])
		draw_polyline(points, INK, 1.0)
	match str(style.temple):
		"pylon":
			for side: float in [-1.0, 1.0]:
				shape.call(PackedVector2Array([p + Vector2(side * w, 0), p + Vector2(side * w * 0.82, -h * 1.25),
					p + Vector2(side * w * 0.3, -h * 1.25), p + Vector2(side * w * 0.22, 0)]), stone)
			box.call(Rect2(p.x - w * 0.22, p.y - h * 0.75, w * 0.44, h * 0.75), stone.darkened(0.25))
		"court":
			box.call(Rect2(p.x - w, p.y - h * 0.55, w * 2, h * 0.75), stone.darkened(0.12))
			box.call(Rect2(p.x - w * 0.55, p.y - h * 1.15, w * 1.1, h * 0.9), stone)
			for i in 6:
				box.call(Rect2(p.x - w + i * w * 0.37, p.y - h * 0.68, w * 0.14, h * 0.14), stone)
			box.call(Rect2(p.x - w * 0.13, p.y - h * 0.65, w * 0.26, h * 0.4), roof.darkened(0.3))
		"hut":
			box.call(Rect2(p.x - w * 0.8, p.y - h * 0.6, w * 1.6, h * 0.7), Color(style.wall))
			shape.call(PackedVector2Array([p + Vector2(-w, -h * 0.55), p + Vector2(0, -h * 1.6), p + Vector2(w, -h * 0.55)]), roof)
			for side: float in [-0.5, 0.5]:
				draw_line(p + Vector2(side * w, -h * 0.55), p + Vector2(side * w, h * 0.1), INK, 2.0)
		_:  # a colonnade under a gable
			var columns: int = {"ionic": 8, "doric": 6, "tuscan": 4}.get(style.temple, 6)
			var thick: float = {"ionic": 0.09, "doric": 0.17, "tuscan": 0.15}.get(style.temple, 0.12)
			box.call(Rect2(p.x - w, p.y - h * 0.12, w * 2, h * 0.2), stone.darkened(0.08))
			draw_rect(Rect2(p.x - w * 0.88, p.y - h * 0.85, w * 1.76, h * 0.73), Color(style.wall).darkened(0.4))
			for i in columns:
				var x := p.x - w * 0.86 + i * w * 1.72 / (columns - 1)
				box.call(Rect2(x - w * thick / 2.0, p.y - h * 0.85, w * thick, h * 0.73), stone)
			box.call(Rect2(p.x - w * 0.95, p.y - h * 1.02, w * 1.9, h * 0.18), stone)
			shape.call(PackedVector2Array([p + Vector2(-w * 1.05, -h * 1.02), p + Vector2(0, -h * 1.5),
				p + Vector2(w * 1.05, -h * 1.02)]), roof)

## One of the town's notable buildings or works.
func _draw_mark(mark: Dictionary) -> void:
	var p: Vector2 = mark.at * _scale
	var u := _u
	var style: Dictionary = _town.style
	var wall := Color(style.wall)
	var roof := Color(style.roofs[0])
	match mark.kind:
		"happening":
			if mark.what == "fire":
				for i in 5:
					var base := p + Vector2((i - 2) * u * 0.9, (i % 2) * u * 0.5)
					draw_colored_polygon(PackedVector2Array([base + Vector2(-u * 0.55, 0), base + Vector2(0, -u * 2.0),
						base + Vector2(u * 0.55, 0)]), Color("e0662a") if i % 2 == 0 else Color("f0b040"))
			draw_circle(p + Vector2(0, -u * 2.6), u * 1.1, Color("a8321f"))
			draw_arc(p + Vector2(0, -u * 2.6), u * 1.1, 0.0, TAU, 24, GOLD, 2.0, true)
			draw_rect(Rect2(p.x - u * 0.17, p.y - u * 3.3, u * 0.34, u * 0.85), Color.WHITE)
			draw_rect(Rect2(p.x - u * 0.17, p.y - u * 2.2, u * 0.34, u * 0.34), Color.WHITE)
		"temple":
			var grand: bool = mark.district == "acropolis" and mark.get("rank", "") != "Shrine"
			var w: float = u * (3.0 if grand else {"Great temple": 1.9, "Temple": 1.5}.get(mark.rank, 1.1))
			if grand:  # on its rock
				var rock := PackedVector2Array([p + Vector2(-w * 1.75, u * 1.9), p + Vector2(-w * 1.25, -u * 0.4),
					p + Vector2(w * 1.25, -u * 0.5), p + Vector2(w * 1.75, u * 1.9), p + Vector2(w * 0.5, u * 2.5), p + Vector2(-w * 0.8, u * 2.4)])
				draw_colored_polygon(rock, Color("98835f"))
				rock.append(rock[0])
				draw_polyline(rock, INK, 1.5)
				draw_rect(Rect2(p.x - w * 1.25, p.y - u * 0.9, w * 2.5, u * 1.5), Color("cbb98f"))
			if mark.get("foreign", false):  # its own ground, set apart
				draw_circle(p + Vector2(0, -u * 0.3), w * 1.35, Color(FOREIGN, 0.35))
				draw_arc(p + Vector2(0, -u * 0.3), w * 1.35, 0.0, TAU, 32, FOREIGN, 2.5, true)
			_draw_temple(p, w, mark.style)
			if mark.get("foreign", false):
				_draw_flag(p + Vector2(w, -u * 0.2), u * 1.6, FOREIGN)
		"citadel":
			var ring := PackedVector2Array()
			for i in 23:
				ring.append(p + Vector2(cos(i * TAU / 22.0) * u * 6.0, sin(i * TAU / 22.0) * u * 2.9 + u * 0.8))
			draw_polyline(ring, INK, u * 0.5 + 2.0)
			draw_polyline(ring, Color(style.stone).darkened(0.1), u * 0.5)
			for i in 22:
				var at := p + Vector2(cos(i * TAU / 22.0) * u * 6.0, sin(i * TAU / 22.0) * u * 2.9 + u * 0.8)
				draw_rect(Rect2(at.x - u * 0.45, at.y - u * 0.7, u * 0.9, u * 0.9), Color(style.stone))
				draw_rect(Rect2(at.x - u * 0.45, at.y - u * 0.7, u * 0.9, u * 0.9), INK, false, 1.0)
		"stoa":
			draw_rect(Rect2(p.x - u * 2.0, p.y - u * 0.9, u * 4.0, u * 1.1), wall.lightened(0.25))
			draw_rect(Rect2(p.x - u * 2.1, p.y - u * 1.4, u * 4.2, u * 0.55), roof)
			for i in 9:
				draw_line(Vector2(p.x - u * 1.85 + i * u * 0.46, p.y - u * 0.85), Vector2(p.x - u * 1.85 + i * u * 0.46, p.y + u * 0.2), INK, 1.5)
		"market":
			for i in 3:
				var x := p.x - u * 1.7 + i * u * 1.25
				draw_rect(Rect2(x, p.y - u * 0.5, u, u * 0.7), Color("8a6a46"))
				draw_colored_polygon(PackedVector2Array([Vector2(x - 2, p.y - u * 0.5), Vector2(x + u * 0.5, p.y - u * 1.2),
					Vector2(x + u + 2, p.y - u * 0.5)]), [Color("b0463a"), Color("3f7a8c"), Color("c99a3a")][i])
		"warehouse":
			draw_rect(Rect2(p.x - u * 1.2, p.y - u * 0.7, u * 2.4, u * 1.0), Color("a48660"))
			draw_rect(Rect2(p.x - u * 1.3, p.y - u * 1.3, u * 2.6, u * 0.65), Color("6a4a34"))
			draw_rect(Rect2(p.x - u * 1.3, p.y - u * 1.3, u * 2.6, u * 1.6), INK, false, 1.0)
			for i in 3:
				draw_rect(Rect2(p.x - u * 0.9 + i * u * 0.75, p.y - u * 0.25, u * 0.3, u * 0.55), INK)
		"granary":
			draw_rect(Rect2(p.x - u * 0.65, p.y - u * 0.9, u * 1.3, u * 1.2), Color("d2b27a"))
			draw_circle(Vector2(p.x, p.y - u * 0.9), u * 0.65, Color("b08c52"))
			draw_rect(Rect2(p.x - u * 0.65, p.y - u * 0.9, u * 1.3, u * 1.2), INK, false, 1.0)
		"workshop":
			draw_rect(Rect2(p.x - u * 0.8, p.y - u * 0.6, u * 1.6, u * 0.9), wall.darkened(0.15))
			draw_rect(Rect2(p.x - u * 0.9, p.y - u * 1.0, u * 1.8, u * 0.45), roof.darkened(0.15))
			draw_rect(Rect2(p.x + u * 0.35, p.y - u * 1.6, u * 0.28, u * 0.65), INK)
			for i in 3:
				draw_circle(p + Vector2(u * (0.55 + i * 0.22), -u * (1.8 + i * 0.4)), u * (0.18 + i * 0.07), Color(0.75, 0.74, 0.72, 0.6))
		"home":
			draw_rect(Rect2(p.x - u, p.y - u, u * 2.0, u * 1.3), wall.lightened(0.3))
			draw_rect(Rect2(p.x - u * 1.1, p.y - u * 1.65, u * 2.2, u * 0.7), roof)
			draw_rect(Rect2(p.x - u * 1.1, p.y - u * 1.65, u * 2.2, u * 1.95), GOLD, false, 2.0)
			_draw_flag(p + Vector2(0, -u * 1.65), u * 1.4, GOLD)
		"site":
			var wood := Color("6e4d2c")
			draw_rect(Rect2(p.x - u * 1.3, p.y - u * 0.15, u * 2.6, u * 0.5), Color("b9a47c"))
			draw_rect(Rect2(p.x - u * 0.9, p.y - u * 0.6, u * 1.1, u * 0.45), Color(style.stone))
			for i in 4:
				var x := p.x - u * 1.2 + i * u * 0.8
				draw_line(Vector2(x, p.y + u * 0.2), Vector2(x, p.y - u * 1.6), wood, 2.0)
			for level: float in [0.7, 1.45]:
				draw_line(Vector2(p.x - u * 1.3, p.y - u * level), Vector2(p.x + u * 1.3, p.y - u * level), wood, 2.0)
			draw_line(Vector2(p.x - u * 1.2, p.y), Vector2(p.x - u * 0.4, p.y - u * 1.45), wood, 1.5)
			draw_line(Vector2(p.x + u * 0.9, p.y - u * 1.6), Vector2(p.x + u * 1.7, p.y - u * 2.4), wood, 2.0)
			draw_line(Vector2(p.x + u * 1.7, p.y - u * 2.4), Vector2(p.x + u * 1.7, p.y - u * 1.6), INK, 1.0)
			draw_rect(Rect2(p.x + u * 1.5, p.y - u * 1.6, u * 0.4, u * 0.35), Color(style.stone))
	if mark.get("mine", false):  # your house paid for it: your colours fly over it
		var reach := maxf(mark.room * _scale * 0.55, u * 1.7)
		draw_arc(p + Vector2(0, -u * 0.3), reach, 0.0, TAU, 32, GOLD, 2.5, true)
		_draw_flag(p + Vector2(-reach * 0.8, -u * 0.3), u * 2.0, GOLD)


## A pole with a pennant.
func _draw_flag(at: Vector2, tall: float, colour: Color) -> void:
	draw_line(at, at + Vector2(0, -tall), INK, 2.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(1, -tall), at + Vector2(tall * 0.65, -tall * 0.8),
		at + Vector2(1, -tall * 0.6)]), colour)

## A heap of broken stone.
func _draw_rubble(at: Vector2) -> void:
	for i in 6:
		var off := Vector2.from_angle(i * 2.4) * _u * 0.16 * i
		draw_rect(Rect2(at + off - Vector2(3, 2), Vector2(3 + i % 3 * 2, 3 + i % 2 * 2)), Color("6d6357") if i % 2 else Color("91877a"))

## Flames and smoke.
func _draw_fire(at: Vector2) -> void:
	var u := _u
	for i in 3:
		draw_circle(at + Vector2(u * 0.3 * i, -u * (1.2 + i * 0.6)), u * (0.3 + i * 0.14), Color(0.16, 0.14, 0.13, 0.45))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-u * 0.55, 0), at + Vector2(-u * 0.15, -u * 1.3),
		at + Vector2(u * 0.1, -u * 0.6), at + Vector2(u * 0.35, -u * 1.05), at + Vector2(u * 0.55, 0)]), Color("e8581c"))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-u * 0.25, 0), at + Vector2(0, -u * 0.65), at + Vector2(u * 0.28, 0)]),
		Color("ffd24a"))

## A galley: ours with a pale sail, an enemy's with a red one.
func _draw_ship(at: Vector2, enemy: bool) -> void:
	var u := _u
	var hull := PackedVector2Array([at + Vector2(-u * 1.3, -u * 0.2), at + Vector2(u * 1.4, -u * 0.35),
		at + Vector2(u * 0.9, u * 0.35), at + Vector2(-u * 0.95, u * 0.35)])
	draw_colored_polygon(hull, Color("5c3c22"))
	draw_line(at + Vector2(0, -u * 0.2), at + Vector2(0, -u * 1.7), INK, 2.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(2, -u * 1.65), at + Vector2(u * 1.0, -u * 1.2),
		at + Vector2(u * 0.85, -u * 0.55), at + Vector2(2, -u * 0.4)]), Color("c03b30") if enemy else Color("efe4c8"))

## A besiegers' camp.
func _draw_camp(camp: Dictionary) -> void:
	var p: Vector2 = camp.at * _scale
	var u := maxf(_u, 13.0)
	for off: Vector2 in [Vector2(-1.9, 0.2), Vector2(0, -0.5), Vector2(1.9, 0.3), Vector2(-0.9, 1.3), Vector2(1.0, 1.4)]:
		var at := p + off * u
		draw_colored_polygon(PackedVector2Array([at + Vector2(-u * 0.85, 0), at + Vector2(0, -u * 1.1), at + Vector2(u * 0.85, 0)]),
			Color("d8c9a6"))
		draw_polyline(PackedVector2Array([at + Vector2(-u * 0.85, 0), at + Vector2(0, -u * 1.1), at + Vector2(u * 0.85, 0),
			at + Vector2(-u * 0.85, 0)]), INK, 1.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-u * 0.2, 0), at + Vector2(0, -u * 0.55), at + Vector2(u * 0.2, 0)]), INK)
	_draw_flag(p + Vector2(0, -u * 1.6), u * 2.0, Color("c03b30"))
	_label("%s: %s men" % [camp.name, Settlement.commas(camp.men)], p + Vector2(0, u * 2.5), Color("ffd9d2"), Color("7c201a"))

## District names, and the siege and damage notices.
func _draw_labels() -> void:
	var placed: Array[Vector2] = []
	var ids: Array = _town.seeds.keys()
	for id: String in ids:
		var p: Vector2 = _town.centres[id] * _scale
		if id == "acropolis":
			p.y -= _u * 6.0
		p = _clear_place(p, placed)
		placed.append(p)
		_label(_town.names[id][0], p, GOLD if id == chosen else Color("f0e6d0"), Color("261c14"))
	var notes := PackedStringArray()
	if not _town.camps.is_empty():
		notes.append("UNDER SIEGE")
	if _town.blockaded:
		notes.append("Harbour blockaded")
	if _town.breach > 0.02:
		notes.append("Walls breached")
	if _town.damage > 0.02:
		notes.append("Damaged: %d%%" % maxi(roundi(_town.damage * 100.0), 1))
	if not notes.is_empty():
		_label("   ".join(notes), Vector2(custom_minimum_size.x / 2.0, 20.0), Color("ffe0da"), Color("8a241c"))
	var style_name: String = Scenario.made_up(_town.style.name)
	_label("Building style: " + style_name, Vector2(104.0, custom_minimum_size.y - 18.0), Color("d8ccb0"), Color("261c14"), 13)

## The nearest spot to a wanted one where a district name hides no building of
## note and no other name.
func _clear_place(wanted: Vector2, placed: Array[Vector2]) -> Vector2:
	var best := wanted
	var least := INF
	for off: Vector2 in [Vector2.ZERO, Vector2(0, 30), Vector2(0, -30), Vector2(0, 55), Vector2(0, -55), Vector2(90, 0),
			Vector2(-90, 0), Vector2(0, 85), Vector2(90, 40), Vector2(-90, 40)]:
		var p := wanted + off
		p.y = clampf(p.y, 16.0, custom_minimum_size.y - 16.0)
		var cost := off.length() * 0.005
		for q in placed:
			if absf(q.y - p.y) < 27.0 and absf(q.x - p.x) < 140.0:
				cost += 10.0
		for mark: Dictionary in _town.landmarks:
			var m: Vector2 = mark.at * _scale
			if mark.kind != "citadel" and absf(m.x - p.x) < 60.0 + _u and absf(m.y - _u * 0.6 - p.y) < 12.0 + _u:
				cost += 3.0 if mark.kind in ["temple", "home", "site"] else 1.0
		if cost < least:
			least = cost
			best = p
	return best

## Words on a dark plate, centred on a point.
func _label(text: String, at: Vector2, colour: Color, back: Color, points := 15) -> void:
	var font := get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	at.x = clampf(at.x, wide / 2.0 + 10.0, maxf(custom_minimum_size.x - wide / 2.0 - 10.0, wide / 2.0 + 10.0))
	var box := Rect2(at - Vector2(wide / 2.0 + 7, points * 0.8), Vector2(wide + 14, points * 1.6))
	draw_rect(box, back)
	draw_rect(box, colour.darkened(0.35), false, 1.0)
	draw_string(font, at + Vector2(-wide / 2.0, points * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, colour)

# ---------- What the mouse is on ----------

## The shape of a district, tinted.
func _tint(district: String) -> ImageTexture:
	var key := "%d:%s" % [hash(_town.region), district]
	if not _tints.has(key):
		if _tints.size() > 24:
			_tints.clear()
		var size_px: Vector2i = _town.size_px
		var region: PackedByteArray = _town.region
		var n := TownLayout.ORDER.find(district) + 1
		var bytes := PackedByteArray()
		bytes.resize(region.size() * 4)
		for i in region.size():
			if region[i] != n:
				continue
			var x := i % size_px.x
			var edge := x < 3 or x >= size_px.x - 3 or i < size_px.x * 3 or i >= region.size() - size_px.x * 3 \
				or region[i - 3] != n or region[i + 3] != n or region[i - size_px.x * 3] != n or region[i + size_px.x * 3] != n
			bytes[i * 4] = 255
			bytes[i * 4 + 1] = 214
			bytes[i * 4 + 2] = 90
			bytes[i * 4 + 3] = 235 if edge else 62
		_tints[key] = ImageTexture.create_from_image(Image.create_from_data(size_px.x, size_px.y, false, Image.FORMAT_RGBA8, bytes))
	return _tints[key]

## What a district holds: its buildings and, if asked, who meets there.
func contents(district: String, with_bodies := true) -> PackedStringArray:
	var lines := PackedStringArray()
	var seen := {}
	for mark: Dictionary in _town.landmarks:
		if mark.district == district and not seen.has(mark.words):
			seen[mark.words] = true
			lines.append(str(mark.words))
	var home: bool = _game.family != null and _game.family.home in _town.members
	for b: Dictionary in (Institutions.of(_game.family.home if home else _city) if with_bodies else []):
		if TownLayout.place(_town, b.district) != district:
			continue
		var who := _game.institutions.patron(b.id) if home else -1
		var tie := "" if who < 0 else (" (your client)" if who == _game.household.player_index() \
			else " (client of %s)" % _game.families[who].name)
		lines.append(str(b.name) + tie)
	return lines

## The highlight and the card by the mouse.
func _draw_over() -> void:
	if target != "" and _town.seeds.has(target):
		_over.draw_texture_rect(_tint(target), Rect2(Vector2.ZERO, custom_minimum_size), false)
		var spot: Vector2 = _town.centres[target] * _scale
		_over.draw_arc(spot, _u * 3.0, 0.0, TAU, 36, GOLD, 4.0, true)
		var head := "Click here to build"
		_over.draw_string_outline(get_theme_default_font(), spot + Vector2(-70, -_u * 3.4), head,
			HORIZONTAL_ALIGNMENT_CENTER, 140, 16, 6, INK)
		_over.draw_string(get_theme_default_font(), spot + Vector2(-70, -_u * 3.4), head,
			HORIZONTAL_ALIGNMENT_CENTER, 140, 16, GOLD)
	if chosen != "" and chosen != _hover and _town.seeds.has(chosen):
		_over.draw_texture_rect(_tint(chosen), Rect2(Vector2.ZERO, custom_minimum_size), false, Color(1, 1, 1, 0.7))
	if _hover == "" and _mark.is_empty():
		return
	var lines := PackedStringArray()
	var title: String
	if not _mark.is_empty():
		title = str(_mark.words)
		_over.draw_arc(_mark.at * _scale, maxf(_mark.room * _scale * 0.7, _u), 0.0, TAU, 28, GOLD, 2.5, true)
	else:
		_over.draw_texture_rect(_tint(_hover), Rect2(Vector2.ZERO, custom_minimum_size), false)
		title = _town.names[_hover][0]
		lines.append(_town.names[_hover][1])
		var held := contents(_hover)
		lines.append_array(held.slice(0, 9))
		if held.size() > 9:
			lines.append("...and %d more" % (held.size() - 9))
		lines.append("Click for more.")
	var font := get_theme_default_font()
	var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	for line in lines:
		wide = maxf(wide, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	var box := Vector2(wide + 24, 34 + LINE * lines.size())
	var at := _mouse + Vector2(18, 18)
	if at.x + box.x > custom_minimum_size.x:
		at.x = maxf(_mouse.x - box.x - 12, 0.0)
	at.y = clampf(at.y, 0.0, maxf(custom_minimum_size.y - box.y, 0.0))
	_over.draw_rect(Rect2(at, box), Color("261c14", 0.96))
	_over.draw_rect(Rect2(at, box), GOLD.darkened(0.2), false, 1.5)
	_over.draw_string(font, at + Vector2(12, 23), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	for i in lines.size():
		_over.draw_string(font, at + Vector2(12, 45 + LINE * i), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ece2cc"))
