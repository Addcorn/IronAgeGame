class_name Hud
extends CanvasLayer
## Everything drawn on top of the map: the top bar and its screens, minimap,
## world map, names, list and info.

## The full-screen map (M).
var world_map := TextureRect.new()
## Name of the world shown in the info box.
var world_name := ""
## The running game.
var game: TerrainGame
## Small map in the corner.
var _minimap := Control.new()
## The box showing what the camera sees, drawn over the minimap's picture.
var _minimap_view := Control.new()
## The minimap's town dots and frame, on top. Drawn only now and then: recording
## hundreds of dots every frame was slow.
var _minimap_marks := Control.new()
## What the marks were last drawn for.
var _minimap_drawn := []
## Bar along the top.
var top_bar := TopBar.new()
## Family, finance and other screens.
var screens := Screens.new()
var page := DetailPage.new()  ## full page on a city, house or person
var _hover := PanelContainer.new()  ## under the minimap
## Text of the info box.
var _hover_text := Label.new()
var _markers := Control.new()     ## settlement names over the main view
var _world_marks := Control.new() ## settlement names over the world map
## List of all settlements (L).
var _list := PanelContainer.new()
var _legend := PanelContainer.new()  ## the raw materials key
## Colour key for the races map.
var _race_key := PanelContainer.new()
var _culture_key := PanelContainer.new()  ## the colours of the culture map
## Side panel about a settlement.
var panel := SettlementPanel.new()
var quick := QuickCard.new()  ## Ctrl+click on a name
var matches := MatchPage.new() ## searching for a husband or wife
var menu := PopupMenu.new()   ## right-click
## Entries of the open right-click menu.
var _menu_actions: Array = []
var selected := -1            ## the army that map clicks give orders to
var retainers := 25          ## how many the +/- buttons are set to raise
## Your goals, in a drop-down at the top left.
var objectives := ObjectivesPanel.new()
## The event log.
var events := EventLog.new()
## The list of armies.
var army_list := ArmyList.new()
## Warning flags under the top bar.
var alerts := AlertBar.new()
## The warning shown while your city is besieged.
var siege_banner := SiegeBanner.new()
var _fort_hits: Array = []       ## [area, fort id] on the main view
## Where each fleet is drawn, on the map and on the world map: [area, id].
var _fleet_hits: Array = []
var _merchant_hits: Array = []  ## [screen rect, merchant id] for each drawn
var _world_fleet_hits: Array = []  ## the same, on the world map
var _world_fort_hits: Array = [] ## the same on the world map
var _info_tab := Button.new()  ## top left: point at it for the world's details
var _windows := Control.new()  ## movable windows
var _hint := Label.new()       ## what a click will do
## What to call when a point is picked on the map.
var _picking := Callable()
var build_what := ""  ## the building being placed by quick build, or ""
## Window waiting for that point.
var _picked_from: EventWindow
var _army_hits: Array = []     ## [area, army id] on the main view
var _middles := {}             ## settlement -> the middle of its streets, in tiles
## Click areas of armies on the world map.
var _world_army_hits: Array = []
var _backdrop := ColorRect.new()  ## behind the world map
## Text of the settlement list.
var _list_text := Label.new()
var _land_hits: Array = []        ## clickable [area, subject] region and area names
var _world_land_hits: Array = []  ## the same on the world map
var _hits: Array = []             ## clickable [area, settlement] on the main view
var _world_hits: Array = []       ## the same on the world map

## Builds the interface.
func setup(p_game: TerrainGame, overview_texture: Texture2D) -> void:
	game = p_game
	# Any button made without hover text is given one, if its words are known.
	var fill := func(node: Node) -> void: Tips.fill.call_deferred(node)
	game.get_tree().node_added.connect(fill)
	tree_exiting.connect(func() -> void: game.get_tree().node_added.disconnect(fill))
	world_map.texture = overview_texture
	world_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	world_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_map.visible = false
	_backdrop.color = UiTheme.BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(world_map)
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_map.offset_top = TopBar.HEIGHT
	_make_minimap()
	_make_hover()
	_make_legend()
	_make_race_key()
	_make_culture_key()
	_make_settlement_ui()
	add_child(panel)
	panel.setup(game.manager, game.influence, game.diplomacy, game.world.deposits)
	panel.name_clicked.connect(func(subject: Variant) -> void:
		# Ctrl looks without leaving the map; a plain click opens the page.
		if _ctrl_held():
			if subject is Settlement:
				game.focus_on(subject)
			else:
				quick_view(subject)
		else:
			show_page(subject))
	Ours.game = game
	add_child(army_list)
	army_list.setup(game)
	add_child(alerts)
	alerts.setup(game)
	add_child(siege_banner)
	siege_banner.setup(game)
	add_child(events)
	events.setup(game)
	add_child(objectives)
	objectives.setup(game)
	add_child(screens)  # over the map and panels, under the bar
	screens.setup(game)
	add_child(page)  # over the screens too
	page.setup(game)
	screens.subject_pressed.connect(show_page)
	add_child(matches)
	matches.setup(game)
	add_child(menu)
	menu.id_pressed.connect(_on_menu)
	menu.theme = UiTheme.theme()
	add_child(quick)  # over every page
	quick.setup(show_page)
	var strip := CenterContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strip.offset_top = TopBar.HEIGHT + 48.0  # below the warning flags
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.06, 0.04, 0.9)
	back.set_content_margin_all(6.0)
	back.set_corner_radius_all(6)
	_hint.add_theme_stylebox_override("normal", back)
	strip.add_child(_hint)
	add_child(_windows)
	_windows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_windows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color", UiTheme.INK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_font_size_override("font_size", 18)
	add_child(top_bar)
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size.y = TopBar.HEIGHT
	top_bar.screen_pressed.connect(toggle_screen)
	screens.changed.connect(top_bar.mark)
	screens.show_on_map.connect(game.focus_on)
	for child in get_children():
		if child is Control:
			child.theme = UiTheme.theme()

## A screen point as the marks on the showing map count it. The world map
## starts below the top bar, so its marks do too.
func _on_marks(point: Vector2) -> Vector2:
	return point - _world_marks.global_position if world_map.visible else point

## The settlement whose dot or name is at this point on screen, or null.
func settlement_at_screen(point: Vector2) -> Settlement:
	var hits := _world_hits if world_map.visible else _hits
	for i in range(hits.size() - 1, -1, -1):  # the one drawn on top first
		if hits[i][0].has_point(_on_marks(point)):
			return hits[i][1]
	return null

## Whether Ctrl (or Cmd) is held.
static func _ctrl_held() -> bool:
	return Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)

## The small card for anything that has a page.
func quick_view(subject: Variant) -> void:
	var brief := page.brief(subject)
	quick.open(subject, brief[0], brief[1])

