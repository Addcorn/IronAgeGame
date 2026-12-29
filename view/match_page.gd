class_name MatchPage
extends PanelContainer
## Searching for a husband or wife for one of your house.

## Most candidates listed at once.
const SHOWN := 40
## Names of the sort orders.
const SORTS := ["Likeliest first", "Youngest first", "Nearest first", "By name"]

## The running game.
var _game: TerrainGame
## Page heading.
var _title := Label.new()
## Which of your family is looking.
var _who := OptionButton.new()
## Name search box.
var _search := LineEdit.new()
## Filter by where they come from.
var _source := OptionButton.new()
## Filter by trait.
var _trait := OptionButton.new()
## Youngest age shown.
var _from_age := SpinBox.new()
## Oldest age shown.
var _to_age := SpinBox.new()
## Filter by distance.
var _distance := OptionButton.new()
## Sort order.
var _sort := OptionButton.new()
## How many were found.
var _count := Label.new()
## The result rows.
var _rows := VBoxContainer.new()
var _people: Array = []   ## who of your house is free
var _found: Array = []    ## every match for the chosen one
var _only: Variant = null ## a Family or Settlement to keep to, if opened from one

## Builds the page.
func setup(game: TerrainGame) -> void:
	_game = game
	var back := UiTheme.box(UiTheme.WOOD, UiTheme.BRONZE, 2, 6.0, 6)
	back.bg_color.a = 1.0
	back.set_content_margin_all(16.0)
	add_theme_stylebox_override("panel", back)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var top := HBoxContainer.new()
	UiTheme.heading(_title, 28)
	_title.text = "Arrange a marriage"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var shut := Button.new()
	shut.text = "Close"
	shut.focus_mode = Control.FOCUS_NONE
	shut.pressed.connect(hide)
	top.add_child(shut)
	column.add_child(top)
	column.add_child(HSeparator.new())

	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation", 12)
	column.add_child(filters)
	_labelled(filters, "For", _who)
	_who.item_selected.connect(func(_i: int) -> void: _look())
	_search.placeholder_text = "Name or house"
	_search.custom_minimum_size.x = 200.0
	_search.text_changed.connect(func(_t: String) -> void: refresh())
	_labelled(filters, "Search", _search)
	_source.add_item("Anywhere")
	for entry_name: String in Matches.SOURCES.values():
		_source.add_item(entry_name)
	_labelled(filters, "From", _source)
	_trait.add_item("Any trait")
	for tag: String in Traits.ALL:
		_trait.add_item(tag)
	_labelled(filters, "Trait", _trait)
	for box: SpinBox in [_from_age, _to_age]:
		box.max_value = 200
		box.value_changed.connect(func(_v: float) -> void: refresh())
	_to_age.value = 200
	_labelled(filters, "Age from", _from_age)
	_labelled(filters, "to", _to_age)
	for item: String in ["Any distance", "Within 25 km", "Within 50 km", "Within 100 km"]:
		_distance.add_item(item)
	_labelled(filters, "Distance", _distance)
	for item: String in SORTS:
		_sort.add_item(item)
	_labelled(filters, "Order", _sort)
	for list: OptionButton in [_source, _trait, _distance, _sort]:
		list.item_selected.connect(func(_i: int) -> void: refresh())
	for list: OptionButton in [_who, _source, _trait, _distance, _sort]:
		list.focus_mode = Control.FOCUS_NONE
	column.add_child(_count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 10.0
	offset_right = -10.0
	offset_top = TopBar.HEIGHT + 10.0
	offset_bottom = -66.0
	hide()

## Adds a labelled control to a row.
func _labelled(row: Container, text: String, control: Control) -> void:
	var pair := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	pair.add_child(label)
	pair.add_child(control)
	row.add_child(pair)

## "person" is the one to marry, if already chosen; "only" keeps the search to
## one house or town.
func open(person: Person = null, only: Variant = null) -> void:
	_people = _game.household.unmarried()
	_who.clear()
	for p: Person in _people:
		_who.add_item("%s, %d" % [p.name, p.age(_game.clock.week)])
	if person != null and person in _people:
		_who.select(_people.find(person))
	_only = only
	_search.text = only.name if only is Family else (only.title if only is Settlement else "")
	_source.select(0)
	_trait.select(0)
	_distance.select(0)
	show()
	_look()

## Finds candidates again for the chosen person.
func _look() -> void:
	_found = [] if _people.is_empty() else Matches.find(_game, _people[_who.selected])
	refresh()

## The matches that pass the filters, in the chosen order.
func shown() -> Array:
	var week := _game.clock.week
	var text := _search.text.strip_edges().to_lower()
	var source: String = "" if _source.selected == 0 else Matches.SOURCES.keys()[_source.selected - 1]
	var tag := "" if _trait.selected == 0 else _trait.get_item_text(_trait.selected)
	var limit: float = [INF, 25.0, 50.0, 100.0][_distance.selected]
	var out := _found.filter(func(m: Dictionary) -> bool:
		var p: Person = m.person
		var age := p.age(week)
		return (text == "" or text in ("%s %s %s" % [p.name, m.kin, m.to.title]).to_lower()) \
			and (source == "" or m.source == source) and (tag == "" or p.has_trait(tag)) \
			and age >= int(_from_age.value) and age <= int(_to_age.value) and m.km <= limit)
	match _sort.selected:
		0: out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var x := Matches.chance(_game, a)
			var y := Matches.chance(_game, b)
			return x > y if x != y else a.km < b.km)
		1: out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.person.born > b.person.born)
		2: out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.km < b.km)
		3: out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.person.name < b.person.name)
	return out

