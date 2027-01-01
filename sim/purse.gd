class_name Purse
extends RefCounted
## A tally of where town coin comes from and where it goes, for the yearly log.
## Nothing in the game reads it back; it is for balancing.

## reason -> drachmae since the last yearly line (negative: coin gone).
static var tally := {}

## Records coin made or spent.
static func note(reason: String, amount: float) -> void:
	if amount != 0.0:
		tally[reason] = tally.get(reason, 0.0) + amount

## The year's figures in words, biggest first, then starts again.
static func take() -> String:
	var keys := tally.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return absf(tally[a]) > absf(tally[b]))
	var parts := PackedStringArray(keys.map(func(k: String) -> String: return "%s %+d" % [k, roundi(tally[k])]))
	tally = {}
	return ", ".join(parts)
