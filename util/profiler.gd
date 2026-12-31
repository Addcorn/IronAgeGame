class_name Profiler
extends RefCounted
## Adds up where processing time goes and which actions happen most, while an
## observer run is watching. It does nothing the rest of the time.

static var on := false  ## whether anything is being measured
static var times := {}   ## part -> [times run, total ms, longest ms]
static var counts := {}  ## action -> how often

## Forgets everything gathered and starts, or stops, gathering.
static func start(gather := true) -> void:
	times = {}
	counts = {}
	on = gather

## Records one run of a part.
static func add(part: String, ms: float) -> void:
	if not on:
		return
	var t: Array = times.get(part, [0, 0.0, 0.0])
	times[part] = [t[0] + 1, t[1] + ms, maxf(t[2], ms)]

## Times a part that began at "started" (microseconds) and returns the time now.
static func lap(part: String, started: int) -> int:
	var now := Time.get_ticks_usec()
	add(part, (now - started) / 1000.0)
	return now

## Counts an action.
static func count(action: String, n := 1) -> void:
	if on:
		counts[action] = counts.get(action, 0) + n

## [[name, value]] for the largest entries, where "value" picks the figure.
static func top(from: Dictionary, most: int, value: Callable) -> Array:
	var found: Array = from.keys().map(func(k: String) -> Array: return [k, value.call(from[k])])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return found.slice(0, most)
