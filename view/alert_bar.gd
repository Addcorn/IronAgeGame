class_name AlertBar
extends Control
## A row of small flags under the top bar, each warning of something that wants
## attention. Point at a flag to read it, click to go there, right-click to hide
## it until it changes.

## Width and height of a flag.
const FLAG := Vector2(34, 40)
## Space between flags.
const GAP := 6.0

## The running game.
var _game: TerrainGame
## What is flying now: {id, icon, text, go (Callable), mark}.
var _alerts: Array = []
## Alert id -> the state it was hidden in.
var _hidden := {}
## Counts clicks, so repeated clicks step through several things.
var _turn := 0

## Remembers the game.
func setup(game: TerrainGame) -> void:
	_game = game
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = Vector2(0, TopBar.HEIGHT + 2.0)

## Everything that deserves a flag at the moment.
func current() -> Array:
	var found := []
	var war := _game.war
	if war == null or _game.family == null:
		return found
	var day := _game.clock.day()
	var long := war.overdue(day)
	if not long.is_empty():
		var lines := PackedStringArray(["Raised for more than %d weeks:" % int(War.WARN_DAYS / 7.0)])
		for army: Dictionary in long:
			lines.append("%s men of %s, %d weeks%s" % [Settlement.commas(int(army.men)), war.town(army.home).title,
				int((day - army.get("raised", day)) / 7.0), " (at home)" if war.at_home(army) else ""])
		lines.append("Men under arms are not working their fields.")
		lines.append("Click to go to them; right-click to hide.")
		var ids := long.map(func(a: Dictionary) -> int: return int(a.id))
		found.append({"id": "raised", "icon": "spear", "text": "\n".join(lines), "mark": str(ids),
			"go": func() -> void: _game.hud.army_list.go_to(ids[_turn % ids.size()])})
	return found

## Called every frame.
func refresh() -> void:
	var now := current().filter(func(a: Dictionary) -> bool: return _hidden.get(a.id, "") != a.mark)
	var changed := str(now.map(func(a: Dictionary) -> Array: return [a.id, a.mark])) \
		!= str(_alerts.map(func(a: Dictionary) -> Array: return [a.id, a.mark]))
	_alerts = now
	visible = not _alerts.is_empty()
	size = Vector2(maxf(_alerts.size() * (FLAG.x + GAP) - GAP, 0.0), FLAG.y)
	position.x = (get_viewport_rect().size.x - size.x) / 2.0
	if changed:
		queue_redraw()

## The alert under a point on the bar, or -1.
func _at(point: Vector2) -> int:
	var i := int(point.x / (FLAG.x + GAP))
	return i if point.x >= 0.0 and i < _alerts.size() else -1

## The words shown on pointing at a flag.
func _get_tooltip(point: Vector2) -> String:
	var i := _at(point)
	return "" if i < 0 else _alerts[i].text

## Left goes there, right hides.
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var i := _at(event.position)
	if i < 0:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var go: Callable = _alerts[i].go
		go.call()
		_turn += 1
		accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_hidden[_alerts[i].id] = _alerts[i].mark
		accept_event()

## Draws each flag as a hanging pennant with its sign.
func _draw() -> void:
	for i in _alerts.size():
		var at := Vector2(i * (FLAG.x + GAP), 0)
		var cloth := PackedVector2Array([at + Vector2(2, 3), at + Vector2(32, 3), at + Vector2(32, 38),
			at + Vector2(17, 30), at + Vector2(2, 38)])
		draw_colored_polygon(cloth, Color("a8342c"))
		cloth.append(cloth[0])
		draw_polyline(cloth, UiTheme.GOLD, 2.0)
		draw_line(at + Vector2(0, 2), at + Vector2(34, 2), UiTheme.GOLD, 4.0)
		match _alerts[i].icon:
			"spear":
				draw_line(at + Vector2(10, 27), at + Vector2(23, 11), UiTheme.PARCHMENT, 2.5)
				draw_line(at + Vector2(24, 27), at + Vector2(11, 11), UiTheme.PARCHMENT, 2.5)
				for tip: Vector2 in [Vector2(23, 11), Vector2(11, 11)]:
					draw_circle(at + tip, 2.5, UiTheme.PARCHMENT)
