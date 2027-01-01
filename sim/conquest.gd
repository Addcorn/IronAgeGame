class_name Conquest
extends RefCounted
## What becomes of a beaten town: mercy, slavery or expulsion for its people,
## and the flight of refugees from any place that is plundered.

## The choices a conqueror has -> what each is called.
const FATES := {"mercy": "Show mercy", "enslave": "Carry off slaves", "expel": "Drive people out"}
const ENSLAVED := 0.10       ## share of the free carried off into slavery
const SLAVES_A_MAN := 2      ## most captives each soldier can drive home
const EXPELLED := 0.30       ## share of the free driven from their homes
const FLIGHT := 0.10         ## share of a plunder's reach that also flees
const FEWEST := 5            ## smaller bands aren't worth counting
const REFUGE_KM := 60.0      ## as far as refugees get
const SLAVE_PRICE := 1.0     ## drachmae a captive fetches
const EXTRA_LOOT := 0.15     ## share of the stores taken when the owners are driven out

## Free people who can be moved: everyone but slaves.
static func free_people(s: Settlement) -> int:
	var total := 0
	for p in s.pops:
		if p.social_class != Pop.SocialClass.SLAVE:
			total += p.number
	return total

## Takes "count" free people out of a town, from each group alike. Returns them
## as [culture, race, religion, number].
static func take_free(game: TerrainGame, s: Settlement, count: int) -> Array:
	var free := free_people(s)
	count = mini(count, free)
	var taken := []
	var seen := 0
	var given := 0
	for p: Pop in s.pops.duplicate():
		if p.social_class == Pop.SocialClass.SLAVE:
			continue
		seen += p.number
		var up_to := int(float(seen) * count / maxi(free, 1))
		var these := up_to - given
		given = up_to
		if these > 0:
			taken.append([p.culture, p.race, p.religion, these])
			game.manager.change_pop(s, p, -these)
	return taken

## Settles people taken from "origin" in another town.
static func settle(game: TerrainGame, to: Settlement, people: Array, origin: String, class_: Pop.SocialClass) -> void:
	for group: Array in people:
		game.manager.add_pop(to, Pop.new(class_, group[0], group[1], group[2], group[3], 20.0, origin))

## Where those fleeing "from" would make for: the nearest towns that are not the
## enemy's.
static func refuges(game: TerrainGame, from: Settlement, enemy: Settlement) -> Array:
	var near: Array = game.settlements.filter(func(s: Settlement) -> bool:
		return not s.gone and s != from and s != enemy and s.suzerain != enemy and s.overlord != enemy \
			and s.type >= 3 and s.island == from.island \
			and s.pos.distance_to(from.pos) * Config.TILE_METRES < REFUGE_KM * 1000.0)
	near.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(from.pos) < b.pos.distance_squared_to(from.pos))
	return near.slice(0, 2)

## Sends refugees on their way. Returns how many went.
static func flee(game: TerrainGame, from: Settlement, count: int, enemy: Settlement) -> int:
	if count < FEWEST:
		return 0
	var havens := refuges(game, from, enemy)
	if havens.is_empty():
		return 0
	var people := take_free(game, from, count)
	var moved := 0
	for i in people.size():
		settle(game, havens[i % havens.size()], [people[i]], from.title, Pop.SocialClass.REFUGEE)
		moved += people[i][3]
	return moved

## A town has just been taken. You are asked what to do; others decide by their
## ruler's nature.
static func decide(war: War, army: Dictionary) -> void:
	var game := war._game
	if war._mine(army) and game.household != null:
		war.conquered.emit(army)
		return
	var from := war.town(army.home)
	var fate := "mercy"
	var rulers := Opinions.rulers(from)
	if not rulers.is_empty():
		var ruler: Person = rulers[0]
		if ruler.has_trait("Cruel") or (ruler.has_trait("Greedy") and war._rng.randf() < 0.6):
			fate = "enslave"
		elif not ruler.has_trait("Kind") and war._rng.randf() < 0.15:
			fate = "expel"
	apply(war, army, war.town(army.target), fate)

## Carries out the choice. Returns a line saying what was done.
static func apply(war: War, army: Dictionary, target: Settlement, fate: String) -> String:
	var game := war._game
	var from := war.town(army.home)
	var text := ""
	match fate:
		"mercy":
			game.repute.good(from, "mercy")
			game.opinions.change(target, from, 15.0)
			if target.government.has("regard") and war._mine(army):
				target.government.regard = minf(target.government.regard + 20.0, 100.0)
			text = "The people of %s are spared." % target.title
		"enslave":
			var count := mini(int(free_people(target) * ENSLAVED), int(army.men) * SLAVES_A_MAN)
			var people := take_free(game, target, count)
			settle(game, from, people, target.title, Pop.SocialClass.SLAVE)
			var moved: int = people.reduce(func(sum: int, g: Array) -> int: return sum + g[3], 0)
			var coin := moved * SLAVE_PRICE
			Purse.note("captives sold", coin)
			from.goods[Goods.MONEY] = from.goods.get(Goods.MONEY, 0.0) + coin
			if war._mine(army) and game.household != null:
				var share := int(coin * War.HOUSE_SHARE)
				from.goods[Goods.MONEY] -= share
				game.household._spend(share, "your share of the captives")
			game.opinions.change(target, from, -25.0)
			game.repute.deed(from, "slaves", target)
			if target.government.has("regard") and war._mine(army):
				target.government.regard = maxf(target.government.regard - 25.0, -100.0)
			text = "%s people of %s are carried off as slaves to %s." % [Settlement.commas(moved), target.title, from.title]
		"expel":
			var moved := flee(game, target, int(free_people(target) * EXPELLED), from)
			Battles.sack(war, army, target, EXTRA_LOOT, {"coin": 0.0, "food": 0.0, "goods": {}})
			game.opinions.change(target, from, -15.0)
			game.repute.deed(from, "slaves", target)
			text = "%s people are driven out of %s." % [Settlement.commas(moved), target.title]
	war._say(army, text)
	return text

## Cuts a town's hold on the one that has just beaten it, so that two places
## can never rule each other: the winner throws off the loser first.
static func throw_off(winner: Settlement, loser: Settlement) -> void:
	if winner.suzerain == loser:
		winner.suzerain = null
		winner.faction = false
	if winner.holder == loser:
		winner.holder = null
		winner.status = Settlement.Status.CITY_STATE if winner.type >= Config.CITY_STATE_TYPE \
			else Settlement.Status.INDEPENDENT
