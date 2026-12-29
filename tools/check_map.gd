extends SceneTree
## Checks a map file and builds it, without opening the game:
##   godot --headless --path . -s tools/check_map.gd -- maps/sicily.json

## Checks the map file named after --.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("Give the map file after --")
		quit(1)
		return
	var path := args[0] if args[0].contains("://") or args[0].is_absolute_path() else "res://" + args[0]
	var result := CustomMap.read(path)
	if result.error != "":
		print("NOT OK: ", result.error)
		quit(1)
		return
	var game := TerrainGame.new()
	game.map_file = path
	game._generate(-1, 1)
	var land := 0
	for id in game.overview.tiles:
		if id > TerrainData.SHALLOW_WATER:
			land += 1
	print("OK: %s. %d km2 of land, %d settlements, %d people." % [result.data.name,
		land / 100, game.settlements.size(), game.manager.total_population()])
	# Where a listed place had to be moved to find dry, buildable land.
	for wanted: Dictionary in result.data.get("settlements", []):
		var target := CustomMap.to_cell(result.data, wanted.at, Config.COARSE_SIZE)
		var found: Array = game.settlements.filter(func(s: Settlement) -> bool: return s.title == wanted.name)
		if found.is_empty():
			print("WARNING: %s was left out (no land near it)" % wanted.name)
		elif Vector2(found[0].pos / Config.DETAIL).distance_to(target) > 20.0:
			print("WARNING: %s was moved %.1f km to reach buildable land" % [wanted.name,
				Vector2(found[0].pos / Config.DETAIL).distance_to(target) / 10.0])
	game.hud.free()
	game.renderer.mode_layer.free()
	game.free()
	quit()
