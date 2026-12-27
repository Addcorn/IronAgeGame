class_name SettlementPanel
extends PanelContainer
# The information box for the settlement that was clicked.

var _manager: SettlementManager
var _shown: Settlement
var _influence: Influence
var _title := Label.new()
var _body := Label.new()
var _needs := Label.new()  # second column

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
	columns.add_child(_body)
	_needs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(_needs)
	column.add_child(columns)
	margin.add_child(column)
	add_child(margin)
	position = Vector2(10, 140)  # left side, clear of the minimap and centre
	custom_minimum_size.x = 340.0
	hide()

func open(s: Settlement) -> void:
	_shown = s
	_refresh()
	show()

func _on_changed(s: Settlement) -> void:
	if s == _shown:
		_refresh()

func _refresh() -> void:
	var s := _shown
	var faith := Religion.path_of(s.religion)
	_title.text = s.title
	var lines := PackedStringArray([
		s.type_name(),
		"Population: " + Settlement.commas(s.population),
		"Farmland: %s hectares" % Settlement.commas(s.farmland_hectares),
		"",
		"Religion: %s %s" % [faith[0], faith[1].to_lower()],
		"    " + faith[2],
		"",
		"Food: %s tonnes" % Settlement.commas(s.food),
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
		weekly.append("In the zone of " + s.overlord.title)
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
