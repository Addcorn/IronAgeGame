class_name Diplomacy
extends RefCounted
## Vassal zones. A zone that touches a more populous one may bend the knee to it.
## It keeps its own centre and later starts paying tribute. Once the first years
## are over it breaks away only if it is unhappy, not frightened of some other
## power near it, and strong enough to stand up to its lord. Unhappy vassals of
## one lord band together in a liberty faction and rise as one.

const UNFRIENDLY := -10.0  ## combined feelings at or below this end all dealings

## What places think of each other, once a household exists.
static var book: Opinions
## Towns with their gates shut against everyone (see Nature).
static var closed := {}

## Armies and fighting strength; without it, numbers of people stand in.
var war: War
## Every settlement.
var _list: Array[Settlement]
## World seed, for repeatable chance.
var _seed: int

## Only friendly or neutral places deal. There is no war yet, so this goes by race.
static func will_trade(a: Settlement, b: Settlement) -> bool:
	var feeling: float = Races.named(a.race).relations.get(b.race, 0.0) \
		+ Races.named(b.race).relations.get(a.race, 0.0)
	return not closed.has(a) and not closed.has(b) and feeling > UNFRIENDLY and (book == null or book.ill_will(a, b) > Opinions.FEUD)

## Remembers the settlements.
func _init(manager: SettlementManager, world_seed: int) -> void:
	_list = manager.list
	_seed = world_seed

## Call once a week, after the food has been gathered in. Returns news to show.
func tick(week: int, zones: Influence) -> PackedStringArray:
	var _p := Profiler.fn("Diplomacy.tick")
	var news := PackedStringArray()
	var members := _members()
	_pay_tribute(week, members)
	if week % 4 == 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, week])  # the same after loading a save
		var people := {}
		for centre: Settlement in members:
			var total := 0
			for s: Settlement in members[centre]:
				total += s.population
			people[centre] = total
		_update_loyalty(week, people, rng, news)
		_seek_vassals(week, zones, people, rng, news)
	return news

## Ends ties that no longer make sense, after zones have been redrawn.
func prune() -> void:
	for s in _list:
		if s.suzerain != null and (s.overlord != null or s.suzerain.overlord != null
				or s.suzerain.suzerain != null):
			_release(s)

## The settlements that are vassals of a centre.
func vassals_of(centre: Settlement) -> Array[Settlement]:
	var found: Array[Settlement] = []
	for s in _list:
		if s.suzerain == centre:
			found.append(s)
	return found

## Each zone centre -> everyone in its zone, itself included.
func _members() -> Dictionary:
	var members := {}
	for s in _list:
		if s.gone:
			continue
		var centre := s.overlord if s.overlord != null else s
		if not members.has(centre):
			members[centre] = []
		members[centre].append(s)
	return members

## Tribute is a share of what the vassal zone makes, sent to the leader's city.
func _pay_tribute(week: int, members: Dictionary) -> void:
	for s in _list:
		s.tribute = 0.0
	for centre: Settlement in members:
		var lord := centre.suzerain
		if lord == null or week - centre.vassal_since < Config.TRIBUTE_AFTER_WEEKS:
			continue
		var sent := 0.0
		var crates := 0
		for s: Settlement in members[centre]:
			if s.hunger <= 0.01:  # the hungry are let off
				var spare := maxf(s.food - s.food_need() * Config.TRADE_TOP_UP_WEEKS, 0.0)
				var share := minf(s.produced * Config.TRIBUTE_SHARE, spare)
				s.food -= share
				sent += share
			if week % 4 == 0:
				var goods := int(s.luxury_goods * Config.TRIBUTE_LUXURY_SHARE)
				s.luxury_goods -= goods
				crates += goods
		centre.tribute = sent
		var km := Vector2(centre.pos - lord.pos).length() * Config.TILE_METRES * Config.DETAIL / 1000.0
		var per_km := Config.CART_LOSS_PER_KM if centre.island == lord.island else Config.SHIP_LOSS_PER_KM
		lord.food += sent * (1.0 - minf(km * per_km, 0.6))
		lord.luxury_goods += crates

