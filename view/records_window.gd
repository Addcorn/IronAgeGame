class_name RecordsWindow
extends RefCounted
## The window of graphs: pick a figure to see how it has moved and why.

## Opens it, showing one of Records.SERIES.
static func open(game: TerrainGame, what := "treasury") -> EventWindow:
	if game.family == null:
		return null
	var w := EventWindow.new("Records", null)
	w.kind = "records"
	_fill(game, w, what)
	return game.hud.popup(w)

## Fills the window for one figure.
static func _fill(game: TerrainGame, w: EventWindow, what: String) -> void:
	w.clear()
	var keys := Records.SERIES.keys()
	w.option("Show", keys.map(func(k: String) -> Array: return [Records.SERIES[k], k]), keys.find(what),
		func(i: int) -> void: _fill.call_deferred(game, w, keys[i]))
	w.add(Graph.of(Records.series(game, what)))
	w.text("Why:\n" + "\n".join(Records.why(game, what)))
	w.choice("Close", Callable())
