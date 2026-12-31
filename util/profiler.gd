class_name Profiler
extends RefCounted
## Adds up where processing time goes and which actions happen most, while an
## observer run is watching. It does nothing the rest of the time.

static var on := false  ## whether anything is being measured
static var times := {}   ## part -> [times run, total ms, longest ms]
static var counts := {}  ## action -> how often
static var funcs := {}   ## function -> [calls, total us, longest us, us outside other timed functions]
## For each function running now, the microseconds spent in timed ones it called.
static var _open: Array[int] = []

## One call of a timed function. It is timed from when it is made until the
## function returns and lets go of it.
class Scope:
	var name: String  ## "Class.function"
	var began: int    ## microseconds

	## Notes when and what.
	func _init(of: String) -> void:
		name = of
		began = Time.get_ticks_usec()

	## The function has returned.
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			Profiler.close(name, began)

## Forgets everything gathered and starts, or stops, gathering.
static func start(gather := true) -> void:
	times = {}
	counts = {}
	funcs = {}
	_open = []
	on = gather

## Times the function it is called from: "var _p := Profiler.fn(...)" as the
## first line. Null, and next to no cost, while nothing is being measured. Only
## the main thread is measured.
static func fn(of: String) -> Scope:
	if not on or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return null
	_open.append(0)
	return Scope.new(of)

## Adds up a call that has ended.
static func close(of: String, began: int) -> void:
	if _open.is_empty():
		return  # begun before the figures were last cleared
	var took := Time.get_ticks_usec() - began
	var inner: int = _open.pop_back()
	if not _open.is_empty():
		_open[-1] += took
	if not on:
		return
	var f: Array = funcs.get(of, [0, 0, 0, 0])
	funcs[of] = [f[0] + 1, f[1] + took, maxi(f[2], took), f[3] + maxi(took - inner, 0)]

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