## Moves every vassal's loyalty, then sees who will stand for freedom.
func _update_loyalty(week: int, people: Dictionary,
		rng: RandomNumberGenerator, news: PackedStringArray) -> void:
	var _p := Profiler.fn("Diplomacy._update_loyalty")
	var lords := {}  # lord -> its vassals
	for s in _list:
		var lord := s.suzerain
		if lord == null or not people.has(s) or not people.has(lord):
			s.faction = false
			continue
		var target := loyalty_target(s, week, float(people[lord]) / maxf(people[s], 1.0))
		s.loyalty = clampf(move_toward(s.loyalty, target, 2.0) + rng.randf_range(-1.0, 1.0), 0.0, 100.0)
		if not lords.has(lord):
			lords[lord] = []
		lords[lord].append(s)
	for lord: Settlement in lords:
		_faction(week, lord, lords[lord], rng, news)

## Gathers one lord's discontented vassals, and lets them or a lone rebel go.
func _faction(week: int, lord: Settlement, vassals: Array, rng: RandomNumberGenerator,
		news: PackedStringArray) -> void:
	var before := faction_of(lord).size()
	for s: Settlement in vassals:
		if s.loyalty < Config.FACTION_JOIN:
			s.faction = true
		elif s.loyalty >= Config.FACTION_LEAVE:
			s.faction = false
	var members := faction_of(lord)
	if members.size() >= 2 and before < 2:
		_tell("%s are banding together against %s." % [_names(members), lord.title], lord, members, news)
	# The faction rises with those whose first years are over.
	var ready: Array[Settlement] = []
	for s in members:
		if bound_weeks(s, week) == 0:
			ready.append(s)
	if ready.size() >= 2 and ready.any(func(s: Settlement) -> bool: return s.loyalty < Config.REVOLT_BELOW):
		var force := force_of(ready, lord)
		if force >= needed_against(lord, ready) and feared_by(ready, lord, force) == null \
				and rng.randf() < Config.REVOLT_CHANCE:
			_tell("%s rise together and throw off %s." % [_names(ready), lord.title], lord, ready, news)
			for s in ready:
				_break(s, week)
			if war != null:
				for i in ready.size():
					for j in range(i + 1, ready.size()):
						var game := war._game
						if Alliances.of(game, ready[i]).size() < Alliances.MOST \
								and Alliances.of(game, ready[j]).size() < Alliances.MOST:
							Alliances.join(game, ready[i], ready[j])
			return
	for s: Settlement in vassals:
		if s.suzerain != lord or bound_weeks(s, week) > 0 or s.loyalty >= Config.REVOLT_BELOW \
				or (s in ready and ready.size() >= 2):  # they go together or not at all
			continue
		var alone: Array[Settlement] = [s]
		var force := force_of(alone, lord)
		if force >= needed_against(lord, alone) and feared_by(alone, lord, force) == null \
				and rng.randf() < Config.REVOLT_CHANCE:
			_tell("%s has broken away from %s." % [s.title, lord.title], lord, alone, news)
			_break(s, week)

## A vassal goes its own way, and its old lord does not forget it.
func _break(s: Settlement, week: int) -> void:
	var lord := s.suzerain
	s.free_after = week + Config.REVOLT_PEACE_WEEKS
	_release(s)
	if not s.government.is_empty():
		s.government.broke_from = _list.find(lord)
		s.government.erase("held_until")
	if not lord.government.is_empty():
		lord.government["grudge"] = _list.find(s)
	if book != null:
		book.change(lord, s, -25.0)

## News of a rising: to the message bar, and to the chronicle and you if it is yours.
func _tell(text: String, lord: Settlement, rebels: Array[Settlement], news: PackedStringArray) -> void:
	news.append(text)
	if war == null:
		return
	var game := war._game
	if game.chronicle != null:
		game.chronicle.add("diplomacy", text, lord)
	if game.family != null and (lord == game.family.home or game.family.home in rebels):
		war.news.emit(text, true)

## "A, B and C".
static func _names(places: Array[Settlement]) -> String:
	var titles := places.map(func(s: Settlement) -> String: return s.title)
	if titles.size() < 2:
		return "".join(titles)
	return ", ".join(titles.slice(0, -1)) + " and " + str(titles.back())

