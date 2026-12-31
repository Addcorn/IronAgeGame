class_name PlaceholderArt
extends Control
## Stand-in pictures for cities, people and family crests, painted in code.
## To replace one later, draw something else in _draw() from "subject": a city
## picture already gets its Settlement, so it can show what the place holds.

## What a picture shows.
enum Kind { CITY, PERSON, CREST, EVENT }

## The kind of picture.
var kind := Kind.CITY
var subject: Variant  ## Settlement, Person or Family
var age := 30         ## for a person, to pick the right portrait
var role := ""        ## "ruler", "priest" or "soldier" changes what they wear
var small := false    ## a little picture beside a name in a list

## A little picture of someone, to sit beside their name.
static func thumb(person: Person, p_age: int, p_role := "") -> PlaceholderArt:
	var art := make(Kind.PERSON, person)
	art.age = p_age
	art.role = p_role
	art.small = true
	art.custom_minimum_size = Vector2(72, 68)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return art

## The line for a list: a link, with a little picture if it leads to a person.
static func beside(link: Control, sitter: Variant, game: TerrainGame) -> Control:
	if not (sitter is Array and sitter[0] is Person):
		return link
	var row := HBoxContainer.new()
	var person: Person = sitter[0]
	row.add_child(thumb(person, person.age(game.clock.week), Looks.role_of(person, sitter[1], game)))
	row.add_child(link)
	return row

## Makes a picture of something.
static func make(p_kind: Kind, p_subject: Variant) -> PlaceholderArt:
	var art := PlaceholderArt.new()
	art.kind = p_kind
	art.subject = p_subject
	art.custom_minimum_size = Vector2(420, 280) if p_kind == Kind.CITY else \
		Vector2(288, 300) if p_kind == Kind.PERSON else Vector2(260, 300)
	art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.clip_contents = true
	return art

## The person drawn by the sprite generator. False for a race without sprites.
func _sprite() -> bool:
	var who := subject as Person
	var shown := Looks.picture(who, age, role)
	if shown.is_empty():
		return false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	draw_rect(Rect2(Vector2.ZERO, size), Color("5a4a38"))
	var full := 1.0 if small else maxf(floorf(size.x / 72.0), 1.0)
	var floor_y := size.y - (2.0 if small else 28.0)
	if not small:
		draw_rect(Rect2(0, floor_y - 6.0, size.x, size.y - floor_y + 6.0), Color("46392b"))
	if age < 2:  # a babe in arms
		var middle := Vector2(size.x / 2.0, floor_y - 9.0 * full)
		draw_circle(middle, 8.0 * full, Color("cfc2a4"))
		draw_circle(middle - Vector2(0, 9.0 * full), 5.0 * full, Color("dfa274"))
		draw_line(middle - Vector2(6, 4) * full, middle + Vector2(6, 4) * full, Color("80705a"), 1.5 * full)
	else:
		var side: float = 72.0 * full * (maxf(shown.scale, 0.75) if small else shown.scale)
		# Feet sit 64 of the 72 rows down, whatever the size.
		draw_texture_rect(shown.texture, Rect2((size.x - side) / 2.0, floor_y - side * 64.0 / 72.0, side, side), false)
	if not small:
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BRONZE, false, 3.0)
	return true

## Races without sprites keep their portrait sheet, or a painted stand-in.
func _old_portrait() -> void:
	var who := subject as Person
	var face := Races.named(who.race).portrait(who.female, age, absi(hash([who.name, who.born])))
	if face != null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("5a4a38"))
		draw_texture_rect(face, Rect2(Vector2(0, size.y - size.x), Vector2(size.x, size.x)), false)
	else:
		_person()

## Paints the picture.
func _draw() -> void:
	match kind:
		Kind.EVENT: _event()
		Kind.CITY: _city()
		Kind.PERSON:
			if _sprite():
				return
			_old_portrait()
		Kind.CREST: _crest()
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BRONZE, false, 3.0)
	draw_string(UiTheme.font(), Vector2(8, size.y - 8), "Placeholder picture",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.75))

## Points given as fractions of the picture.
func _shape(points: Array, colour: Color) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(p * size)
	draw_colored_polygon(out, colour)

## A rectangle, given as fractions of the picture.
func _box(x: float, y: float, w: float, h: float, colour: Color) -> void:
	draw_rect(Rect2(Vector2(x, y) * size, Vector2(w, h) * size), colour)

