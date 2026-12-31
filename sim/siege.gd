class_name Siege
extends RefCounted
## The rules of walled cities: what it takes to ring one or to storm it, what
## feeds it, and what a week outside (and inside) the walls costs. Armies are the
## plain records kept by War. All figures are the game's own.

## Defensive works a walled city can add, each making it harder to take.
const WORKS := {
	"towers": {"name": "towers", "price": 200, "weeks": 30},
	"ditch": {"name": "a ditch and outworks", "price": 150, "weeks": 20},
	"citadel": {"name": "a citadel", "price": 500, "weeks": 52},
}
## Cities that start the historical game with a high citadel.
const CITADELS := ["Athens", "Corinth", "Thebes", "Argos"]
const STORM_LEAST := 5.0     ## attackers to each defender to storm bare walls
const STORM_MOST := 8.0      ## and the best defended ones
const RING_LEAST := 2.0      ## attackers to each defender to ring bare walls
const RING_MOST := 4.0       ## and the best defended ones
const MOST_LEVEL := 3        ## works that count towards those figures
const LEAST_DAYS := 84.0     ## no walled city is starved out sooner than this
const STARVE_WEEKS := 8      ## weeks a city holds out with nothing left to eat
const SEA_GIVES_UP := 84.0   ## days an army sits before a city it can't cut off
const RATION := 0.75         ## share of its usual bread a besieged city eats
const CAMP_FEVER := 0.015    ## share of a besieging army lost each week
const INSIDE_EARLY := 0.002  ## share of the city lost each week while food lasts
const INSIDE_HUNGRY := 0.02  ## and once it is gone
const TERMS_AFTER := 56.0    ## days before a city will talk

## How well a town is fortified, 0 (bare walls) to MOST_LEVEL.
static func level(s: Settlement) -> int:
	var found := s.defences.size()
	for pair: Array in Walls.LONG_WALLS:
		if s.title.trim_suffix(Scenario.MADE_UP) == pair[0]:
			found += 1
	return mini(found, MOST_LEVEL)

## Attackers needed for each defender to go over the walls.
static func storm_ratio(s: Settlement) -> float:
	return lerpf(STORM_LEAST, STORM_MOST, level(s) / float(MOST_LEVEL))

## Attackers needed for each defender to close a ring round the town.
static func ring_ratio(s: Settlement) -> float:
	return lerpf(RING_LEAST, RING_MOST, level(s) / float(MOST_LEVEL))

## What holds the walls, counted without the walls' own help. Behind a wall every
## man who can bear arms turns out, not just the few who can be had at once.
static func defenders(war: War, s: Settlement) -> float:
	var open := war.garrison(s) / war.wall_factor(s)
	if s.walled.is_empty():
		return open
	var rest := war.available(s) * (1.0 - War.DEFENDERS) * war.edge_of(s)
	return open + rest * (War.SPARTA_AT_HOME if war.homeland(s) else 1.0)

## Attackers to each defender.
static func ratio(war: War, army: Dictionary) -> float:
	return army.men * army.edge / maxf(defenders(war, war.town(army.target)), 1.0)

## A town's defences and what they ask of an attacker, in words.
static func words(s: Settlement) -> String:
	if s.walled.is_empty():
		return "No walls"
	var parts := ["walls"]
	for work: String in s.defences:
		parts.append(WORKS[work].name)
	return "%s. To besiege: %s to 1. To storm: %s to 1" % [", ".join(parts).capitalize() if parts.size() == 1
		else "Walls, " + ", ".join(parts.slice(1)), _figure(ring_ratio(s)), _figure(storm_ratio(s))]

## A ratio without needless decimals.
static func _figure(value: float) -> String:
	return "%d" % roundi(value) if is_equal_approx(value, roundf(value)) else "%.1f" % value

## The harbour a town is fed through: its own, or the port its long walls reach.
static func port(war: War, s: Settlement) -> Settlement:
	if s.harbour:
		return s
	if s.walled.is_empty():
		return null
	for pair: Array in Walls.LONG_WALLS:
		if s.title.trim_suffix(Scenario.MADE_UP) == pair[0]:
			var found := SeaWar._named(war._game, pair[1])
			return found if found != null and found.harbour else null
	return null

## Whether food still reaches a town by sea, so that it can't be starved.
static func sea_fed(war: War, s: Settlement) -> bool:
	var found := port(war, s)
	return found != null and not found.blockaded and not s.blockaded \
		and (found == s or found.holder == null)

## Why this army can't go over the walls, or "".
static func storm_problem(war: War, army: Dictionary, day: float) -> String:
	var target := war.town(army.target)
	if army.phase != "siege":
		return "The city must first be besieged."
	if not Battles.engines_ready(army, day):
		return "The rams and ladders are not ready."
	if ratio(war, army) < storm_ratio(target) and not Cheats.yes_man:
		return "Storming these walls needs %s men to each defender; you have %.1f." % [
			_figure(storm_ratio(target)), ratio(war, army)]
	return ""

