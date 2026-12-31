class_name SettlementPanel
extends PanelContainer
## The information box for the settlement that was clicked.

signal name_clicked(subject: Variant)  ## a settlement's or a religion's name in the text

## Source of settlement changes.
var _manager: SettlementManager
## The settlement showing.
var _shown: Settlement
## Zones of influence.
var _influence: Influence
## Settlement name.
var _title := Label.new()
## Size and status line.
var _subtitle := Label.new()
## Vassal ties.
var _diplomacy: Diplomacy
## Raw materials.
var _deposits: Deposits
var _near := {}  ## settlement -> the materials within reach, worked out once
## The week last reported, for timing.
var _diplomacy_week := 0
var _bond := VBoxContainer.new()   ## a vassal's loyalty
## Loyalty line.
var _bond_text := Label.new()
## Loyalty bar.
var _bond_bar := ProgressBar.new()
var _body := RichTextLabel.new()   ## these two can hold clickable names
var _needs := RichTextLabel.new()  ## second column
var _people := Label.new()  ## third column

## Builds the panel.
func setup(manager: SettlementManager, influence: Influence, diplomacy: Diplomacy, deposits: Deposits) -> void:
	_deposits = deposits
	_diplomacy = diplomacy
	_manager = manager
	_influence = influence
	_manager.changed.connect(_on_changed)
	var column := VBoxContainer.new()
	var top := HBoxContainer.new()
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE  # so arrow keys keep scrolling the map
	close.pressed.connect(hide)
	UiTheme.heading(_title, 22)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(close)
	column.add_child(top)
	_subtitle.add_theme_color_override("font_color", UiTheme.FADED)
	_subtitle.add_theme_font_size_override("font_size", 14)
	column.add_child(_subtitle)
	column.add_child(HSeparator.new())
	_bond_text.add_theme_font_size_override("font_size", 14)
	_bond_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bond_text.custom_minimum_size.x = 420.0
	_bond_bar.custom_minimum_size.y = 8.0
	_bond_bar.show_percentage = false
	_bond.add_child(_bond_text)
	_bond.add_child(_bond_bar)
	_bond.add_child(HSeparator.new())
	column.add_child(_bond)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	for text: RichTextLabel in [_body, _needs]:
		text.bbcode_enabled = true
		text.fit_content = true
		text.autowrap_mode = TextServer.AUTOWRAP_OFF
		text.focus_mode = Control.FOCUS_NONE
		text.meta_clicked.connect(_on_name_clicked)
		text.add_theme_font_size_override("normal_font_size", 14)
	_body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(_body)
	_needs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(_needs)
	_people.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_people.add_theme_font_size_override("font_size", 14)
	_people.add_theme_constant_override("line_spacing", 0)
	columns.add_child(_people)
	column.add_child(columns)
	add_child(column)
	position = Vector2(10, TopBar.HEIGHT + 10.0)  # left side, clear of the minimap and centre
	custom_minimum_size.x = 340.0
	hide()

## Shows a settlement.
func open(s: Settlement) -> void:
	set_meta("subject", s)  # for the right-click menu
	_shown = s
	_refresh()
	show()

## The raw materials a settlement could work, a few to a line.
func _materials(s: Settlement) -> String:
	if not _near.has(s):
		var found := _deposits.nearby(s.pos / Config.DETAIL)
		var names := PackedStringArray()
		for what in range(Deposits.KINDS.size() - 1, 0, -1):  # the precious first
			if found.has(what):
				names.append("%s (%s)" % [Deposits.KINDS[what][0], Deposits.RICHNESS[found[what][1]]])
		var rows := PackedStringArray()
		for k in range(0, names.size(), 2):
			rows.append(", ".join(names.slice(k, k + 2)))
		_near[s] = "Nothing of note" if rows.is_empty() else "\n".join(rows)
	return _near[s]

## A settlement's name written as a link.
func _link(s: Settlement) -> String:
	return "[url=%d][color=#8ecbff]%s[/color][/url]" % [_manager.list.find(s), s.title]

## A section title inside the columns.
func _head(text: String) -> String:
	return "[color=#e0bd6c]%s[/color]" % text

## Redraws the panel if it is showing.
func refresh_if_open(week := -1) -> void:
	if week >= 0:
		_diplomacy_week = week
	if _shown != null and visible:
		_refresh()

## Tonnes written out.
func _tonnes(amount: float) -> String:
	if amount < 10.0:
		return "%.1f t" % amount
	return Settlement.commas(roundi(amount)) + " t"

## How long the food will last, in words.
func _weeks(s: Settlement) -> String:
	if s.hunger > 0.01:
		return "[color=#ff8a70]going hungry[/color]"
	return "%d weeks" % roundi(s.food / maxf(s.food_need(), 0.000001))

## Point at the newest zones after they have been worked out again.
func use_zones(zones: Influence) -> void:
	_influence = zones
	if _shown != null and visible:
		_refresh()

## Reports a clicked name.
func _on_name_clicked(meta: Variant) -> void:
	var text := str(meta)
	if text.begins_with("culture:"):
		name_clicked.emit({"culture": text.trim_prefix("culture:")})
	elif text.begins_with("faith:"):
		name_clicked.emit({"faith": text.trim_prefix("faith:")})
	else:
		name_clicked.emit(_manager.list[int(text)])

## Redraws if the shown settlement changed.
func _on_changed(s: Settlement) -> void:
	if s == _shown:
		_refresh()

