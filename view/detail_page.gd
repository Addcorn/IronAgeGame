class_name DetailPage
extends PanelContainer
## A full page about one city, house or person, with its picture. Names on it
## lead to further pages, and Back returns the way you came.

## Most opinions listed on a page, each way.
const OPINIONS_SHOWN := 12

## The running game.
var _game: TerrainGame
## Page heading.
var _title := Label.new()
## Returns to the previous page.
var _back := Button.new()
## Jumps to the subject on the map.
var _locate := Button.new()
var _tabs := HBoxContainer.new()  ## the views of a city's page
## Which tab is open.
var _tab := 0
## Holds the picture on the left.
var _picture := VBoxContainer.new()
## The boxes of information.
var _sections := HFlowContainer.new()
## Scrolls the boxes.
var _scroll := ScrollContainer.new()
var _trail: Array = []  ## what has been opened: Settlement, Family, Race or [Person, Family]

## Builds the page.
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
	for tab in ["City", "Military", "Stores", "Industry", "Religion", "Politics"]:
		var choose := Button.new()
		choose.text = tab
		choose.toggle_mode = true
		var number := _tabs.get_child_count()
		_button(_tabs, choose, func() -> void:
			_tab = number
			refresh())
	top.add_child(_tabs)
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

## Adds a button to the top row.
func _button(row: HBoxContainer, button: Button, action: Callable) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)

## A Settlement, a Family, a Race, or [Person, their Family].
func open(subject: Variant) -> void:
	_trail.append(subject)
	_tab = 0
	refresh()
	_scroll.scroll_vertical = 0
	show()

## Goes back one page, closing after the first.
func go_back() -> void:
	_trail.pop_back()
	if _trail.is_empty():
		hide()
	else:
		refresh()

## Closes the page.
func close() -> void:
	_trail.clear()
	hide()

## Shows what the page is about on the map.
func _show_on_map() -> void:
	var subject: Variant = _trail.back()
	if subject is Race:
		return
	var place: Settlement
	if subject is Settlement:
		place = subject
	elif subject is Family:
		place = subject.home
	elif subject is Array:
		place = subject[1].home
	else:
		place = subject.get("city")
	if place == null:
		return
	close()
	_game.hud.screens.close()
	_game.focus_on(place)

## Redraws the current page.
func refresh() -> void:
	if _trail.is_empty():
		return
	for box: Container in [_picture, _sections]:
		for old in box.get_children():
			box.remove_child(old)
			old.queue_free()
	_back.visible = _trail.size() > 1
	var subject: Variant = _trail.back()
	_tabs.visible = subject is Settlement
	for i in _tabs.get_child_count():
		(_tabs.get_child(i) as Button).set_pressed_no_signal(i == _tab)
	if subject is Settlement and _tab == 1:
		_soldiers(subject)
	elif subject is Settlement and _tab == 2:
		_stores(subject)
	elif subject is Settlement and _tab == 3:
		_industry(subject)
	elif subject is Settlement and _tab == 4:
		_religion(subject)
	elif subject is Settlement and _tab == 5:
		_politics(subject)
	elif subject is Settlement:
		_city(subject)
	elif subject is Family:
		_house(subject)
	elif subject is Race:
		_race(subject)
	elif subject is Dictionary and subject.has("culture"):
		_culture(subject.culture)
	elif subject is Dictionary and subject.has("peoples"):
		_all_peoples()
	elif subject is Dictionary and subject.has("faith"):
		_faith(subject.faith)
	elif subject is Dictionary and subject.has("temple"):
		_temple(subject.temple, subject.city)
	elif subject is Dictionary and subject.has("custom"):
		_custom(subject.custom, subject.city)
	elif subject is Dictionary and subject.has("trait"):
		_trait(subject["trait"])
	elif subject is Dictionary and subject.has("area"):
		_area(subject.area)
	elif subject is Dictionary and subject.has("region"):
		_region(subject.region)
	elif subject is Dictionary and subject.has("person"):
		_ruler(subject)
	elif subject is Dictionary and subject.has("good"):
		_good(subject.good)
	elif subject is Dictionary and subject.has("institution"):
		_institution(subject.institution, subject.city)
	elif subject is Dictionary:
		_workshop(subject.industry, subject.get("city"))
	else:
		_person(subject[0], subject[1])
	_title.text = Ours.mark(_title.text, subject)
	if not (subject is Settlement and _tab not in [0, 4]):
		_actions(subject)

## A body of a town: who it is, what it wants and whose client it is.
func _institution(id: String, city: Settlement) -> void:
	var b := Institutions.body(id)
	var ties := _game.institutions
	_title.text = "%s of %s" % [b.name, city.title]
	_locate.visible = false
	var wants: Array = []
	for issue: String in b.stance:
		wants.append("On %s: %s" % [Institutions.ISSUES[issue][0], Institutions.ISSUES[issue][1 if int(b.stance[issue]) > 0 else 2]])
	var chief := ties.leader(city, id)
	_section(Scenario.made_up("About"), [b.about, "About %s strong" % Settlement.commas(Institutions.members(city, b)),
		"%s: %s, %s" % [b.leader, chief.name, ", ".join(PackedStringArray(chief.traits)).to_lower()],
		"Found in: " + TownLayout.DISTRICTS[b.district][0]])
	_section("What they want", wants)
	_section("What a patron gets", [Institutions.GIVES[b.gives]])
	if _game.family == null or city != _game.family.home:
		return
	var houses: Array = []
	for i in _game.families.size():
		var house: Family = _game.families[i]
		houses.append(["%s%s" % [house.title(), " (patron)" if ties.patron(id) == i else ""], house])
		houses.append("    regard %d" % roundi(float(ties.regards(id)[i])))
	_section("The houses", houses)
	_section("Your ties", ["They owe you %d." % int(ties.obligations.get(id, 0))])

## What your house can do about the page's subject, as buttons.
func _actions(subject: Variant) -> void:
	var box := Actions.box(_game, subject, refresh)
	if box != null:
		_sections.add_child(box)
		_sections.move_child(box, 0)  # first, where it is easy to find

## A boxed list. Each line is plain text, or [text, subject] for a link to it.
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
			column.add_child(PlaceholderArt.beside(link(line[0], line[1], open, _game.hud.quick_view), line[1], _game))
		else:
			var body := Label.new()
			body.text = line
			if str(line).length() > 48:
				body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.custom_minimum_size.x = 300.0
			column.add_child(body)
	_sections.add_child(box)

