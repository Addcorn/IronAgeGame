class_name MapModes
extends RefCounted
## The list of every map mode, and which of them the number keys 1 to 0 show.

## The mode on each key at first: 1 to 9, then 0.
const USUAL := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
## The keys, in the order they are kept.
const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]

## The mode on each of the ten keys; -1 for none.
static func bound() -> Array:
	var saved: Variant = Settings.get_value("mode_keys", USUAL)
	var found: Array = []
	for i in KEYS.size():
		var mode: int = int(saved[i]) if saved is Array and i < saved.size() else USUAL[i]
		found.append(mode if mode < MapRenderer.MODE_NAMES.size() else -1)
	return found

## Puts a mode on a key (-1 takes it off every key). A mode has one key, and a
## key one mode.
static func bind(mode: int, key: int) -> void:
	var keys := bound()
	for i in keys.size():
		if keys[i] == mode:
			keys[i] = -1
	if key >= 0:
		keys[key] = mode
	Settings.set_value("mode_keys", keys)

## The window of map modes.
static func open(game: TerrainGame) -> EventWindow:
	var w := EventWindow.new("Map modes")
	w.kind = "map_modes"
	game.hud.popup(w)
	_fill(w, game)
	return w

## Writes, or rewrites, the list.
static func _fill(w: EventWindow, game: TerrainGame) -> void:
	if not is_instance_valid(w):
		return
	w.clear()
	w.text("Click a mode to show it. The list beside it chooses its number key.")
	var keys := bound()
	var options: Array = [["no key", -1]]
	for i in KEYS.size():
		options.append(["key " + KEYS[i], i])
	for mode in MapRenderer.MODE_NAMES.size():
		var row := HBoxContainer.new()
		var show_it := Button.new()
		show_it.text = MapRenderer.MODE_NAMES[mode] + ("  (also R)" if mode == 10 else "")
		show_it.focus_mode = Control.FOCUS_NONE
		show_it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		show_it.pressed.connect(func() -> void: game.set_mode(mode))
		row.add_child(show_it)
		var list := OptionButton.new()
		list.focus_mode = Control.FOCUS_NONE
		for option: Array in options:
			list.add_item(option[0])
		list.select(keys.find(mode) + 1)
		list.item_selected.connect(func(n: int) -> void:
			bind(mode, options[n][1])
			_fill.call_deferred(w, game))
		row.add_child(list)
		w.add(row)
	w.choice("Put the keys back as they were", func() -> void:
		Settings.set_value("mode_keys", USUAL)
		_fill.call_deferred(w, game), "", true)
	w.choice("Close", Callable())