## An army arrives before walls: it rings them if it is strong enough.
static func invest(war: War, army: Dictionary, day: float) -> void:
	var target := war.town(army.target)
	var home := war.town(army.home)
	if ratio(war, army) < ring_ratio(target) and not Cheats.yes_man:
		war._say(army, "The army of %s is too small to ring %s: it needs %s men to each defender and has %.1f." % [
			home.title, target.title, _figure(ring_ratio(target)), ratio(war, army)])
		war._finish(army, day)
		return
	Battles._resent(war, army, target, "take")
	army.phase = "siege"
	army.path = [army.at, army.at]
	army.siege = 0.0
	army.starved = 0
	army.city_food = target.food
	army.siege_start = day
	army.from = day
	army.until = day + 7.0
	war._say(army, "%s shuts its gates. %s is under siege." % [target.title, target.title])
	_send_ships(war, army, day)

## A computer city with idle warships closes its enemy's harbour.
static func _send_ships(war: War, army: Dictionary, day: float) -> void:
	var found := port(war, war.town(army.target))
	if found == null or war.commandable(army):
		return
	for f: Dictionary in war._game.fleets.list:
		if int(f.home) == int(army.home) and f.order == "station" and f.path.is_empty() and int(f.ships) >= 10:
			war._game.fleets.order(f, "blockade", day, war._index(found))
			return

## One week of a siege: the city eats, the camp sickens, and one side or the
## other may give up.
static func week(war: War, army: Dictionary, day: float) -> void:
	var game := war._game
	var target := war.town(army.target)
	var fed := sea_fed(war, target)
	var first := war.armies.filter(func(a: Dictionary) -> bool:
		return a.phase == "siege" and int(a.target) == int(army.target))
	# Only one of several camps counts the city's bread.
	if first.is_empty() or first[0] == army:
		if fed:
			army.city_food = target.food
			army.starved = 0
		else:
			var left: float = minf(army.get("city_food", target.food), target.food) - target.food_need() * RATION
			army.starved = int(army.get("starved", 0)) + 1 if left <= 0.0 else 0
			army.city_food = maxf(left, 0.0)
			target.food = minf(target.food, army.city_food)
			var share := INSIDE_HUNGRY if left <= 0.0 else INSIDE_EARLY
			game.manager.set_population(target, target.population - ceili(target.population * share))
			Events._cheer(target, -6.0 if left <= 0.0 else -1.5)
	var fell := war._bury(army, CAMP_FEVER)
	var dead: Dictionary = army.get("siege_dead", {})
	for kind: String in fell:
		dead[kind] = dead.get(kind, 0) + fell[kind]
	army.siege_dead = dead
	var spent: float = day - army.get("siege_start", day)
	var thin := ratio(war, army) < ring_ratio(target) * 0.75 and not Cheats.yes_man
	if army.men < 20 or thin or (fed and spent >= SEA_GIVES_UP and army.command in ["", "auto"]):
		if fed and not thin:
			war._say(army, "%s is fed by sea. Without a fleet off her harbour there is no taking her." % target.title)
		elif thin:
			war._say(army, "Too few are left to hold the ring round %s." % target.title)
		war._say(army, "The siege of %s is given up." % target.title)
		Battles.siege_over(war, army, day, false)
		war.recall(army, day)
	elif int(army.get("starved", 0)) >= STARVE_WEEKS and spent >= LEAST_DAYS:
		war._say(army, "Starved, %s opens its gates." % target.title)
		Battles.siege_over(war, army, day, true)
		war._subdue(army)
		war._finish(army, day)
	else:
		army.until = day + 7.0
		Battles.siege_council(war, army, day)

## Weeks of bread a besieged city has left, for the besieger's eyes.
static func weeks_left(war: War, army: Dictionary) -> float:
	var target := war.town(army.target)
	return minf(army.get("city_food", target.food), target.food) / maxf(target.food_need() * RATION, 0.001)

## The chance a besieged city would yield if asked now.
static func terms_chance(war: War, army: Dictionary, day: float) -> float:
	var target := war.town(army.target)
	if sea_fed(war, target) or day - army.get("siege_start", day) < TERMS_AFTER:
		return 0.0
	var hunger := clampf(1.0 - weeks_left(war, army) / 20.0, 0.0, 1.0)
	var starving := clampf(int(army.get("starved", 0)) / float(STARVE_WEEKS), 0.0, 1.0)
	return clampf(0.02 + 0.2 * hunger * hunger + 0.7 * starving, 0.0, 0.9)

## Gives a new world's great cities their towers, and the famous ones a citadel.
static func fortify_start(game: TerrainGame) -> void:
	for s: Settlement in game.settlements:
		if s.walled.is_empty() or s.type < 5:
			continue
		if not "towers" in s.defences:
			s.defences.append("towers")
		if Scenario.active() and s.title.trim_suffix(Scenario.MADE_UP) in CITADELS and not "citadel" in s.defences:
			s.defences.append("citadel")

## Now and then a great city at war adds to its defences.
static func build_week(game: TerrainGame, week_number: int) -> void:
	if week_number % 26 != 0 or game.leagues == null:
		return
	for s: Settlement in game.settlements:
		if s.gone or s.type < 5 or s.walled.is_empty() or game.leagues.enemies(s).is_empty() \
				or (game.family != null and s == game.family.home):
			continue
		for kind: String in WORKS:
			if kind in s.defences or Walls._building(s, kind):
				continue
			if s.goods.get(Goods.MONEY, 0.0) >= WORKS[kind].price:
				s.goods[Goods.MONEY] -= WORKS[kind].price
				Walls.begin(s, kind, week_number)
			break