## Opens the full page about something.
func show_page(subject: Variant) -> void:
	quick.hide()
	matches.hide()
	_list.visible = false
	panel.hide()
	game.advisor.hide()
	page.close()
	page.open(subject)
	if not game.testing:
		GameLog.write("ACTION", "Page opened: " + _describe(subject))

## A subject's name for the log.
func _describe(subject: Variant) -> String:
	if subject is Settlement:
		return subject.title
	if subject is Family:
		return "house of the " + subject.name
	if subject is Array:
		return "a family member"
	return page.brief(subject)[0]

## True while a full page is hiding the map.
func covered() -> bool:
	return page.visible or matches.visible or screens.current >= 0

## Opens or closes one of the top bar's screens.
func toggle_screen(screen: int) -> void:
	matches.hide()
	page.close()
	_list.visible = false
	panel.hide()
	game.advisor.hide()
	screens.toggle(screen)
	top_bar.mark(screens.current)
	if screens.current >= 0 and not game.testing:
		GameLog.write("ACTION", "Screen opened: " + TopBar.SCREENS[screens.current])

## Shows or hides the world map.
func toggle_world_map() -> void:
	matches.hide()
	screens.close()
	page.close()
	game.advisor.hide()
	world_map.visible = not world_map.visible

## Shows or hides the list of settlements.
func toggle_list() -> void:
	matches.hide()
	screens.close()
	page.close()
	game.advisor.hide()
	_list.visible = not _list.visible
	if _list.visible:
		_fill_list()
		panel.hide()  # they share the same corner

## Opens the side panel on a settlement.
func show_settlement(s: Settlement) -> void:
	matches.hide()
	screens.close()
	page.close()
	game.advisor.hide()
	_list.visible = false
	panel.open(s)
	if not game.testing:
		GameLog.write("ACTION", "Panel opened: " + s.title)

## Opens a screen with its lists set.
func show_screen(screen: int, want := {}) -> void:
	matches.hide()
	page.close()
	_list.visible = false
	panel.hide()
	game.advisor.hide()
	screens.show_with(screen, want)
	top_bar.mark(screens.current)

## Opens the orders screen with a choice already made.
func show_orders(want: Dictionary) -> void:
	show_screen(Screens.ORDERS, want)

## Opens the search for a husband or wife.
func find_match(person: Person = null, only: Variant = null) -> void:
	show_screen(Screens.FAMILY)
	matches.open(person, only)

# ---------- Right-click ----------

## What a control, or anything holding it, stands for. Names and pictures carry it.
static func subject_of(control: Control) -> Variant:
	while control != null:
		if control.has_meta("subject"):
			return control.get_meta("subject")
		control = control.get_parent() as Control
	return null

## Opens the right-click menu for something; false if there is nothing.
func open_menu_for(subject: Variant, at: Vector2) -> bool:
	if subject == null:
		return false
	_menu_actions = Actions.of(game, subject)
	menu.clear()
	menu.add_separator(Ours.mark(Actions.title(game, subject), subject))
	if not (subject is Dictionary and (subject.has("army") or subject.has("orders") or subject.has("fort"))):
		menu.add_item("Open full page", 0)
		menu.set_item_metadata(menu.item_count - 1, subject)
	for i in _menu_actions.size():
		var action: Dictionary = _menu_actions[i]
		var deeds: Array = action.get("deeds", [])
		menu.add_item(action.text + Shame.tag(game, deeds), i + 1)
		if Shame.tag(game, deeds) != "":
			menu.set_item_icon(menu.item_count - 1, Shame.skull())
		menu.set_item_disabled(menu.item_count - 1, not action.ok)
		var tip: String = action.why if action.why != "" else str(action.get("tip", Tips.for_action(action.text)))
		menu.set_item_tooltip(menu.item_count - 1, (tip + Shame.warning(game, deeds)).strip_edges())
	quick.hide()
	menu.reset_size()
	menu.position = Vector2i(at)
	menu.popup()
	return true

## Carries out the menu entry chosen.
func _on_menu(id: int) -> void:
	if id == 0:
		show_page(menu.get_item_metadata(menu.get_item_index(0)))
		return
	_menu_actions[id - 1].run.call()
	screens.refresh()
	page.refresh()

# ---------- Windows ----------

## Shows a movable window, each a little down and right of the last.
## Only one of a kind: asking again brings it forward, or swaps in the new
## subject where the old one stood.
func popup(window: EventWindow) -> EventWindow:
	quick.hide()
	var place: Variant = null
	for other: EventWindow in _windows.get_children():
		if other.is_queued_for_deletion() or other.kind != window.kind:
			continue
		if other.key == window.key:
			if not other.visible:
				cancel_pick()
			other.show()
			other.move_to_front()
			other.opened = Engine.get_process_frames()
			window.free()
			return other
		place = other.position
		other.close()
	var step := 28.0 * (_windows.get_child_count() % 6)
	_offer_quiet.call_deferred(window)  # once we know whether an event brought it
	window.opened = EventWindow.answering if EventWindow.answering >= 0 else Engine.get_process_frames()
	window.closed.connect(func() -> void:
		if window.passive:
			return
		# Looked at once the answer has done its work, which may open another window.
		_answered.call_deferred(window.opened, _ctrl_held()))
	_windows.add_child(window)
	window.reset_size()
	var room := game.get_viewport_rect().size
	window.position = place if place != null else \
		Vector2(room.x * 0.5 - EventWindow.WIDTH * 0.5 + step, TopBar.HEIGHT + 24.0 + step)
	return window

## On a window an event brought, a box to stop that kind pausing the game.
func _offer_quiet(window: EventWindow) -> void:
	if not is_instance_valid(window) or window.passive or not _of_event(window.opened):
		return
	var kind: String = game.clock.stop_kinds.get(window.opened, "")
	if not Household.PAUSE_KINDS.has(kind):
		return
	var tick := CheckBox.new()
	tick.text = "Don't pause for %s again" % String(Household.PAUSE_KINDS[kind]).to_lower()
	tick.tooltip_text = "Turn it back on in the Family screen, under Event log."
	tick.focus_mode = Control.FOCUS_NONE
	tick.add_theme_font_size_override("font_size", 13)
	tick.toggled.connect(func(on: bool) -> void:
		game.household.quiet.erase(kind)
		if on:
			game.household.quiet.append(kind))
	window.add_footer(tick)

## Whether a window belongs to the event now holding the clock.
func _of_event(opened: int) -> bool:
	return game.clock.stop_frames.has(opened)

## Whether any of that event's windows is still waiting for an answer.
func event_waiting() -> bool:
	return _windows.get_children().any(func(w: EventWindow) -> bool:
		return not w.is_queued_for_deletion() and not w.passive and _of_event(w.opened))

