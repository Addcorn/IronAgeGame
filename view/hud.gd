class_name Hud
extends CanvasLayer
# Everything drawn on top of the map: minimap, world map, names, list and info.

var world_map := TextureRect.new()
var world_name := ""
var game: TerrainGame
var _minimap := Control.new()
var _info := Label.new()
var _markers := Control.new()     # settlement names over the main view
var _world_marks := Control.new() # settlement names over the world map
var _list := PanelContainer.new()
var panel := SettlementPanel.new()
var _backdrop := ColorRect.new()  # behind the world map
var _list_text := Label.new()
var _hits: Array = []             # clickable [area, settlement] on the main view
var _world_hits: Array = []       # the same on the world map

func setup(p_game: TerrainGame, overview_texture: Texture2D) -> void:
	game = p_game
	world_map.texture = overview_texture
	world_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	world_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_map.visible = false
	_backdrop.color = Color("0d1b2a")
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(world_map)
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_make_minimap()
	add_child(_info)
	_info.position = Vector2(10, 10)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 6)
	_make_settlement_ui()
	add_child(panel)
	panel.setup(game.manager, game.influence)
	panel.name_clicked.connect(game.focus_on)

# The settlement whose dot or name is at this point on screen, or null.
func settlement_at_screen(point: Vector2) -> Settlement:
	var hits := _world_hits if world_map.visible else _hits
	for i in range(hits.size() - 1, -1, -1):  # the one drawn on top first
		if hits[i][0].has_point(point):
			return hits[i][1]
	return null

func toggle_world_map() -> void:
	world_map.visible = not world_map.visible

func toggle_list() -> void:
	_list.visible = not _list.visible
	if _list.visible:
		_fill_list()
		panel.hide()  # they share the same corner

func show_settlement(s: Settlement) -> void:
	_list.visible = false
	panel.open(s)

# Called every frame.
func refresh() -> void:
	_backdrop.visible = world_map.visible
	_minimap.visible = not world_map.visible
	_markers.visible = not world_map.visible
	_update_info()

# Called when the camera or unit has moved.
func redraw() -> void:
	_markers.queue_redraw()
	_minimap.queue_redraw()

# Top right corner. Shows the unit (red) and what the camera can see (white).
func _make_minimap() -> void:
	add_child(_minimap)
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -Config.MINIMAP_SIZE - 10.0
	_minimap.offset_top = 10.0
	_minimap.offset_right = -10.0
	_minimap.offset_bottom = Config.MINIMAP_SIZE + 10.0
	_minimap.draw.connect(_draw_minimap)
	_minimap.gui_input.connect(_on_minimap_input)

func _draw_minimap() -> void:
	var area := Rect2(Vector2.ZERO, _minimap.size)
	_minimap.draw_texture_rect(world_map.texture, area, false)
	var to_minimap := _minimap.size / Vector2(Config.MAP_SIZE * Config.TILE)
	var view := game.get_viewport_rect().size / game._camera.zoom
	var centre := game._camera.get_screen_center_position()
	_minimap.draw_rect(Rect2((centre - view / 2.0) * to_minimap, view * to_minimap), Color.WHITE, false, 1.0)
	for s in game.settlements:
		if s.type >= 3:
			_minimap.draw_circle(game.map_to_local(s.pos) * to_minimap, 2.0, Color(Config.SETTLEMENT_TYPES[s.type][6]))
	_minimap.draw_circle(game.map_to_local(game.unit.pos) * to_minimap, 3.0, Color.RED)
	_minimap.draw_rect(area, Color.BLACK, false, 2.0)

func _on_minimap_input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragged: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if clicked or dragged:
		game.move_camera(event.position / _minimap.size * Vector2(Config.MAP_SIZE * Config.TILE))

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
	scroll.custom_minimum_size = Vector2(420, 460)
	scroll.add_child(_list_text)
	_list.add_child(scroll)
	_list.position = Vector2(10, 124)
	_list.visible = false
	add_child(_list)

