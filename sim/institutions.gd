class_name Institutions
extends RefCounted
## The bodies within a town (crews, clubs, brotherhoods, sects, factions) and
## how the great houses become their patrons. Which bodies a town has is read
## from data/institutions.json; every figure is the game's own.

const FILE := "res://data/institutions.json"  ## the bodies and their towns
const PATRON := 30.0        ## regard a house needs to be a body's patron
const DRIFT := 0.25         ## regard lost each week with neglect
const COURT_CHANCE := 0.15  ## each week, that a rival house courts somebody
const COURT_GAIN := 6.0     ## regard a rival wins by it
const VOTE_EACH := 0.04     ## to your chance of office for each client
const VOTE_MOST := 0.2      ## the most clients can add
const PLEDGE := 0.1         ## added by canvassing you have called in
const CALL_COST := 2        ## obligations spent to call in help
const REST := 6             ## weeks before the same favour can be done again
const QUARREL_CHANCE := 0.03  ## each week, that two bodies fall out
const QUARREL_REST := 10    ## weeks of peace after a quarrel
const HOST_COST := 60       ## drachmae to feast the town's bodies at your house
const HOST_REGARD := 5.0    ## regard each of them takes away from it
const HOST_REST := 8        ## weeks before you can do so again
const GIFT_REGARD := 10.0   ## regard for paying for a building where a body meets
## Where each kind of building a house pays for stands.
const STANDS := {"temple": "sanctuary", "warehouse": "harbour", "granary": "agora", "market": "agora",
	"workshop": "craft"}

## favour -> [words, drachmae, regard won, obligations earned]
const FAVOURS := {
	"feast": ["Pay for their feast", 30, 10.0, 1],
	"work": ["Find work for their people", 60, 16.0, 2],
	"defend": ["Speak for one of theirs in court", 0, 12.0, 1],
}
## what a body gives -> what calling it in does
const GIVES := {
	"votes": "Canvass for you: a better chance at your next offices",
	"muster": "Turn out: your city's men fight 8% better for a season",
	"coin": "Open their purses: 100 drachmae",
	"muscle": "Lean on your strongest rival, who loses standing",
	"rumour": "Spread what they know about your strongest rival",
}
## issue -> [what is argued, what the "for" side wants, what the "against" side wants]
const ISSUES := {
	"war": ["whether the city should fight", "war", "peace"],
	"pay": ["how the city's money is spent", "public pay and works", "low levies"],
	"outsiders": ["the rights of foreigners", "a welcome", "closed doors"],
	"tradition": ["the old customs", "the ways of the fathers", "change"],
}

static var _all: Array = []  ## the file, read once

## body id -> regard for each house of your city
var regard := {}
var obligations := {}  ## body id -> what it owes your house
var leaders := {}      ## "city number:body id" -> the leader, as Person data
var rested := {}       ## "body id:favour" -> the week it may be done again
var pledged := 0       ## the week until which canvassing helps you
var quiet_until := 0   ## no quarrel before this week
var happenings: Happenings  ## what is going on in the town just now
var _game: TerrainGame  ## the world
var _rng := RandomNumberGenerator.new()  ## for chance

## Ties the bodies to a game.
func _init(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "institutions"])
	happenings = Happenings.new(game)

# ---------- What is where ----------

## Every body in the file.
static func all() -> Array:
	if _all.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_all = parsed if parsed is Array else []
	return _all

## The bodies of a town: its own if the scenario names it, else the common ones.
static func of(city: Settlement) -> Array:
	if city == null or city.gone or city.type < Config.TOWN_TYPE:
		return []
	var title := city.title.trim_suffix(Scenario.MADE_UP) if Scenario.active() else ""
	var own := all().filter(func(b: Dictionary) -> bool: return title in b.towns)
	return own if not own.is_empty() else all().filter(func(b: Dictionary) -> bool: return "any" in b.towns)