## The vassals of a lord who have joined together against it.
func faction_of(lord: Settlement) -> Array[Settlement]:
	var found: Array[Settlement] = []
	for s in _list:
		if s.suzerain == lord and s.faction:
			found.append(s)
	return found

## Weeks before a vassal is free to think of leaving.
static func bound_weeks(s: Settlement, week: int) -> int:
	var held := int(s.government.get("held_until", 0))  # longer for a city retaken
	return maxi(maxi(s.vassal_since + Config.VASSAL_BOUND_WEEKS, held) - week, 0)

## Call when a city is forced under a lord. One that had broken from this same
## lord is watched closely, and stays bound far longer.
static func forced_under(s: Settlement, lord_number: int, week: int) -> void:
	if s.government.is_empty():
		return
	s.government.erase("held_until")
	if int(s.government.get("broke_from", -1)) == lord_number:
		s.government.held_until = week + Config.RETAKEN_BOUND_WEEKS

## The fighting men a town can put in the field.
func strength_of(s: Settlement) -> float:
	var _p := Profiler.fn("Diplomacy.strength_of")
	return float(war.available(s)) if war != null else s.population * 0.1

## What a town's friends would send it, leaving out those already counted.
func _help(s: Settlement, counted: Array) -> float:
	if war == null:
		return 0.0
	var total := 0.0
	for ally in Alliances.of(war._game, s):
		if ally not in counted:
			total += strength_of(ally) * Alliances.CONTINGENT
	return total

## The men rebels could muster between them, friends included.
func force_of(rebels: Array[Settlement], lord: Settlement) -> float:
	var _p := Profiler.fn("Diplomacy.force_of")
	var counted: Array = rebels.duplicate()
	counted.append(lord)
	var total := 0.0
	for s in rebels:
		total += strength_of(s) + _help(s, counted)
	return total

## The men it takes to stand up to a lord: a share of its own and what it can call on.
func needed_against(lord: Settlement, rebels: Array[Settlement]) -> float:
	var _p := Profiler.fn("Diplomacy.needed_against")
	var counted: Array = rebels.duplicate()
	counted.append(lord)
	var total := strength_of(lord) + _help(lord, counted)
	for s in _list:  # vassals still content send soldiers
		if s.suzerain == lord and s not in rebels and s.loyalty >= Config.FACTION_JOIN:
			total += strength_of(s) * Alliances.CONTINGENT
	return total * Config.BREAK_STRENGTH

## The strongest unfriendly power near the rebels that they would not dare face
## without their lord's protection, or null.
func feared_by(rebels: Array[Settlement], lord: Settlement, force: float,
		besides: Settlement = null) -> Settlement:
	var worst: Settlement = null
	var most := force * Config.FEARED_RATIO
	for o in _list:
		if o.gone or o == lord or o == besides or o in rebels or o.type < Config.TOWN_TYPE \
				or o.overlord != null or o.suzerain != null:
			continue
		for s in rebels:
			if Household._km(Vector2(s.pos), Vector2(o.pos)) > Config.FEARED_WITHIN_KM:
				continue
			if war != null and (Alliances.allied(war._game, s, o) \
					or Peace.truce(war, _list.find(s), _list.find(o))):
				continue
			if book != null and book.of(o, s) >= Config.FRIENDLY_ENOUGH:
				continue
			var theirs := strength_of(o)
			if theirs > most:
				most = theirs
				worst = o
			break
	return worst

