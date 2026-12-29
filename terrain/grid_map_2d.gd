## One byte per tile instead of one object per tile.

class_name GridMap2D
extends RefCounted

## Emitted when one tile changes.
signal cell_changed(pos: Vector2i)

## Width and height in tiles.
var size: Vector2i
## One terrain id per tile, row by row.
var tiles := PackedByteArray()
var occupants: Dictionary = {}  ## Vector2i -> Unit

## Makes an empty map.
func _init(p_size: Vector2i) -> void:
	size = p_size
	tiles.resize(size.x * size.y)

## Whether a position is on the map.
func has_cell(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y

## Terrain id at a position.
func get_terrain(p: Vector2i) -> int:
	return tiles[p.y * size.x + p.x]

## Changes a tile and announces it.
func set_terrain(p: Vector2i, id: int) -> void:
	tiles[p.y * size.x + p.x] = id
	cell_changed.emit(p)