## A body by its id.
static func body(id: String) -> Dictionary:
	for b: Dictionary in all():
		if b.id == id:
			return b
	return {}

## How many belong to it in a town.
static func members(city: Settlement, b: Dictionary) -> int:
	var count := 0
	for p in city.pops:
		if p.social_class == int(b.social_class):
			count += p.number
	return maxi(int(count * float(b.share)), 12)

## Who leads a body in a town, made on first asking.
func leader(city: Settlement, id: String) -> Person:
	var key := "%d:%s" % [_game.settlements.find(city), id]
	if not leaders.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_game.world_seed, key])
		leaders[key] = Government._someone(city, rng, _game.clock.week, "", []).to_data()
	return Person.from_data(leaders[key])

# ---------- Patrons ----------

## The regard a body has for each house of your city.
func regards(id: String) -> Array:
	if not regard.has(id):
		var start: Array = []
		for i in _game.families.size():
			start.append(0.0 if i == _game.household.player_index() else float(absi(hash([_game.world_seed, id, i])) % 28))
		regard[id] = start
	return regard[id]

## Your house's regard with a body.
func yours(id: String) -> float:
	return float(regards(id)[_game.household.player_index()])

## The house that is a body's patron, by number, or -1.
func patron(id: String) -> int:
	var list := regards(id)
	var best := -1
	var most := PATRON
	for i in list.size():
		if float(list[i]) >= most:
			most = float(list[i])
			best = i
	return best

## Changes a house's regard with a body, and says if you have won or lost it.
func change(id: String, house: int, amount: float) -> void:
	var before := patron(id)
	var list := regards(id)
	list[house] = clampf(float(list[house]) + amount, -100.0, 100.0)
	var now := patron(id)
	var me := _game.household.player_index()
	if before != now and (before == me or now == me):
		_game.household.note("%s %s your house as patron." % [body(id).name,
			"now look to" if now == me else "no longer look to"], false, "politics")

## The bodies of your city that look to a house.
func clients(house: int) -> Array:
	return of(_game.family.home).filter(func(b: Dictionary) -> bool: return patron(b.id) == house)

## What your clients, and your rivals', do for your chance of office.
func vote_bonus() -> float:
	var me := _game.household.player_index()
	var mine := clients(me).size()
	var theirs := 0
	for b: Dictionary in of(_game.family.home):
		var who := patron(b.id)
		if who >= 0 and who != me:
			theirs += 1
	var canvass := PLEDGE if _game.clock.week < pledged else 0.0
	return minf(mine * VOTE_EACH, VOTE_MOST) - minf(theirs * VOTE_EACH / 2.0, VOTE_MOST / 2.0) + canvass

# ---------- What you can do ----------

## Why you can't do a body a favour, or "".
func favour_problem(id: String, kind: String) -> String:
	var house := _game.household
	if _game.clock.week < int(rested.get(id + ":" + kind, 0)):
		return "Done lately (once every %d weeks): ready in %d weeks." % [REST, int(rested[id + ":" + kind]) - _game.clock.week]
	var price: int = FAVOURS[kind][1]
	return "" if house.treasury >= price else "It costs %d drachmae." % price

## Does a body a favour. Returns what happened.
func do_favour(id: String, kind: String) -> String:
	if favour_problem(id, kind) != "":
		return favour_problem(id, kind)
	var house := _game.household
	var what: Array = FAVOURS[kind]
	var name: String = body(id).name
	rested[id + ":" + kind] = _game.clock.week + REST
	if what[1] > 0:
		house._spend(-int(what[1]), "a favour to %s" % name.trim_prefix("The ").to_lower())
	var said := "%s: done. They will remember it." % name
	if kind == "defend" and not Cheats.yes_man and _rng.randf() >= 0.3 + house.favour / 150.0:
		change(id, house.player_index(), -4.0)
		said = "%s: you speak, and the court is not moved." % name
	else:
		change(id, house.player_index(), what[2])
		obligations[id] = int(obligations.get(id, 0)) + int(what[3])
	house.note(said, false, "politics")
	return said

