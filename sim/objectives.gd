class_name Objectives
extends RefCounted
## The goals of each nation and of your house, broken into steps the game can
## check, and what meeting them pays. A goal's words are in
## data/history/nations.json, its steps in data/history/steps.json (the steps
## and rewards are the game's own: see TODO.md). Nothing is won or lost by them
## yet.
##
## A step's check is "kind:detail", for example "take:Plataea", "ships:30" or
## "hold:Potidaea:429" (still held in 429 BC). See _true for them all.

const STEPS := "res://data/history/steps.json"  ## nation -> a list of steps for each goal
## Weeks between looks.
const EVERY := 4
## City pay for a step and for a whole goal: drachmae to the city, contentment.
const CITY_STEP := [300, 2.0]
const CITY_GOAL := [1000, 5.0]  ## for a whole goal
## House pay: drachmae and standing in the city.
const HOUSE_STEP := [100, 3.0]
const HOUSE_GOAL := [300, 8.0]  ## for a whole goal
## Standing the house gains when its city meets a step or goal while it holds office.
const CITY_FAVOUR := [2.0, 6.0]
## Ships a computer's city lays down at a time when a goal asks for them.
const SHIPS := 5

static var _steps := {}  ## the parsed steps file

## Step or goal key -> the week it was met (-1: it was so from the start).
var done := {}
## The running game.
var _game: TerrainGame

## Ties the goals to a game.
func _init(game: TerrainGame) -> void:
	_game = game

## The steps file, read once.
static func steps() -> Dictionary:
	if _steps.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STEPS))
		_steps = parsed if parsed is Dictionary else {}
	return _steps

## The year BC, or 0 outside a scenario.
func _year() -> int:
	return int(Scenario.info().year) - _game.clock.year() + 1 if Scenario.active() else 0

## The town of this name, or null.
func _town(title: String) -> Settlement:
	return SeaWar._named(_game, title)

## The steps of your own city's goals: [{title, key, steps}].
func city_goals() -> Array:
	var home: Settlement = _game.leagues.nation(_game.family.home)
	if not Scenario.active():
		return _goals("SANDBOX", ["Feed your people", "Grow the city", "Keep your neighbours at bay"], home)
	var nation := Histories.nation(_game.family.home)
	if not steps().has(nation.name):
		return _goals("", nation.goals, home)
	return _goals(nation.name, nation.goals, home)

## Pairs goal titles with their steps. "me" is the town they belong to.
func _goals(nation: String, titles: Array, me: Settlement) -> Array:
	var lists: Array = steps().get(nation, [])
	var out := []
	for n in titles.size():
		var key := "%s|%d" % [nation if nation != "SANDBOX" else me.title, n]
		out.append({"title": titles[n], "key": key, "me": me, "steps": lists[n] if n < lists.size() else []})
	return out

## The goals of your house.
func house_goals() -> Array:
	var family := _game.family
	var titles := Histories.family_goals(family)
	var out := []
	for n in titles.size():
		var title := titles[n]
		var list: Array = []
		if title.begins_with("Win high office"):
			list = [["Stand for an office or hold one", "campaign"], ["Hold an office", "office"], ["Reach a standing of 50", "favour:50"]]
		elif title.begins_with("Keep your sacred"):
			list = [["Hold a feast or festival", "held"], ["Reach a standing of 40", "favour:40"], ["Reach a standing of 60", "favour:60"]]
		elif title.begins_with("Grow the family") or title.begins_with("Add to your estates"):
			list = [["Save 1,000 drachmae", "purse:1000"], ["Save 3,000 drachmae", "purse:3000"], ["Save 8,000 drachmae", "purse:8000"]]
		elif title.begins_with("Win a name"):
			list = [["Keep 20 armed retainers", "retinue:20"], ["Keep 60 armed retainers", "retinue:60"], ["Reach a standing of 50", "favour:50"]]
		elif title.begins_with("Build up your herds"):
			list = [["Save 1,000 drachmae", "purse:1000"], ["Reach a standing of 40", "favour:40"]]
		elif title.begins_with("Marry") or title.begins_with("Secure"):
			list = [["See one more of your children married", "married:%d" % (_married() + 1)], ["And another", "married:%d" % (_married() + 2)]]
		elif title.begins_with("Make your house"):
			list = [["Reach a standing of 40", "favour:40"], ["Reach a standing of 65", "favour:65"], ["Stand above every other house", "first"]]
		elif title.begins_with("Come through"):
			list = [["See 430 BC with 500 drachmae put by", "purse:500:430"], ["See 425 BC with 2,000 drachmae put by", "purse:2000:425"]]
		var key := "house|%s" % ("marry" if title.begins_with("Marry") or title.begins_with("Secure") else title)
		var found := []
		for pair: Array in list:
			found.append({"text": pair[0], "check": pair[1]})
		out.append({"title": title, "key": key, "me": null, "steps": found})
	return out

