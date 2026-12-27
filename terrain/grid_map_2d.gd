# One byte per tile instead of one object per tile.
class_name GridMap2D
extends RefCounted

signal cell_changed(pos: Vector2i)

var size: Vector2i
var tiles := PackedByteArray()
var occupants: Dictionary = {}  # Vector2i -> Unit

func _init(p_size: Vector2i) -> void:
	size = p_size
	tiles.resize(size.x * size.y)

func has_cell(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y

func get_terrain(p: Vector2i) -> int:
	return tiles[p.y * size.x + p.x]

func set_terrain(p: Vector2i, id: int) -> void:
	tiles[p.y * size.x + p.x] = id
	cell_changed.emit(p)