## A name that can be clicked for its full page, or Ctrl+clicked for a quick view.
static func link(text: String, subject: Variant, open_page: Callable, quick: Callable) -> Button:
	var button := Button.new()
	if subject != null:
		button.set_meta("subject", subject)  # for the right-click menu
	button.text = Ours.mark(text, subject)
	if subject != null:
		button.tooltip_text = "Open its page. Ctrl+click: quick view. Right-click: what you can do."
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", Color("8ecbff"))
	var none := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, none)
	button.pressed.connect(func() -> void:
		if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
			quick.call(subject)
		else:
			open_page.call(subject))
	return button

## The notable houses of a city: the player's own list for the home city.
func _houses(city: Settlement) -> Array[Family]:
	if _game.family != null and city == _game.family.home:
		return _game.families
	var none: Array[Family] = []
	if city.type < Config.START_CITY_TYPE:
		return none
	return FamilyGenerator.generate(city, _game.settlements.find(city), _game.world_seed)

# ---------- Areas and regions ----------

## An area's page: who lives there and what stands in it.
func _area(number: int) -> void:
	_game.territories.recount()
	var area: Dictionary = _game.territories.areas[number]
	_title.text = area.name
	_locate.visible = false
	_section("Area", [["Part of the " + _game.territories.regions[area.region].name, {"region": area.region}],
		"People: " + Settlement.commas(area.people), "About %d km²" % roundi(area.km2),
		"Mostly %s" % area.culture if area.culture != "" else "Empty country"])
	_section("Peoples", _shares(area.cultures, area.people))
	var towns: Array = area.towns
	var lines := towns.slice(0, 14).map(func(s: Settlement) -> Variant:
		return ["%s, %s" % [s.title, s.type_name().to_lower()], s])
	if towns.size() > 14:
		lines.append("and %d more places" % (towns.size() - 14))
	_section("Places", lines)

## A region's page: its areas and great towns.
func _region(number: int) -> void:
	_game.territories.recount()
	var region: Dictionary = _game.territories.regions[number]
	_title.text = region.name
	_locate.visible = false
	_section("Region", ["People: " + Settlement.commas(region.people), "About %d km²" % roundi(region.km2),
		"Mostly %s" % region.culture if region.culture != "" else "Empty country"])
	_section("Peoples", _shares(region.cultures, region.people))
	_section("Areas", region.areas.map(func(a: int) -> Variant:
		return [_game.territories.areas[a].name, {"area": a}]))
	var towns: Array = region.towns.filter(func(s: Settlement) -> bool: return s.type >= 3)
	_section("Towns and cities", towns.slice(0, 12).map(func(s: Settlement) -> Variant:
		return ["%s, %s" % [s.title, s.type_name().to_lower()], s]))

## Each culture's share of some people, largest first.
func _shares(totals: Dictionary, people: int) -> Array:
	var names := totals.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
	return names.map(func(n: String) -> String:
		return "%s: %d%%" % [n, roundi(totals[n] * 100.0 / maxi(people, 1))])

# ---------- A city ----------

## The overview tab of a city.
func _city(city: Settlement) -> void:
	_title.text = "%s, %s" % [city.title, city.type_name().to_lower()]
	_locate.visible = true
	_picture.add_child(PlaceholderArt.make(PlaceholderArt.Kind.CITY, city))
	var faith := Religion.path_of(city.religion)
	var overview := [city.status_text(),
		"Population: " + Settlement.commas(city.population),
		"Satisfaction: %d%%" % roundi(city.satisfaction()),
		["Rulers' culture: " + city.ruler_culture(), {"culture": city.ruler_culture()}],
		["People's culture: " + city.populace_culture(), {"culture": city.populace_culture()}],
		["Worships %s (%s)" % [faith[2], faith[0]], {"faith": city.religion}]]
	var map_of := _game.territories
	if map_of != null and map_of.area_of(city) >= 0:
		var a := map_of.area_of(city)
		var r := map_of.region_of(city)
		overview.append([map_of.areas[a].name, {"area": a}])
		overview.append([map_of.regions[r].name, {"region": r}])
	if city.deme_of != null:
		overview.append(["Deme of " + city.deme_of.title, city.deme_of])
		overview.append("Head " + ("sent by the city" if city.deme_appointed else "chosen by its own people"))
	if city.class_system != "":
		overview.append("Society: " + ClassSystems.SYSTEMS[city.class_system].name)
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
	for row: Array in ClassSystems.rows(city):
		classes.append("%s: %s (%d%% satisfied)" % [row[0], Settlement.commas(row[1]), roundi(row[2])])
	_section("Classes", classes)
	var demes := Demes.of(_game, city)
	_section("Demes", demes.map(func(d: Settlement) -> Array:
		return ["%s, %s" % [d.title, Settlement.commas(d.population)], d]))
	for group: Array in [["Cultures", "culture"], ["Races", "race"], ["Faiths", "religion"]]:
		var totals := city.breakdown(group[1])
		var names := totals.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
		_section(group[0], names.map(func(n: String) -> Variant:
			var line := "%s: %s" % [n, Settlement.commas(totals[n])]
			if group[1] == "religion":
				return [line, {"faith": n}]
			if group[1] == "culture":
				return [line, {"culture": n}]
			return [line, Races.named(n)]))
	_section("Who they are", _peoples(city))

	var stores := ["Food: %s tonnes (%d weeks)" % [Settlement.commas(roundi(city.food)),
			roundi(city.food / maxf(city.food_need(), 0.000001))],
		"Made last week: %.1f t" % city.produced,
		"%s last week: %.1f t" % ["Received" if city.traded >= 0.0 else "Sent away", absf(city.traded)],
		"Construction materials: %s cartloads" % Settlement.commas(city.construction_materials),
		"Luxury goods: %s crates" % Settlement.commas(city.luxury_goods)]
	if city.hunger > 0.01:
		stores.append("The people are going hungry")
	stores.append("Warehouses: %d (usual for its size: %d)" % [city.warehouses,
		Hardship.usual_warehouses(city.population, city.type)])
	stores.append("Food keeps for up to %d weeks" % roundi(Hardship.food_weeks(city)))
	stores.append("Granaries: %d. %s" % [city.granaries, "Has a market hall." if city.market_hall else "No market hall."])
	if city.food_coin != 0.0:
		stores.append("%s food last week: %d drachmae" % ["Sold" if city.food_coin > 0.0 else "Bought",
			absi(int(city.food_coin))])
	if city.type >= Config.TOWN_TYPE:
		stores.append("Market tolls: %s (%d%%)" % [Caravans.TOLL_NAMES[city.toll], roundi(Caravans.TOLLS[city.toll] * 100.0)])
	if Market.is_port(city):
		stores.append("Foreign ships put in here")
	if Hardship.pinch(city) > 0.0:
		var short: Array = city.lacking.keys()
		stores.append("Going short (%d%% unmet)%s" % [roundi(city.shortfall * 100.0),
			": " + ", ".join(PackedStringArray(short.slice(0, 3))).to_lower() if not short.is_empty() else ""])
	_section("Stores", stores)
	var land := ["Farmland: %s hectares" % Settlement.commas(city.farmland_hectares),
		"Fertility: %.2f (%s)" % [city.fertility, Fertility.describe(city.fertility)]]
	for kind: String in city.farm_animals:
		land.append("%s: %s" % [kind, Settlement.commas(city.farm_animals[kind])])
	_section("Land and herds", land)
	var needs := city.weekly_needs()
	_section("Needed each week", needs.keys().map(func(item: String) -> String:
		return "%s: %s %s" % [item, Settlement.commas(needs[item]), Races.unit(item)]))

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
	if centre.suzerain != null:
		ties.append("Loyalty: %d%% (%s)" % [roundi(centre.loyalty), Diplomacy.mood(centre.loyalty)])
		_game.diplomacy.war = _game.war
		for line in _game.diplomacy.standing(centre, _game.clock.week):
			ties.append(line)
	for ally in Alliances.of(_game, centre):
		ties.append(["Allied with %s" % ally.title, ally])
	for vassal in _game.diplomacy.vassals_of(city):
		ties.append(["Vassal: %s, loyalty %d%%%s" % [vassal.title, roundi(vassal.loyalty),
			", in a liberty faction" if vassal.faction else ""], vassal])
	var faction := _game.diplomacy.faction_of(city)
	if faction.size() >= 2:
		_game.diplomacy.war = _game.war
		ties.append("Their liberty faction can muster %d men; it needs %d to rise." % [
			roundi(_game.diplomacy.force_of(faction, city)), ceili(_game.diplomacy.needed_against(city, faction))])
	var members := _game.settlements.filter(func(s: Settlement) -> bool: return s.overlord == city)
	members.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	for member: Settlement in members.slice(0, 12):
		ties.append(["%s, %s" % [member.title, member.type_name().to_lower()], member])
	if members.size() > 12:
		ties.append("and %d more places in its zone" % (members.size() - 12))
	_section("Ties", ties if not ties.is_empty() else ["Answers to no one"])
	if _game.nature != null:
		var year := _game.clock.week / 52
		var lands := ["This year: %s." % Nature.WEATHER[_game.nature.weather(year, Nature.region(city))][0]]
		if _game.nature.ill(city):
			lands.append("Sickness is in the streets.")
		if _game.nature.gates_shut(city):
			lands.append("Its gates are shut to traders.")
		if not city.ruined.is_empty():
			lands.append("Empty houses stand at its edges.")
		_section("Weather and health", lands)
	var trade := []
	for partner: Array in _game.network.partners_of(centre):
		trade.append(["%s by %s, %d km" % [partner[0].title, partner[1], roundi(partner[2])], partner[0]])
	_section("Trades with", trade if not trade.is_empty() else ["No one beyond its own zone"])
	var traffic := _game.economy.market.traffic(centre)
	if not traffic.is_empty():
		_section("Carried this season", traffic.slice(0, 8))
	_opinions(city)

