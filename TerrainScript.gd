# TerrainScript.gd - attach to a TileMapLayer node, then run the scene.
# WASD/arrows scroll, wheel zooms, left click moves, click or drag the minimap
# to jump around, M shows the world map, Esc quits.
# L lists every settlement and its population.
# Map modes: 1 terrain, 2 height, 3 temperature, 4 moisture, 5 movement cost.
class_name TerrainGame
extends TileMapLayer
# Ties the parts together and handles input and unit movement.
# Settings are in config.gd.

var terrains: Array[TerrainType] = []
var map := GridMap2D.new(Config.MAP_SIZE)
var overview := GridMap2D.new(Config.COARSE_SIZE)  # coarse copy, for pictures
var world: WorldGenerator                   # keeps the height and climate data
var settlements: Array[Settlement] = []
var pathfinder: Pathfinder
var manager: SettlementManager
var influence: Influence
var renderer := MapRenderer.new()
var hud := Hud.new()
var unit := Unit.new()
var hovered := Vector2i(-1, -1)
var path: Array[Vector2i] = []
var _timer := 0.0
var _last_view := []                        # what was on screen last redraw
var _overlay := Node2D.new()
var _camera := Camera2D.new()

func _ready() -> void:
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	var menu := MapMenu.new()
	menu.chosen.connect(func(index: int, world_seed: int) -> void:
		start_game(index, world_seed)
		menu.queue_free())
	add_child(menu)

# Builds the world once a map type has been picked.
func start_game(map_type: int, world_seed: int) -> void:
	for id in TerrainData.TERRAIN_DATA.size():
		terrains.append(TerrainType.new(id, TerrainData.TERRAIN_DATA[id][0], Color(TerrainData.TERRAIN_DATA[id][1])))
	world = WorldGenerator.new(Config.COARSE_SIZE, world_seed, map_type)
	hud.world_name = "%s, seed %d" % [world.settings.name, world_seed]
	overview.tiles = world.generate()
	var builder := SettlementBuilder.new(overview, world.rng, world.settings.all_islands)
	settlements = builder.build()
	Townscape.lay_out(overview, builder, world.elevation, world.river_barrier)
	Farmland.lay_out(overview, builder, world.river_barrier)
	Expander.expand(overview, builder, map, world.rng)
	influence = Influence.new(overview, builder.under, world, settlements)
	for s in settlements:  # show the town shapes in the zoomed-out picture
		for i in s.cells:
			overview.tiles[i] = TerrainData.BUILDING
	manager = SettlementManager.new(settlements)
	var stores := RandomNumberGenerator.new()
	stores.seed = world.rng.seed
	manager.fill_starting_values(stores)
	pathfinder = Pathfinder.new(map, terrains)
	unit.pos = settlements[0].pos if not settlements.is_empty() else _find_start()
	map.occupants[unit.pos] = unit

	renderer.setup(self, _camera, map, overview, world, terrains)
	renderer.influence = influence
	renderer.settlements = settlements
	map.cell_changed.connect(renderer.on_cell_changed)
	_overlay.z_index = 2
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_camera.position = map_to_local(unit.pos)
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = Config.MAP_SIZE.x * Config.TILE
	_camera.limit_bottom = Config.MAP_SIZE.y * Config.TILE
	add_child(_camera)
	_camera.make_current()
	add_child(hud)
	hud.setup(self, renderer.overview_texture)
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)

# The land tile nearest the middle of the map.
func _find_start() -> Vector2i:
	var centre := Config.MAP_SIZE / 2
	for r in Config.MAP_SIZE.x / 2:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := centre + Vector2i(dx, dy)
				var id := map.get_terrain(p)
				if id > TerrainData.SHALLOW_WATER and id != TerrainData.RIVER and id != TerrainData.LAKE:
					return p
	return centre