## The Aegean on the eve of war: a temple on its rock and two war galleys.
func _aegean() -> void:
	_box(0, 0, 1, 1, Color("d98e5f"))
	draw_circle(Vector2(0.5, 0.56) * size, size.y * 0.2, Color("f4d488"))
	_box(0, 0.6, 1, 0.4, Color("2d4f6e"))
	_shape([Vector2(0.02, 0.6), Vector2(0.12, 0.34), Vector2(0.3, 0.32), Vector2(0.42, 0.6)], Color("4a3b32"))
	_box(0.13, 0.31, 0.16, 0.025, Color("e8dcc0"))
	for n in 5:
		_box(0.14 + n * 0.033, 0.19, 0.012, 0.12, Color("e8dcc0"))
	_shape([Vector2(0.125, 0.19), Vector2(0.21, 0.1), Vector2(0.295, 0.19)], Color("e8dcc0"))
	for ship: Array in [[0.5, 0.72, Color("9c2f2f")], [0.72, 0.64, Color("2f4f9c")]]:
		var x: float = ship[0]
		var y: float = ship[1]
		_shape([Vector2(x, y), Vector2(x + 0.24, y), Vector2(x + 0.2, y + 0.09), Vector2(x + 0.04, y + 0.09)], Color("2a1c12"))
		_box(x + 0.115, y - 0.27, 0.008, 0.27, Color("2a1c12"))
		_shape([Vector2(x + 0.05, y - 0.25), Vector2(x + 0.19, y - 0.25), Vector2(x + 0.17, y - 0.07), Vector2(x + 0.07, y - 0.07)], ship[2])
		for n in 8:
			draw_line(Vector2(x + 0.05 + n * 0.02, y + 0.06) * size, Vector2(x + 0.02 + n * 0.02, y + 0.15) * size, Color("c9b48a"), 1.0)

## Paints a city.
func _city() -> void:
	_box(0, 0, 1, 1, Color("8fc1e8"))
	draw_circle(Vector2(0.84, 0.17) * size, size.y * 0.08, Color("fff0b0"))
	_shape([Vector2(0, 0.62), Vector2(0.22, 0.36), Vector2(0.45, 0.58), Vector2(0.7, 0.3), Vector2(1, 0.55),
		Vector2(1, 1), Vector2(0, 1)], Color("7d8f63"))
	_box(0, 0.62, 1, 0.38, Color("b39a6b"))
	# A temple on its rise.
	_shape([Vector2(0.28, 0.62), Vector2(0.36, 0.48), Vector2(0.64, 0.48), Vector2(0.72, 0.62)], Color("9a8660"))
	_box(0.37, 0.45, 0.26, 0.03, Color("e8e0cc"))
	for n in 6:
		_box(0.385 + n * 0.045, 0.31, 0.018, 0.14, Color("f2ead6"))
	_box(0.37, 0.28, 0.26, 0.03, Color("e8e0cc"))
	_shape([Vector2(0.36, 0.28), Vector2(0.5, 0.18), Vector2(0.64, 0.28)], Color("b5553c"))
	# Houses in three rows, nearer ones bigger.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash((subject as Settlement).title)
	for row in 3:
		var wide := 0.07 + row * 0.02
		var x := rng.randf_range(-0.03, 0.02)
		while x < 1.0:
			var top := 0.64 + row * 0.11 + rng.randf_range(-0.015, 0.015)
			_box(x, top, wide * 0.85, wide * 0.9, Color("e6d4ac").darkened(rng.randf_range(0.0, 0.2)))
			_shape([Vector2(x - 0.008, top), Vector2(x + wide * 0.425, top - wide * 0.55),
				Vector2(x + wide * 0.85 + 0.008, top)], Color("a9604c").darkened(rng.randf_range(0.0, 0.2)))
			_box(x + wide * 0.32, top + wide * 0.45, wide * 0.18, wide * 0.45, Color("5a4330"))
			x += wide + rng.randf_range(0.0, 0.03)