## The military tab of a city.
func _soldiers(city: Settlement) -> void:
	_title.text = "%s, %s" % [city.title, city.type_name().to_lower()]
	_locate.visible = true
	if _game.scouting != null and _game.family != null and not _game.scouting.knows(city):
		_section("Who serves", ["You know little of its soldiers.", "Send scouts to find out",
			"(right-click the town)."])
		return
	var centre := city.overlord if city.overlord != null else city
	var partners := []
	for partner: Array in _game.network.partners_of(centre):
		partners.append(partner[0])
	var m := Military.muster(city, _game.settlements, _game.world.deposits, partners)
	_sections.add_child(MusterChart.make(m))
	var law := CheckButton.new()
	law.text = "Women may be called up"
	law.focus_mode = Control.FOCUS_NONE
	law.button_pressed = city.women_fight
	law.disabled = not "female" in Races.named(city.race).sexes or Laws.locked(city, "women")
	law.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	law.toggled.connect(func(on: bool) -> void:
		city.women_fight = on
		refresh.call_deferred())
	_sections.add_child(law)
	var who := OptionButton.new()
	for law_name: String in Military.LAWS:
		who.add_item(law_name)
	who.selected = city.service_law
	who.focus_mode = Control.FOCUS_NONE
	who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	who.disabled = not (_game.family != null and city == _game.family.home and _game.household.commands_city()) \
		or Laws.locked(city, "service")
	who.tooltip_text = "Who is called up. Only your city's strategos or head may change it, and not against a treaty." if who.disabled \
		else "Who is called up."
	who.item_selected.connect(func(i: int) -> void:
		city.service_law = i
		refresh.call_deferred())
	_sections.add_child(who)
	var serving := [["Every able-bodied male citizen.", "The able-bodied men of property.",
		"Every able-bodied free man.", "Every able-bodied man, slave or free."][city.service_law]
			+ (" Women too." if city.women_fight else ""),
		"Aged %d and over, not too old" % m.service_age, "or unfit.",
		"They fight at %d%%." % roundi(m.quality * 100.0),
		"In store: %d arms, %d armour" % [city.goods.get("Arms", 0.0), city.goods.get("Armour", 0.0)],
		"Readiness: %d%% (arms bought for %d men)" % [roundi(m.overall * 100.0), int(city.armoury)],
		"%s: %s" % [Scenario.made_up("Defences"), Siege.words(city)],
		"Men: %s" % Settlement.commas(m.fighting - m.women_fighting)]
	if m.women_fighting > 0:
		serving.append("Women: %s, each fighting at %d%%" % [Settlement.commas(m.women_fighting),
			roundi(100.0 - Races.named(city.race).military_dimorphism)])
		serving.append("Fighting strength: that of %s men" % Settlement.commas(roundi(m.strength)))
	_section("Who serves", serving + [
		"Overall readiness: %d%%" % roundi(m.overall * 100.0)])
	var quality: Array = (Config.TROOPS + [Tiers.NAVY] if city.coastal else Config.TROOPS).map(
		func(troop: String) -> String: return "%s: %s" % [troop, Tiers.words(Tiers.of(city, troop))])
	if city.class_system == ClassSystems.SPARTAN:
		quality.append("Unbeaten: they fight %d%% better until they lose a battle." % roundi((Tiers.UNBEATEN - 1.0) * 100.0)
			if Tiers.unbeaten(city) else "They have been beaten: no bonus for being feared.")
	_section(Scenario.made_up("Quality, tiers 1 to 5"), quality)
	_section("Equipment (in reach / needed)", Military.MATERIALS.map(func(stuff: String) -> String:
		if m.need[stuff] <= 0.0:
			return "%s: none needed" % stuff
		return "%s: %s / %s" % [stuff, Settlement.commas(roundi(minf(m.have[stuff], m.need[stuff]))),
			Settlement.commas(roundi(m.need[stuff]))]))