## Why you can't call on a body, or "".
func call_problem(id: String) -> String:
	if patron(id) != _game.household.player_index():
		return "They do not look to your house (%d of %d regard, and more than any rival)." % [
			roundi(yours(id)), int(PATRON)]
	if int(obligations.get(id, 0)) < CALL_COST:
		return "They do not owe you enough (%d of %d)." % [int(obligations.get(id, 0)), CALL_COST]
	return ""

## The rival house with the most standing, by number, or -1.
func _rival() -> int:
	var house := _game.household
	var best := -1
	for i in _game.families.size():
		if i != house.player_index() and (best < 0 or house.standing_of(i) > house.standing_of(best)):
			best = i
	return best

## Calls in what a body owes. Returns what happened.
func call_in(id: String) -> String:
	if call_problem(id) != "":
		return call_problem(id)
	var house := _game.household
	var b := body(id)
	obligations[id] = int(obligations[id]) - CALL_COST
	var said := "%s pay what they owe. " % b.name
	match b.gives:
		"votes":
			pledged = _game.clock.week + 26
			said += "They will canvass for you for half a year."
		"muster":
			_game.omens._add(_game.family.home, "war", 1.08, 13)
			said += "They turn out in strength this season."
		"coin":
			house._spend(100, "help from %s" % b.name.trim_prefix("The ").to_lower())
			said += "A purse of 100 drachmae arrives."
		_:
			var rival := _rival()
			var loss := 8.0 if b.gives == "muscle" else 6.0
			if rival >= 0:
				house.renown[str(rival)] = float(house.renown.get(str(rival), 0.0)) - loss
				said += "%s lose standing." % _game.families[rival].title()
	house.note(said, false, "politics")
	return said

# ---------- Your house's own hall and buildings ----------

## Why you can't feast the town's bodies at your house, or "".
func host_problem() -> String:
	if _game.clock.week < int(rested.get("host", 0)):
		return "Done lately (once every %d weeks): ready in %d weeks." % [HOST_REST, int(rested["host"]) - _game.clock.week]
	return "" if _game.household.treasury >= HOST_COST else "It costs %d drachmae." % HOST_COST

## Feasts the heads of every body at your house.
func host() -> String:
	if host_problem() != "":
		return host_problem()
	var house := _game.household
	house._spend(-HOST_COST, "a feast at your house")
	rested["host"] = _game.clock.week + HOST_REST
	for b: Dictionary in of(_game.family.home):
		change(b.id, house.player_index(), HOST_REGARD)
	var said := "The heads of the town's bodies eat at your table."
	house.note(said, false, "politics")
	return said

## Regard with the bodies that meet in a district, or a little with all of them
## where none does.
func warm(district: String, amount: float, house: int) -> void:
	var bodies := of(_game.family.home)
	var there := bodies.filter(func(b: Dictionary) -> bool: return b.district == district)
	for b: Dictionary in bodies if there.is_empty() else there:
		change(b.id, house, amount * (0.3 if there.is_empty() else 1.0))

## Records a building your house has paid for in its own city: "kind" is one of
## STANDS and "what" its god or industry. It is marked on the town map, and the
## bodies that meet there think the better of you.
func paid_for(city: Settlement, kind: String, what: String) -> void:
	if _game.family == null or city != _game.family.home:
		return
	var gifts: Array = city.government.get("gifts", [])
	gifts.append({"kind": kind, "what": what})
	city.government["gifts"] = gifts
	warm(STANDS[kind], GIFT_REGARD, _game.household.player_index())

## Whether your house has put up a building in a district.
func built_in(district: String) -> bool:
	return _game.family.home.government.get("gifts", []).any(
		func(g: Dictionary) -> bool: return STANDS.get(g.kind, "") == district)