func set_mode(new_mode: int) -> void:
	hud.world_map.texture = renderer.set_mode(new_mode)  # the minimap uses this too

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		hud.toggle_world_map()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_L:
		hud.toggle_list()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_6:
		set_mode(event.physical_keycode - KEY_1)
	elif event is InputEventMouseMotion:
		hovered = local_to_map(get_local_mouse_position())
		_overlay.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_camera(1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_camera(1.0 / 1.1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			# A settlement's dot or name only opens its information.
			var clicked := hud.settlement_at_screen(event.position)
			if clicked != null:
				hud.show_settlement(clicked)
				return
			if hud.world_map.visible:
				return
			var target := local_to_map(get_local_mouse_position())
			# Its buildings open the information too, and the unit walks there.
			var town := manager.at(target)
			if town != null:
				hud.show_settlement(town)
			if map.has_cell(target):
				path = pathfinder.find_path(unit.pos, target)
				if not path.is_empty():
					path.pop_front()  # the tile we're already on
					path.reverse()    # next step last: removing from the end is cheap
				_overlay.queue_redraw()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):  # Esc closes the panel, then quits
		if hud.panel.visible:
			hud.panel.hide()
		else:
			get_tree().quit()

# Takes the camera to a settlement and shows its information.
func focus_on(s: Settlement) -> void:
	hud.world_map.hide()
	# Close enough to see the streets, far enough to fit a bigger town.
	var fit := get_viewport_rect().size.y / (s.radius * 2.5 * Config.TILE)
	var z := clampf(fit, Config.TILE_ZOOM, 1.0)
	_camera.zoom = Vector2(z, z)
	move_camera(map_to_local(s.pos))
	hud.show_settlement(s)

# Keeps the view inside the map.
func move_camera(target: Vector2) -> void:
	var half := get_viewport_rect().size / (2.0 * _camera.zoom.x)
	_camera.position = target.clamp(half, Vector2(Config.MAP_SIZE * Config.TILE) - half)

func _pan_camera(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	dir.x += int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	dir.y += int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	if dir == Vector2.ZERO:
		return
	move_camera(_camera.position + dir.limit_length() * Config.PAN_SPEED * delta / _camera.zoom.x)
	hovered = local_to_map(get_local_mouse_position())
	_overlay.queue_redraw()

func _zoom_camera(factor: float) -> void:
	var z := clampf(_camera.zoom.x * factor, Config.MIN_ZOOM, Config.MAX_ZOOM)
	_camera.zoom = Vector2(z, z)
	move_camera(_camera.position)

func _process(delta: float) -> void:
	_pan_camera(delta)
	renderer.update_chunks()
	hud.refresh()
	var state := [_camera.position, _camera.zoom, unit.pos, get_viewport_rect().size]
	if state != _last_view:  # only redraw these when something has changed
		_last_view = state
		hud.redraw()
		_overlay.queue_redraw()
	if path.is_empty():
		return
	_timer += delta
	if _timer >= Config.STEP_TIME:
		_timer = 0.0
		_move_unit(path.pop_back())

func _move_unit(to: Vector2i) -> void:
	map.occupants.erase(unit.pos)
	unit.pos = to
	map.occupants[to] = unit
	_overlay.queue_redraw()

func _draw_overlay() -> void:
	# Only dots that are on screen, fewer when zoomed out, drawn as cheap squares.
	var view := get_viewport_rect().size / _camera.zoom.x
	var centre := _camera.get_screen_center_position()
	var screen := Rect2(centre - view / 2.0, view).grow(Config.TILE)
	var stride := maxi(1, roundi(1.0 / _camera.zoom.x))
	var dot := Vector2.ONE * Config.TILE * 0.3 * maxf(1.0, stride * 0.6)
	for i in range(0, path.size(), stride):
		var at := map_to_local(path[i])
		if screen.has_point(at):
			_overlay.draw_rect(Rect2(at - dot / 2.0, dot), Color(1, 1, 1, 0.7))
	_overlay.draw_circle(map_to_local(unit.pos), Config.TILE * 0.4, Color.RED)
	if map.has_cell(hovered):
		var corner := map_to_local(hovered) - Vector2(Config.TILE, Config.TILE) / 2.0
		_overlay.draw_rect(Rect2(corner, Vector2(Config.TILE, Config.TILE)), Color.WHITE, false, 3.0)