## Each resource: what is held, used, roomed and offered, then last week's deals.
func _stores(city: Settlement) -> void:
	_title.text = "%s, %s" % [city.title, city.type_name().to_lower()]
	_locate.visible = true
	var table := GridContainer.new()
	table.columns = 8
	table.add_theme_constant_override("h_separation", 24)
	table.add_theme_constant_override("v_separation", 3)
	for heading in ["Resource", "In store", "Used a week", "Can store", "Spare, for sale", "Gathered a week", "To pass on", "Price each"]:
		_cell(table, heading, UiTheme.GOLD)
	for entry_name: String in Goods.names():
		var info := Goods.info(entry_name)
		var row: Array
		if info.has("kept_as"):
			if info.kept_as == "food":  # tonnes, handled by the farming system
				var need := city.food_need()
				row = [city.food, need, need * Hardship.food_weeks(city),
					maxf(city.food - need * Config.TRADE_KEEP_WEEKS, 0.0), city.produced, 0.0]
			else:
				row = [city.get(info.kept_as), 0.0, -1.0, 0.0, 0.0, 0.0]
		elif info.get("money", false):
			row = [city.goods.get(entry_name, 0.0), 0.0, -1.0, 0.0, 0.0, 0.0]
		else:
			row = [city.goods.get(entry_name, 0.0), Market.need(city, entry_name), Market.capacity(city, entry_name),
				Market.surplus(city, entry_name), Market.output(city, entry_name), city.relay.get(entry_name, 0.0)]
		var label := link(entry_name + (" (t)" if entry_name == "Food" else ""), {"good": entry_name}, open, _game.hud.quick_view)
		table.add_child(label)
		for i in row.size():
			var value: float = row[i]
			var text := "no limit" if value < 0.0 else \
				(Settlement.commas(int(value)) if value >= 10.0 or value == floorf(value) else "%.1f" % value)
			_cell(table, text, UiTheme.FADED if value == 0.0 else UiTheme.PARCHMENT)
		var traded := entry_name in Goods.traded()
		_cell(table, "%.2f dr." % Market.price(city, entry_name) if traded else "-",
			UiTheme.PARCHMENT if traded else UiTheme.FADED)
	var box := PanelContainer.new()
	box.add_child(table)
	_sections.add_child(box)
	var deals := []
	for deal: Dictionary in city.deals.slice(0, 16):
		deals.append([deal.text, deal["with"]] if deal.has("with") else deal.text)
	if city.deals.size() > 16:
		deals.append("and %d more" % (city.deals.size() - 16))
	_section("Trade last week", deals if not deals.is_empty() else ["Nothing yet. Trade happens weekly."])
	if _game.caravans != null:
		var merchants := _game.caravans.about(city)
		_section("Merchants", merchants.slice(0, 12) if not merchants.is_empty() else ["None on the way."])
	var demands := city.tribute_log.slice(0, 10).map(func(d: Dictionary) -> Array: return [d.text, d["with"]])
	_section("Tribute demands", demands if not demands.is_empty() else ["None yet. They come monthly."])

## Adds one cell to a table.
func _cell(table: GridContainer, text: String, colour := UiTheme.PARCHMENT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", colour)
	table.add_child(label)
	return label

# ---------- Industry ----------

## The industry tab of a city.
func _industry(city: Settlement) -> void:
	_title.text = "%s, %s" % [city.title, city.type_name().to_lower()]
	_locate.visible = true
	if city.buildings.is_empty():
		_section("Industry", ["No workshops here."])
		return
	var staff := Market.staffing(city)
	var employed := {"craftsmen": 0, "labourers": 0}
	for entry_name: String in city.buildings:
		var industry := Goods.industry(entry_name)
		var workers := roundi(city.buildings[entry_name] * industry.workers * staff[industry.labour])
		employed[industry.labour] += workers
		var made: Array = city.industry_report.get(entry_name, [0.0, 0.0])
		var better: int = city.improved.get(entry_name, 0)
		_section("%s x %d%s" % [entry_name, city.buildings[entry_name],
				" (improved +%d%%)" % roundi(better * Config.WORKSHOP_GAIN * 100.0) if better > 0 else ""], [
			["About this building", {"industry": entry_name, "city": city}],
			"Workers: %s %s" % [Settlement.commas(workers), industry.labour],
			["Makes: " + industry.makes, {"good": industry.makes}],
			"Made last week: %s" % _amount(made[0]),
			"Working at %d%% of full" % roundi(made[1] * 100.0)]
			+ (industry.uses as Dictionary).keys().map(func(input: String) -> Array:
				return ["Uses %s: %s in store" % [input.to_lower(),
					Settlement.commas(int(city.goods.get(input, 0.0)))], {"good": input}]))
	var labour := city.class_total(Pop.SocialClass.SLAVE) + city.class_total(Pop.SocialClass.LOW)
	_section("Workforce", [
		"Craftsmen (middle class): %s of %s" % [Settlement.commas(employed.craftsmen),
			Settlement.commas(city.class_total(Pop.SocialClass.MIDDLE))],
		"Labourers (slaves and lower class): %s of %s" % [Settlement.commas(employed.labourers),
			Settlement.commas(labour)]])

## A quantity written out.
static func _amount(value: float) -> String:
	return Settlement.commas(int(value)) if value >= 10.0 or value == floorf(value) else "%.1f" % value

## Page about a kind of workshop.
func _workshop(entry_name: String, city: Settlement) -> void:
	var industry := Goods.industry(entry_name)
	_title.text = entry_name
	_locate.visible = city != null
	var about := [industry.description, "",
		["Makes: " + industry.makes, {"good": industry.makes}],
		"%s a week when fully worked" % _amount(industry.per_week)]
	for input: String in industry.uses:
		about.append(["Each needs %s %s" % [str(industry.uses[input]), input.to_lower()], {"good": input}])
	_section("The work", about)
	_section("Where it can stand", ["%d %s each" % [industry.workers, industry.labour],
		"From: %s" % Config.SETTLEMENT_TYPES[int(industry.min_type)][0].to_lower(),
		"Up to: %s" % Config.SETTLEMENT_TYPES[int(industry.max_type)][0].to_lower(),
		{"coast": "Needs a harbour", "fields": "Needs good land or wild vines"}.get(industry.get("needs", ""), "")])
	if city != null:
		_section("In " + city.title, [[city.title, city], "%d standing" % city.buildings.get(entry_name, 0)])

## Page about a resource.
func _good(entry_name: String) -> void:
	var info := Goods.info(entry_name)
	_title.text = entry_name
	_locate.visible = false
	_section("About", _wrapped(info.description, 44) + ["",
		"Worth %s drachma a unit" % str(info.value),
		"A unit weighs %s kg" % str(info.kg_per_unit),
		"%s kg to the cubic metre" % str(info.kg_per_m3)])
	var from := []
	for industry: Dictionary in Goods.industries():
		if industry.makes == entry_name:
			from.append(["Made by: " + industry.name, {"industry": industry.name}])
	for source: String in info.get("sources", []):
		from.append("Gathered from: " + source.replace("_", " "))
	for animal: String in info.get("herd", {}):
		from.append("Taken from: " + animal.to_lower())
	_section("Where it comes from", from)
	var into := []
	for industry: Dictionary in Goods.industries():
		if industry.uses.has(entry_name):
			into.append(["%s, into %s" % [industry.name, industry.makes.to_lower()], {"industry": industry.name}])
	_section("Used to make", into)
	var holders := _game.settlements.filter(func(s: Settlement) -> bool: return s.goods.get(entry_name, 0.0) >= 1.0)
	holders.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.goods[entry_name] > b.goods[entry_name])
	_section("Largest stores", holders.slice(0, 8).map(func(s: Settlement) -> Array:
		return ["%s: %s" % [s.title, Settlement.commas(int(s.goods[entry_name]))], s]))

