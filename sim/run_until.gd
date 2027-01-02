class_name RunUntil
extends RefCounted
## "Run until something happens": runs time fast and stops it when what you are
## waiting for comes about, saying what it was.

const SPEED := 5            ## position of 8x in GameClock.SPEEDS
const MOST_WEEKS := 104     ## given up after this long
## What can be waited for, and how each is offered.
const KINDS := {"any": "Anything happens", "army": "An army arrives or attacks",
	"done": "Something is finished", "festival": "The next festival", "season": "The next season"}

var kind := ""              ## what is being waited for, or ""
var _game: TerrainGame
var _from := 0              ## the week it began
var _week := 0              ## the week last looked at
var _resume := 0            ## the speed to leave as the one to resume
var _armies := {}           ## army number -> what it was doing
var _done: Array = []       ## [orders out, works under way, things built]

func _init(game: TerrainGame) -> void:
	_game = game

## Starts the clock and watches for the thing.
func start(wanted: String) -> void:
	if _game.family == null:
		return
	_resume = _game.clock._resume
	_game.clock.set_speed(SPEED)
	kind = wanted
	_from = _game.clock.week
	_week = _from
	_armies = _army_states()
	_done = _progress()

## What each army that concerns you is doing.
func _army_states() -> Dictionary:
	var found := {}
	for army: Dictionary in _game.war.armies:
		if ArmySides.concerns_you(_game, army) and (_game.war.is_mine(army) or _game.scouting.army_seen(army)):
			found[int(army.id)] = army.phase
	return found

## Your orders out, your city's works under way, and what stands built.
func _progress() -> Array:
	var home := _game.family.home
	var built: int = home.defences.size() + home.warehouses + home.granaries + int(home.market_hall) + int(home.harbour)
	for name: String in home.buildings:
		built += int(home.buildings[name])
	return [_game.household.orders.size(), home.government.get("works", {}).size(), built]

## Why the army news is worth stopping for, or "".
func _army_news() -> String:
	var now := _army_states()
	var found := ""
	for id: int in now:
		var army := _game.war.find(id)
		var where := "the army of %s" % _game.war.town(army.home).title
		if not _armies.has(id):
			if ArmySides.colour(_game, army) == ArmySides.AGAINST_YOU:
				found = "A hostile army is in sight: %s." % where
		elif now[id] != _armies[id] and now[id] in ["siege", "raid", "battle", "hold"]:
			found = "%s has arrived or joined a fight." % where.capitalize()
	_armies = now
	return found

## Why it should stop now, or "".
func _reached() -> String:
	var clock := _game.clock
	if kind in ["army", "any"]:
		var news := _army_news()
		if news != "":
			return news
	if clock.week == _week:
		return ""
	_week = clock.week
	if kind in ["done", "any"]:
		var now := _progress()
		var finished: bool = now[0] < _done[0] or now[1] < _done[1] or now[2] > _done[2]
		_done = now
		if finished:
			return "Something you were waiting on is finished."
	if kind in ["festival", "any"]:
		var home := _game.family.home
		var feast := Lore.next_festival(home.title, clock.week)
		var today := int(feast.weeks) == 0 if not feast.is_empty() \
			else Events.festival_week(home.religion) == clock.week % 52
		if today:
			return "It is festival week in %s." % home.title
	if kind == "season" and clock.week % 13 == 0:
		return "%s has begun." % clock.season()
	if clock.week - _from >= MOST_WEEKS:
		return "Two years have passed without it."
	return ""

## Called every frame.
func check() -> void:
	if kind == "":
		return
	if _game.clock.speed != SPEED:  # you, or an event, have taken the clock back
		kind = ""
		_keep_speed()
		return
	var why := _reached()
	if why != "":
		kind = ""
		_game.clock.stop_for(why)
		_keep_speed()
		_game.toolbar.say(why)

## Whatever starts time again should use your own speed, not the fast one.
func _keep_speed() -> void:
	var clock := _game.clock
	if clock.stopped_by.is_empty():
		return
	clock._held = [_resume, 0.0]
	clock._resume = _resume
