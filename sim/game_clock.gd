class_name GameClock
extends RefCounted
## Game time, counted in weeks. A year has four seasons of 13 weeks.

## Emitted each time a new week begins.
signal week_passed

## Season names, starting with spring.
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const SPEEDS := [0.0, 0.25, 1.0, 2.0, 4.0, 8.0, 16.0]  ## 0 = paused
## Button labels for the speeds, in the same order.
const NAMES := ["Pause", "¼x", "1x", "2x", "4x", "8x", "16x"]
## Position in SPEEDS of normal (1x) speed.
const NORMAL := 2
## Position of 4x: what "advance a week" runs at, and what the tests watch at.
const FOUR := 4

var week := Config.START_WEEK  ## weeks since the start of year 1
var speed := 0                 ## position in SPEEDS
var fast := 0.0  ## for long test runs: how many times normal speed, or 0
var _resume := NORMAL          ## speed to go back to after a pause
## Seconds counted towards the next week.
var _timer := 0.0
## Seconds of game time still to run before pausing, after "advance"; else 0.
var left := 0.0
## Why an event has stopped the clock, newest last; empty if none has.
var stopped_by: PackedStringArray = []
## The frames it happened in: windows that open in those frames belong to the
## event, and answering them starts time again.
var stop_frames := {}
## Frame -> the kind of report that stopped it then (see Household.PAUSE_KINDS).
var stop_kinds := {}
## [speed, seconds left] to go back to once the event is answered.
var _held: Array = []

## The time in days, for things that happen part way through a week.
func day() -> float:
	return (week + clampf(_timer / Config.SECONDS_PER_WEEK, 0.0, 0.999)) * 7.0

## Adds real time and starts a new week when enough has passed.
func advance(delta: float) -> void:
	if speed == 0:
		return
	var passed: float = delta * (fast if fast > 0.0 else SPEEDS[speed])
	var over := false
	if left > 0.0:
		over = passed >= left
		passed = left + 0.00001 if over else passed  # a hair over, so the week turns
		left = 0.0 if over else left - passed
	_timer += passed
	# At most one week per frame, so a slow frame can't snowball.
	if _timer >= Config.SECONDS_PER_WEEK:
		_timer = minf(_timer - Config.SECONDS_PER_WEEK, Config.SECONDS_PER_WEEK)
		step()
	if over:
		var was := _resume
		set_speed(0)
		_resume = was

## Runs on for this many weeks and then pauses. Anything that changes the speed,
## a report that stops the clock included, ends it early.
func advance_weeks(count: int) -> void:
	var was := _resume
	set_speed(FOUR)
	_resume = was
	left = count * Config.SECONDS_PER_WEEK

## Stops the clock because something has happened, remembering how fast it ran.
## Does nothing if you had stopped it yourself.
func stop_for(why: String, kind := "") -> void:
	if speed > 0:
		var was := [speed, left]
		set_speed(0)
		_held = was
	elif stopped_by.is_empty():
		return
	stopped_by.append(why)
	stop_frames[Engine.get_process_frames()] = true
	if kind != "" or not stop_kinds.has(Engine.get_process_frames()):
		stop_kinds[Engine.get_process_frames()] = kind

## Starts time again after an event, as it was running before.
func carry_on() -> void:
	if stopped_by.is_empty():
		return
	var was := _held
	set_speed(was[0])
	left = was[1]

## How far through the week it is, from 0 to 1, for running a week unseen.
func set_part(part: float) -> void:
	_timer = clampf(part, 0.0, 0.999) * Config.SECONDS_PER_WEEK

## Moves on exactly one week.
func step() -> void:
	week += 1
	week_passed.emit()

## Changes the speed (0 pauses).
func set_speed(value: int) -> void:
	var was := speed
	left = 0.0
	stopped_by.clear()  # once you touch the clock, no event is holding it
	stop_frames.clear()
	stop_kinds.clear()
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