# ---------- Religion ----------

## The religion tab of a city.
func _religion(city: Settlement) -> void:
	_title.text = "%s, %s" % [city.title, city.type_name().to_lower()]
	_locate.visible = true
	var path := Religion.path_of(city.religion)
	_section("Official cult", [[city.religion, {"faith": city.religion}],
		"%s, %s" % [path[0], path[1]], Religion.INFO[city.religion][0]])
	var followers := city.breakdown("religion")
	var cults := followers.keys()
	cults.sort_custom(func(a: String, b: String) -> bool: return followers[a] > followers[b])
	_section("Who worships what", cults.map(func(cult: String) -> Array:
		return ["%s: %s (%d%%)" % [cult, Settlement.commas(followers[cult]),
			roundi(100.0 * followers[cult] / maxf(city.population, 1.0))], {"faith": cult}]))
	_section("Temples and shrines", Religion.temples(city).map(func(t: Dictionary) -> Array:
		return [t.name + (" (official)" if t.official else ""), {"temple": t, "city": city}]))
	_section("Standing with gods and men: " + city.title, Standing.lines(_game, city))
	if _game.family != null and city == _game.family.home:
		_section("Standing of your house", Standing.lines(_game, _game.family))
	_record(city)

## What the research workbook records of a city's worship.
func _record(city: Settlement) -> void:
	var entry := Lore.place(city.title)
	if entry.is_empty():
		return
	var rows: Array = []
	for pair: Array in [["held", "Held above the others"], ["temples", "Temples"], ["others", "Also honoured"],
			["worship", "Worship"]]:
		if entry.has(pair[0]):
			rows.append("%s: %s" % [pair[1], Lore.marked(entry[pair[0]], entry)])
	if Scenario.debug and entry.has("doubt"):
		rows.append("Unsure: " + entry.doubt)
	_section("As recorded", rows)
	_section("Sanctuaries and districts nearby", entry.get("near", []).map(func(n: Dictionary) -> String:
		var line: String = n.sheet
		for key in ["held", "temples", "known"]:
			if n.has(key):
				line += ". " + n[key]
		return Lore.marked(line, n)))
	_section("Shrines of foreign gods", Lore.foreign_temples(city.title).map(func(t: Dictionary) -> String:
		return Lore.marked("%s (%s): %s" % [t.get("god", ""), t.get("people", ""), t.get("temple", "")], t)))
	_section("Festivals and customs", Lore.customs(city.title).map(func(f: Dictionary) -> Array:
		return [Lore.marked(f.name, f), {"custom": f, "city": city}]))

## Page about one festival or custom.
func _custom(custom: Dictionary, city: Settlement) -> void:
	_title.text = Lore.marked(custom.name, custom)
	_locate.visible = true
	var rows: Array = [["At " + city.title, city], "%s, %s" % [custom.get("type", "Custom"), custom.get("when", "time not recorded")]]
	if custom.has("god"):
		rows.append("For " + custom.god)
	rows.append_array(_wrapped(custom.get("what", ""), 46))
	if Scenario.debug and custom.has("doubt"):
		rows.append_array(_wrapped("Unsure: " + custom.doubt, 46))
	_section("What was done", rows)

## Page about a temple.
func _temple(temple: Dictionary, city: Settlement) -> void:
	_title.text = temple.name
	_locate.visible = true
	var info: Array = Religion.INFO[temple.cult]
	_section("The " + temple.rank.to_lower(), [["In " + city.title, city],
		["Dedicated to " + temple.cult, {"faith": temple.cult}],
		"Worshippers: " + Settlement.commas(temple.followers),
		"Priests and attendants: %d" % temple.priests,
		"The city's official cult" if temple.official else "Kept by a minority"])
	_section("Observance", ["Festival: " + info[2], "Offering: " + info[3]])

## Page about a cult.
func _faith(cult: String) -> void:
	_title.text = cult
	_locate.visible = false
	var path := Religion.path_of(cult)
	var info: Array = Religion.INFO[cult]
	_section("%s: %s" % [path[0], path[1]], [info[0], ""] + _wrapped(info[1], 46) + ["",
		"Festival: " + info[2], "Offering: " + info[3]])
	var total := 0
	var official: Array[Settlement] = []
	for s in _game.towns():
		total += s.breakdown("religion").get(cult, 0)
		if s.religion == cult:
			official.append(s)
	official.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	var places: Array = ["Followers in the world: " + Settlement.commas(total),
		"Official in %d settlements" % official.size()]
	for s in official.slice(0, 10):
		places.append([s.title, s])
	_section("Following", places)
	var kin := []
	for other: String in Religion.TREE[path[0]][path[1]]:
		if other != cult:
			kin.append([other, {"faith": other}])
	_section("Related cults", kin)

# ---------- Quick views ----------