## Why a vassal is, or is not yet, about to break away, in words.
func standing(s: Settlement, week: int) -> PackedStringArray:
	var _p := Profiler.fn("Diplomacy.standing")
	var lines := PackedStringArray()
	var lord := s.suzerain
	if lord == null:
		return lines
	var waiting := bound_weeks(s, week)
	if waiting > 0:
		lines.append("Bound by its oath for %d more weeks." % waiting)
	var members := faction_of(lord)
	var rebels: Array[Settlement] = [s]
	if s.faction and members.size() >= 2:
		rebels = members
		var others: Array[Settlement] = members.duplicate()
		others.erase(s)
		lines.append("In a liberty faction with %s." % _names(others))
	if s.loyalty >= (Config.FACTION_JOIN if rebels.size() > 1 else Config.REVOLT_BELOW):
		lines.append("Content enough to stay.")
		return lines
	var force := force_of(rebels, lord)
	var needed := needed_against(lord, rebels)
	var feared := feared_by(rebels, lord, force)
	if force < needed:
		lines.append("Wants freedom but is too weak: %d men, and it would take %d." % [roundi(force), ceili(needed)])
	if feared != null:
		lines.append("Wants freedom but fears %s." % feared.title)
	if force >= needed and feared == null:
		lines.append("Ready to break away once its oath runs out." if waiting > 0 else "Ready to break away.")
	return lines

## Where loyalty is heading. "strength" is the leader's people over the vassal's.
func loyalty_target(s: Settlement, week: int, strength: float) -> float:
	var lord := s.suzerain
	var target := 50.0
	target += [-12.0, 0.0, 6.0, 15.0][Cultures.kinship(s.main_culture(), lord.main_culture())]
	target += 5.0 if Religion.path_of(s.religion)[0] == Religion.path_of(lord.religion)[0] else -3.0
	target += (s.satisfaction() - 45.0) * 0.5
	target += clampf((strength - 1.0) * 6.0, -30.0, 18.0)  # fear of a mighty neighbour
	if week - s.vassal_since >= Config.TRIBUTE_AFTER_WEEKS:
		target -= 10.0  # nobody likes paying
	target -= s.hunger * 40.0
	if book != null:
		target += book.ill_will(s, lord) * 0.25  # old wrongs rankle
	return clampf(target, 0.0, 100.0)

## Lets small zones submit to big neighbours.
func _seek_vassals(week: int, zones: Influence, people: Dictionary,
		rng: RandomNumberGenerator, news: PackedStringArray) -> void:
	var strongest := {}  # weaker centre -> the biggest free neighbour
	for pair: Vector2i in zones.borders:
		var a := _list[pair.x]
		var b := _list[pair.y]
		if not people.has(a) or not people.has(b) or people[a] == people[b]:
			continue
		var big := a if people[a] > people[b] else b
		var small := b if big == a else a
		if big.suzerain != null or small.suzerain != null or week < small.free_after:
			continue
		if not strongest.has(small) or people[big] > people[strongest[small]]:
			strongest[small] = big
	var leading := {}  # those who already have vassals can't become one
	for s in _list:
		if s.suzerain != null:
			leading[s.suzerain] = true
	for small: Settlement in strongest:
		var big: Settlement = strongest[small]
		if leading.has(small) or big.suzerain != null \
				or (war != null and not war._game.leagues.entries_of(small).is_empty()):  # sworn to a league
			continue
		var ratio := float(people[big]) / maxf(people[small], 1.0)
		if rng.randf() >= Config.VASSAL_CHANCE * clampf(ratio - 1.0, 0.1, 3.0):
			continue
		small.suzerain = big
		small.vassal_since = week
		small.loyalty = clampf((45.0 + Cultures.kinship(small.main_culture(), big.main_culture()) * 5.0)
			+ rng.randf_range(-8.0, 8.0), 0.0, 100.0)
		leading[big] = true
		Profiler.count("New vassal")
		news.append("%s is now a vassal of %s." % [small.title, big.title])

## Ends a vassal tie.
func _release(s: Settlement) -> void:
	s.suzerain = null
	s.loyalty = 0.0
	s.tribute = 0.0
	s.faction = false

## A word for a loyalty score.
static func mood(loyalty: float) -> String:
	if loyalty >= 70.0:
		return "loyal"
	if loyalty >= 45.0:
		return "content"
	if loyalty >= Config.REVOLT_BELOW:
		return "restless"
	return "rebellious"

## The colour a loyalty score is shown in.
static func mood_colour(loyalty: float) -> Color:
	if loyalty >= 70.0:
		return Color("8fbf6a")
	if loyalty >= 45.0:
		return Color("d9c36a")
	if loyalty >= Config.REVOLT_BELOW:
		return Color("e09a52")
	return Color("e0685a")