## Children of the house who have married.
func _married() -> int:
	var known := int(done.get("married_at_start", -1))
	var now := _game.family.children.filter(func(c: Person) -> bool: return c.spouse != null).size()
	if known < 0:
		done["married_at_start"] = now
		known = now
	return known

## The key of a goal's n-th step.
static func step_key(goal: Dictionary, n: int) -> String:
	return "%s|%s" % [goal.key, goal.steps[n].text]

## How many of a goal's steps are met.
func count(goal: Dictionary) -> int:
	var total := 0
	for n in goal.steps.size():
		if done.has(step_key(goal, n)):
			total += 1
	return total

## Whether "me" rules a town.
func _rules(me: Settlement, t: Settlement) -> bool:
	return _game.leagues.nation(t) == me or t.suzerain == me or t.holder == me or t.overlord == me

## Whether a step's check holds now for the town "me" (null for the house).
func _true(check: String, me: Settlement) -> bool:
	var part := check.split(":")
	var kind := part[0]
	var arg := part[1] if part.size() > 1 else ""
	var number := int(arg)
	var house := _game.household
	match kind:
		"campaign": return not house.campaigns.is_empty() or not house.posts.is_empty()
		"office": return not house.posts.is_empty()
		"held": return not house.last_held.is_empty()
		"favour": return house.favour >= number
		"retinue": return house.retinue >= number
		"purse": return house.treasury >= number and (part.size() < 3 or _year() <= int(part[2]))
		"married": return _game.family.children.filter(func(c: Person) -> bool: return c.spouse != null).size() >= number
		"first":
			var mine := house.standing_of(house.player_index())
			return range(_game.families.size()).all(func(i: int) -> bool:
				return i == house.player_index() or house.standing_of(i) < mine)
	if me == null:
		return false
	match kind:
		"food": return me.food >= me.food_need() * number
		"content": return me.satisfaction() >= number
		"content_until": return me.satisfaction() >= number and _year() <= int(part[2])
		"coin": return me.goods.get(Goods.MONEY, 0.0) + me.government.get("fund", 0.0) >= number
		"stores": return me.warehouses >= number
		"ships": return SeaWar.ships(_game, me.title) >= number and (part.size() < 3 or _year() == int(part[2]))
		"vassals": return _game.diplomacy.vassals_of(me).size() >= number
		"friends": return Alliances.of(_game, me).size() >= number
		"sybota": return _game.war_story.sybota == arg
		"fort": return _game.war_story.holder(_town(arg)) == me
		"league":
			var entry: Dictionary = _game.leagues.of(me)
			return not entry.is_empty() and _game.leagues.members(entry).size() >= number \
				and (part.size() < 3 or _year() <= int(part[2]))
		"others_war":
			var a := _town(arg)
			var b := _town(part[2])
			return a != null and b != null and _game.leagues.hostile(a, b)
	var town := me if arg == "SELF" else _town(arg)
	if town == null:
		return false
	match kind:
		"take": return _rules(me, town)
		"war": return _game.leagues.hostile(me, town)
		"ally": return Alliances.allied(_game, me, town)
		"friend": return _game.opinions.of(town, me) >= int(part[2])
		"opinion_below": return _game.opinions.of(town, me) <= int(part[2])
		"peace": return not _game.leagues.hostile(me, town) and _year() <= int(part[2])
		"hold":
			var mine := (town.overlord == null and town.suzerain == null and town.holder == null) if arg == "SELF" \
				or town == me else _rules(me, town)
			return mine and _year() == int(part[2])  # held in that very year
		"free":
			var lord := _town(part[2])
			var year := int(part[3])
			return lord != null and not _rules(lord, town) and not _game.leagues.bound(lord, town) \
				and (year == 0 or _year() <= year)
	return false

## Every nation on the map with goals of its own: [town, goals].
func _all() -> Array:
	var out := []
	var mine: Settlement = null if _game.family == null else _game.leagues.nation(_game.family.home)
	if mine != null:
		out.append([mine, city_goals()])
	if not Scenario.active():
		return out
	var nations := Histories.nations()
	var own: String = "" if mine == null else Histories.nation(_game.family.home).name
	for name: String in nations:
		if name == own:
			continue
		for title: String in nations[name].towns:
			var town := _town(title)
			if town != null and town.overlord == null:
				out.append([town, _goals(name, nations[name].goals, town)])
				break
	return out

