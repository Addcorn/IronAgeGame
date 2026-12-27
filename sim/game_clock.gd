class_name GameClock
extends RefCounted
# Game time, counted in weeks. A year has four seasons of 13 weeks.

signal week_passed

const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const SPEEDS := [0.0, 1.0, 2.0, 4.0]  # 0 = paused

var week := Config.START_WEEK  # weeks since the start of year 1
var speed := 0                 # position in SPEEDS
var _resume := 1               # speed to go back to after a pause
var _timer := 0.0

func advance(delta: float) -> void:
	if speed == 0:
		return
	_timer += delta * SPEEDS[speed]
	# At most one week per frame, so a slow frame can't snowball.
	if _timer >= Config.SECONDS_PER_WEEK:
		_timer = minf(_timer - Config.SECONDS_PER_WEEK, Config.SECONDS_PER_WEEK)
		step()

func step() -> void:
	week += 1
	week_passed.emit()

func set_speed(value: int) -> void:
	speed = clampi(value, 0, SPEEDS.size() - 1)
	if speed > 0:
		_resume = speed

func toggle_pause() -> void:
	set_speed(_resume if speed == 0 else 0)

func year() -> int:
	return week / 52 + 1

func week_of_year() -> int:
	return week % 52

func season() -> String:
	return SEASONS[week_of_year() / 13]

func date_text() -> String:
	return "Year %d, %s, week %d" % [year(), season(), week_of_year() % 13 + 1]
