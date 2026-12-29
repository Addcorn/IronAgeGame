class_name StartChooser
extends CanvasLayer
## Shown when a new game begins: choose a home city, then one of its families.

## Emitted when a family is chosen.
signal chosen(families: Array[Family], index: int)
## Emitted to return to the start screen.
signal back_to_menu

## The running game.
var _game: TerrainGame
## Cities that can be chosen.
var _cities: Array[Settlement] = []
## Scrolls the city list.
var _scroll := ScrollContainer.new()
## The city picked.
var _selected: Settlement
var _buttons := {}             ## city -> its button in the list
## Holds both pages.
var _root := Control.new()
## The city choice page.
var _city_page := HBoxContainer.new()
## The family choice page.
var _family_page := VBoxContainer.new()
## About the picked city.
var _details := Label.new()
## Button that settles in the picked city.
var _settle := Button.new()
var _marks := Control.new()    ## city markers over the map
## Heading of the family page.
var _family_title := Label.new()
## The family cards.
var _cards := HFlowContainer.new()

## Builds both pages.
func setup(game: TerrainGame) -> void:
	_game = game
	layer = 4
	_cities = eligible(game.settlements)
	_root.theme = UiTheme.theme()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = UiTheme.BACKDROP
	_root.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_make_city_page()
	_make_family_page()
	select(_cities[0])

## Towns and cities; villages too in a world that has hardly any.
static func eligible(places: Array[Settlement]) -> Array[Settlement]:
	var found: Array[Settlement] = []
	var smallest := Config.START_CITY_TYPE
	while found.size() < 3 and smallest >= 0:
		found = places.filter(func(s: Settlement) -> bool: return s.type >= smallest)
		smallest -= 1
	found.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	return found

## A word after a city's name if it lies on the sea.
static func _shore(s: Settlement) -> String:
	return ", harbour" if s.harbour else (", coast" if s.coastal else "")