## Marks what is already so when a game begins, without paying for it.
func baseline() -> void:
	if _game.family == null:
		return
	var groups := _all()
	groups.append([null, house_goals()])
	for group: Array in groups:
		for goal: Dictionary in group[1]:
			for n in goal.steps.size():
				if _true(goal.steps[n].check, group[0]):
					done[step_key(goal, n)] = -1
			if not goal.steps.is_empty() and count(goal) == goal.steps.size():
				done[goal.key] = -1

## Looks for newly met steps and pays for them.
func week(week_number: int) -> void:
	if _game.family == null or week_number % EVERY != 0:
		return
	var _p := Profiler.fn("Objectives.week")
	for group: Array in _all():
		_settle(group[0], group[1], week_number)
		_build(group[0], group[1])
	_settle(null, house_goals(), week_number)

## Checks one owner's goals. A null town is your house.
func _settle(me: Settlement, goals: Array, week_number: int) -> void:
	for goal: Dictionary in goals:
		if done.has(goal.key) or goal.steps.is_empty():
			continue
		for n in goal.steps.size():
			var key := step_key(goal, n)
			if not done.has(key) and _true(goal.steps[n].check, me):
				done[key] = week_number
				_pay(me, goal.steps[n].text, false)
		if count(goal) == goal.steps.size():
			done[goal.key] = week_number
			_pay(me, goal.title, true)

## Hands out the reward for a step or a whole goal, and says so.
func _pay(me: Settlement, words: String, whole: bool) -> void:
	var house := _game.household
	var what := "Goal met" if whole else "Step met"
	if me == null:
		var pay: Array = HOUSE_GOAL if whole else HOUSE_STEP
		house._spend(pay[0], "%s: %s" % [what.to_lower(), words])
		house.favour = clampf(house.favour + pay[1], 0.0, 100.0)
		house.note("%s for your house: %s (+%d drachmae, +%d standing)." % [what, words, pay[0], int(pay[1])], whole, "house")
		return
	var city: Array = CITY_GOAL if whole else CITY_STEP
	me.goods[Goods.MONEY] = me.goods.get(Goods.MONEY, 0.0) + city[0]
	for pop in me.pops:
		pop.satisfaction = clampf(pop.satisfaction + city[1], 0.0, 100.0)
	if whole:
		for friend in Alliances.of(_game, me):
			_game.opinions.change(friend, me, 5.0)
	var text := "%s for %s: %s" % [what, me.title, words]
	if me != _game.leagues.nation(_game.family.home):
		if whole:
			GameLog.write("NEWS", text)
		return
	var shared := ""
	if not house.posts.is_empty():
		var favour: float = CITY_FAVOUR[1 if whole else 0]
		house.favour = clampf(house.favour + favour, 0.0, 100.0)
		shared = " Your house shares the credit (+%d standing)." % int(favour)
	house.note("%s (+%d drachmae to the city, +%d contentment).%s" % [text, city[0], int(city[1]), shared], whole, "city")

## A computer's city lays down ships when a goal asks for more than it has.
func _build(me: Settlement, goals: Array) -> void:
	if _game.family != null and me == _game.leagues.nation(_game.family.home):
		return  # yours are built on your word
	var price := SHIPS * Fleets.SHIP_PRICE
	if me.goods.get(Goods.MONEY, 0.0) < price * 3:
		return
	for goal: Dictionary in goals:
		for n in goal.steps.size():
			var part: PackedStringArray = goal.steps[n].check.split(":")
			if part[0] == "ships" and not done.has(step_key(goal, n)) and SeaWar.ships(_game, me.title) < int(part[1]):
				var before := SeaWar.ships(_game, me.title)
				SeaWar.add_ships(_game, me.title, SHIPS)
				if SeaWar.ships(_game, me.title) > before:
					me.goods[Goods.MONEY] -= price
				return

## A town a computer's city wants to bring under it, from its unmet steps, or null.
func wanted_town(me: Settlement) -> Settlement:
	if not Scenario.active():
		return null
	var nations := Histories.nations()
	for name: String in nations:
		if me.title.trim_suffix(" †") not in nations[name].towns:
			continue
		for goal: Dictionary in _goals(name, nations[name].goals, me):
			for n in goal.steps.size():
				var part: PackedStringArray = goal.steps[n].check.split(":")
				if part[0] == "take" and not done.has(step_key(goal, n)):
					return _town(part[1])
	return null

## For saving.
func to_data() -> Dictionary:
	return done

## For loading.
func from_data(data: Dictionary) -> void:
	done = data.duplicate()

## The goals of one owner for the guide: each with its steps and whether met.
func report(goals: Array) -> Array:
	var out := []
	for goal: Dictionary in goals:
		var list := []
		for n in goal.steps.size():
			list.append({"step": goal.steps[n].text, "met": done.has(step_key(goal, n))})
		out.append({"goal": goal.title, "met": done.has(goal.key), "steps": list})
	return out
