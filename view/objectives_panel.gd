class_name ObjectivesPanel
extends VBoxContainer
## The "Objectives" drop-down on the main map: your city's goals and your
## house's. Click the button to open or close it.

## The running game.
var _game: TerrainGame
## The button that opens and closes the list.
var _tab := Button.new()
## The open list.
var _sheet := PanelContainer.new()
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
	_sheet.custom_minimum_size.x = 380.0
	_sheet.add_child(_list)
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
	if Scenario.active():
		var nation := Histories.nation(home)
		_section("%s (%s)" % [home.title, nation.name] if nation.name != home.title else home.title, nation.goals)
	else:
		_section(home.title, ["Feed your people", "Grow the city", "Keep your neighbours at bay"])
	_section(_game.family.title(), Histories.family_goals(_game.family))

## One heading and its dot points.
func _section(title: String, goals: Array) -> void:
	var head := Label.new()
	head.text = title
	UiTheme.heading(head, 18)
	_list.add_child(head)
	var body := Label.new()
	body.text = Histories.dots(goals)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 360.0
	body.add_theme_font_size_override("font_size", 14)
	_list.add_child(body)
