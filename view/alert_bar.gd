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
	_threats(found)
	_city(found)
	_house(found)
	return found

## Adds a flag if there is anything to say: "lines" are its words.
func _flag(found: Array, id: String, icon: String, lines: PackedStringArray, go: Callable, mark := "") -> void:
	if lines.size() < 2:
		return
	lines.append("Click to see; right-click to hide.")
	found.append({"id": id, "icon": icon, "text": "\n".join(lines), "go": go,
		"mark": mark if mark != "" else str(lines.size())})

## Armies coming for your city.
func _threats(found: Array) -> void:
	var _p := Profiler.fn("AlertBar._threats")
	var war := _game.war
	var foes := war.armies.filter(func(a: Dictionary) -> bool:
		# the sighting check is the slow one, so it comes last
		return not war.is_mine(a) and war.town(a.target) == _game.family.home and a.phase != "return" \
			and _game.scouting.army_seen(a))
	var lines := PackedStringArray(["Coming for your city:"])
	for army: Dictionary in foes:
		lines.append("%s men of %s" % [Settlement.commas(int(army.men)), war.town(army.home).title])
	var ids := foes.map(func(a: Dictionary) -> int: return int(a.id))
	_flag(found, "threat", "shield", lines, func() -> void: _game.hud.army_list.go_to(ids[_turn % ids.size()]), str(ids))
	_friends(found)

const MOST_NAMED := 8  ## attacks listed on the allies' flag

## Armies on their way to your allies, lord or vassals.
func _friends(found: Array) -> void:
	var war := _game.war
	var home := _game.family.home
	var foes := war.armies.filter(func(a: Dictionary) -> bool:
		if war.is_mine(a) or a.has("relief") or a.phase == "return" \
				or a.get("objective", {}).get("kind", "") not in ["take", "raid", "pillage"]:
			return false
		var aim := war.town(a.target)
		return aim != home and war.town(a.home) != home \
			and (aim.suzerain == home or home.suzerain == aim or Alliances.allied(_game, home, aim)) \
			and _game.scouting.army_seen(a))
	var lines := PackedStringArray(["Your friends are attacked:"])
	for army: Dictionary in foes.slice(0, MOST_NAMED):
		lines.append("%s on %s" % [war.town(army.home).title, war.town(army.target).title])
	if foes.size() > MOST_NAMED:
		lines.append("and %d more" % (foes.size() - MOST_NAMED))
	var ids := foes.map(func(a: Dictionary) -> int: return int(a.id))
	_flag(found, "friends", "spear", lines, func() -> void: _game.hud.army_list.go_to(ids[_turn % ids.size()]), str(ids))

## Hunger, anger and disloyalty.
func _city(found: Array) -> void:
	var home := _game.family.home
	var hungry := PackedStringArray(["Going hungry:"])
	var angry := PackedStringArray(["Close to revolt:"])
	for s: Settlement in _game.settlements:
		if s.gone or not (s == home or s.suzerain == home):
			continue
		if s.hunger > 0.01:
			hungry.append(s.title)
		if s.satisfaction() < 35.0 or (s.suzerain == home and s.loyalty < 25.0):
			angry.append(s.title)
	_flag(found, "hunger", "grain", hungry, func() -> void: RecordsWindow.open(_game, "food"))
	_flag(found, "unrest", "fist", angry, func() -> void: RecordsWindow.open(_game, "mood"))

## Prisoners to ransom and grown children still unwed.
func _house(found: Array) -> void:
	var war := _game.war
	var held := war.captives.filter(func(c: Dictionary) -> bool: return c.ours or c.taken_by_us)
	var lines := PackedStringArray(["Prisoners:"])
	for c: Dictionary in held:
		lines.append("%s, %s" % [c.name, "held by " + war.town(c.holder).title if c.ours else "your prisoner"])
	_flag(found, "captive", "chain", lines, func() -> void: WarTalk.captive(_game, held[_turn % held.size()]), str(lines))
	var unwed := PackedStringArray(["Of age and unmarried:"])
	var adult := Races.named(_game.family.race).adult_age
	for child: Person in _game.family.children:
		if child.spouse == null and child.age(_game.clock.week) >= adult:
			unwed.append(child.name)
	_flag(found, "unwed", "ring", unwed, func() -> void: _game.hud.show_screen(Screens.FAMILY), str(unwed))

## Called every frame.
func refresh() -> void:
	var _p := Profiler.fn("AlertBar.refresh")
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
	var _p := Profiler.fn("AlertBar._draw")
	for i in _alerts.size():
		var at := Vector2(i * (FLAG.x + GAP), 0)
		var cloth := PackedVector2Array([at + Vector2(2, 3), at + Vector2(32, 3), at + Vector2(32, 38),
			at + Vector2(17, 30), at + Vector2(2, 38)])
		draw_colored_polygon(cloth, Color("a8342c"))
		cloth.append(cloth[0])
		draw_polyline(cloth, UiTheme.GOLD, 2.0)
		draw_line(at + Vector2(0, 2), at + Vector2(34, 2), UiTheme.GOLD, 4.0)
		match _alerts[i].icon:
			"shield":
				draw_circle(at + Vector2(17, 18), 9.0, UiTheme.PARCHMENT)
				draw_circle(at + Vector2(17, 18), 3.0, Color("a8342c"))
			"grain":
				draw_line(at + Vector2(17, 29), at + Vector2(17, 10), UiTheme.PARCHMENT, 2.0)
				for k in 3:
					for side in [-1.0, 1.0]:
						draw_line(at + Vector2(17, 16 + k * 4), at + Vector2(17 + side * 6, 11 + k * 4), UiTheme.PARCHMENT, 2.0)
			"fist":
				draw_rect(Rect2(at + Vector2(10, 14), Vector2(14, 10)), UiTheme.PARCHMENT)
				for k in 4:
					draw_rect(Rect2(at + Vector2(10 + k * 3.6, 10), Vector2(2.6, 5)), UiTheme.PARCHMENT)
				draw_rect(Rect2(at + Vector2(14, 24), Vector2(7, 5)), UiTheme.PARCHMENT)
			"chain":
				for x: float in [12.0, 22.0]:
					draw_arc(at + Vector2(x, 19), 6.0, 0.0, TAU, 16, UiTheme.PARCHMENT, 2.5)
			"ring":
				draw_arc(at + Vector2(17, 21), 8.0, 0.0, TAU, 20, UiTheme.PARCHMENT, 3.0)
				draw_circle(at + Vector2(17, 11), 3.0, UiTheme.GOLD)
			"spear":
				draw_line(at + Vector2(10, 27), at + Vector2(23, 11), UiTheme.PARCHMENT, 2.5)
				draw_line(at + Vector2(24, 27), at + Vector2(11, 11), UiTheme.PARCHMENT, 2.5)
				for tip: Vector2 in [Vector2(23, 11), Vector2(11, 11)]:
					draw_circle(at + tip, 2.5, UiTheme.PARCHMENT)
