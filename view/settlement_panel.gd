class_name SettlementPanel
extends PanelContainer
# The information box for the settlement that was clicked.

signal name_clicked(settlement: Settlement)  # a settlement's name in the text

var _manager: SettlementManager
var _shown: Settlement
var _influence: Influence
var _title := Label.new()
var _body := RichTextLabel.new()   # these two can hold clickable names
var _needs := RichTextLabel.new()  # second column
var _people := Label.new()  # third column

func setup(manager: SettlementManager, influence: Influence) -> void:
	_manager = manager
	_influence = influence
	_manager.changed.connect(_on_changed)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	var column := VBoxContainer.new()
	var top := HBoxContainer.new()
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE  # so arrow keys keep scrolling the map
	close.pressed.connect(hide)
	_title.add_theme_font_size_override("font_size", 20)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(close)
	column.add_child(top)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	for text: RichTextLabel in [_body, _needs]:
		text.bbcode_enabled = true
		text.fit_content = true
		text.autowrap_mode = TextServer.AUTOWRAP_OFF
		text.focus_mode = Control.FOCUS_NONE
		text.meta_clicked.connect(_on_name_clicked)
	_body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(_body)
	_needs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(_needs)
	_people.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(_people)
	column.add_child(columns)
	margin.add_child(column)
	add_child(margin)
	position = Vector2(10, 124)  # left side, clear of the minimap and centre
	custom_minimum_size.x = 340.0
	hide()

func open(s: Settlement) -> void:
	_shown = s
	_refresh()
	show()

# A settlement's name written as a link.
func _link(s: Settlement) -> String:
	return "[url=%d][color=#8ecbff]%s[/color][/url]" % [_manager.list.find(s), s.title]

func _tonnes(amount: float) -> String:
	if amount < 10.0:
		return "%.1f t" % amount
	return Settlement.commas(roundi(amount)) + " t"

func _weeks(s: Settlement) -> String:
	if s.hunger > 0.01:
		return "[color=#ff8a70]going hungry[/color]"
	return "%d weeks" % roundi(s.food / maxf(s.food_need(), 0.000001))

# Point at the newest zones after they have been worked out again.
func use_zones(zones: Influence) -> void:
	_influence = zones
	if _shown != null and visible:
		_refresh()

func _on_name_clicked(meta: Variant) -> void:
	name_clicked.emit(_manager.list[int(str(meta))])

func _on_changed(s: Settlement) -> void:
	if s == _shown:
		_refresh()

func _refresh() -> void:
	var s := _shown
	var faith := Religion.path_of(s.religion)
	_title.text = s.title
	var lines := PackedStringArray([
		s.type_name(),
		s.status_text(_link),
		"Population: " + Settlement.commas(s.population),
		"Farmland: %s hectares" % Settlement.commas(s.farmland_hectares),
		"",
		"Religion: %s %s" % [faith[0], faith[1].to_lower()],
		"    " + faith[2],
		"",
		"Food: %s (%s)" % [_tonnes(s.food), _weeks(s)],
		"Made last week: " + _tonnes(s.produced),
		("Received: " if s.traded >= 0.0 else "Sent away: ") + _tonnes(absf(s.traded)),
		"Construction materials: %s cartloads" % Settlement.commas(s.construction_materials),
		"Luxury goods: %s crates" % Settlement.commas(s.luxury_goods),
		"",
		"Farm animals: " + Settlement.commas(s.total_animals()),
	])
	for kind in s.farm_animals:
		lines.append("    %s: %s" % [kind, Settlement.commas(s.farm_animals[kind])])
	_body.text = "\n".join(lines)
	var weekly := PackedStringArray(["Needed each week:"])
	var needs := s.weekly_needs()
	for item in needs:
		weekly.append("%s: %s %s" % [item, Settlement.commas(needs[item]), Config.WEEKLY_NEEDS[item][1]])
	weekly.append("")
	if s.overlord != null:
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
	_needs.text = "\n".join(weekly)
	_people.text = _describe_people(s)
	reset_size()  # shrink again after a longer entry

# Classes with their mood, then the mix of cultures, races and faiths.
func _describe_people(s: Settlement) -> String:
	var lines := PackedStringArray(["Satisfaction: %d%%" % roundi(s.satisfaction()), "", "Classes:"])
	for c in Pop.SocialClass.values():
		var number := s.class_total(c)
		if number > 0:
			lines.append("    %s: %s (%d%%)" % [Pop.CLASS_NAMES[c], Settlement.commas(number),
				roundi(s.satisfaction(c))])
	for group in [["Cultures:", "culture"], ["Races:", "race"], ["Faiths:", "religion"]]:
		lines.append(group[0])
		var totals := s.breakdown(group[1])
		var names := totals.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
		for i in mini(names.size(), 4):
			lines.append("    %s: %s" % [names[i], Settlement.commas(totals[names[i]])])
		if names.size() > 4:
			lines.append("    and %d more" % (names.size() - 4))
	return "\n".join(lines)
