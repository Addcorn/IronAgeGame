class_name ObjectivesPanel
extends VBoxContainer
## The "Objectives" drop-down on the main map: your city's goals and your
## house's, with their steps. Click the button to open or close it.

## The running game.
var _game: TerrainGame
## The button that opens and closes the list.
var _tab := Button.new()
## The open list.
var _sheet := PanelContainer.new()
## Scrolls a long list.
var _scroll := ScrollContainer.new()
## Its headings and goals.
var _list := VBoxContainer.new()

## Builds the button and the hidden list.
func setup(game: TerrainGame) -> void:
	_game = game
	position = Vector2(180, TopBar.HEIGHT + 10.0)
	_tab.text = "Objectives  ▾"
	_tab.focus_mode = Control.FOCUS_NONE
	_tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_tab.pressed.connect(toggle)
	add_child(_tab)
	_sheet.custom_minimum_size.x = 420.0
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_sheet.add_child(_scroll)
	_sheet.visible = false
	add_child(_sheet)

## Shows the button only while a house is being played.
func _process(_delta: float) -> void:
	visible = _game.family != null and not _game.hud.covered() and not _game.hud.panel.visible \
		and not _game.advisor.visible

## Opens the list afresh, or closes it.
func toggle() -> void:
	_sheet.visible = not _sheet.visible
	_tab.text = "Objectives  ▴" if _sheet.visible else "Objectives  ▾"
	if _sheet.visible:
		refresh()

## Writes out the goals of your city and house.
func refresh() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var home := _game.family.home
	var title := home.title
	if Scenario.active():
		var nation := Histories.nation(home)
		if nation.name != home.title:
			title = "%s (%s)" % [home.title, nation.name]
	_line("Each step pays a little; a whole goal pays more.", 12, Color(1, 1, 1, 0.6))
	_section(title, _game.objectives.city_goals())
	_section(_game.family.title(), _game.objectives.house_goals())
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y,
		_game.get_viewport_rect().size.y - TopBar.HEIGHT - 150.0)

## One heading, its goals and their steps.
func _section(title: String, goals: Array) -> void:
	var head := Label.new()
	head.text = title
	UiTheme.heading(head, 18)
	_list.add_child(head)
	for goal: Dictionary in goals:
		var met: bool = _game.objectives.done.has(goal.key)
		var tally := "" if goal.steps.is_empty() else "  (%d of %d)" % [_game.objectives.count(goal), goal.steps.size()]
		_line(("✔  " if met else "•  ") + goal.title + tally, 14, Color("9fdc8f") if met else Color.WHITE)
		if met:
			continue
		for n in goal.steps.size():
			var so: bool = _game.objectives.done.has(Objectives.step_key(goal, n))
			_line("       %s %s" % ["✔" if so else "–", goal.steps[n].text], 13,
				Color("9fdc8f") if so else Color(1, 1, 1, 0.7))

## A line of the list.
func _line(words: String, points: int, colour: Color) -> void:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 400.0
	label.add_theme_font_size_override("font_size", points)
	label.modulate = colour
	_list.add_child(label)
