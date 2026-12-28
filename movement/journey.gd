class_name Journey
extends RefCounted
# A trip being walked. Only the stretch just ahead is planned as tiles; the
# rest is a list of stages that Router fills in as the traveller gets near.

class Stage:
	var from: Vector2i
	var to: Vector2i
	var goal: Vector2i               # where this stretch of walking ends
	var sea: Array[Vector2i] = []    # a boat's tiles, already worked out
	var corner := Vector2i(-1, -1)   # where replanning round the join starts

	func _init(p_from: Vector2i, p_to: Vector2i, p_goal: Vector2i) -> void:
		from = p_from
		to = p_to
		goal = p_goal

var target: Vector2i
var end: Vector2i                    # where the planned steps finish
var steps: Array[Vector2i] = []      # next step last: removing from the end is cheap
var stages: Array[Stage] = []        # still to be planned, in order
var failed := false

func done() -> bool:
	return steps.is_empty() and stages.is_empty()