## When the last of an event's windows is answered time runs again, unless
## Ctrl was held, which leaves it paused.
func _answered(opened: int, stay: bool) -> void:
	if not _of_event(opened) or event_waiting():
		return
	if stay:
		game.clock.set_speed(0)
	else:
		game.clock.carry_on()

## Asks before doing something.
func confirm(title: String, text: String, picture: Variant, yes: String, run: Callable) -> EventWindow:
	var window := EventWindow.new(title, picture)
	window.key = text
	window.text(text)
	window.choice(yes, func() -> void:
		run.call()
		screens.refresh()
		if page.visible:
			page.refresh())
	window.choice("Cancel", Callable())
	return popup(window)

## Closes the window on top. False if there is none.
func close_window() -> bool:
	for i in range(_windows.get_child_count() - 1, -1, -1):
		var window := _windows.get_child(i) as EventWindow
		if window != null and window.visible and not window.is_queued_for_deletion():
			window.close()
			return true
	return false

# ---------- Armies and picking on the map ----------

## Clears the way to the map, then waits for a click. "from" is hidden meanwhile.
func pick(prompt: String, from: EventWindow, then: Callable) -> void:
	_picking = then
	_picked_from = from
	if from != null:
		from.hide()
	_clear_view()
	_hint.text = prompt + " (Esc to cancel)"

## Whether a point on the map is being asked for.
func picking() -> bool:
	return _picking.is_valid()

## Gives up asking for a point.
func cancel_pick() -> void:
	_picking = Callable()
	if is_instance_valid(_picked_from):
		_picked_from.show()
	_hint.text = ""

## Starts placing a building: click cities to order it.
func start_building(what: String) -> void:
	_clear_view()
	build_what = what
	_hint.text = "Click a ringed city to build a %s there. Esc to stop." % what.to_lower()
	redraw()

## Leaves quick build.
func stop_building() -> void:
	build_what = ""
	_hint.text = ""
	redraw()

## Rings the cities that could take the building being placed.
func _draw_build_rings(canvas: Control, hits: Array) -> void:
	if build_what == "":
		return
	for hit: Array in hits:
		if QuickBuild.suits(hit[1], build_what):
			var box: Rect2 = hit[0]
			canvas.draw_arc(box.get_center(), maxf(box.size.y * 0.7, 11.0), 0.0, TAU, 24, UiTheme.GOLD, 2.5, true)

## Closes everything covering the map.
func _clear_view() -> void:
	matches.hide()
	screens.close()
	page.close()
	panel.hide()
	game.advisor.hide()
	_list.visible = false
	top_bar.mark(screens.current)

## Puts the map on screen with this army chosen.
func show_armies(army: Dictionary) -> void:
	if army.is_empty():
		return
	_clear_view()
	select_army(int(army.id))
	if not world_map.visible:
		game.focus_camera(Vector2i(game.war.position_of(army, game.clock.day())))
	redraw()

## Picks out an army.
func select_army(id: int) -> void:
	selected = id
	redraw()

## The army drawn at this point on screen, or an empty one.
func army_at_screen(point: Vector2) -> Dictionary:
	var hits := _world_army_hits if world_map.visible else _army_hits
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(_on_marks(point)):
			return game.war.find(hits[i][1])
	return {}

## The map tile under a screen position.
func tile_at_screen(point: Vector2) -> Vector2i:
	if world_map.visible:
		var fit := map_rect(_world_marks.size)
		return Vector2i((point - _world_marks.global_position - fit.position) / fit.size * Vector2(Config.MAP_SIZE))
	var world := game.get_viewport().get_canvas_transform().affine_inverse() * point
	return game.local_to_map(game.to_local(world))

## The town under a screen position, or null.
func _town_under(point: Vector2) -> Settlement:
	var s := settlement_at_screen(point)
	if s == null and not world_map.visible:
		s = game.manager.at(tile_at_screen(point))
	return s

## Handles clicks on the map and on names.
func _input(event: InputEvent) -> void:
	if game == null or game.household == null or not (event is InputEventMouseButton and event.pressed):
		return
	var over := get_viewport().gui_get_hovered_control()
	var on_map := over == null and not covered()
	var handled := false
	if event.button_index == MOUSE_BUTTON_LEFT and on_map:
		handled = _click_land_name(event.position) or _click_viewpoint(event.position) \
			or _left_on_map(event.position)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if picking():
			cancel_pick()
			handled = true
		elif build_what != "":
			stop_building()
			handled = true
		else:
			handled = open_menu_for(_subject_at(event.position, over, on_map), event.position)
	if handled:
		get_viewport().set_input_as_handled()

## On the leagues and war maps a click takes a city's point of view (Ctrl
## still opens its quick view); a click on open country goes back.
func _click_viewpoint(point: Vector2) -> bool:
	if game.renderer.mode not in [MapRenderer.LEAGUES, MapRenderer.WAR] or picking() or selected >= 0 \
			or _ctrl_held() or not army_at_screen(point).is_empty():
		return false
	var town := _town_under(point)
	game.look_from(town)
	return town != null

## Names whose view is shown under the minimap.
func _bloc_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if game.leagues == null or game.family == null:
		return lines
	if game.renderer.mode == MapRenderer.WAR:
		var me := game.leagues.nation(game.viewpoint if game.viewpoint != null else game.family.home)
		var foes := game.leagues.enemies(me)
		lines.append("As %s sees it" % me.title)
		if foes.is_empty():
			lines.append("At peace")
		else:
			lines.append("At war with %d, beside %d" % [foes.size(), game.leagues.comrades(me).size()])
	elif game.viewpoint != null:
		var shown := game.leagues.bloc(game.viewpoint)
		lines.append("%s: %s" % [game.viewpoint.title, "stands alone" if shown.is_empty() else shown[0]])
	return lines

## Picking a point, choosing an army, or ordering the chosen one.
func _left_on_map(point: Vector2) -> bool:
	var tile := tile_at_screen(point)
	if picking():
		var then := _picking
		var town := _town_under(point)
		cancel_pick()
		then.call(tile, town)
		return true
	var there := army_at_screen(point)
	var mine := game.war.find(selected)
	if build_what != "":
		var city := _town_under(point)
		if city != null:
			game.toolbar.say(QuickBuild.build(game, city, build_what))
			redraw()
		return true
	if there.is_empty() and fleet_at_screen(point) >= 0:
		ArmyWindows.fleet(game, fleet_at_screen(point))
		return true
	if not there.is_empty() and game.war.is_mine(there) and int(there.id) != selected:
		select_army(int(there.id))
		ArmyWindows.army(game, there)  # its units, as soon as you click it
		return true
	if there.is_empty() and mine.is_empty() and merchant_at_screen(point) >= 0:
		ArmyWindows.merchant(game, merchant_at_screen(point))
		return true
	if there.is_empty() and mine.is_empty() and fort_at_screen(point) >= 0:
		ArmyWindows.fort(game, fort_at_screen(point))
		return true
	if mine.is_empty() or not game.war.commandable(mine):
		if there.is_empty():
			select_army(-1)
			return false
		ArmyWindows.army(game, there)
		return true
	if not there.is_empty():
		if int(there.id) == selected:
			ArmyWindows.army(game, mine)
		else:
			ArmyWindows.send(game, mine, {"kind": "destroy", "army": int(there.id)})
		return true
	if mine.phase == "return":
		return false
	var town := _town_under(point)
	var objective := {"kind": "move", "at": [tile.x, tile.y]}
	if town != null:
		objective = {"kind": "move", "town": game.settlements.find(town)}
	elif not game.map.has_cell(tile) or game.is_sea(tile):
		return false
	ArmyWindows.send(game, mine, objective)
	return true