## [title, lines] for the small card, for anything that has a page.
func brief(subject: Variant) -> Array:
	var lines := PackedStringArray()
	if subject is Settlement:
		lines = PackedStringArray([subject.type_name(), subject.status_text(),
			"Population: " + Settlement.commas(subject.population),
			"Rulers: " + subject.ruler_culture(),
			"People: " + subject.populace_culture(),
			"Deme of " + subject.deme_of.title if subject.deme_of != null else "Own master" if subject.overlord == null else "In the land of " + subject.overlord.title,
			"Satisfaction: %d%%" % roundi(subject.satisfaction()),
			"Worships " + subject.religion])
		return [subject.title, _with_approval(lines, subject)]
	if subject is Family:
		lines = PackedStringArray([subject.standing, "Home: " + Ours.mark(subject.home.title, subject.home),
			"Head: " + Ours.mark(subject.head.name, subject.head), "Members: %d" % subject.members().size()])
		return [subject.title(), _with_approval(lines, subject)]
	if subject is Race:
		lines = PackedStringArray(_wrapped(subject.description, 46))
		return [subject.plural, lines]
	if subject is Dictionary and subject.has("institution"):
		var b := Institutions.body(subject.institution)
		lines = PackedStringArray(_wrapped(b.about, 46))
		lines.append("About %s strong" % Settlement.commas(Institutions.members(subject.city, b)))
		return [b.name, lines]
	if subject is Dictionary and subject.has("culture"):
		return [subject.culture, PackedStringArray([" > ".join(PackedStringArray(Cultures.line(subject.culture)))])]
	if subject is Dictionary and subject.has("peoples"):
		return ["Peoples of the world", PackedStringArray()]
	if subject is Dictionary and subject.has("person"):
		lines = PackedStringArray(_wrapped(subject.person.description(_game.clock.week), 46))
		return ["%s %s" % [subject.role, subject.person.name], _with_approval(lines, subject.person)]
	if subject is Dictionary and subject.has("trait"):
		return [subject["trait"], PackedStringArray(_wrapped(Traits.meaning(subject["trait"]), 46))]
	if subject is Array:
		var person: Person = subject[0]
		var house: Family = subject[1]
		lines = PackedStringArray([_role(person, house), "Age: " + _age(person, _game.clock.week),
			Ours.mark(house.title(), house), "Lives in " + Ours.mark(house.home.title, house.home)]
			+ _wrapped(person.description(_game.clock.week), 46))
		return [person.name, _with_approval(lines, person)]
	if subject.has("area") or subject.has("region"):
		var found: Dictionary = _game.territories.areas[subject.area] if subject.has("area") \
			else _game.territories.regions[subject.region]
		lines = PackedStringArray(["An area" if subject.has("area") else "A region of %d areas" % found.areas.size(),
			"People: " + Settlement.commas(found.people), "Mostly %s" % found.culture])
		return [found.name, lines]
	if subject.has("faith"):
		var info: Array = Religion.INFO[subject.faith]
		var path := Religion.path_of(subject.faith)
		lines = PackedStringArray(["%s, %s" % [path[0], path[1]], info[0], "Festival: " + info[2]])
		return [subject.faith, lines]
	if subject.has("custom"):
		var f: Dictionary = subject.custom
		lines = PackedStringArray(["At " + subject.city.title, f.get("when", "")] + _wrapped(f.get("what", ""), 46))
		return [Lore.marked(f.name, f), lines]
	if subject.has("temple"):
		var t: Dictionary = subject.temple
		lines = PackedStringArray(["In " + subject.city.title, "Worshippers: " + Settlement.commas(t.followers),
			"Priests and attendants: %d" % t.priests])
		return [t.name, lines]
	if subject.has("good"):
		var info := Goods.info(subject.good)
		lines = PackedStringArray(_wrapped(info.description, 46))
		lines.append("Worth %s drachma a unit" % str(info.value))
		return [subject.good, lines]
	var industry := Goods.industry(subject.industry)
	lines = PackedStringArray(_wrapped(industry.description, 46))
	lines.append("Makes " + industry.makes.to_lower())
	lines.append("%d %s each" % [industry.workers, industry.labour])
	return [subject.industry, lines]

## Every group that isn't simply the townsfolk: who they are and where from.
func _peoples(city: Settlement) -> Array:
	var groups := city.pops.filter(func(p: Pop) -> bool:
		return p.origin != "" or p.race != city.race or p.culture != city.main_culture())
	groups.sort_custom(func(a: Pop, b: Pop) -> bool: return a.number > b.number)
	var lines := []
	for p: Pop in groups.slice(0, 12):
		var kind := "slaves" if p.social_class == Pop.SocialClass.SLAVE else \
			("refugees" if p.social_class == Pop.SocialClass.REFUGEE else ClassSystems.title_of(city, p))
		var line := "%s %s %s, %s, %s" % [Settlement.commas(p.number), p.culture, Races.named(p.race).plural,
			kind, "from " + p.origin if p.origin != "" else "born here"]
		var home := _game.settlements.filter(func(s: Settlement) -> bool: return s.title == p.origin)
		lines.append(line if home.is_empty() else [line, home[0]])
	return lines

# ---------- Peoples ----------

## Page about a culture: where it sits among the peoples, and who holds to it.
func _culture(culture: String) -> void:
	_title.text = culture
	_locate.visible = false
	var line := Cultures.line(culture)
	var about := [" > ".join(PackedStringArray(line)), ""]
	if Cultures.TREE.has(culture):
		about.append_array(_wrapped(Cultures.TREE[culture][3], 46))
	if Cultures.note(culture) != "":
		about.append("")
		about.append_array(_wrapped(Cultures.note(culture), 46))
	_section("Who they are", about)
	var history := Cultures.history(culture)
	_section("History", _wrapped(history if history != "" else "Not yet written.", 46))
	for group: Dictionary in (Lore.groups(culture) if Scenario.active() else []):
		var rows_of: Array = []
		for pair: Array in [["lived", "Lived"], ["dialect", "Dialect"], ["divisions", "Divisions"],
				["gods", "Gods and festivals"], ["shrine", "Shrine or league"], ["side", "In the war"]]:
			if group.has(pair[0]):
				rows_of.append_array(_wrapped("%s: %s" % [pair[1], group[pair[0]]], 46))
		if Scenario.debug and group.has("doubt"):
			rows_of.append_array(_wrapped("Unsure: " + group.doubt, 46))
		_section(Lore.marked(group.name, group), rows_of)
	for step: String in line:
		if Cultures.ABOUT.has(step) and step != culture:
			_section(step, _wrapped(Cultures.ABOUT[step], 46))
	var homes: Array = _game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and s.main_culture() == culture)
	homes.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	var people := 0
	for s: Settlement in _game.settlements:
		if not s.gone:
			people += s.breakdown("culture").get(culture, 0)
	var rows: Array = ["%s people in all" % Settlement.commas(people), "%d places mostly %s" % [homes.size(), culture], ""]
	for s: Settlement in homes.slice(0, 14):
		rows.append(["%s, %s" % [s.title, Settlement.commas(s.population)], s])
	_section("Where they live", rows)
	var kin: Array = Cultures.TREE.keys().filter(func(c: String) -> bool:
		return c != culture and Cultures.kinship(c, culture) == 2 and c != "Hellenic")
	_section("Closest kin", kin.map(func(c: String) -> Array: return [c, {"culture": c}]))
	_section("More", [["All the peoples of the world", {"peoples": true}]])

