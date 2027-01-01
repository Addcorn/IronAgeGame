class_name WallLayer
extends Node2D
## Draws city walls, their gates and harbour piers over the map.

## Zoomed further out than this, walls are too small to draw.
const HIDE_ZOOM := 0.025

## The running game.
var _game: TerrainGame
## Settlement -> {lines, piers, walled, harbour, cells}, in map pixels. A town is
## worked out again only when something about its own stretch has changed.
var _made := {}
var _inside := {}  ## every walled cell, so joined towns share one circuit
## The camera zoom last drawn at, which sets the line width.
var _zoom := 0.0

## Remembers the game.
func setup(game: TerrainGame) -> void:
	_game = game
	z_index = 1

## Walls or harbours have changed somewhere: forget the towns that it touches.
func refresh() -> void:
	var _p := Profiler.fn("WallLayer.refresh")
	if _game == null:  # tools that run the world without a screen never set this up
		return
	var now := Walls.all_walled(_game)
	var near := {}  # cells that changed, and those beside them
	var w := Config.COARSE_SIZE.x
	for both: Array in [[now, _inside], [_inside, now]]:
		for i: int in both[0]:
			if not both[1].has(i):
				for n: int in [i, i - 1, i + 1, i - w, i + w]:
					near[n] = true
	_inside = now
	for s: Settlement in _made.keys():
		var made: Dictionary = _made[s]
		var same: bool = made.walled == s.walled and made.harbour == s.harbour and (not s.harbour or made.cells == s.cells)
		if same:
			for i in s.walled:
				if near.has(i):
					same = false
					break
		if not same:
			_made.erase(s)
	queue_redraw()

## The ground has changed (a new road opens a gate): work every town out afresh
## at the next redraw.
func forget() -> void:
	_made.clear()

## Redraws when the zoom changes enough to matter.
func _process(_delta: float) -> void:
	var zoom := _game._camera.zoom.x
	if absf(zoom - _zoom) > _zoom * 0.05:
		_zoom = zoom
		visible = zoom >= HIDE_ZOOM
		queue_redraw()

## The pixel position of a point given in tiles.
func _pixel(tile: Vector2) -> Vector2:
	return tile * Config.TILE

## Works out one town's wall lines and piers.
func _make(s: Settlement) -> Dictionary:
	var lines := PackedVector2Array()
	for p in Walls.lines(_game, s, _inside):
		lines.append(_pixel(p))
	var piers := PackedVector2Array()
	if s.harbour:
		piers = _piers(s)
	return {"lines": lines, "piers": piers, "walled": s.walled.duplicate(), "harbour": s.harbour,
		"cells": s.cells.duplicate()}

## Up to three piers running from the town's shore into the sea.
func _piers(s: Settlement) -> PackedVector2Array:
	var found := PackedVector2Array()
	var w := Config.COARSE_SIZE.x
	var used: Array[Vector2i] = []
	for i in s.cells:
		var here := Vector2i(i % w, i / w)
		for side: Vector2i in Walls._SIDES:
			var p := here + side
			if used.size() >= 3 or not _game.overview.has_cell(p) or not _game.is_sea(p * Config.DETAIL):
				continue
			if used.any(func(u: Vector2i) -> bool: return Vector2(u - here).length() < 4.0):
				continue
			used.append(here)
			var from := (Vector2(here) + Vector2(0.5, 0.5) + Vector2(side) * 0.3) * Config.DETAIL
			found.append_array([_pixel(from), _pixel(from + Vector2(side) * Config.DETAIL * 2.0)])
	return found

## Draws piers, then walls with a dark edge so they read as solid stone.
func _draw() -> void:
	var _p := Profiler.fn("WallLayer._draw")
	if _game == null or _game.manager == null:
		return
	var width := maxf(Config.TILE * 0.55, 3.0 / maxf(_zoom, 0.001))
	if _inside.is_empty():
		_inside = Walls.all_walled(_game)
	for s: Settlement in _game.settlements:
		if s.gone or (s.walled.is_empty() and not s.harbour):
			continue
		if not _made.has(s):
			_made[s] = _make(s)
		var made: Dictionary = _made[s]
		if not made.piers.is_empty():
			draw_multiline(made.piers, Color("3b2a18"), width * 1.6)
			draw_multiline(made.piers, Color("a8814f"), width)
		if not made.lines.is_empty():
			draw_multiline(made.lines, Color("241d14"), width * 1.8)
			draw_multiline(made.lines, Color("cfc7b4"), width)