## Paints a person.
func _person() -> void:
	var who := subject as Person
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([who.name, who.born])
	var cloth := Color.from_hsv(rng.randf(), 0.45, 0.6)
	var hair := Color(["2b1d14", "4a3020", "6b4a2a", "15100c"][rng.randi() % 4])
	var skin := Color("d8a878").darkened(rng.randf_range(0.0, 0.18))
	_box(0, 0, 1, 1, Color("5a4a38"))
	if who.female:
		draw_circle(Vector2(0.5, 0.4) * size, size.x * 0.24, hair)
	_shape([Vector2(0.14, 1), Vector2(0.24, 0.72), Vector2(0.4, 0.62), Vector2(0.6, 0.62), Vector2(0.76, 0.72),
		Vector2(0.86, 1)], cloth)
	_box(0.43, 0.52, 0.14, 0.12, skin)
	draw_circle(Vector2(0.5, 0.39) * size, size.x * 0.19, skin)
	_shape([Vector2(0.31, 0.37), Vector2(0.36, 0.23), Vector2(0.5, 0.18), Vector2(0.64, 0.23), Vector2(0.69, 0.37),
		Vector2(0.5, 0.29)], hair)
	for x: float in [0.43, 0.57]:
		draw_circle(Vector2(x, 0.39) * size, size.x * 0.018, UiTheme.INK)

## Paints a family crest.
func _crest() -> void:
	var house := subject as Family
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(house.name)
	var field := Color.from_hsv(rng.randf(), 0.65, 0.55)
	_box(0, 0, 1, 1, Color("2a2117"))
	var centre := size * Vector2(0.5, 0.48)
	draw_circle(centre, size.x * 0.42, UiTheme.GOLD)
	draw_circle(centre, size.x * 0.36, field)
	draw_arc(centre, size.x * 0.28, 0.0, TAU, 40, UiTheme.GOLD, 2.0)
	var font := UiTheme.font()
	var letter := house.name.left(1)
	var font_size := int(size.x * 0.34)
	var across := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, centre + Vector2(-across / 2.0, font_size * 0.34), letter,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiTheme.PARCHMENT)

## A stand-in scene for a window: a sky, a hall or a field, and a few marks
## that say what kind of thing is happening.
func _event() -> void:
	if str(subject) == "aegean":
		_aegean()
		return
	var what := str(subject)
	if what in ["battle", "field", "raid", "sack", "siege", "sea"]:
		_fighting(what)
		return
	var floor_y := size.y * 0.68
	draw_rect(Rect2(Vector2.ZERO, size), Color("8fbfe6") if what == "war" else Color("5a4a38"))
	draw_rect(Rect2(0, floor_y, size.x, size.y - floor_y), Color("8a7a52") if what == "war" else Color("46392b"))
	for i in 5:
		var x := size.x * (0.14 + 0.18 * i)
		match what:
			"war":  # spears and shields
				draw_line(Vector2(x + 10, floor_y + 12), Vector2(x + 10, floor_y - 62), Color("3a2a1a"), 3.0)
				draw_circle(Vector2(x, floor_y - 12), 15.0, Color("b06a2c"))
				draw_circle(Vector2(x, floor_y - 12), 5.0, Color("e0bd6c"))
			"marriage":  # garlands
				draw_circle(Vector2(x, size.y * 0.3 + (i % 2) * 10.0), 11.0, Color("7fa05a"))
				draw_circle(Vector2(x, size.y * 0.3 + (i % 2) * 10.0), 4.0, Color("d9788a"))
			"feast":  # jars on a long table
				draw_rect(Rect2(x - 8, floor_y - 34, 16, 26), Color("b0583a"))
				draw_rect(Rect2(x - 4, floor_y - 42, 8, 8), Color("b0583a"))
			_:  # columns
				draw_rect(Rect2(x - 7, size.y * 0.2, 14, floor_y - size.y * 0.2), Color("d8cfb8"))
				draw_rect(Rect2(x - 11, size.y * 0.16, 22, 7), Color("d8cfb8"))
	if what == "feast":
		draw_rect(Rect2(size.x * 0.08, floor_y - 8, size.x * 0.84, 8), Color("8b5a2b"))
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BRONZE, false, 3.0)
	draw_string(UiTheme.font(), Vector2(8, size.y - 8), "Placeholder picture", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))

