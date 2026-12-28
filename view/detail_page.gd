class_name DetailPage
extends PanelContainer
# A full page about one city, house or person, with its picture. Names on it
# lead to further pages, and Back returns the way you came.

var _game: TerrainGame
var _title := Label.new()
var _back := Button.new()
var _locate := Button.new()
var _picture := VBoxContainer.new()
var _sections := HFlowContainer.new()
var _scroll := ScrollContainer.new()
var _trail: Array = []  # what has been opened: Settlement, Family or [Person, Family]

func setup(game: TerrainGame) -> void:
	_game = game
	var back := UiTheme.box(UiTheme.WOOD, UiTheme.BRONZE, 2, 6.0, 6)
	back.bg_color.a = 1.0  # the map doesn't show through
	back.set_content_margin_all(16.0)
	add_theme_stylebox_override("panel", back)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var top := HBoxContainer.new()
	_back.text = "Back"
	_button(top, _back, go_back)
	UiTheme.heading(_title, 28)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_locate.text = "Show on the map"
	_button(top, _locate, _show_on_map)
	var shut := Button.new()
	shut.text = "Close"
	_button(top, shut, close)
	column.add_child(top)
	column.add_child(HSeparator.new())
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 16)
	across.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(across)
	across.add_child(_picture)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	across.add_child(_scroll)
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override("h_separation", 14)
	_sections.add_theme_constant_override("v_separation", 14)
	_scroll.add_child(_sections)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 10.0
	offset_right = -10.0
	offset_top = TopBar.HEIGHT + 10.0
	offset_bottom = -66.0  # leaves the date and speed buttons usable
	hide()

func _button(row: HBoxContainer, button: Button, action: Callable) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)

# A Settlement, a Family, or [Person, their Family].
func open(subject: Variant) -> void:
	_trail.append(subject)
	refresh()
	_scroll.scroll_vertical = 0
	show()

func go_back() -> void:
	_trail.pop_back()
	if _trail.is_empty():
		hide()
	else:
		refresh()

func close() -> void:
	_trail.clear()
	hide()

func _show_on_map() -> void:
	var subject: Variant = _trail.back()
	var place: Settlement = subject if subject is Settlement else \
		(subject.home if subject is Family else subject[1].home)
	close()
	_game.hud.screens.close()
	_game.focus_on(place)

func refresh() -> void:
	if _trail.is_empty():
		return
	for box: Container in [_picture, _sections]:
		for old in box.get_children():
			box.remove_child(old)
			old.queue_free()
	_back.visible = _trail.size() > 1
	var subject: Variant = _trail.back()
	if subject is Settlement:
		_city(subject)
	elif subject is Family:
		_house(subject)
	else:
		_person(subject[0], subject[1])

# A boxed list. Each line is plain text, or [text, subject] for a link to it.
func _section(heading: String, lines: Array) -> void:
	if lines.is_empty():
		return
	var box := PanelContainer.new()
	box.custom_minimum_size.x = 320.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	box.add_child(column)
	var title := Label.new()
	title.text = heading
	UiTheme.heading(title, 19)
	column.add_child(title)
	column.add_child(HSeparator.new())
	for line: Variant in lines:
		if line is Array:
			column.add_child(link(line[0], open.bind(line[1])))
		else:
			var body := Label.new()
			body.text = line
			column.add_child(body)
	_sections.add_child(box)

# A name that can be clicked.
static func link(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", Color("8ecbff"))
	var none := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, none)
	button.pressed.connect(action)
	return button

# The notable houses of a city: the player's own list for the home city.
func _houses(city: Settlement) -> Array[Family]:
	if _game.family != null and city == _game.family.home:
		return _game.families
	var none: Array[Family] = []
	if city.type < Config.START_CITY_TYPE:
		return none
	return FamilyGenerator.generate(city, _game.settlements.find(city), _game.world_seed)

# ---------- A city ----------

