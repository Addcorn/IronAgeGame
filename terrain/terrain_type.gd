class_name TerrainType
extends RefCounted

var move_cost: float
var passable: bool
var atlas_coords: Vector2i
var colour: Color

func _init(id: int, p_cost: float, p_colour: Color) -> void:
	move_cost = maxf(p_cost, 0.5)
	passable = p_cost > 0.0
	atlas_coords = Vector2i(id, 0)
	colour = p_colour
