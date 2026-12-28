class_name Screens
extends PanelContainer
# The full-page views opened from the top bar. They are deliberately simple:
# each one is a few headed blocks of text, ready to be built out.

enum { FAMILY, CITY, HOLDINGS, FINANCES, DIPLOMACY }

signal changed(screen: int)  # -1 when closed
signal show_on_map(settlement: Settlement)
signal subject_pressed(subject: Variant)  # a house or person was clicked

var current := -1
var _game: TerrainGame
var _title := Label.new()
var _sections := HFlowContainer.new()
var _locate := Button.new()

func setup(game: TerrainGame) -> void:
	_game = game
	var back := UiTheme.box(UiTheme.WOOD, UiTheme.BRONZE, 2, 6.0, 6)
	back.bg_color.a = 1.0  # a full page: nothing shows through
	back.set_content_margin_all(16.0)
	add_theme_stylebox_override("panel", back)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var top := HBoxContainer.new()
	UiTheme.heading(_title, 28)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_locate.focus_mode = Control.FOCUS_NONE
	_locate.pressed.connect(func() -> void:
		var home := _game.family.home
		close()
		show_on_map.emit(home))
	top.add_child(_locate)
	var shut := Button.new()
	shut.text = "Close"
	shut.focus_mode = Control.FOCUS_NONE
	shut.pressed.connect(close)
	top.add_child(shut)
	column.add_child(top)
	column.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override("h_separation", 14)
	_sections.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_sections)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 10.0
	offset_right = -10.0
	offset_top = TopBar.HEIGHT + 10.0
	offset_bottom = -66.0  # leaves the date and speed buttons usable
	hide()

# Opens a screen, or closes it if it is already open.
func toggle(screen: int) -> void:
	if screen == current:
		close()
		return
	if _game.family == null:
		return
	current = screen
	refresh()
	show()
	changed.emit(current)

func close() -> void:
	current = -1
	hide()
	changed.emit(current)

func refresh() -> void:
	if current < 0:
		return
	for old in _sections.get_children():
		_sections.remove_child(old)
		old.queue_free()
	var home := _game.family.home
	_locate.text = "Show %s on the map" % home.title
	_locate.visible = current == CITY
	match current:
		FAMILY: _family(_game.family)
		CITY: _city(home)
		HOLDINGS: _holdings()
		FINANCES: _finances()
		DIPLOMACY: _diplomacy(home)

func _section(heading: String, lines: Array) -> void:
	var box := PanelContainer.new()
	box.custom_minimum_size.x = 340.0
	var column := VBoxContainer.new()
	box.add_child(column)
	var title := Label.new()
	title.text = heading
	UiTheme.heading(title, 19)
	column.add_child(title)
	column.add_child(HSeparator.new())
	for line: Variant in lines:
		if line is Array:  # [text, subject]: a link to its page
			column.add_child(DetailPage.link(line[0], subject_pressed.emit.bind(line[1])))
		else:
			var body := Label.new()
			body.text = line
			column.add_child(body)
	_sections.add_child(box)

func _family(family: Family) -> void:
	var week := _game.clock.week
	_title.text = "%s of %s" % [family.title(), family.home.title]
	_section("Heads of the house", [[family.title(), family], family.standing, "",
		["%s, %d" % [family.head.name, family.head.age(week)], [family.head, family]],
		["%s, %d" % [family.wife.name, family.wife.age(week)], [family.wife, family]]])
	var children := []
	for child in family.children:
		var age := child.age(week)
		children.append(["%s, %s (%s)" % [child.name, "infant" if age < 1 else str(age),
			"daughter" if child.female else "son"], [child, family]])
	_section("Children", children if not children.is_empty() else ["No children"])
	var others := []
	for other in _game.families:
		if other != family:
			others.append(["%s: %s" % [other.title(), other.standing.to_lower()], other])
	_section("Other notable houses", others)

func _city(city: Settlement) -> void:
	_title.text = city.title
	var faith := Religion.path_of(city.religion)
	_section("Overview", [city.type_name(), city.status_text(),
		"Population: " + Settlement.commas(city.population),
		"Satisfaction: %d%%" % roundi(city.satisfaction()),
		"Worships " + faith[2]])
	var classes := []
	for c in Pop.SocialClass.values():
		var number := city.class_total(c)
		if number > 0:
			classes.append("%s: %s (%d%% satisfied)" % [Pop.CLASS_NAMES[c],
				Settlement.commas(number), roundi(city.satisfaction(c))])
	_section("Classes", classes)
	var totals := city.breakdown("culture")
	var cultures := []
	for culture: String in totals:
		cultures.append("%s: %s" % [culture, Settlement.commas(totals[culture])])
	_section("Cultures", cultures)
	_section("Stores and land", [
		"Food: %s tonnes" % Settlement.commas(roundi(city.food)),
		"Construction materials: %s cartloads" % Settlement.commas(city.construction_materials),
		"Luxury goods: %s crates" % Settlement.commas(city.luxury_goods),
		"Farmland: %s hectares" % Settlement.commas(city.farmland_hectares),
		"Field fertility: %.2f (%s)" % [city.fertility, Fertility.describe(city.fertility)]])
	var found := _game.world.deposits.nearby(city.pos / Config.DETAIL)
	var materials := []
	for what in range(Deposits.KINDS.size() - 1, 0, -1):
		if found.has(what):
			materials.append("%s: %s, %s hectares" % [Deposits.KINDS[what][0],
				Deposits.RICHNESS[found[what][1]], Settlement.commas(found[what][0])])
	_section("Raw materials within %d km" % (Deposits.REACH / 10), materials)

func _holdings() -> void:
	_title.text = "Holdings"
	_section("Your property", ["Your house owns nothing yet.",
		"Estates, workshops, ships and herds", "will be listed here."])

func _finances() -> void:
	_title.text = "Finances"
	_section("Treasury", ["There is no money in the game yet.",
		"Your house's income and spending", "will be shown here."])

func _diplomacy(city: Settlement) -> void:
	_title.text = "Diplomacy"
	_section("Your house", ["No dealings with anyone yet."])
	var centre := city.overlord if city.overlord != null else city
	var standing := []
	if centre != city:
		standing.append("%s lies in the zone of %s." % [city.title, centre.title])
	if centre.suzerain != null:
		standing.append("%s is a vassal of %s." % [centre.title, centre.suzerain.title])
		standing.append("Loyalty: %d%% (%s)" % [roundi(centre.loyalty), Diplomacy.mood(centre.loyalty)])
	else:
		standing.append("%s answers to no one." % centre.title)
	_section("Your city's standing", standing)
	var vassals := []
	for vassal in _game.diplomacy.vassals_of(centre):
		vassals.append("%s, loyalty %d%%" % [vassal.title, roundi(vassal.loyalty)])
	_section("Vassals of " + centre.title, vassals if not vassals.is_empty() else ["None"])