# Every settlement, largest first.
func _fill_list() -> void:
	var total := 0
	var lines: PackedStringArray = []
	var sorted := game.settlements.duplicate()
	sorted.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	for s in sorted:
		total += s.population
		lines.append("%s - %s - %s%s" % [s.title, s.type_name(), Settlement.commas(s.population),
			" - hungry" if s.hunger > 0.01 else ""])
	_list_text.text = "Total population: %s in %d settlements\n\n%s" % [
		Settlement.commas(total), sorted.size(), "\n".join(lines)]

func _draw_marker(canvas: Control, at: Vector2, s: Settlement, labelled: bool, hits: Array) -> void:
	var colour := Color(Config.SETTLEMENT_TYPES[s.type][6])
	canvas.draw_circle(at, 3.0 + s.type, Color.BLACK)
	canvas.draw_circle(at, 2.0 + s.type, colour)
	var reach := Vector2.ONE * (6.0 + s.type)
	hits.append([Rect2(at - reach, reach * 2.0), s])
	if labelled:
		var font := ThemeDB.fallback_font
		var where := at + Vector2(8, 4)
		canvas.draw_string_outline(font, where, s.label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color.BLACK)
		canvas.draw_string(font, where, s.label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, colour)
		var text_size := font.get_string_size(s.label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		hits.append([Rect2(where - Vector2(0, 13), Vector2(text_size.x, 18)), s])

# Zoom in to see the names of smaller places.
func _draw_markers() -> void:
	_hits.clear()
	var zoom := game._camera.zoom.x
	var smallest := 3 if zoom < 0.2 else (2 if zoom < 0.4 else 0)
	var to_screen := game.get_viewport().get_canvas_transform() * game.global_transform
	var screen := Rect2(Vector2(-150, -20), _markers.size + Vector2(170, 40))
	for s in game.settlements:
		var at := to_screen * game.map_to_local(s.pos)
		if screen.has_point(at):
			_draw_marker(_markers, at, s, s.type >= smallest, _hits)

func _draw_world_marks() -> void:
	_world_hits.clear()
	var side := minf(_world_marks.size.x, _world_marks.size.y)
	var corner := (_world_marks.size - Vector2(side, side)) / 2.0
	for s in game.settlements:
		var at := corner + Vector2(s.pos) / Vector2(Config.MAP_SIZE) * side
		_draw_marker(_world_marks, at, s, s.type >= 3, _world_hits)

# Top left: the current mode and the values under the mouse.
func _update_info() -> void:
	var text := "[1-6] Map mode: %s" % MapRenderer.MODE_NAMES[game.renderer.mode]
	if game.renderer.mode != 0:
		text += "  (%s)" % MapRenderer.MODE_KEYS[game.renderer.mode]
	if game.map.has_cell(game.hovered) and not world_map.visible:
		var i := (game.hovered.y / Config.DETAIL) * Config.COARSE_SIZE.x + game.hovered.x / Config.DETAIL
		var terrain := game.terrains[game.map.get_terrain(game.hovered)]
		var cost := str(terrain.move_cost) if terrain.passable else "blocked"
		text += "\nTile %d, %d   height %.2f   temp %.2f   moisture %.2f   cost %s" % [
			game.hovered.x, game.hovered.y, game.world.elevation[i], game.world.temperature[i], game.world.moisture[i], cost]
		var km := Vector2(game.hovered - game.unit.pos).length() * Config.TILE_METRES / 1000.0
		text += "\n%.2f km from your unit (straight line)" % km
		if game.renderer.mode == 5:
			var centre := game.influence.centre_at(game.hovered, game.settlements)
			text += "\nZone of " + (centre.title if centre != null else "no one")
		var town := game.manager.at(game.hovered)
		if town != null:
			text += "\n%s: %s, population %s" % [town.title, town.type_name(), Settlement.commas(town.population)]
	var people := "People: %s   Hungry settlements: %d" % [
		Settlement.commas(game.manager.total_population()), game.economy.short_count]
	_info.text = "FPS: %d\n%s\n%s\n%s" % [Engine.get_frames_per_second(), world_name, people, text]
