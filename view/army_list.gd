class_name ArmyList
extends PanelContainer
## Right-hand side: your armies, those coming for your city, and any at sea.
## Click one to go to it; Ctrl+click for a quick view.

## The running game.
var _game: TerrainGame
## The list's rows.
var _rows := VBoxContainer.new()
## Scrolls the rows.
var _scroll := ScrollContainer.new()
## What is listed now, so it is only rebuilt on a change.
var _shown := ""

## Builds the list.
func setup(game: TerrainGame) -> void:
	_game = game
	custom_minimum_size.x = Config.MINIMAP_SIZE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	add_child(_scroll)
	position = Vector2(0, TopBar.HEIGHT + Config.MINIMAP_SIZE + 20.0)

## Whether an army is on the water.
func _at_sea(army: Dictionary) -> bool:
	var tile := Vector2i(_game.war.position_of(army, _game.clock.day()))
	return _game.map.has_cell(tile) and _game.is_sea(tile)

## A word for what an army is doing.
func _state(army: Dictionary) -> String:
	if _game.war.at_home(army):
		return "at home"
	return {"march": "marching", "battle": "fighting", "raid": "raiding", "siege": "besieging", "return": "going home",
		"hold": "waiting"}[army.phase]

## [heading, armies] pairs.
func groups() -> Array:
	var war := _game.war
	var mine := []
	var fleets := []
	var foes := []
	for army: Dictionary in war.armies:
		if war.is_mine(army):
			(fleets if _at_sea(army) else mine).append(army)
		elif war.town(army.target) == _game.family.home and army.phase != "return" and _game.scouting.army_seen(army):
			foes.append(army)
	var found := [["Armies", mine], ["Navies", fleets]]
	if not foes.is_empty():
		found.append(["Against your city", foes])
	return found

## Called every frame; rebuilds only when something has changed.
func refresh() -> void:
	position.x = get_viewport_rect().size.x - size.x - 10.0
	if _game.war == null or _game.family == null:
		return
	var list := groups()
	var now := str(list.map(func(g: Array) -> Array: return g[1].map(func(a: Dictionary) -> String:
		return "%d %d %s %s %d" % [a.id, a.men, _state(a), ArmySides.words(_game.war, a, _game.clock.day()),
			int(_game.hud.selected == int(a.id))]))) \
		+ str(_game.fleets.mine().map(func(f: Dictionary) -> String: return "%d %d %s" % [f.id, f.ships, f.order]))
	if now == _shown:
		return
	_shown = now
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for group: Array in list:
		var heading := Label.new()
		heading.text = group[0]
		UiTheme.heading(heading, 16)
		_rows.add_child(heading)
		if group[0] == "Navies":
			for f: Dictionary in _game.fleets.mine():
				_rows.add_child(_fleet_row(f))
		if group[1].is_empty() and (group[0] != "Navies" or _game.fleets.mine().is_empty()):
			var none := Label.new()
			none.text = "None at sea." if group[0] == "Navies" else "None in the field."
			none.add_theme_font_size_override("font_size", 13)
			none.add_theme_color_override("font_color", UiTheme.FADED)
			_rows.add_child(none)
		for army: Dictionary in group[1]:
			_rows.add_child(_row(army))
	_scroll.custom_minimum_size.y = minf(_rows.get_combined_minimum_size().y,
		maxf(get_viewport_rect().size.y - position.y - 160.0, 120.0))
	reset_size()

## The button for one of your fleets.
func _fleet_row(f: Dictionary) -> Button:
	var id := int(f.id)
	var row := Button.new()
	row.text = "Fleet: %d ships, %s" % [int(f.ships), {"station": "at anchor", "hunt": "hunting",
		"blockade": "blockading", "return": "coming home"}[f.order]]
	row.tooltip_text = "Click to go to it and give orders."
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.focus_mode = Control.FOCUS_NONE
	row.add_theme_font_size_override("font_size", 13)
	row.pressed.connect(func() -> void:
		var found := _game.fleets.find(id)
		if not found.is_empty():
			_game.hud.world_map.visible = false
			_game.focus_camera(Vector2i(_game.fleets.position_of(found, _game.clock.day())))
			ArmyWindows.fleet(_game, id))
	return row

## The button for one army.
func _row(army: Dictionary) -> Button:
	var id := int(army.id)
	var row := Button.new()
	row.text = Ours.mark("%s: %s, %s" % [_game.war.town(army.home).title, Settlement.commas(int(army.men)), _state(army)],
		_game.war.town(army.home))
	var against := ArmySides.words(_game.war, army, _game.clock.day())
	if against != "":
		row.text += "\n      " + against
	row.tooltip_text = "Click to go to it. Ctrl+click for a quick view."
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.toggle_mode = true
	row.button_pressed = _game.hud.selected == id
	row.focus_mode = Control.FOCUS_NONE
	row.add_theme_font_size_override("font_size", 13)
	row.set_meta("subject", {"army": id})
	row.pressed.connect(func() -> void:
		_shown = ""  # redraw the lit row
		if Hud._ctrl_held():
			quick(id)
		else:
			go_to(id))
	return row

## Centres the view on an army.
func go_to(id: int) -> void:
	_game.hud.world_map.visible = false
	_game.hud.show_armies(_game.war.find(id))

## Shows a quick view of an army.
func quick(id: int) -> void:
	var army := _game.war.find(id)
	if army.is_empty():
		return
	var war := _game.war
	var lines := PackedStringArray(["%s men" % Settlement.commas(int(army.men))])
	var against := ArmySides.words(war, army, _game.clock.day())
	if against != "":
		lines.append("Fighting " + against)
	if army.leader != "":
		lines.append("Led by %s, %s" % [army.leader, army.leader_title])
	if army.command != "":
		lines.append("Command: %s" % War.COMMANDS[army.command].to_lower())
	lines.append(ArmyWindows.doing(_game, army))
	lines.append("%d km from your city" % roundi(Household._km(war.position_of(army, _game.clock.day()),
		Vector2(_game.family.home.pos))))
	_game.hud.quick.open({"army": id}, "Army of %s" % war.town(army.home).title, lines,
		"Details and orders", func() -> void: ArmyWindows.army(_game, war.find(id)))
