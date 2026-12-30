class_name Diplomacy
extends RefCounted
## Vassal zones. A zone that touches a more populous one may bend the knee to it.
## It keeps its own centre, later starts paying tribute, and can break away
## again if its loyalty falls too far.

const UNFRIENDLY := -10.0  ## combined feelings at or below this end all dealings

## What places think of each other, once a household exists.
static var book: Opinions
## Towns with their gates shut against everyone (see Nature).
static var closed := {}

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

## Moves every vassal's loyalty and lets the discontented revolt.
func _update_loyalty(week: int, people: Dictionary,
		rng: RandomNumberGenerator, news: PackedStringArray) -> void:
	for s in _list:
		var lord := s.suzerain
		if lord == null or not people.has(s) or not people.has(lord):
			continue
		var target := loyalty_target(s, week, float(people[lord]) / maxf(people[s], 1.0))
		s.loyalty = clampf(move_toward(s.loyalty, target, 2.0) + rng.randf_range(-1.0, 1.0), 0.0, 100.0)
		if s.loyalty < Config.REVOLT_BELOW and rng.randf() < Config.REVOLT_CHANCE:
			news.append("%s has broken away from %s." % [s.title, lord.title])
			s.free_after = week + Config.REVOLT_PEACE_WEEKS
			_release(s)

## Where loyalty is heading. "strength" is the leader's people over the vassal's.
func loyalty_target(s: Settlement, week: int, strength: float) -> float:
	var lord := s.suzerain
	var target := 50.0
	target += 15.0 if s.main_culture() == lord.main_culture() else -12.0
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
		if leading.has(small) or big.suzerain != null:
			continue
		var ratio := float(people[big]) / maxf(people[small], 1.0)
		if rng.randf() >= Config.VASSAL_CHANCE * clampf(ratio - 1.0, 0.1, 3.0):
			continue
		small.suzerain = big
		small.vassal_since = week
		small.loyalty = clampf((60.0 if small.main_culture() == big.main_culture() else 45.0)
			+ rng.randf_range(-8.0, 8.0), 0.0, 100.0)
		leading[big] = true
		news.append("%s is now a vassal of %s." % [small.title, big.title])

## Ends a vassal tie.
func _release(s: Settlement) -> void:
	s.suzerain = null
	s.loyalty = 0.0
	s.tribute = 0.0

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