func _city(city: Settlement) -> void:
	_title.text = "%s, %s" % [city.title, city.type_name().to_lower()]
	_locate.visible = true
	_picture.add_child(PlaceholderArt.make(PlaceholderArt.Kind.CITY, city))
	var faith := Religion.path_of(city.religion)
	var overview := [city.status_text(),
		"Population: " + Settlement.commas(city.population),
		"Satisfaction: %d%%" % roundi(city.satisfaction()),
		"Main culture: " + city.main_culture(),
		"Worships %s (%s)" % [faith[2], faith[0]]]
	if city.parent != null:
		overview.append(["Parent city: " + city.parent.title, city.parent])
	if city.holder != null:
		overview.append(["Held by " + city.holder.title, city.holder])
	_section("Overview", overview)

	var houses := []
	for house: Family in _houses(city):
		houses.append(["%s, %s" % [house.title(), house.standing.to_lower()], house])
	_section("Notable houses", houses)

	var classes := []
	for c in Pop.SocialClass.values():
		var number := city.class_total(c)
		if number > 0:
			classes.append("%s: %s (%d%% satisfied)" % [Pop.CLASS_NAMES[c],
				Settlement.commas(number), roundi(city.satisfaction(c))])
	_section("Classes", classes)
	for group: Array in [["Cultures", "culture"], ["Races", "race"], ["Faiths", "religion"]]:
		var totals := city.breakdown(group[1])
		var names := totals.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
		_section(group[0], names.map(func(n: String) -> String:
			return "%s: %s" % [n, Settlement.commas(totals[n])]))

	var stores := ["Food: %s tonnes (%d weeks)" % [Settlement.commas(roundi(city.food)),
			roundi(city.food / maxf(city.food_need(), 0.000001))],
		"Made last week: %.1f t" % city.produced,
		"%s last week: %.1f t" % ["Received" if city.traded >= 0.0 else "Sent away", absf(city.traded)],
		"Construction materials: %s cartloads" % Settlement.commas(city.construction_materials),
		"Luxury goods: %s crates" % Settlement.commas(city.luxury_goods)]
	if city.hunger > 0.01:
		stores.append("The people are going hungry")
	_section("Stores", stores)
	var land := ["Farmland: %s hectares" % Settlement.commas(city.farmland_hectares),
		"Fertility: %.2f (%s)" % [city.fertility, Fertility.describe(city.fertility)]]
	for kind: String in city.farm_animals:
		land.append("%s: %s" % [kind, Settlement.commas(city.farm_animals[kind])])
	_section("Land and herds", land)
	var needs := city.weekly_needs()
	_section("Needed each week", needs.keys().map(func(item: String) -> String:
		return "%s: %s %s" % [item, Settlement.commas(needs[item]), Config.WEEKLY_NEEDS[item][1]]))

	var found := _game.world.deposits.nearby(city.pos / Config.DETAIL)
	var materials := []
	for what in range(Deposits.KINDS.size() - 1, 0, -1):
		if found.has(what):
			materials.append("%s: %s" % [Deposits.KINDS[what][0], Deposits.RICHNESS[found[what][1]]])
	_section("Raw materials within %d km" % (Deposits.REACH / 10),
		materials if not materials.is_empty() else ["Nothing of note"])

	var centre := city.overlord if city.overlord != null else city
	var ties := []
	if centre != city:
		ties.append(["In the zone of " + centre.title, centre])
	if centre.suzerain != null:
		ties.append(["%s is a vassal of %s" % [centre.title, centre.suzerain.title], centre.suzerain])
		ties.append("Loyalty: %d%% (%s)" % [roundi(centre.loyalty), Diplomacy.mood(centre.loyalty)])
	for vassal in _game.diplomacy.vassals_of(city):
		ties.append(["Vassal: %s, loyalty %d%%" % [vassal.title, roundi(vassal.loyalty)], vassal])
	var members := _game.settlements.filter(func(s: Settlement) -> bool: return s.overlord == city)
	members.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	for member: Settlement in members.slice(0, 12):
		ties.append(["%s, %s" % [member.title, member.type_name().to_lower()], member])
	if members.size() > 12:
		ties.append("and %d more places in its zone" % (members.size() - 12))
	_section("Ties", ties if not ties.is_empty() else ["Answers to no one"])
	var trade := []
	for partner: Array in _game.network.partners_of(centre):
		trade.append(["%s by %s, %d km" % [partner[0].title, partner[1], roundi(partner[2])], partner[0]])
	_section("Trades with", trade if not trade.is_empty() else ["No one beyond its own zone"])

# ---------- A house ----------

func _house(house: Family) -> void:
	_title.text = "%s of %s" % [house.title(), house.home.title]
	_locate.visible = true
	_picture.add_child(PlaceholderArt.make(PlaceholderArt.Kind.CREST, house))
	var about := [house.standing, "Culture: " + house.culture, ["Home: " + house.home.title, house.home]]
	if _game.family != null and house == _game.family:
		about.append("This is your house")
	_section("The house", about)
	var week := _game.clock.week
	_section("Members", house.members().map(func(p: Person) -> Array:
		return ["%s, %s, %s" % [p.name, _role(p, house).to_lower(), _age(p, week)], [p, house]]))
	var others := []
	for other: Family in _houses(house.home):
		if other.name != house.name:
			others.append([other.title(), other])
	_section("Other houses of " + house.home.title, others)

# ---------- A person ----------

func _person(person: Person, house: Family) -> void:
	_title.text = person.name
	_locate.visible = true
	_picture.add_child(PlaceholderArt.make(PlaceholderArt.Kind.PERSON, person))
	var week := _game.clock.week
	_section("About", [_role(person, house), "Age: " + _age(person, week),
		"Born in " + _season(person.born),
		"Culture: " + house.culture,
		["House: " + house.title(), house],
		["Lives in " + house.home.title, house.home]])
	var kin := []
	var relations := []
	if person == house.head:
		relations.append(["Wife", house.wife])
	elif person == house.wife:
		relations.append(["Husband", house.head])
	else:
		relations.append(["Father", house.head])
		relations.append(["Mother", house.wife])
	for child in house.children:
		if child != person:
			var parent := person == house.head or person == house.wife
			var word := ("Daughter" if child.female else "Son") if parent \
				else ("Sister" if child.female else "Brother")
			relations.append([word, child])
	for pair: Array in relations:
		kin.append(["%s: %s, %s" % [pair[0], pair[1].name, _age(pair[1], week)], [pair[1], house]])
	_section("Close family", kin)

func _role(person: Person, house: Family) -> String:
	if person == house.head:
		return "Head of the house"
	if person == house.wife:
		return "Lady of the house"
	return "Daughter of the house" if person.female else "Son of the house"

static func _age(person: Person, week: int) -> String:
	var years := person.age(week)
	return "infant" if years < 1 else str(years)

# The year starts in spring (see game_clock.gd).
static func _season(week: int) -> String:
	return ["spring", "summer", "autumn", "winter"][posmod(week, 52) / 13]