## What is under a screen position: an army, place, person or other subject.
func _subject_at(point: Vector2, over: Control, on_map: bool) -> Variant:
	if not on_map:
		return subject_of(over)
	var there := army_at_screen(point)
	var mine := game.war.find(selected)
	var town := _town_under(point)
	if not mine.is_empty() and game.war.commandable(mine) and (there.is_empty() or int(there.id) != selected):
		var tile := tile_at_screen(point)
		return {"orders": selected, "town": town, "at": [tile.x, tile.y],
			"enemy": -1 if there.is_empty() or game.war.is_mine(there) else int(there.id)}
	if not there.is_empty():
		return {"army": int(there.id)}
	if fort_at_screen(point) >= 0:
		return {"fort": fort_at_screen(point)}
	return town

## Called every frame.
func refresh() -> void:
	var _p := Profiler.fn("Hud.refresh")
	if selected >= 0 and game.war.find(selected).is_empty():
		selected = -1
	if not picking():
		var chosen := game.war.find(selected) if game.war != null and not covered() else {}
		_hint.text = "" if chosen.is_empty() else ("Army of %s, %d men: left-click to send it, right-click for orders, Esc to let go" % [
			game.war.town(chosen.home).title, chosen.men] if game.war.commandable(chosen) else "")
	_hint.visible = _hint.text != ""
	_backdrop.visible = world_map.visible or page.visible  # a page hides the map
	_minimap.visible = not world_map.visible and not covered()
	army_list.visible = not covered()
	events.visible = not covered()
	if not covered():
		army_list.refresh()
		events.refresh()
		alerts.refresh()
		siege_banner.refresh()
	else:
		alerts.visible = false
		siege_banner.visible = false
	_markers.visible = not world_map.visible
	_legend.visible = game.renderer.mode == 7 and not covered() \
		and not panel.visible and not _list.visible \
		and not game.advisor.visible
	_race_key.visible = game.renderer.mode == 9 and not covered() \
		and not panel.visible and not _list.visible \
		and not game.advisor.visible
	_culture_key.visible = game.renderer.mode == MapRenderer.CULTURES and not covered() \
		and not panel.visible and not _list.visible \
		and not game.advisor.visible
	_update_info()

## Called when the camera or unit has moved.
func redraw() -> void:
	_markers.queue_redraw()
	_minimap.queue_redraw()
	_minimap_view.queue_redraw()
	# Home, the size or the world changing shows at once; towns within half a second.
	var shown := [game.family.home if game.family != null else null, _minimap.size,
		game.settlements.size(), Time.get_ticks_msec() / 500]
	if shown != _minimap_drawn:
		_minimap_drawn = shown
		_minimap_marks.queue_redraw()

## Top right corner. Shows the unit (red) and what the camera can see (white).
func _make_minimap() -> void:
	add_child(_minimap)
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# A wide world gets a wider, shallower minimap.
	var aspect := float(Config.MAP_SIZE.x) / Config.MAP_SIZE.y
	var shown := Vector2(Config.MINIMAP_SIZE, Config.MINIMAP_SIZE) if aspect <= 1.0 else \
		Vector2(Config.MINIMAP_SIZE * 1.6, Config.MINIMAP_SIZE * 1.6 / aspect)
	_minimap.offset_left = -shown.x - 10.0
	_minimap.offset_top = TopBar.HEIGHT + 10.0
	_minimap.offset_right = -10.0
	_minimap.offset_bottom = TopBar.HEIGHT + shown.y + 10.0
	_minimap.draw.connect(_draw_minimap)
	_minimap.gui_input.connect(_on_minimap_input)
	for sheet: Control in [_minimap_view, _minimap_marks]:
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_minimap.add_child(sheet)
		sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minimap_view.draw.connect(_draw_minimap_view)
	_minimap_marks.draw.connect(_draw_minimap_marks)

## Draws the minimap's picture of the world.
func _draw_minimap() -> void:
	var _p := Profiler.fn("Hud._draw_minimap")
	_minimap.draw_texture_rect(world_map.texture, Rect2(Vector2.ZERO, _minimap.size), false)

## Draws the box showing what the camera sees.
func _draw_minimap_view() -> void:
	var _p := Profiler.fn("Hud._draw_minimap_view")
	var to_minimap := _minimap.size / Vector2(Config.MAP_SIZE * Config.TILE)
	var view := game.get_viewport_rect().size / game._camera.zoom
	var centre := game._camera.get_screen_center_position()
	_minimap_view.draw_rect(Rect2((centre - view / 2.0) * to_minimap, view * to_minimap), Color.WHITE, false, 1.0)

## Draws the towns, your home and the frame.
func _draw_minimap_marks() -> void:
	var _p := Profiler.fn("Hud._draw_minimap_marks")
	var area := Rect2(Vector2.ZERO, _minimap.size)
	var to_minimap := _minimap.size / Vector2(Config.MAP_SIZE * Config.TILE)
	for s in game.towns():
		if s.type >= 3:
			_minimap_marks.draw_circle(game.map_to_local(s.pos) * to_minimap, 2.0, Color(Config.SETTLEMENT_TYPES[s.type][6]))
	if game.family != null:  # where home is
		_minimap_marks.draw_circle(game.map_to_local(game.family.home.pos) * to_minimap, 3.0, Color.RED)
	_minimap_marks.draw_rect(area, UiTheme.INK, false, 6.0)
	_minimap_marks.draw_rect(area, UiTheme.GOLD, false, 2.0)

## Moves the camera when the minimap is clicked or dragged.
func _on_minimap_input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragged: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if clicked or dragged:
		game.move_camera(event.position / _minimap.size * Vector2(Config.MAP_SIZE * Config.TILE))

