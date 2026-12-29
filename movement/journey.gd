class_name Journey
extends RefCounted
## A trip being walked. Only the stretch just ahead is planned as tiles; the
## rest is a list of stages that Router fills in as the traveller gets near.

## A leg of the trip that has not been planned yet.
class Stage:
	## Tile the leg starts on.
	var from: Vector2i
	## Tile the leg ends on.
	var to: Vector2i
	## Tile where this stretch of walking ends.
	var goal: Vector2i
	## A boat's tiles, already worked out.
	var sea: Array[Vector2i] = []
	## Where replanning round the join starts.
	var corner := Vector2i(-1, -1)

	## Makes a leg.
	func _init(p_from: Vector2i, p_to: Vector2i, p_goal: Vector2i) -> void:
		from = p_from
		to = p_to
		goal = p_goal

## Tile the traveller is heading for.
var target: Vector2i
var end: Vector2i                    ## where the planned steps finish
var steps: Array[Vector2i] = []      ## next step last: removing from the end is cheap
var stages: Array[Stage] = []        ## still to be planned, in order
## Set when no way could be found.
var failed := false

## Whether there is nothing left to walk.
func done() -> bool:
	return steps.is_empty() and stages.is_empty()
