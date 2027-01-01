class_name GameClock
extends RefCounted
## Game time, counted in weeks. A year has four seasons of 13 weeks.

## Emitted each time a new week begins.
signal week_passed

## Season names, starting with spring.
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const SPEEDS := [0.0, 0.25, 1.0, 2.0, 4.0]  ## 0 = paused
## Button labels for the speeds, in the same order.
const NAMES := ["Pause", "¼x", "1x", "2x", "4x"]
## Position in SPEEDS of normal (1x) speed.
const NORMAL := 2

var week := Config.START_WEEK  ## weeks since the start of year 1
var speed := 0                 ## position in SPEEDS
var fast := 0.0  ## for long test runs: how many times normal speed, or 0
var _resume := NORMAL          ## speed to go back to after a pause
## Seconds counted towards the next week.
var _timer := 0.0

## The time in days, for things that happen part way through a week.
func day() -> float:
	return (week + clampf(_timer / Config.SECONDS_PER_WEEK, 0.0, 0.999)) * 7.0

## Adds real time and starts a new week when enough has passed.
func advance(delta: float) -> void:
	if speed == 0:
		return
	_timer += delta * (fast if fast > 0.0 else SPEEDS[speed])
	# At most one week per frame, so a slow frame can't snowball.
	if _timer >= Config.SECONDS_PER_WEEK:
		_timer = minf(_timer - Config.SECONDS_PER_WEEK, Config.SECONDS_PER_WEEK)
		step()

## Moves on exactly one week.
func step() -> void:
	week += 1
	week_passed.emit()

## Changes the speed (0 pauses).
func set_speed(value: int) -> void:
	var was := speed
	speed = clampi(value, 0, SPEEDS.size() - 1)
	if speed != was:
		GameLog.write("ACTION", "Time %s" % ("paused" if speed == 0 else "at " + NAMES[speed]))
		if speed == 0:
			PauseWatch.stopped(Time.get_ticks_msec(), PauseWatch.caller() if Scenario.debug else "")
		elif was == 0:
			PauseWatch.started(Time.get_ticks_msec())
	if speed > 0:
		_resume = speed

## Pauses, or goes back to the last speed.
func toggle_pause() -> void:
	set_speed(_resume if speed == 0 else 0)

## Current year, starting at 1.
func year() -> int:
	return week / 52 + 1

## Weeks since the start of the year.
func week_of_year() -> int:
	return week % 52

## Name of the current season.
func season() -> String:
	return SEASONS[week_of_year() / 13]

## The date as shown to the player.
func date_text() -> String:
	return "%s, %s, week %d" % [Scenario.year_words(year()), season(), week_of_year() % 13 + 1]