## Pictures for battle reports: an assault, a battle in the open, a raid on
## farms, a sacked town and a siege.
func _fighting(what: String) -> void:
	_box(0, 0, 1, 1, Color("d98a5a") if what in ["raid", "sack"] else Color("8fbfe6"))
	_box(0, 0.68, 1, 0.32, Color("8a7a52"))
	match what:
		"sea":  # two ships on the water
			_box(0, 0.55, 1, 0.45, Color("2f6fb0"))
			for ship: Array in [[0.18, Color("4a78c0")], [0.6, Color("b84a3c")]]:
				var x: float = ship[0]
				_shape([Vector2(x, 0.66), Vector2(x + 0.24, 0.66), Vector2(x + 0.19, 0.8), Vector2(x + 0.05, 0.8)], Color("6b4526"))
				_box(x + 0.115, 0.22, 0.01, 0.44, Color("3a2a1a"))
				_box(x + 0.06, 0.26, 0.12, 0.3, ship[1])
		"field":  # two lines of spears, blue and red
			for i in 6:
				_soldier(0.06 + i * 0.062, Color("4a78c0"), 0.12)
				_soldier(0.63 + i * 0.062, Color("b84a3c"), -0.12)
		"battle":  # spearmen against a wall
			_wall(0.6, 0.4)
			for i in 6:
				_soldier(0.08 + i * 0.075, Color("4a78c0"), 0.14)
		"siege":  # tents before the walls
			_wall(0.6, 0.4)
			for i in 3:
				var x := 0.08 + i * 0.15
				_shape([Vector2(x, 0.78), Vector2(x + 0.06, 0.55), Vector2(x + 0.12, 0.78)], Color("d8c8a0"))
				_box(x + 0.045, 0.69, 0.03, 0.09, Color("4a3826"))
		"raid":  # a farm alight, its crop in rows
			for i in 9:
				_box(0.02 + i * 0.11, 0.76, 0.05, 0.2, Color("c9a94a"))
			_house(0.2, 0.52)
			_house(0.62, 0.5)
			flame(self, Vector2(0.27, 0.46) * size, size.y * 0.16)
			flame(self, Vector2(0.69, 0.44) * size, size.y * 0.2)
		"sack":  # a town alight
			for i in 6:
				_house(0.04 + i * 0.16, 0.5 + (i % 2) * 0.08)
			for i in 4:
				flame(self, Vector2(0.11 + i * 0.25, 0.46 + (i % 2) * 0.05) * size, size.y * (0.14 + (i % 3) * 0.04))
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BRONZE, false, 3.0)

## A spearman with a round shield; "lean" tips the spear towards the enemy.
func _soldier(x: float, colour: Color, lean: float) -> void:
	draw_line(Vector2(x, 0.86) * size, Vector2(x + lean * 0.5, 0.36) * size, Color("3a2a1a"), 3.0)
	_box(x - 0.015, 0.58, 0.03, 0.24, colour.darkened(0.3))
	draw_circle(Vector2(x, 0.54) * size, size.y * 0.05, Color("c8963c"))
	draw_circle(Vector2(x, 0.68) * size, size.y * 0.09, colour)

## A stretch of town wall with battlements and a gate.
func _wall(x: float, w: float) -> void:
	_box(x, 0.42, w, 0.38, Color("b9b2a3"))
	for i in 6:
		_box(x + i * w / 6.0, 0.34, w / 12.0, 0.09, Color("b9b2a3"))
	_box(x + w * 0.4, 0.6, w * 0.2, 0.2, Color("4a3826"))

## A small house with a tiled roof.
func _house(x: float, y: float) -> void:
	_box(x, y, 0.13, 0.24, Color("e6d4ac"))
	_shape([Vector2(x - 0.015, y), Vector2(x + 0.065, y - 0.11), Vector2(x + 0.145, y)], Color("8a4838"))
	_box(x + 0.05, y + 0.12, 0.03, 0.12, Color("4a3826"))

## A tongue of flame standing on "at", "tall" pixels high. Also marks looted
## places on the map.
static func flame(canvas: CanvasItem, at: Vector2, tall: float) -> void:
	for layer: Array in [[1.0, Color("d2481e")], [0.55, Color("ffc43a")]]:
		var h: float = tall * layer[0]
		var shape := PackedVector2Array()
		for p: Vector2 in [Vector2(0, -1), Vector2(0.22, -0.6), Vector2(0.4, -0.72), Vector2(0.42, -0.25),
				Vector2(0.22, 0), Vector2(-0.22, 0), Vector2(-0.42, -0.3), Vector2(-0.18, -0.55)]:
			shape.append(at + p * h)
		canvas.draw_colored_polygon(shape, layer[1])