## Creates the settlement markers, panel, list and info box.
func _make_settlement_ui() -> void:
	for overlay in [_markers, _world_marks]:
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_markers)
	move_child(_markers, 0)  # underneath the world map and minimap
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.draw.connect(_draw_markers)
	world_map.add_child(_world_marks)
	_world_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_marks.draw.connect(_draw_world_marks)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list_text)
	_list.add_child(scroll)
	_list.position = Vector2(10, TopBar.HEIGHT + 10.0)
	_list.visible = false
	add_child(_list)

## Armies: a square with the number of men, blue for yours, red for the rest.
## The chosen one is ringed, with the road still ahead of it.
func _draw_armies(canvas: Control, place: Callable) -> void:
	var _p := Profiler.fn("Hud._draw_armies")
	var day := game.clock.day()
	var hits := _world_army_hits if canvas == _world_marks else _army_hits
	hits.clear()
	var watchers := game.scouting.watchers() if game.family != null else []
	for army: Dictionary in game.war.armies:
		if game.family != null and not game.scouting.army_seen(army, watchers):
			continue
		var here := game.war.position_of(army, day)
		var p: Vector2 = place.call(here)
		if game.manager.at(Vector2i(here)) != null:
			p.y -= 20.0  # clear of the town's name
		var foe := ArmySides.foe(game.war, army, day)
		if int(army.id) == selected:
			if foe != null:  # a red dashed line to whom it is set against
				canvas.draw_dashed_line(p, place.call(Vector2(foe.pos)), ArmySides.AGAINST_YOU, 2.5, 10.0)
			if army.phase in ["march", "return"] and army.path.size() > 1:
				var share := clampf((day - army.from) / maxf(army.until - army.from, 0.01), 0.0, 1.0)
				var total := 0.0
				for i in army.path.size() - 1:
					total += Vector2(army.path[i][0], army.path[i][1]).distance_to(Vector2(army.path[i + 1][0], army.path[i + 1][1]))
				var ahead := PackedVector2Array([p])
				var walked := 0.0
				for i in range(1, army.path.size()):
					walked += Vector2(army.path[i - 1][0], army.path[i - 1][1]).distance_to(Vector2(army.path[i][0], army.path[i][1]))
					if walked > total * share:
						ahead.append(place.call(Vector2(army.path[i][0], army.path[i][1])))
				if ahead.size() > 1:
					canvas.draw_polyline(ahead, UiTheme.GOLD, 2.5)
					canvas.draw_circle(ahead[-1], 5.0, UiTheme.GOLD)
			canvas.draw_arc(p, 17.0, 0.0, TAU, 32, UiTheme.GOLD, 3.0)
		if army.has("then") and not army.muster.is_empty():  # the muster flag
			canvas.draw_line(p + Vector2(-9, -8), p + Vector2(-9, -28), Color.BLACK, 3.0)
			canvas.draw_rect(Rect2(p + Vector2(-8, -28), Vector2(14, 9)), UiTheme.GOLD)
		if army.phase == "battle":  # crossed swords above those fighting
			for side in [-1.0, 1.0]:
				canvas.draw_line(p + Vector2(-9 * side, -28), p + Vector2(9 * side, -11), Color.BLACK, 5.0)
				canvas.draw_line(p + Vector2(-9 * side, -28), p + Vector2(9 * side, -11), Color.WHITE, 2.0)
		var box := Rect2(p - Vector2(8, 8), Vector2(16, 16))
		canvas.draw_rect(box, ArmySides.colour(game, army))
		canvas.draw_rect(box, Color.BLACK, false, 2.0)
		hits.append([box.grow(5.0), int(army.id)])
		var font := canvas.get_theme_default_font()
		var label := str(int(army.men))
		canvas.draw_string_outline(font, p + Vector2(11, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
		canvas.draw_string(font, p + Vector2(11, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		# Whom it is fighting, under the numbers. The world map only says so for your own quarrels.
		if foe != null and (canvas != _world_marks or int(army.id) == selected
				or game.family == null or ArmySides.concerns_you(game, army)):
			var against := "vs %s" % foe.title
			canvas.draw_string_outline(font, p + Vector2(11, 19), against, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
			canvas.draw_string(font, p + Vector2(11, 19), against, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffb4a8"))

## Your riders and ships: a pale diamond at where each one has got to.
func _draw_messengers(canvas: Control, place: Callable) -> void:
	var _p := Profiler.fn("Hud._draw_messengers")
	if game.household == null:
		return
	if canvas != _world_marks and game._camera.zoom.x >= Caravans.SEEN_ZOOM:
		_draw_caravans(canvas, place)
	_draw_forts(canvas, place)
	_draw_burns(canvas, place)
	_draw_fleets(canvas, place)
	_draw_armies(canvas, place)
	for herald: Dictionary in game.dispatches.list:
		var spot: Vector2 = place.call(Dispatches.position_of(herald, game.clock.day()))
		if _near_screen(canvas, spot):
			var flag := Color("ff5a4a") if herald.kind == "declare" else Color("c79bff")
			var outline := PackedVector2Array([spot + Vector2(0, -8), spot + Vector2(8, 0), spot + Vector2(0, 8),
				spot + Vector2(-8, 0), spot + Vector2(0, -8)])
			canvas.draw_colored_polygon(outline.slice(0, 4), flag)
			canvas.draw_polyline(outline, Color.BLACK, 1.5)
	for order: Dictionary in game.household.orders:
		var at := game.household.position_of(order)
		if at.x < 0.0:
			continue
		var p: Vector2 = place.call(at)
		if not _near_screen(canvas, p):
			continue
		var shape := PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)])
		canvas.draw_colored_polygon(shape, Color("8ecbff") if order.by == "ship" else Color("fff3b0"))
		shape.append(shape[0])
		canvas.draw_polyline(shape, Color.BLACK, 1.5)

## Flames over the fields and streets looted in the last few weeks.
func _draw_burns(canvas: Control, place: Callable) -> void:
	var _p := Profiler.fn("Hud._draw_burns")
	var day := game.clock.day()
	var screen := Rect2(Vector2.ZERO, canvas.size).grow(20.0)
	for burn: Dictionary in game.war.burns:
		if day >= burn.until:
			continue
		for spot: Array in burn.get("spots", [burn.at]):
			var p: Vector2 = place.call(Vector2(spot[0], spot[1]))
			if screen.has_point(p):
				PlaceholderArt.flame(canvas, p, 8.0 if canvas == _world_marks else 22.0)

## Whether a point falls on, or just off, what is drawn on.
func _near_screen(canvas: Control, p: Vector2) -> bool:
	return p.x > -60.0 and p.y > -60.0 and p.x < canvas.size.x + 60.0 and p.y < canvas.size.y + 60.0

## Fleets: a hull and square sail, blue for yours, black for pirates.
func _draw_fleets(canvas: Control, place: Callable) -> void:
	var _p := Profiler.fn("Hud._draw_fleets")
	var hits := _world_fleet_hits if canvas == _world_marks else _fleet_hits
	hits.clear()
	var day := game.clock.day()
	var ours: Array = game.fleets.mine()
	var watchers := game.scouting.watchers() if game.family != null else []
	for f: Dictionary in game.fleets.list:
		if f not in ours and game.family != null and not game.scouting.sees(game.fleets.position_of(f, day), watchers):
			continue
		var p: Vector2 = place.call(game.fleets.position_of(f, day))
		if not _near_screen(canvas, p):  # far off points break the drawing of shapes
			continue
		var colour := Color("5aa0ff") if f in ours else (Color("222222") if int(f.home) < 0 else Color("e0554a"))
		canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-18, 3), p + Vector2(18, 3), p + Vector2(11, 14),
			p + Vector2(-11, 14)]), Color("6b4526"))
		canvas.draw_line(p + Vector2(0, 3), p + Vector2(0, -24), Color.BLACK, 3.0)
		canvas.draw_rect(Rect2(p + Vector2(-13, -21), Vector2(26, 20)), colour)
		canvas.draw_rect(Rect2(p + Vector2(-13, -21), Vector2(26, 20)), Color.WHITE, false, 2.0)
		var font := canvas.get_theme_default_font()
		canvas.draw_string_outline(font, p + Vector2(20, 9), str(int(f.ships)), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color.BLACK)
		canvas.draw_string(font, p + Vector2(20, 9), str(int(f.ships)), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		hits.append([Rect2(p - Vector2(19, 25), Vector2(38, 40)), int(f.id)])

## The id of the fleet drawn at this point on screen, or -1.
func fleet_at_screen(point: Vector2) -> int:
	for hit: Array in (_world_fleet_hits if world_map.visible else _fleet_hits):
		if hit[0].has_point(_on_marks(point)):
			return hit[1]
	return -1

## The id of the merchant drawn at this point on screen, or -1.
func merchant_at_screen(point: Vector2) -> int:
	if world_map.visible or game._camera.zoom.x < Caravans.SEEN_ZOOM:
		return -1  # none are drawn
	var hits := _merchant_hits
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(_on_marks(point)):
			return hits[i][1]
	return -1

## Merchants: a brown cart, or a white sail at sea.
func _draw_caravans(canvas: Control, place: Callable) -> void:
	var _p := Profiler.fn("Hud._draw_caravans")
	var day := game.clock.day()
	var screen := Rect2(Vector2.ZERO, canvas.size).grow(20.0)
	var hits := _merchant_hits
	hits.clear()
	for c: Dictionary in game.caravans.list:
		var p: Vector2 = place.call(game.caravans.position_of(c, day))
		if not screen.has_point(p):
			continue
		hits.append([Rect2(p - Vector2(10, 11), Vector2(20, 20)), int(c.id)])
		if c.by == "ship":
			var sail := PackedVector2Array([p + Vector2(0, -8), p + Vector2(6, 3), p + Vector2(-6, 3)])
			canvas.draw_colored_polygon(sail, Color("f2ead8"))
			sail.append(sail[0])
			canvas.draw_polyline(sail, Color.BLACK, 1.2)
			canvas.draw_line(p + Vector2(-7, 5), p + Vector2(7, 5), Color("6b4526"), 3.0)
		else:
			canvas.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 7)), Color("b98a52"))
			canvas.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 7)), Color.BLACK, false, 1.2)
			canvas.draw_circle(p + Vector2(-3, 3), 2.0, Color.BLACK)
			canvas.draw_circle(p + Vector2(3, 3), 2.0, Color.BLACK)

