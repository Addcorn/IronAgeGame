class_name FindWindow
extends RefCounted
## Find a town, family or person by name and go to it. Also home and the
## bookmarked places. Ctrl+F.

const MOST := 14  ## matches listed

## Everything whose name contains the words: [shown, subject], towns first.
static func matches(game: TerrainGame, words: String) -> Array:
	var want := words.strip_edges().to_lower()
	if want == "":
		return []
	var towns := game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and want in s.title.to_lower())
	towns.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		var first := a.title.to_lower().begins_with(want)
		return first if first != b.title.to_lower().begins_with(want) else a.population > b.population)
	var found: Array = towns.map(func(s: Settlement) -> Array:
		return ["%s, %s people" % [s.title, Settlement.commas(s.population)], s])
	for house: Family in game.families:
		if want in house.title().to_lower():
			found.append([house.title(), house])
		for person: Person in house.members():
			if want in person.name.to_lower():
				found.append(["%s of %s" % [person.name, house.title()], [person, house]])
	return found.slice(0, MOST)

## Goes to what was picked. Towns are centred on the map.
static func go(game: TerrainGame, subject: Variant) -> void:
	if subject is Settlement:
		game.focus_on(subject)
	if Hud._ctrl_held():
		game.hud.quick_view(subject)
	else:
		game.hud.show_page(subject)

## Centres the view on your own city.
static func go_home(game: TerrainGame) -> void:
	if game.family != null:
		game.focus_on(game.family.home)

## Keeps the present view under a number.
static func mark(game: TerrainGame, number: int) -> void:
	if game.household == null:
		return
	var at := game.camera_spot()
	game.household.bookmarks[str(number)] = [at.x, at.y, game._camera.zoom.x]
	game.toolbar.say("Bookmark %d set. Alt+%d comes back here." % [number, number])

## Goes back to a bookmarked view.
static func recall(game: TerrainGame, number: int) -> void:
	if game.household == null or not game.household.bookmarks.has(str(number)):
		game.toolbar.say("No bookmark %d. Ctrl+%d sets it to the present view." % [number, number])
		return
	var kept: Array = game.household.bookmarks[str(number)]
	game.hud.world_map.hide()
	game._camera.zoom = Vector2(kept[2], kept[2])
	game.move_camera(Vector2(kept[0], kept[1]))

## Opens the search window.
static func open(game: TerrainGame) -> EventWindow:
	var w := EventWindow.new("Find")
	w.kind = "find"
	var line := LineEdit.new()
	line.placeholder_text = "A town, family or person"
	w.add(line)
	var results := VBoxContainer.new()
	w.add(results)
	var pick := func(subject: Variant) -> void:
		go(game, subject)
		w.close()
	line.text_changed.connect(func(words: String) -> void:
		for child in results.get_children():
			results.remove_child(child)
			child.queue_free()
		for entry: Array in matches(game, words):
			var button := Button.new()
			button.text = entry[0]
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.focus_mode = Control.FOCUS_NONE
			button.pressed.connect(func() -> void: pick.call(entry[1]))
			results.add_child(button))
	line.text_submitted.connect(func(words: String) -> void:
		var found := matches(game, words)
		if not found.is_empty():
			pick.call(found[0][1]))
	w.text("Home or H: your city. Ctrl+1 to 9 bookmarks the view; Alt+1 to 9 returns to it.")
	w.choice("Go home", func() -> void: go_home(game))
	var kept: Array = [] if game.household == null else game.household.bookmarks.keys()
	kept.sort()
	for number: String in kept:
		w.choice("Bookmark %s" % number, func() -> void: recall(game, int(number)))
	w.choice("Close", Callable())
	game.hud.popup(w)
	line.grab_focus.call_deferred()
	return w
