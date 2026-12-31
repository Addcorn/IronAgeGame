class_name Sacred
extends RefCounted
## The religious moments of the war, read from data/religion/war_events.json, and
## the holy month in which Spartans will not march. Both belong to the
## historical scenario only.
##
## An event's "effects" are each one of: "mood" (who, amount), "plague" (who,
## share of the people lost), "regard" (who, amount), "opinion" (a, b, amount),
## "ally" (a, b), "war", "fleet" (who, ships, at), "sail" (who, to) and "sybota". An "everyone" event is shown to any player. "who" is a town, which includes its demes and subjects, or "all".

const EVENTS := "res://data/religion/war_events.json"  ## the list of events
## The events leading up to the war, for an early start.
const PRELUDE := "res://data/religion/prelude.json"
## The weeks of the year the Karneia is kept, in late summer.
const KARNEIA := [22, 25]

## The game these happen in.
var _game: TerrainGame
var done := {}  ## titles of the events already past

## Ties the events to a game.
func _init(game: TerrainGame) -> void:
	_game = game

## Every event due in this game: the war's, and with an early start those that
## led up to it.
static func events() -> Array:
	var all := []
	for file: String in ([PRELUDE, EVENTS] if Scenario.early else [EVENTS]):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if parsed is Array:
			all.append_array(parsed)
	return all

## Whether this is the month the men of Sparta's lands may not march to attack.
static func holy_month(home: Settlement, week_number: int) -> bool:
	if not Scenario.active() or Scenario.fantasy or home == null:
		return false
	var of_year := week_number % 52
	var head := home.deme_of if home.deme_of != null else (home.overlord if home.overlord != null else home)
	return head.title == "Sparta" and of_year >= KARNEIA[0] and of_year <= KARNEIA[1]

## Brings on whatever falls due this week.
func week(week_number: int) -> void:
	if not Scenario.active():
		return
	var year := int(Scenario.info().year) - _game.clock.year() + 1
	for event: Dictionary in events():
		if done.has(event.title) or int(event.year) != year or week_number % 52 < int(event.week):
			continue
		# In fantasy the war still breaks out; the rest of history does not.
		if Scenario.fantasy and not event.effects.any(func(e: Dictionary) -> bool: return e.do == "war"):
			continue
		done[event.title] = true
		_happen(event)

## The town of this name, or null.
func _named(title: String) -> Settlement:
	for s: Settlement in _game.settlements:
		if not s.gone and s.title == title:
			return s
	return null

## A town with its demes and subjects, or every town for "all".
func _reach(who: String) -> Array:
	if who == "all":
		return _game.settlements.filter(func(s: Settlement) -> bool: return not s.gone)
	var head := _named(who)
	if head == null:
		return []
	return _game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and (s == head or s.deme_of == head or s.overlord == head))

## Applies one event and says so: in a window if it touches the player's own
## city, in the log if not.
func _happen(event: Dictionary) -> void:
	var home: Settlement = _game.family.home if _game.family != null else null
	var ours := false
	var fought := false  ## the player has a window of their own for it
	for effect: Dictionary in event.effects:
		if effect.do == "opinion":
			var a := _named(effect.a)
			var b := _named(effect.b)
			if a != null and b != null:
				_game.opinions.change(a, b, float(effect.amount))
				_game.opinions.change(b, a, float(effect.amount))
			continue
		if effect.do == "war":
			Scenario.begin_war(_game)
			ours = true
			continue
		if effect.do == "ally":
			var first := _named(effect.a)
			var second := _named(effect.b)
			if first != null and second != null and not _game.leagues.bound(first, second):
				_game.leagues.found_one("%s of %s and %s" % [Leagues.KINDS["defensive"][0], first.title, second.title],
					"defensive", [first, second], "5fa8b8")
			continue
		match effect.do:
			"fleet":
				SeaWar.add_ships(_game, effect.who, int(effect.ships), effect.get("at", ""))
				continue
			"sail":
				SeaWar.send(_game, effect.who, effect.to)
				continue
			"sybota":
				fought = SeaWar.player_side(_game) != ""
				SeaWar.sybota(_game)
				continue
		var reached := _reach(effect.who)
		ours = ours or (effect.who != "all" and home in reached)
		for s: Settlement in reached:
			match effect.do:
				"mood":
					for p in s.pops:
						p.satisfaction = clampf(p.satisfaction + float(effect.amount), 0.0, 100.0)
				"plague":
					for p: Pop in s.pops.duplicate():
						var lost := int(p.number * float(effect.share))
						if lost > 0:
							_game.manager.change_pop(s, p, -lost)
				"regard":
					if s.government.has("regard"):
						s.government.regard = clampf(s.government.regard + float(effect.amount), -100.0, 100.0)
	var title := Lore.marked(event.title, event)
	GameLog.write("NEWS", title)
	if _game.household == null:
		return
	ours = ours or event.get("everyone", false) or (home != null and event.at == home.title)
	_game.household.note("%s: %s" % [title, event.text], ours, "city")
	if ours and not fought:
		var w := EventWindow.new(title, "temple")
		w.text(event.text)
		w.choice("So be it", Callable())
		_game.hud.popup(w)