## Fills the panel.
func _refresh() -> void:
	var s := _shown
	var faith := Religion.path_of(s.religion)
	_title.text = Ours.mark(s.full_name(), s)
	_subtitle.text = s.type_name()
	_bond.visible = s.suzerain != null
	if s.suzerain != null:
		var paying := "Tribute begins in %d weeks" % maxi(
			Config.TRIBUTE_AFTER_WEEKS - (_diplomacy_week - s.vassal_since), 0)
		if _diplomacy_week - s.vassal_since >= Config.TRIBUTE_AFTER_WEEKS:
			paying = "Tribute last week: " + _tonnes(s.tribute)
		_bond_text.text = "Loyalty to %s: %d%% (%s)\n%s" % [s.suzerain.title, roundi(s.loyalty),
			Diplomacy.mood(s.loyalty), paying]
		var why := _diplomacy.standing(s, _diplomacy_week)
		if not why.is_empty():
			_bond_text.text += "\n" + "\n".join(why)
		_bond_bar.value = s.loyalty
		_bond_bar.add_theme_stylebox_override("fill", UiTheme.box(
			Diplomacy.mood_colour(s.loyalty), Diplomacy.mood_colour(s.loyalty), 0, 0.0))
	var lines := PackedStringArray([
		s.status_text(_link),
		"Population: " + Settlement.commas(s.population),
		"Farmland: %s hectares" % Settlement.commas(s.farmland_hectares),
		"Fertility: %.2f (%s)" % [s.fertility, Fertility.describe(s.fertility)],
		"",
		_head("Within %d km" % (Deposits.REACH / 10)),
		_materials(s),
		"",
		_head("Religion"),
		"%s %s" % [faith[0], faith[1].to_lower()],
		"    [url=faith:%s][color=#8ecbff]%s[/color][/url]" % [faith[2], faith[2]],
		"",
		_head("Stores"),
		"Food: %s (%s)" % [_tonnes(s.food), _weeks(s)],
		"Made last week: " + _tonnes(s.produced),
		("Received: " if s.traded >= 0.0 else "Sent away: ") + _tonnes(absf(s.traded)),
		"Granaries: %d%s" % [s.granaries, ", market hall" if s.market_hall else ""],
		"Construction materials: %s cartloads" % Settlement.commas(s.construction_materials),
		"Luxury goods: %s crates" % Settlement.commas(s.luxury_goods),
		"",
		_head("Farm animals") + ": " + Settlement.commas(s.total_animals()),
	])
	for kind in s.farm_animals:
		lines.append("    %s: %s" % [kind, Settlement.commas(s.farm_animals[kind])])
	_body.text = "\n".join(lines)
	var weekly := PackedStringArray([_head("Needed each week")])
	var needs := s.weekly_needs()
	for item in needs:
		weekly.append("%s: %s %s" % [item, Settlement.commas(needs[item]), Races.unit(item)])
	weekly.append("")
	for pair: Array in [["Rulers' culture", s.ruler_culture()], ["People's culture", s.populace_culture()]]:
		weekly.append("%s: [url=culture:%s][color=#8ecbff]%s[/color][/url]" % [pair[0], pair[1], pair[1]])
	if s.class_system != "":
		weekly.append("Society: " + ClassSystems.SYSTEMS[s.class_system].name)
	if s.deme_of != null:
		weekly.append("Deme of " + _link(s.deme_of))
		weekly.append("Head %s" % ("sent by the city" if s.deme_appointed else "chosen locally"))
	elif s.overlord != null:
		weekly.append("In the zone of " + _link(s.overlord))
	elif s.type < Config.ZONE_MIN_TYPE:
		weekly.append("No zone of control")
	else:
		var n := _manager.list.find(s)
		var members := 0
		var people := 0
		for other in _manager.list:
			if other == s or other.overlord == s:
				members += 1
				people += other.population
		weekly.append("Centre of its own zone")
		weekly.append("Area: %s km²" % Settlement.commas(roundi(_influence.area_km2.get(n, 0.0))))
		weekly.append("Settlements: %d" % members)
		weekly.append("People: " + Settlement.commas(people))
		var vassals := _diplomacy.vassals_of(s)
		if not vassals.is_empty():
			weekly.append("")
			weekly.append(_head("Vassals (loyalty)"))
			for i in mini(vassals.size(), 6):
				weekly.append("%s  %d%%%s" % [_link(vassals[i]), roundi(vassals[i].loyalty),
					"  (faction)" if vassals[i].faction else ""])
			if vassals.size() > 6:
				weekly.append("and %d more" % (vassals.size() - 6))
	_needs.text = "\n".join(weekly)
	_people.text = _describe_people(s)
	reset_size()  # shrink again after a longer entry

## Classes with their mood, then the mix of cultures, races and faiths.
func _describe_people(s: Settlement) -> String:
	var lines := PackedStringArray(["Satisfaction: %d%%" % roundi(s.satisfaction()), "", "Classes:"])
	for row: Array in ClassSystems.rows(s):
		lines.append("    %s: %s (%d%%)" % [row[0], Settlement.commas(row[1]), roundi(row[2])])
	for group in [["Cultures:", "culture"], ["Races:", "race"], ["Faiths:", "religion"]]:
		lines.append(group[0])
		var totals := s.breakdown(group[1])
		var names := totals.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
		for i in mini(names.size(), 4):
			lines.append("    %s: %s" % [names[i], Settlement.commas(totals[names[i]])])
		if names.size() > 4:
			lines.append("    and %d more" % (names.size() - 4))
	var strangers := s.pops.filter(func(p: Pop) -> bool: return p.origin != "")
	strangers.sort_custom(func(a: Pop, b: Pop) -> bool: return a.number > b.number)
	if not strangers.is_empty():
		lines.append("Come from elsewhere:")
		for p: Pop in strangers.slice(0, 4):
			lines.append("    %s %s from %s" % [Settlement.commas(p.number), p.race, p.origin])
	return "\n".join(lines)