## Every culture present, gathered by group.
func _all_peoples() -> void:
	_title.text = "Peoples of the world"
	_locate.visible = false
	var count := {}
	for s: Settlement in _game.settlements:
		if not s.gone:
			for culture: String in s.breakdown("culture"):
				count[culture] = count.get(culture, 0) + s.breakdown("culture")[culture]
	var groups := {}
	for culture: String in count:
		groups.get_or_add(Cultures.group(culture), []).append(culture)
	for group: String in groups:
		var names: Array = groups[group]
		names.sort_custom(func(a: String, b: String) -> bool: return count[a] > count[b])
		_section(group, names.map(func(c: String) -> Array:
			return ["%s: %s" % [c, Settlement.commas(count[c])], {"culture": c}]))

# ---------- A race ----------

## Page about a race.
func _race(race: Race) -> void:
	_title.text = race.plural
	_locate.visible = false
	for female: bool in [false, true]:
		var sex := "female" if female else "male"
		if sex not in race.sexes:
			continue
		var grown := race.adult_age + 10
		var sample := Person.new(race.plural, female, Config.START_WEEK - grown * 52)
		sample.race = race.name
		if RaceSprites.has(race.name) or race.portrait(female, grown, 0) != null:
			var art := PlaceholderArt.make(PlaceholderArt.Kind.PERSON, sample)
			art.age = grown
			art.custom_minimum_size = Vector2(216, 230)
			_picture.add_child(art)
	var about := Label.new()
	about.text = race.description
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 660.0
	_sections.add_child(about)
	_section("Nature: " + race.kind, _wrapped(race.nature, 40))
	_section("Life", ["Lives about %d years" % roundi(race.lifespan), "Grown at %d" % race.adult_age,
		"%.1f births per 1,000 a year" % race.births_per_1000,
		"Growth when fed: %.1f%% a year" % (race.growth_per_1000() / 10.0),
		"Travels at %.0f%% of human pace" % (race.movement_speed * 100.0),
		"Women fight at %d%% of a man" % roundi(100.0 - race.military_dimorphism)])
	_section("Eats each week", race.diet.keys().map(func(item: String) -> String:
		return "%s: %s %s" % [item, str(race.diet[item]), Races.unit(item)]))
	_section("Goods they miss", race.goods.map(func(g: Dictionary) -> String: return str(g.name)))
	_section("Skills (not yet used)", race.skills.keys().map(func(s: String) -> String:
		return "%s: %d%%" % [s.capitalize(), roundi(race.skills[s] * 100.0)]))

## Breaks text into lines of about this width.
static func _wrapped(text: String, width: int) -> Array:
	var lines := []
	var line := ""
	for word in text.split(" ", false):
		if line != "" and line.length() + word.length() + 1 > width:
			lines.append(line)
			line = ""
		line += ("" if line == "" else " ") + word
	if line != "":
		lines.append(line)
	return lines

# ---------- A house ----------

## Page about a house.
func _house(house: Family) -> void:
	_title.text = "%s of %s" % [house.title(), house.home.title]
	_locate.visible = true
	_picture.add_child(PlaceholderArt.make(PlaceholderArt.Kind.CREST, house))
	var about := [house.standing, ["Race: " + house.race, Races.named(house.race)], "Culture: " + house.culture,
		["Home: " + house.home.title, house.home]]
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
	_opinions(house)

# ---------- A person ----------

## Page about a person.
func _person(person: Person, house: Family) -> void:
	_title.text = person.name
	_locate.visible = true
	var week := _game.clock.week
	var art := PlaceholderArt.make(PlaceholderArt.Kind.PERSON, person)
	art.age = person.age(week)
	art.role = Looks.role_of(person, house, _game)
	art.set_meta("subject", [person, house])
	art.mouse_filter = Control.MOUSE_FILTER_PASS
	_picture.add_child(art)
	_section("About", [_role(person, house), "Age: " + _age(person, week),
		"Born in " + _season(person.born),
		["Race: " + person.race, Races.named(person.race)],
		"Culture: " + house.culture,
		["House: " + house.title(), house],
		["Lives in " + house.home.title, house.home]])
	_character(person, week)
	var kin := []
	for other: Person in house.members():
		if other == person:
			continue
		var word := ""
		if (person == house.head and other == house.partner) or (person == house.partner and other == house.head) \
				or person.spouse == other or other.spouse == person:
			word = "Wife" if other.female else "Husband"
		elif other.name in person.parents:
			word = "Mother" if other.female else "Father"
		elif person.name in other.parents:
			word = "Daughter" if other.female else "Son"
		elif not person.parents.is_empty() and person.parents == other.parents:
			word = "Sister" if other.female else "Brother"
		if word != "":
			kin.append(["%s: %s, %s" % [word, other.name, _age(other, week)], [other, house]])
	_section("Close family", kin)
	_opinions(person)

## Adds a person's description and traits.
func _character(person: Person, week: int) -> void:
	_section("Character", _wrapped(person.description(week), 44))
	_section("Traits", person.traits.map(func(t: String) -> Array: return [t, {"trait": t}]))

## A person's place in their house.
func _role(person: Person, house: Family) -> String:
	if person == house.head:
		return "Head of the house"
	if person == house.partner:
		return "Lady of the house" if person.female else "Consort of the house"
	if person in house.elders:
		return "Elder of the house"
	for child in house.children:
		if child.spouse == person:
			return "Married into the house"
	return "Daughter of the house" if person.female else "Son of the house"

# ---------- Rulers and politics ----------

## Page about a ruler.
func _ruler(subject: Dictionary) -> void:
	var person: Person = subject.person
	var city: Settlement = subject.city
	var week := _game.clock.week
	_title.text = "%s %s" % [subject.role, person.name]
	_locate.visible = true
	var art := PlaceholderArt.make(PlaceholderArt.Kind.PERSON, person)
	art.age = person.age(week)
	art.role = "ruler"
	_picture.add_child(art)
	var about := ["%s of %s" % [subject.role, city.title], "Age: " + _age(person, week),
		["Race: " + person.race, Races.named(person.race)], [city.title, city]]
	if not person.parents.is_empty():
		about.insert(1, "Of the " + person.parents[0])
	_section("About", about)
	_character(person, week)
	_opinions(person)