## Forts: a little tower, hollow while still being built.
func _draw_forts(canvas: Control, place: Callable) -> void:
	var hits := _world_fort_hits if canvas == _world_marks else _fort_hits
	hits.clear()
	for f: Dictionary in game.war.forts:
		var p: Vector2 = place.call(Vector2(game.war.fort_tile(f)))
		var shape := PackedVector2Array()
		for corner: Vector2 in [Vector2(-9, 9), Vector2(-9, -9), Vector2(-5, -9), Vector2(-5, -5), Vector2(-2, -5),
				Vector2(-2, -9), Vector2(2, -9), Vector2(2, -5), Vector2(5, -5), Vector2(5, -9), Vector2(9, -9), Vector2(9, 9)]:
			shape.append(p + corner)
		canvas.draw_colored_polygon(shape, Color("b9b2a3") if f.built else Color(0.3, 0.28, 0.25, 0.7))
		shape.append(shape[0])
		canvas.draw_polyline(shape, Color.BLACK, 2.0)
		hits.append([Rect2(p - Vector2(11, 11), Vector2(22, 22)), int(f.id)])
		var font := canvas.get_theme_default_font()
		var width := font.get_string_size(f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		canvas.draw_string_outline(font, p + Vector2(-width / 2.0, 24), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
		canvas.draw_string(font, p + Vector2(-width / 2.0, 24), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiTheme.PARCHMENT)

## The id of the fort drawn at this point on screen, or -1.
func fort_at_screen(point: Vector2) -> int:
	for hit: Array in (_world_fort_hits if world_map.visible else _fort_hits):
		if hit[0].has_point(_on_marks(point)):
			return hit[1]
	return -1

## Every settlement, largest first.
func _fill_list() -> void:
	var total := 0
	var lines: PackedStringArray = []
	var sorted := game.towns()
	sorted.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	for s in sorted:
		total += s.population
		var extra := " - hungry" if s.hunger > 0.01 else ""
		if s.suzerain != null:
			extra += " - loyalty %d%%" % roundi(s.loyalty)
		lines.append("%s - %s - %s%s" % [s.full_name(), s.type_name(),
			Settlement.commas(s.population), extra])
	_list_text.text = "Total population: %s in %d settlements\n\n%s" % [
		Settlement.commas(total), sorted.size(), "\n".join(lines)]

## The middle of the built-up area, where its name goes. The founding spot if
## the middle falls outside the streets (round a bay, say).
func middle_of(s: Settlement) -> Vector2i:
	if not _middles.has(s):
		var w := Config.COARSE_SIZE.x
		var sum := Vector2.ZERO
		for i in s.cells:
			sum += Vector2(i % w, i / w)
		var middle := s.pos
		if not s.cells.is_empty():
			var found := Vector2i(sum / s.cells.size()) * Config.DETAIL + Vector2i.ONE
			if game.manager.at(found) == s:
				middle = found
		_middles[s] = middle
	return _middles[s]

## Streets have spread or places merged: names and pages need redoing.
func towns_changed() -> void:
	_middles.clear()
	if game == null:  # a world with no screen, as in some tests
		return
	if panel.visible and panel._shown != null and panel._shown.gone:
		show_settlement(panel._shown.absorbed_by)
	game._last_view = []
	redraw()

## Draws one settlement's marker and name.
func _draw_marker(canvas: Control, at: Vector2, s: Settlement, labelled: bool, hits: Array) -> void:
	var colour := Color(Config.SETTLEMENT_TYPES[s.type][6])
	if labelled:  # the name sits on the middle of the place
		var font := UiTheme.font()
		var written := Ours.mark(s.label(), s)
		var held := game.war_story.holder(s) if game.war_story != null else null
		if held != null:
			written += " - fort of " + held.title
		var text_size := font.get_string_size(written, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var where := at + Vector2(-text_size.x / 2.0, 5.0)
		canvas.draw_string_outline(font, where, written, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, UiTheme.INK)
		canvas.draw_string(font, where, written, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, colour)
		hits.append([Rect2(where - Vector2(0, 13), Vector2(text_size.x, 18)), s])
		return
	canvas.draw_circle(at, 3.0 + s.type, Color.BLACK)
	canvas.draw_circle(at, 2.0 + s.type, colour)
	var reach := Vector2.ONE * (6.0 + s.type)
	hits.append([Rect2(at - reach, reach * 2.0), s])

## Zoom in to see the names of smaller places.
func _draw_markers() -> void:
	var _p := Profiler.fn("Hud._draw_markers")
	_hits.clear()
	_land_hits.clear()
	var zoom := game._camera.zoom.x
	var smallest := 3 if zoom < 0.2 else (2 if zoom < 0.4 else 0)
	var to_screen := game.get_viewport().get_canvas_transform() * game.global_transform
	var screen := Rect2(Vector2(-150, -20), _markers.size + Vector2(170, 40))
	for s in game.towns():
		var at := to_screen * game.map_to_local(middle_of(s))
		if screen.has_point(at):
			_draw_marker(_markers, at, s, s.type >= smallest, _hits)
	_draw_build_rings(_markers, _hits)
	_draw_messengers(_markers, func(tile: Vector2) -> Vector2:
		return to_screen * (game.map_to_local(Vector2i.ZERO) + tile * Config.TILE))
	_draw_land_names(_markers, func(tile: Vector2) -> Vector2:
		return to_screen * (game.map_to_local(Vector2i.ZERO) + tile * Config.TILE), zoom >= 0.08, _land_hits)

## Names of regions (or, zoomed in, areas) on the territory map.
func _draw_land_names(canvas: Control, place: Callable, close: bool, hits: Array) -> void:
	var _p := Profiler.fn("Hud._draw_land_names")
	var lands := game.territories
	if game.renderer.mode != 10 or lands == null:
		return
	var font := UiTheme.font()
	var size := 15 if close else 19
	for n in (lands.areas.size() if close else lands.regions.size()):
		var entry: Dictionary = lands.areas[n] if close else lands.regions[n]
		var at: Vector2 = place.call(entry.middle)
		var text_size := font.get_string_size(entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
		var where := at + Vector2(-text_size.x / 2.0, 5.0)
		canvas.draw_string_outline(font, where, entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, UiTheme.INK)
		canvas.draw_string(font, where, entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiTheme.PARCHMENT)
		hits.append([Rect2(where - Vector2(0, size), Vector2(text_size.x, size + 6)),
			{"area": n} if close else {"region": n}])

## Opens the page or quick view for a region or area name under the mouse.
func _click_land_name(point: Vector2) -> bool:
	for hit: Array in (_world_land_hits if world_map.visible else _land_hits):
		if game.renderer.mode == 10 and hit[0].has_point(_on_marks(point)):
			if _ctrl_held():
				quick_view(hit[1])
			else:
				show_page(hit[1])
			return true
	return false

## Where the picture of the whole world sits inside a space this big: as large
## as it will go without stretching, in the middle.
static func map_rect(area: Vector2) -> Rect2:
	var fit := minf(area.x / Config.MAP_SIZE.x, area.y / Config.MAP_SIZE.y)
	var size := Vector2(Config.MAP_SIZE) * fit
	return Rect2((area - size) / 2.0, size)

## Draws the settlements on the world map.
func _draw_world_marks() -> void:
	var _p := Profiler.fn("Hud._draw_world_marks")
	_world_hits.clear()
	_world_land_hits.clear()
	var fit := map_rect(_world_marks.size)
	for s in game.towns():
		var at := fit.position + Vector2(middle_of(s)) / Vector2(Config.MAP_SIZE) * fit.size
		# The zone map also names every vassal, however small.
		if game.renderer.mode >= 7 and s.type < (5 if game.renderer.mode == 10 else 3):
			continue  # small places would hide the materials and routes
		var named: bool = s.type >= 3 or (game.renderer.mode == 5 and s.suzerain != null)
		_draw_marker(_world_marks, at, s, named, _world_hits)
	_draw_build_rings(_world_marks, _world_hits)
	_draw_messengers(_world_marks, func(tile: Vector2) -> Vector2:
		return fit.position + tile / Vector2(Config.MAP_SIZE) * fit.size)
	_draw_land_names(_world_marks, func(tile: Vector2) -> Vector2:
		return fit.position + tile / Vector2(Config.MAP_SIZE) * fit.size, false, _world_land_hits)

## Top left, out of the way until pointed at. Clicking pins it open.
func _make_hover() -> void:
	_info_tab.text = "Info (click to pin)"
	_info_tab.toggle_mode = true
	_info_tab.focus_mode = Control.FOCUS_NONE
	_info_tab.position = Vector2(10, TopBar.HEIGHT + 10.0)
	add_child(_info_tab)
	_hover.add_child(_hover_text)
	_hover_text.add_theme_font_size_override("font_size", 13)
	_hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover.visible = false
	add_child(_hover)
	_hover.position = Vector2(10, TopBar.HEIGHT + 48.0)

## Bottom left, above the toolbar, while the raw materials map is showing.
func _make_legend() -> void:
	var _p := Profiler.fn("Hud._make_legend")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	for what in range(1, Deposits.KINDS.size()):
		var row := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.color = Color(Deposits.KINDS[what][1])
		swatch.custom_minimum_size = Vector2(12, 12)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var label := Label.new()
		label.text = Deposits.KINDS[what][0]
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		grid.add_child(row)
	_legend.add_child(grid)
	_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_legend)
	_legend.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_legend.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_legend.offset_left = 10.0
	_legend.offset_top = -80.0
	_legend.offset_bottom = -80.0

## The same corner, for the races map.
func _make_race_key() -> void:
	var column := VBoxContainer.new()
	for race: Race in Races.all():
		var row := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.color = race.colour
		swatch.custom_minimum_size = Vector2(12, 12)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var label := Label.new()
		label.text = race.plural
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		column.add_child(row)
	_race_key.add_child(column)
	_race_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_race_key)
	_race_key.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_race_key.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_race_key.offset_left = 10.0
	_race_key.offset_top = -80.0
	_race_key.offset_bottom = -80.0

## The key to the culture map: a colour for each group, and a way to the pages.
func _make_culture_key() -> void:
	var column := VBoxContainer.new()
	var groups := {}  # group -> one of its cultures, for the colour
	for culture: String in Cultures.TREE:
		var group := Cultures.group(culture)
		if Cultures.HUES.has(group) or Cultures.HUES.has(Cultures.TREE[culture][0]):
			groups.get_or_add(group if Cultures.TREE[culture][0] == "Hellenes" else Cultures.TREE[culture][0], culture)
	for group: String in groups:
		var row := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.color = Color.from_hsv(Cultures.HUES.get(group, 0.7), 0.7, 0.85)
		swatch.custom_minimum_size = Vector2(12, 12)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var label := Label.new()
		label.text = group
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		column.add_child(row)
	var all := Button.new()
	all.text = "All peoples..."
	all.focus_mode = Control.FOCUS_NONE
	all.pressed.connect(func() -> void: show_page({"peoples": true}))
	column.add_child(all)
	_culture_key.add_child(column)
	add_child(_culture_key)
	_culture_key.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_culture_key.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_culture_key.offset_left = 10.0
	_culture_key.offset_top = -80.0
	_culture_key.offset_bottom = -80.0

## What moves along the trade route under the pointer, if there is one.
func _route_lines(point: Vector2) -> Array:
	for links: Array in [game.network.land, game.network.sea]:
		for link: Array in links:
			var points: PackedVector2Array = link[3]
			for i in points.size() - 1:
				if Geometry2D.get_closest_point_to_segment(point, points[i], points[i + 1]).distance_to(point) > 8.0:
					continue
				var out := ["%s to %s:" % [link[0].title, link[1].title]]
				for way: Array in [[link[0], link[1]], [link[1], link[0]]]:
					var words := game.economy.market.carried_words(way[0], way[1])
					out.append("  from %s: %s" % [way[0].title, words if words != "" else "nothing lately"])
				return out
	return []

## Totals go in the top bar; the world, map mode and mouse go under the minimap.
func _update_info() -> void:
	var _p := Profiler.fn("Hud._update_info")
	if game.family != null:
		top_bar.house.text = "%s of %s" % [game.family.title(), game.family.home.title]
		if game.repute != null:
			var home := game.family.home
			top_bar.house.mouse_filter = Control.MOUSE_FILTER_STOP
			top_bar.house.tooltip_text = "%s: honour %s of 10, overreach %d.\nYour house: favour of the gods %d.\nMore on the Standing screen." % [
				home.title, String.num(game.repute.honour(home), 2), roundi(game.repute.overreach(home)),
				roundi(game.repute.favour(game.family))]
	var purse := ""
	var change := 0
	if game.household != null:
		purse = "Drachmae " + Settlement.commas(int(game.household.treasury))
		change = game.household.last_change
	top_bar.show_totals(purse, change, "People " + Settlement.commas(game.manager.total_population()))
	if game.family != null and game.household != null:
		top_bar.explain("\n".join(Records.why(game, "treasury")), "Your city: %s\n%s" % [
			Settlement.commas(game.family.home.population), "\n".join(Records.why(game, "people"))])

	var lines := PackedStringArray(["%s    %d FPS" % [world_name, Engine.get_frames_per_second()],
		"Map %d: %s" % [game.renderer.mode + 1, MapRenderer.MODE_NAMES[game.renderer.mode]]])
	if game.renderer.mode != 0:
		lines.append(MapRenderer.MODE_KEYS[game.renderer.mode])
	if game.renderer.mode in [MapRenderer.LEAGUES, MapRenderer.WAR]:
		lines.append_array(_bloc_lines())
	if game.map.has_cell(game.hovered) and not world_map.visible:
		var i := (game.hovered.y / Config.DETAIL) * Config.COARSE_SIZE.x + game.hovered.x / Config.DETAIL
		var terrain := game.terrains[game.map.get_terrain(game.hovered)]
		var cost := str(terrain.move_cost) if terrain.passable else "blocked"
		var from: Settlement = game.family.home if game.family != null else null
		if from != null:
			lines.append("Tile %d, %d   %.1f km from %s" % [game.hovered.x, game.hovered.y,
				Vector2(game.hovered - from.pos).length() * Config.TILE_METRES / 1000.0, from.title])
		else:
			lines.append("Tile %d, %d" % [game.hovered.x, game.hovered.y])
		lines.append(TerrainData.NAMES[game.map.get_terrain(game.hovered)])
		lines.append("height %.2f  temp %.2f  moisture %.2f  cost %s" % [
			game.world.elevation[i], game.world.temperature[i], game.world.moisture[i], cost])
		var rich := game.world.fertility[i] / 100.0
		lines.append("fertility %.2f (%s)" % [rich, Fertility.describe(rich)] if rich > 0.0 else "nothing grows here")
		var material := game.world.deposits.describe(game.hovered / Config.DETAIL)
		if material != "":
			lines.append(material)
		if game.renderer.mode == 9:
			var here := game.manager.at(game.hovered)
			if here != null:
				lines.append("A %s %s" % [here.race, here.type_name().to_lower()])
		var area := game.territories.area_at(game.hovered) if game.territories != null else -1
		if area >= 0:
			lines.append("%s, %s" % [game.territories.areas[area].name,
				game.territories.regions[game.territories.areas[area].region].name])
		if game.renderer.mode == MapRenderer.CULTURES:
			var lived := game.manager.at(game.hovered)
			if lived != null:
				lines.append(" > ".join(PackedStringArray(Cultures.line(lived.main_culture()))))
		if game.renderer.mode == 8:
			lines.append_array(_route_lines(Vector2(game.hovered) / Config.DETAIL))
		if game.renderer.mode == 5:
			var centre := game.influence.centre_at(game.hovered, game.settlements)
			lines.append("Zone of " + (centre.full_name() if centre != null else "no one"))
		var town := game.manager.at(game.hovered)
		if town != null:
			lines.append("%s: %s, population %s" % [town.full_name(), town.type_name(),
				Settlement.commas(town.population)])
	_hover_text.text = "\n".join(lines)
	# The panels that open in this corner take its place.
	_info_tab.visible = not covered() and not panel.visible and not _list.visible and not game.advisor.visible
	var mouse := get_viewport().get_mouse_position()
	var pointed := _info_tab.get_global_rect().has_point(mouse) or \
		(_hover.visible and _hover.get_global_rect().grow(8.0).has_point(mouse))
	_hover.visible = _info_tab.visible and (_info_tab.button_pressed or pointed)
	_hover.reset_size()
