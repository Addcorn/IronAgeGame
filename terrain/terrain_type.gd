class_name TerrainType
extends RefCounted

## One kind of terrain: its movement cost, tile picture and map colour.

## Cost of crossing a tile (at least 0.5).
var move_cost: float
## Whether it can be walked on.
var passable: bool
## Which picture in the tile atlas it uses.
var atlas_coords: Vector2i
## Colour on overview maps.
var colour: Color

## Makes a terrain kind.
func _init(id: int, p_cost: float, p_colour: Color) -> void:
	move_cost = maxf(p_cost, 0.5)
	passable = p_cost > 0.0
	atlas_coords = Vector2i(id, 0)
	colour = p_colour
