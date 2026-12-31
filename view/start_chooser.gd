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
## About the picked city, in headed sections.
var _details := VBoxContainer.new()
## Scrolls those sections.
var _about := ScrollContainer.new()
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
	_settle.pressed.connect(func() -> void: show_families(_selected))
	column.add_child(_settle)
	var menu := Button.new()
	menu.text = "Back to main menu"
	menu.pressed.connect(back_to_menu.emit)
	column.add_child(menu)

	var sheet := PanelContainer.new()
	sheet.custom_minimum_size.x = 390.0
	_city_page.add_child(sheet)
	_about.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(_about)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 3)
	_about.add_child(_details)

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
	var fit := Hud.map_rect(_marks.size)
	return fit.position + Vector2(s.pos) / Vector2(Config.MAP_SIZE) * fit.size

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
	for old in _details.get_children():
		_details.remove_child(old)
		old.queue_free()
	var town := Label.new()
	town.text = s.title
	UiTheme.heading(town, 24)
	_details.add_child(town)
	for section: Array in report(_game, s):
		var head := Label.new()
		head.text = section[0]
		UiTheme.heading(head, 17)
		_details.add_child(HSeparator.new())
		_details.add_child(head)
		var body := Label.new()
		body.text = "\n".join(PackedStringArray(section[1]))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 14)
		_details.add_child(body)
	_about.scroll_vertical = 0
	_settle.text = "Settle in " + s.title
	_marks.queue_redraw()

## Everything worth knowing before settling somewhere, as [heading, lines].
static func report(game: TerrainGame, s: Settlement) -> Array:
	var index := game.settlements.find(s)
	var centre := s.overlord if s.overlord != null else s
	var found := game.world.deposits.nearby(s.pos / Config.DETAIL)
	var materials := PackedStringArray()
	for what in range(Deposits.KINDS.size() - 1, 0, -1):
		if found.has(what):
			materials.append("%s (%s)" % [Deposits.KINDS[what][0], Deposits.RICHNESS[found[what][1]]])
	var partners := []
	for partner: Array in game.network.partners_of(centre):
		partners.append(partner[0])
	var muster := Military.muster(s, game.settlements, game.world.deposits, partners)
	var weeks := roundi(s.food / maxf(s.food_need(), 0.000001))
	var places := game.settlements.filter(func(o: Settlement) -> bool: return not o.gone and o.overlord == s).size()
	var vassals := game.settlements.filter(func(o: Settlement) -> bool: return not o.gone and o.suzerain == s).size()

	# What stands out, for good and ill.
	var good := PackedStringArray()
	var bad := PackedStringArray()
	if s.fertility >= 1.0:
		good.append("rich farmland")
	elif s.fertility < 0.7:
		bad.append("poor soil")
	if s.harbour:
		good.append("a harbour")
	elif not s.coastal:
		bad.append("no way to the sea")
	if places >= 10:
		good.append("a wide zone of its own")
	if s.overlord != null:
		bad.append("in another city's zone")
	if not found.is_empty() and materials.size() >= 4:
		good.append("many raw materials")
	elif materials.size() <= 1:
		bad.append("few raw materials")
	if weeks < 40:
		bad.append("thin food stores")
	if s.satisfaction() < 45.0:
		bad.append("unhappy people")
	var glance := [s.type_name() + _shore(s), s.status_text(),
		"Population: " + Settlement.commas(s.population), "Satisfaction: %d%%" % roundi(s.satisfaction())]
	if not good.is_empty():
		glance.append("In its favour: " + ", ".join(good) + ".")
	if not bad.is_empty():
		glance.append("Against it: " + ", ".join(bad) + ".")
	var out := [["At a glance", glance]]
	if Scenario.active():
		var account := Histories.city(s.title)
		if not account.is_empty():
			out.push_front(["History", account])

	var rule := []
	if not s.government.is_empty():
		var ruler := Person.from_data(s.government.rulers[0])
		rule.append(s.government.form)
		rule.append("%s %s of the %s" % [Government.title_of(s, ruler), ruler.name,
			ruler.parents[0] if not ruler.parents.is_empty() else "city"])
		if not s.government.senate.is_empty():
			rule.append("With a %s of %d seats" % [s.government.senate.name, s.government.senate.seats])
	rule.append("In the zone of " + s.overlord.title if s.overlord != null
		else "Its zone holds %d other places" % places)
	if s.suzerain != null:
		rule.append("A vassal of " + s.suzerain.title)
	if vassals > 0:
		rule.append("Vassal cities and towns: %d" % vassals)
	out.append(["Rule", rule])

	var people := []
	var classes := PackedStringArray()
	for c: int in Pop.SocialClass.values():
		if s.class_total(c) > 0:
			classes.append("%s %s" % [Pop.CLASS_NAMES[c], Settlement.commas(s.class_total(c))])
	people.append("Classes: " + ", ".join(classes))
	for group: Array in [["Races", "race"], ["Cultures", "culture"], ["Faiths", "religion"]]:
		var totals := s.breakdown(group[1])
		var names := totals.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
		var parts := PackedStringArray()
		for n: String in names.slice(0, 3):
			parts.append("%s %d%%" % [n, roundi(totals[n] * 100.0 / maxi(s.population, 1))])
		people.append("%s: %s" % [group[0], ", ".join(parts)])
	out.append(["People", people])

	var land := ["Farmland: %s hectares" % Settlement.commas(s.farmland_hectares),
		"Fertility: %.2f (%s)" % [s.fertility, Fertility.describe(s.fertility)],
		"Food in store: %d weeks" % weeks]
	var herds := PackedStringArray()
	for kind: String in s.farm_animals:
		herds.append("%s %s" % [Settlement.commas(s.farm_animals[kind]), kind.to_lower()])
	if not herds.is_empty():
		land.append("Herds: " + ", ".join(herds))
	land.append("Within %d km: %s" % [Deposits.REACH / 10,
		", ".join(materials) if not materials.is_empty() else "nothing of note"])
	out.append(["Land and resources", land])

	out.append(["War", ["Men who can be called up: " + Settlement.commas(muster.fighting),
		"Readiness: %d%%" % roundi(muster.overall * 100.0),
		"Walled" if not s.walled.is_empty() else "No walls"]])

	var others: Array = game.towns().filter(func(o: Settlement) -> bool: return o != s and o.type >= 4)
	others.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(s.pos) < b.pos.distance_squared_to(s.pos))
	var near := others.slice(0, 3).map(func(o: Settlement) -> String:
		return "%s: %d km, %s people%s" % [o.title, roundi(Household._km(Vector2(o.pos), Vector2(s.pos))),
			Settlement.commas(o.population), "" if o.island == s.island else ", over the sea"])
	if not near.is_empty():
		out.append(["Nearest large towns and cities", near])

	if s.type >= Config.START_CITY_TYPE:
		out.append(["Houses you could lead", FamilyGenerator.generate(s, index, game.world_seed).map(
			func(f: Family) -> String: return "%s: %s" % [f.title(), f.standing.to_lower()])])
	return out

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
	var account := Histories.house(family.name.trim_suffix(" †")) if Scenario.active() else ""
	if account != "":
		var story := Label.new()
		story.text = account
		story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		story.custom_minimum_size.x = 320.0
		story.add_theme_font_size_override("font_size", 14)
		column.add_child(story)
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