# ---------- Quarrels ----------

## Two bodies of your city that want opposite things, as [issue, for, against],
## or [].
func quarrel() -> Array:
	var bodies := of(_game.family.home)
	var found: Array = []
	for issue: String in ISSUES:
		for a: Dictionary in bodies:
			for b: Dictionary in bodies:
				if int(a.stance.get(issue, 0)) > 0 and int(b.stance.get(issue, 0)) < 0:
					found.append([issue, a.id, b.id])
	return [] if found.is_empty() else found[_rng.randi() % found.size()]

## Takes a side: "backed" gains, "other" takes it amiss. With "" you stay out.
func side(backed: String, other: String) -> void:
	var me := _game.household.player_index()
	var rival := _rival()
	if backed == "":
		change(other, me, -3.0)
		return
	change(backed, me, 12.0)
	change(other, me, -12.0)
	obligations[backed] = int(obligations.get(backed, 0)) + 1
	if rival >= 0:  # your rival takes up whoever you passed over
		change(other, rival, 10.0)
	_game.household.note("You stand with %s against %s." % [body(backed).name, body(other).name], false, "politics")

## Puts a quarrel before you.
func ask(found: Array) -> EventWindow:
	var issue: Array = ISSUES[found[0]]
	var a := body(found[1])
	var b := body(found[2])
	var w := EventWindow.new("A quarrel in %s" % _game.family.home.title, "council")
	w.kind = "quarrel"
	var other := "the " + str(b.name).trim_prefix("The ")
	w.text("%s and %s are at odds over %s. %s want %s; %s want %s." % [a.name, other, issue[0], a.name, issue[1],
		other, issue[2]])
	w.choice("Stand with %s" % str(a.name).replace("The ", "the "), func() -> void: side(a.id, b.id))
	w.choice("Stand with %s" % str(b.name).replace("The ", "the "), func() -> void: side(b.id, a.id))
	w.choice("Stay out of it", func() -> void: side("", a.id if yours(a.id) > yours(b.id) else b.id))
	return _game.hud.popup(w)

# ---------- Time ----------

## Weekly: neglect, rivals courting, and quarrels.
func week() -> void:
	if _game.family == null or _game.household == null:
		return
	var bodies := of(_game.family.home)
	if bodies.is_empty():
		return
	var me := _game.household.player_index()
	for b: Dictionary in bodies:
		for i in _game.families.size():
			var now := float(regards(b.id)[i])
			# Your own buildings nearby keep you in mind, so you are forgotten more slowly.
			var fade := DRIFT * (0.5 if i == me and built_in(b.district) else 1.0)
			change(b.id, i, move_toward(now, 0.0, fade) - now)
	happenings.week()
	for i in _game.families.size():
		if i != me and _rng.randf() < COURT_CHANCE:
			change(bodies[_rng.randi() % bodies.size()].id, i, COURT_GAIN)
	if _game.clock.week >= quiet_until and _rng.randf() < QUARREL_CHANCE:
		var found := quarrel()
		if not found.is_empty():
			quiet_until = _game.clock.week + QUARREL_REST
			ask(found)

# ---------- Saving ----------

## Everything to be saved.
func to_data() -> Dictionary:
	return {"regard": regard, "obligations": obligations, "leaders": leaders, "rested": rested,
		"pledged": pledged, "quiet": quiet_until, "happenings": happenings.list, "next_happening": happenings._next}

## Restores saved ties.
func from_data(data: Dictionary) -> void:
	regard = data.get("regard", {})
	obligations = data.get("obligations", {})
	leaders = data.get("leaders", {})
	rested = data.get("rested", {})
	pledged = int(data.get("pledged", 0))
	quiet_until = int(data.get("quiet", 0))
	happenings.list = data.get("happenings", [])
	happenings._next = int(data.get("next_happening", 1))
