class_name ArmySides
extends RefCounted
## Who an army is fighting, and whose side it is on as you see it.

const HOSTILE := ["take", "raid", "pillage"]  ## orders that mean harm to a town
const SAME_FIGHT_KM := 3.0                    ## armies fighting this close fight each other

## Colours of an army's marker.
const MINE := Color("5aa0ff")
const AGAINST_YOU := Color("e0554a")
const FRIEND := Color("5fbf6a")
const OTHERS := Color("a8a29a")

## The town whose army or walls this army is set against, or null if none.
static func foe(war: War, army: Dictionary, day: float) -> Settlement:
	var home := war.town(army.home)
	if army.phase == "return":
		return null
	if army.phase == "battle":
		var near := SAME_FIGHT_KM * 1000.0 / Config.TILE_METRES
		var here := war.position_of(army, day)
		for other: Dictionary in war.armies:
			if other != army and other.phase == "battle" and war.town(other.home) != home \
					and war.position_of(other, day).distance_to(here) <= near \
					and Supply.enemies(war, home, war.town(other.home)):
				return war.town(other.home)
	var objective: Dictionary = army.get("then", army.get("objective", {}))
	var kind: String = objective.get("kind", "")
	if kind == "destroy":
		var hunted := war.find(int(objective.army))
		return null if hunted.is_empty() else war.town(hunted.home)
	if kind in HOSTILE and int(objective.get("town", -1)) >= 0:
		var aim := war.town(objective.town)
		return null if aim == home else aim
	if army.phase in ["siege", "raid", "battle"]:
		var aim := war.town(army.target)
		return null if aim == home else aim
	return null

## "against Sparta", or "".
static func words(war: War, army: Dictionary, day: float) -> String:
	var other := foe(war, army, day)
	return "" if other == null else "against %s" % other.title

## The colour to mark an army with.
static func colour(game: TerrainGame, army: Dictionary) -> Color:
	var war := game.war
	if war.is_mine(army):
		return MINE
	if game.family == null:
		return OTHERS
	var mine := game.family.home
	var theirs := war.town(army.home)
	if theirs == mine:
		return FRIEND
	if foe(war, army, game.clock.day()) == mine or Supply.enemies(war, mine, theirs):
		return AGAINST_YOU
	return FRIEND if war.welcome(mine, theirs) else OTHERS

## Whether this army's fight is any of your business: yours, or on one side.
static func concerns_you(game: TerrainGame, army: Dictionary) -> bool:
	return colour(game, army) != OTHERS
