class_name PauseWatch
extends RefCounted
## Debug aid (see TODO: remove once the needless pauses are gone). While debug
## marks are on, it notes in the log when the player has to start the clock
## again and again, and what keeps stopping it.

const UNPAUSES := 3      ## this many starts of the clock
const WITHIN_MS := 1000  ## within this long is reported
const AT_ONCE_MS := 1000 ## a stop this soon after a start is reported too

## When the clock was lately started, in milliseconds.
static var starts: Array[int] = []
## Reports made this session.
static var reports := 0

## The clock has been started again after a pause.
static func started(now: int) -> void:
	if not Scenario.debug:
		return
	starts.append(now)
	while not starts.is_empty() and now - starts[0] > WITHIN_MS:
		starts.pop_front()
	if starts.size() >= UNPAUSES:
		_report("unpaused %d times within %d ms" % [starts.size(), WITHIN_MS])
		starts.clear()

## The clock has been stopped. "by" says what stopped it.
static func stopped(now: int, by: String) -> void:
	if Scenario.debug and not starts.is_empty() and now - starts.back() <= AT_ONCE_MS:
		_report("stopped again %d ms after being started, by %s" % [now - starts.back(), by])

## Who called for the stop: only known in debug builds of the engine.
static func caller() -> String:
	var stack := get_stack()
	for frame: Dictionary in stack:
		if not str(frame.source).ends_with("game_clock.gd") and not str(frame.source).ends_with("pause_watch.gd"):
			return "%s:%d %s()" % [str(frame.source).get_file(), frame.line, frame.function]
	return "unknown"

## Writes a report to the log.
static func _report(text: String) -> void:
	reports += 1
	GameLog.write("PAUSE", text)