## Applies the filters and redraws the rows.
func refresh() -> void:
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	if _people.is_empty():
		_count.text = "No one of your house is old enough and free to marry."
		return
	var matches := shown()
	_count.text = "%d of %d shown. Dowry %d drachmae; you have %s." % [mini(matches.size(), SHOWN), matches.size(),
		Config.DOWRY, Settlement.commas(int(_game.household.treasury))]
	var week := _game.clock.week
	var mine: Person = _people[_who.selected]
	for m: Dictionary in matches.slice(0, SHOWN):
		var p: Person = m.person
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(PlaceholderArt.thumb(p, p.age(week)))
		var about := Label.new()
		var tags := ", ".join(PackedStringArray(p.traits)).to_lower()
		about.text = "%s, %d%s\n%s of %s, %d km (%s)" % [p.name, p.age(week), "" if tags == "" else " - " + tags,
			m.kin, m.to.title, roundi(m.km), Matches.SOURCES[m.source].to_lower()]
		about.custom_minimum_size.x = 620.0
		row.add_child(about)
		var order := Matches.order(m, mine.name)
		var q := _game.household.quote("marry", order)
		var odds := Label.new()
		odds.text = "Likely yes: %d%%\n%s" % [roundi(Matches.chance(_game, m) * 100.0),
			"In your own city" if q.days == 0.0 else \
			("A day away" if q.days <= 1.0 else "%d days away" % ceili(q.days))]
		odds.custom_minimum_size.x = 180.0
		row.add_child(odds)
		var send := Button.new()
		send.text = "Propose"
		send.focus_mode = Control.FOCUS_NONE
		send.disabled = not q.ok
		send.tooltip_text = q.why
		send.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		send.pressed.connect(func() -> void:
			_game.hud.confirm("Propose a match", "Offer %s in marriage to %s of %s?\nThe dowry is %d drachmae. They are likely to say yes: %d%%." % [
				mine.name, m.person.name, m.to.title, q.cost, roundi(Matches.chance(_game, m) * 100.0)], m.person,
				"Send the offer", func() -> void:
					if _game.household.send("marry", order):
						hide()))
		row.add_child(send)
		_rows.add_child(row)
