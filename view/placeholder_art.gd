class_name PlaceholderArt
extends Control
# Stand-in pictures for cities, people and family crests, painted in code.
# To replace one later, draw something else in _draw() from "subject": a city
# picture already gets its Settlement, so it can show what the place holds.

enum Kind { CITY, PERSON, CREST }

var kind := Kind.CITY
var subject: Variant  # Settlement, Person or Family
var age := 30         # for a person, to pick the right portrait

static func make(p_kind: Kind, p_subject: Variant) -> PlaceholderArt:
	var art := PlaceholderArt.new()
	art.kind = p_kind
	art.subject = p_subject
	art.custom_minimum_size = Vector2(420, 280) if p_kind == Kind.CITY else Vector2(260, 300)
	art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.clip_contents = true
	return art

func _draw() -> void:
	match kind:
		Kind.CITY: _city()
		Kind.PERSON:
			var who := subject as Person
			var face := Races.named(who.race).portrait(who.female, age, absi(hash([who.name, who.born])))
			if face != null:  # from the race's portrait sheet
				draw_rect(Rect2(Vector2.ZERO, size), Color("5a4a38"))
				draw_texture_rect(face, Rect2(Vector2(0, size.y - size.x), Vector2(size.x, size.x)), false)
			else:
				_person()
		Kind.CREST: _crest()
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BRONZE, false, 3.0)
	draw_string(UiTheme.font(), Vector2(8, size.y - 8), "Placeholder picture",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.75))

# Points given as fractions of the picture.
func _shape(points: Array, colour: Color) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(p * size)
	draw_colored_polygon(out, colour)

func _box(x: float, y: float, w: float, h: float, colour: Color) -> void:
	draw_rect(Rect2(Vector2(x, y) * size, Vector2(w, h) * size), colour)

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