## Builds the city page.
func _make_city_page() -> void:
	_city_page.add_theme_constant_override("separation", 14)
	_root.add_child(_city_page)
	_city_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)

	var side := PanelContainer.new()
	side.custom_minimum_size.x = 400.0
	_city_page.add_child(side)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	side.add_child(column)
	var title := Label.new()
	title.text = "Choose your home city"
	UiTheme.heading(title, 26)
	column.add_child(title)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	var group := ButtonGroup.new()
	for s in _cities:
		var button := Button.new()
		button.text = "%s  -  %s, %s%s" % [s.title, s.type_name(), Settlement.commas(s.population), _shore(s)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(select.bind(s))
		list.add_child(button)
		_buttons[s] = button
	column.add_child(HSeparator.new())
	column.add_child(_details)
	_settle.pressed.connect(func() -> void: show_families(_selected))
	column.add_child(_settle)
	var menu := Button.new()
	menu.text = "Back to main menu"
	menu.pressed.connect(back_to_menu.emit)
	column.add_child(menu)

	var map := TextureRect.new()
	map.texture = _game.renderer.overview_texture
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_city_page.add_child(map)
	map.add_child(_marks)
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	_marks.gui_input.connect(_on_map_input)

## Where a settlement falls on the map picture.
func _on_map(s: Settlement) -> Vector2:
	var side := minf(_marks.size.x, _marks.size.y)
	var corner := (_marks.size - Vector2(side, side)) / 2.0
	return corner + Vector2(s.pos) / Vector2(Config.MAP_SIZE) * side

## Draws the cities on the map.
func _draw_marks() -> void:
	var font := UiTheme.font()
	for s in _cities:
		var at := _on_map(s)
		var picked := s == _selected
		if picked:
			_marks.draw_circle(at, 13.0, UiTheme.GOLD)
		_marks.draw_circle(at, 3.0 + s.type, UiTheme.INK)
		_marks.draw_circle(at, 2.0 + s.type, Color(Config.SETTLEMENT_TYPES[s.type][6]))
		if picked or s.type >= 4:  # naming them all would be a muddle
			var where := at + Vector2(15, 5)
			var size := 18 if picked else 13
			_marks.draw_string_outline(font, where, s.title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, UiTheme.INK)
			_marks.draw_string(font, where, s.title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiTheme.PARCHMENT)

## Picks the city clicked on the map.
func _on_map_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var nearest: Settlement = null
	for s in _cities:
		if nearest == null or _on_map(s).distance_to(event.position) < _on_map(nearest).distance_to(event.position):
			nearest = s
	if _on_map(nearest).distance_to(event.position) < 24.0:
		select(nearest)

## Picks a city, in the list and on the map.
func select(s: Settlement) -> void:
	_selected = s
	# Setting a button this way skips its group, so release the others by hand.
	for city: Settlement in _buttons:
		_buttons[city].set_pressed_no_signal(city == s)
	if _scroll.is_inside_tree():
		_scroll.ensure_control_visible.call_deferred(_buttons[s])
	var faith := Religion.path_of(s.religion)
	var zone := "Its own zone"
	if s.overlord != null:
		zone = "In the zone of " + s.overlord.title
	_details.text = "%s\n%s of %s people\n%s culture, worships %s\nFarmland: %s hectares\n%s" % [
		s.title, s.type_name(), Settlement.commas(s.population), "%s, %s" % [Races.named(s.race).plural, s.main_culture()], faith[2],
		Settlement.commas(s.farmland_hectares), zone]
	_details.text += "\n" + ("Has a harbour: it can build ships." if s.harbour else
		("On the coast, with no harbour yet." if s.coastal else "Inland: no ships."))
	_settle.text = "Settle in " + s.title
	_marks.queue_redraw()

## Builds the family page.
func _make_family_page() -> void:
	_family_page.add_theme_constant_override("separation", 14)
	_family_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(_family_page)
	_family_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	_family_page.visible = false
	UiTheme.heading(_family_title, 30)
	_family_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_family_page.add_child(_family_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_family_page.add_child(scroll)
	_cards.alignment = FlowContainer.ALIGNMENT_CENTER
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_cards)
	var back := Button.new()
	back.text = "Choose a different city"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		_family_page.visible = false
		_city_page.visible = true)
	_family_page.add_child(back)

## Offers the notable families of a city.
func show_families(city: Settlement) -> void:
	var families := FamilyGenerator.generate(city, _game.settlements.find(city), _game.world_seed)
	_family_title.text = "Choose your family in " + city.title
	for card in _cards.get_children():
		card.queue_free()
	for i in families.size():
		_cards.add_child(_card(families, i))
	_city_page.visible = false
	_family_page.visible = true

## Makes one family's card.
func _card(families: Array[Family], index: int) -> PanelContainer:
	var family := families[index]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(344, 430)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var title := Label.new()
	title.text = family.title()
	UiTheme.heading(title, 24)
	column.add_child(title)
	var standing := Label.new()
	standing.text = family.standing
	standing.add_theme_color_override("font_color", UiTheme.FADED)
	column.add_child(standing)
	column.add_child(HSeparator.new())
	var people := Label.new()
	people.text = describe(family, _game.clock.week)
	people.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(people)
	var pick := Button.new()
	pick.text = "Lead this family"
	pick.pressed.connect(func() -> void: chosen.emit(families, index))
	column.add_child(pick)
	return card

## The members of a household, one to a line.
static func describe(family: Family, week: int) -> String:
	var lines := PackedStringArray([
		"Head of the house", "    %s, %d" % [family.head.name, family.head.age(week)], "",
		"Lady of the house", "    %s, %d" % [family.partner.name, family.partner.age(week)], ""])
	if family.children.is_empty():
		lines.append("No children")
	else:
		lines.append("Children")
		for child in family.children:
			var age := child.age(week)
			lines.append("    %s, %s (%s)" % [child.name, "infant" if age < 1 else str(age),
				"daughter" if child.female else "son"])
	return "\n".join(lines)
