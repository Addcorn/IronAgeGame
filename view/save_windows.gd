class_name SaveWindows
extends RefCounted
## The windows for choosing where to save and what to load.

## Offers the numbered slots to save into, and how often to autosave.
static func save(game: TerrainGame) -> void:
	var window := EventWindow.new("Save game")
	window.kind = "save"
	window.key = "save"
	for n in range(1, SaveGame.SLOTS + 1):
		var file := SaveGame.slot_path(n)
		var taken := FileAccess.file_exists(file)
		var button := Button.new()
		button.text = "Slot %d: %s" % [n, SaveGame.about(file) if taken else "empty"]
		button.clip_text = true
		button.tooltip_text = button.text + ("\nSaving here replaces it." if taken else "")
		button.pressed.connect(func() -> void:
			game.save_game(file)
			window.close())
		window.add(button)
	window.text("Autosave (keeps the last %d)" % SaveGame.AUTOSAVES)
	var every := OptionButton.new()
	for i in SaveGame.AUTOSAVE_CHOICES.size():
		every.add_item(SaveGame.AUTOSAVE_CHOICES[i][0])
		if SaveGame.AUTOSAVE_CHOICES[i][1] == SaveGame.autosave_weeks():
			every.select(i)
	every.item_selected.connect(func(i: int) -> void:
		Settings.set_value("autosave", SaveGame.AUTOSAVE_CHOICES[i][1]))
	window.add(every)
	window.choice("Close", Callable())
	game.hud.popup(window)

## Fills a window with every save; "open" is given the path picked.
static func fill_load(window: EventWindow, open: Callable) -> void:
	var saves := SaveGame.all()
	if saves.is_empty():
		window.text("There are no saved games yet.")
	for entry: Dictionary in saves:
		var button := Button.new()
		button.text = "%s: %s" % [entry.name, entry.about]
		button.clip_text = true
		button.tooltip_text = button.text
		var file: String = entry.path
		button.pressed.connect(func() -> void:
			window.close()
			open.call(file))
		window.add(button)
	window.choice("Close", Callable())

## Offers every save to load.
static func load_list(game: TerrainGame) -> void:
	var window := EventWindow.new("Load game")
	window.kind = "save"
	window.key = "load"
	fill_load(window, game.load_game)
	game.hud.popup(window)
