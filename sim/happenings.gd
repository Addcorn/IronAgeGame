class_name Happenings
extends RefCounted
## Things going on in your own town that you may do something about: a fire in
## the slums, a brawl between two bodies in the agora, a rival house courting
## one of them. Each is flagged on the town map for a few weeks; left alone, it
## plays out without you. Every figure is the game's own.

const CHANCE := 0.07       ## each week, that something new happens
const MOST := 2            ## how many can be going on at once
const LASTS := 4           ## weeks before it plays out unanswered
const REBUILD := 80        ## drachmae to rebuild after a fire
const PAY_OFF := 40        ## drachmae to quiet a brawl
const OUTBID := 50         ## drachmae to outbid a rival
const FIRE_HARM := 0.1     ## damage to the town from an unfought fire

## What is going on: {id, kind, district, until, a, b, rival}
var list: Array = []
var _next := 1                       ## the number of the next happening
var _game: TerrainGame               ## the world
var _rng := RandomNumberGenerator.new()  ## for chance

## Ties the happenings to a game.
func _init(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "happenings"])

## Lets old happenings play out, and now and then starts a new one.
func week() -> void:
	var now := _game.clock.week
	for h: Dictionary in list.duplicate():
		if now >= int(h.until):
			_ignored(h)
			list.erase(h)
	if list.size() < MOST and _rng.randf() < CHANCE:
		start(["fire", "brawl", "courting"][_rng.randi() % 3])

## Starts a happening of a kind ("fire", "brawl" or "courting"), if the town
## allows it. Returns it, or {}.
func start(kind: String) -> Dictionary:
	if list.any(func(h: Dictionary) -> bool: return h.kind == kind):
		return {}
	var ties := _game.institutions
	var bodies := Institutions.of(_game.family.home)
	var h := {"id": _next, "kind": kind, "until": _game.clock.week + LASTS, "a": "", "b": "", "rival": -1}
	match kind:
		"fire":
			h.district = "slums"
		"brawl":
			if bodies.size() < 2:
				return {}
			var first := _rng.randi() % bodies.size()
			h.a = bodies[first].id
			h.b = bodies[(first + 1 + _rng.randi() % (bodies.size() - 1)) % bodies.size()].id
			h.district = "agora"
		_:
			var rival := ties._rival()
			if bodies.is_empty() or rival < 0:
				return {}
			var body: Dictionary = bodies[_rng.randi() % bodies.size()]
			h.a = body.id
			h.rival = rival
			h.district = body.district
	_next += 1
	list.append(h)
	_game.household.note("%s (see the Town screen)." % words(h), false, "city")
	return h

## What is going on, in a sentence.
func words(h: Dictionary) -> String:
	match h.kind:
		"fire": return "Fire has broken out in the slums"
		"brawl": return "A brawl between %s and %s in the agora" % [_name(h.a), _name(h.b)]
	return "%s are courting %s" % [_game.families[int(h.rival)].title(), _name(h.a)]

## A body's name inside a sentence.
func _name(id: String) -> String:
	return "the " + str(Institutions.body(id).name).trim_prefix("The ")

## The choices open to you: [words, why you can't or "", what choosing does].
func choices(h: Dictionary) -> Array:
	var short := func(price: int) -> String:
		return "" if _game.household.treasury >= price else "It costs %d drachmae." % price
	match h.kind:
		"fire":
			return [["Pay to rebuild (%d drachmae)" % REBUILD, short.call(REBUILD), func() -> String: return answer(h, 0)],
				["Send your people to fight it", "", func() -> String: return answer(h, 1)]]
		"brawl":
			return [["Stand with %s" % _name(h.a), "", func() -> String: return answer(h, 0)],
				["Stand with %s" % _name(h.b), "", func() -> String: return answer(h, 1)],
				["Pay both sides off (%d drachmae)" % PAY_OFF, short.call(PAY_OFF), func() -> String: return answer(h, 2)]]
	return [["Outbid them (%d drachmae)" % OUTBID, short.call(OUTBID), func() -> String: return answer(h, 0)],
		["Speak against them", "", func() -> String: return answer(h, 1)]]

## Takes the choice numbered "pick". Returns what came of it.
func answer(h: Dictionary, pick: int) -> String:
	if h not in list:
		return "It is over."
	var ties := _game.institutions
	var house := _game.household
	var me := house.player_index()
	var said := ""
	match h.kind:
		"fire":
			if pick == 0:
				house._spend(-REBUILD, "rebuilding after the fire")
				_warm(h.district, 8.0)
				house.favour = minf(house.favour + 4.0, 100.0)
				said = "You pay to rebuild. The poor quarters will not forget it."
			elif _rng.randf() < 0.6:
				house.favour = minf(house.favour + 3.0, 100.0)
				said = "Your people put the fire out."
			else:
				_burn()
				said = "Your people fight the fire, but much is lost."
		"brawl":
			if pick == 2:
				house._spend(-PAY_OFF, "quieting a brawl")
				ties.change(h.a, me, 3.0)
				ties.change(h.b, me, 3.0)
				said = "Coins change hands and the fists come down."
			else:
				var backed: String = h.a if pick == 0 else h.b
				ties.side(backed, h.b if pick == 0 else h.a)
				said = "You stand with %s." % _name(backed)
		_:
			if pick == 0:
				house._spend(-OUTBID, "outbidding a rival")
				ties.change(h.a, me, 10.0)
				said = "Your gifts are the better ones."
			elif _rng.randf() < 0.5:
				ties.change(h.a, int(h.rival), -10.0)
				said = "What you say sticks. They think less of your rival."
			else:
				ties.change(h.a, me, -5.0)
				said = "What you say is taken as spite."
	list.erase(h)
	house.note(said, false, "politics")
	return said

## How it goes when you do nothing.
func _ignored(h: Dictionary) -> void:
	var ties := _game.institutions
	var me := _game.household.player_index()
	match h.kind:
		"fire":
			_burn()
		"brawl":
			ties.change(h.a, me, -4.0)
			ties.change(h.b, me, -4.0)
		_:
			ties.change(h.a, int(h.rival), 15.0)

## The unfought fire takes its toll on the town.
func _burn() -> void:
	var home := _game.family.home
	home.government["damage"] = minf(float(home.government.get("damage", 0.0)) + FIRE_HARM, 1.0)

## Regard with the bodies of a district, or a little with all where none meet there.
func _warm(district: String, amount: float) -> void:
	_game.institutions.warm(district, amount, _game.household.player_index())