## Your head, house and city, leaving out the one named: [what it is, page].
func _yours(party: Variant) -> Array:
	var book := _game.opinions
	var mine := book.key(party)
	var found := []
	for pair: Array in [["Your house", _game.family], ["Head of your house", [_game.family.head, _game.family]],
			["Your city", _game.family.home]]:
		if book.key(Opinions.party(pair[1])) != mine:
			found.append(pair)
	return found

## A city, house or character's approval of your house, its head and your city,
## then what else it thinks of others, and others of it.
func _opinions(who: Variant) -> void:
	_section("Standing with gods and men", Standing.lines(_game, who))
	var book := _game.opinions
	if book == null or _game.family == null:
		return
	var shown := {book.key(who): true}
	var approval := []
	for pair: Array in _yours(who):
		var party: Variant = Opinions.party(pair[1])
		shown[book.key(party)] = true
		approval.append(_opinion_line(pair[1], book.of(who, party), pair[0]))
	_section("Approval of your house", approval)
	var views := []
	if who is Family:  # the other houses of its city are always listed
		for other: Family in book.houses_of(who.home):
			if not shown.has(book.key(other)):
				shown[book.key(other)] = true
				views.append(_opinion_line(other, book.of(who, other)))
	var felt := book.thinks(who)
	for pair: Array in felt:
		if views.size() >= OPINIONS_SHOWN:
			break
		var other: Variant = null if shown.has(pair[0]) else book.page_of(pair[0])
		if other != null:
			views.append(_opinion_line(other, pair[1]))
	views.append("Everyone else not listed: 0, neutral" if felt.size() < OPINIONS_SHOWN
		else "Only the strongest feelings are listed")
	_section("Opinion of others (-100 to 100)", views)
	var held := []
	for pair: Array in book.thought_of(who):
		if held.size() >= OPINIONS_SHOWN:
			break
		var other: Variant = book.page_of(pair[0])
		if other != null:
			held.append(_opinion_line(other, pair[1]))
	_section("What others think", held if not held.is_empty() else ["No one minds either way yet."])

## "Name: +20" as a link to the one named, or "What it is: Name, +20".
func _opinion_line(page: Variant, value: float, what := "") -> Array:
	var party: Variant = Opinions.party(page)
	var label: String = party.title() if party is Family else (party.title if party is Settlement else party.name)
	if page is Dictionary:
		label = "%s %s" % [page.role, label]
	var text := "%s: %s" % [label, _signed(value)] if what == "" else "%s (%s): %s" % [what, label, _signed(value)]
	return [text, page]

## Puts the approval of your house, head and city at the top of a quick view.
func _with_approval(lines: PackedStringArray, who: Variant) -> PackedStringArray:
	if _game.opinions == null or _game.family == null:
		return lines
	var found := PackedStringArray()
	for pair: Array in _yours(who):
		var what: String = pair[0]
		found.append("Approval of %s: %s" % [what.substr(0, 1).to_lower() + what.substr(1),
			_signed(_game.opinions.of(who, Opinions.party(pair[1])))])
	found.append("")
	found.append_array(lines)
	return found

## An opinion as written: +20, -5 or 0.
static func _signed(value: float) -> String:
	return "%+d" % roundi(value) if roundi(value) != 0 else "0"

## The politics tab of a city.
func _politics(city: Settlement) -> void:
	_title.text = "%s, %s" % [city.title, city.type_name().to_lower()]
	_locate.visible = true
	var government: Dictionary = city.government
	var rule: Array = Government.FORMS[government.form]
	var lines := [government.form, ""] + _wrapped(rule[3], 44)
	if rule[2] > 0:
		lines.append("Terms of %d year%s" % [rule[2], "" if rule[2] == 1 else "s"])
	if government.form == "Governor":
		var sender: Settlement = city.overlord if city.overlord != null else city.parent
		if sender != null:
			lines.append(["Appointed from " + sender.title, sender])
	_section("Government", lines)
	var m := Politics.motion(city)
	var business: Array = []
	var aim := CityAI.describe(_game, city)
	if aim != "":
		business.append_array(_wrapped("It means to %s." % aim, 46))
	if not m.is_empty():
		business.append("Now weighing: %s (%d weeks)" % [Politics.MOTIONS[m.kind].name.to_lower(),
			maxi(int(m.due) - _game.clock.week, 0)])
	for item: String in government.get("record", []):
		business.append_array(_wrapped(item, 46))
	if not business.is_empty():
		_section("Recent business", business)
	_section("Rulers", government.rulers.map(func(data: Array) -> Array:
		var person := Person.from_data(data)
		var role := Government.title_of(city, person)
		return ["%s %s, %d" % [role, person.name, person.age(_game.clock.week)],
			{"person": person, "city": city, "role": role}]))
	var senate: Dictionary = government.senate
	if not senate.is_empty():
		var seats := ["%s seats" % Settlement.commas(int(senate.seats)), ""]
		for faction: String in senate.factions:
			seats.append("%s: %d%%" % [faction, int(senate.factions[faction])])
		seats.append("")
		seats.append("Leading voices:")
		for voice: Array in senate.voices:
			var person := Person.from_data(voice[1])
			seats.append(["%s, for %s" % [person.name, str(voice[0]).to_lower()],
				{"person": person, "city": city, "role": "Senator" if senate.name == "Senate" else "Councillor"}])
		_section(senate.name, seats)
	var house := _game.household
	if house != null and city == house.home():
		var rows := []
		for office: String in Offices.open_in(city):
			var held: int = house.offices.get(office, -1)
			if house.posts.has(office):
				var person := house.member(house.posts[office].person)
				if person != null:
					rows.append(["%s: %s" % [Offices.title(office, city, person.female), person.name],
						[person, _game.family]])
			elif held >= 0:
				rows.append(["%s: %s" % [Offices.title(office, city, false), _game.families[held].title()],
					_game.families[held]])
		rows.append_array(["", "Stand for office from the", "Holdings screen."])
		_section("Offices and the notable houses", rows)

## Page about a trait.
func _trait(entry_name: String) -> void:
	_title.text = entry_name
	_locate.visible = false
	_section("Trait", _wrapped(Traits.meaning(entry_name), 44) + ["", "Opposite: " + Traits.ALL[entry_name][0],
		"Traits affect gifts, elections", "and envy; more is to come."])
	if _game.household != null:
		var bearers := []
		for house: Family in _game.families:
			for person in house.members():
				if person.has_trait(entry_name):
					bearers.append(["%s of the %s" % [person.name, house.name], [person, house]])
		_section("In your city's houses", bearers)

## An age in words.
static func _age(person: Person, week: int) -> String:
	var years := person.age(week)
	return "infant" if years < 1 else str(years)

## The year starts in spring (see game_clock.gd).
static func _season(week: int) -> String:
	return ["spring", "summer", "autumn", "winter"][posmod(week, 52) / 13]
