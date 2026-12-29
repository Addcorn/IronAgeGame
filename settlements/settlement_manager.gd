class_name SettlementManager
extends RefCounted
# Owns the settlements during play. Change their information through here.

signal changed(settlement: Settlement)

const STOCKS := ["food", "construction_materials", "luxury_goods"]

var list: Array[Settlement]
var _ground := {}  # coarse cell -> the settlement built there

func _init(settlements: Array[Settlement]) -> void:
	list = settlements
	reclaim()

# Works out afresh who is built where.
func reclaim() -> void:
	_ground.clear()
	for s in list:
		if not s.gone:
			for i in s.cells:
				_ground[i] = s

func claim(cell: int, s: Settlement) -> void:
	_ground[cell] = s

# ---------- Looking things up ----------

# The settlement whose built-up area covers this tile, or null.
func at(tile: Vector2i) -> Settlement:
	var cell := tile / Config.DETAIL
	return _ground.get(cell.y * Config.COARSE_SIZE.x + cell.x)

func total_population() -> int:
	var total := 0
	for s in list:
		total += s.population
	return total

# ---------- Changing things ----------

# Grows or shrinks every pop by the same proportion.
func set_population(s: Settlement, people: int) -> void:
	people = maxi(people, 0)
	if s.pops.is_empty():
		s.pops.append(Pop.new(Pop.SocialClass.LOW, _culture_of(s.religion), s.race, s.religion, people))
	else:
		var old := 0
		for p in s.pops:
			old += p.number
		if old == 0:
			s.pops[0].number = people
		else:
			# Rounding the running total keeps any one group from gaining over time.
			var seen := 0
			var given := 0
			for p in s.pops:
				seen += p.number
				var up_to := int(float(seen) * people / old)
				p.number = up_to - given
				given = up_to
	_after_pop_change(s)

# New arrivals join a matching group if there is one.
func add_pop(s: Settlement, newcomers: Pop) -> void:
	for p in s.pops:
		if p.same_kind(newcomers):
			var total := p.number + newcomers.number
			if total > 0:
				p.satisfaction = (p.satisfaction * p.number + newcomers.satisfaction * newcomers.number) / total
			p.number = total
			_after_pop_change(s)
			return
	s.pops.append(newcomers)
	_after_pop_change(s)

# A negative amount removes people; an emptied group disappears.
func change_pop(s: Settlement, p: Pop, amount: int) -> void:
	assert(p in s.pops, "That pop does not live here")
	p.number = maxi(p.number + amount, 0)
	if p.number == 0:
		s.pops.erase(p)
	_after_pop_change(s)

func change_satisfaction(s: Settlement, p: Pop, amount: float) -> void:
	p.satisfaction = clampf(p.satisfaction + amount, 0.0, 100.0)
	changed.emit(s)

func _after_pop_change(s: Settlement) -> void:
	s.recount()
	changed.emit(s)

# stock is one of STOCKS. A negative amount uses it up; it stops at zero.
func add_stock(s: Settlement, stock: String, amount: int) -> void:
	assert(stock in STOCKS, "Unknown stock: " + stock)
	s.set(stock, maxi(int(s.get(stock)) + amount, 0))  # whole units
	changed.emit(s)

func add_animals(s: Settlement, kind: String, amount: int) -> void:
	assert(s.farm_animals.has(kind), "Unknown animal: " + kind)
	s.farm_animals[kind] = maxi(s.farm_animals[kind] + amount, 0)
	changed.emit(s)

func set_religion(s: Settlement, cult: String) -> void:
	assert(not Religion.path_of(cult).is_empty(), "Unknown cult: " + cult)
	s.religion = cult
	changed.emit(s)

func set_status(s: Settlement, status: Settlement.Status, parent: Settlement = null,
		holder: Settlement = null) -> void:
	s.status = status
	s.parent = parent
	s.holder = holder
	changed.emit(s)

# ---------- A new world ----------

# Gives every settlement its standing, religion, people, stores and herds.
# Give the land to have races settle in their homelands; without it (as for
# historical maps) everyone is human unless the map says otherwise.
func fill_starting_values(rng: RandomNumberGenerator, land: GridMap2D = null) -> void:
	# Places outside any zone are whoever lives in that region. Those inside
	# one take after their zone, unless the map says otherwise.
	for s in list:
		if s.set_culture == "" and s.overlord == null:
			s.set_culture = s.area_culture
	_assign_standing(rng)
	_apply_mothers()
	# Races draw on their own numbers, so they don't disturb anything else.
	var race_rng := RandomNumberGenerator.new()
	race_rng.seed = hash([rng.seed, "races"])
	for s in list:
		s.race = s.set_race if s.set_race != "" else "Human"
	if land != null:
		RacePlacer.place(list, land, race_rng)
	for s in list:
		_make_pops(s, rng)
	_add_newcomers(race_rng, land != null)

	for s in list:
		var people := float(s.population)
		var outpost := s.type == 0
		s.food = s.food_need() * rng.randf_range(44.0, 60.0)  # lasts to next harvest
		s.construction_materials = roundi(people * (0.5 if outpost else 0.05) * rng.randf_range(0.6, 1.4))
		s.luxury_goods = roundi(people * (0.012 if s.type >= 3 else 0.003) * rng.randf_range(0.3, 1.7))
		s.farm_animals["Horses"] = roundi(people * Config.HORSES_PER_PERSON)
		var herd := {"Sheep": 0.6, "Goats": 0.25, "Cattle": 0.08, "Pigs": 0.12}
		for kind in herd:
			s.farm_animals[kind] = roundi(people * herd[kind] * rng.randf_range(0.6, 1.4) * (0.2 if outpost else 1.0))

# Colonies named by a map file.
func _apply_mothers() -> void:
	for s in list:
		if s.set_mother == "":
			continue
		for mother in list:
			if mother.title == s.set_mother and mother != s:
				s.status = Settlement.Status.COLONY
				s.parent = mother
				s.holder = null

# Only Greek and Roman gods are written so far; others share the Greek ones.
func _worship(culture: String) -> String:
	return "Roman" if culture == "Roman" else "Hellenic"

# ---------- Starting standing and religion ----------

# Cities are city states. Other villages and towns are independent, unless they
# are tied to someone. Everything else is a satellite of a town or village.
# Religion (and so culture) follows from that.
func _assign_standing(rng: RandomNumberGenerator) -> void:
	var biggest_first := list.duplicate()
	biggest_first.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	var towns := biggest_first.filter(func(s: Settlement) -> bool: return s.type >= Config.TOWN_TYPE)
	var cults := Religion.all_cults()
	var states: Array[Settlement] = []  # places answering to no zone but their own

	# Villages and towns that head their own zone.
	for s: Settlement in biggest_first:
		if not _heads_zone(s):
			continue
		var mother: Settlement = null
		var bigger := states.filter(func(c: Settlement) -> bool: return c.type > s.type and c.status != Settlement.Status.COLONY)
		if s.set_culture == "" and s.type >= Config.TOWN_TYPE and s.type < Config.CITY_STATE_TYPE \
				and not bigger.is_empty() and rng.randf() < Config.DISTANT_COLONY_CHANCE:
			mother = _nearest(s, bigger)
		if mother != null:
			s.status = Settlement.Status.COLONY
			s.parent = mother
			s.religion = _cult_for(_culture_of(mother.religion), mother.religion, rng)
		else:
			s.status = Settlement.Status.CITY_STATE if s.type >= Config.CITY_STATE_TYPE \
				else Settlement.Status.INDEPENDENT
			var near := _nearest(s, states)
			if near != null and rng.randf() < 0.5:
				s.religion = near.religion
			else:
				s.religion = cults[rng.randi() % cults.size()]
			if s.set_culture != "":
				s.religion = _cult_for(_worship(s.set_culture), s.religion, rng)
		states.append(s)

	# Towns inside another's zone.
	for s: Settlement in towns:
		if s.overlord == null:
			continue
		var leader := s.overlord
		var same := _culture_of(leader.religion)
		var other := "Roman" if same == "Hellenic" else "Hellenic"
		var culture := same
		var roll := rng.randf()
		s.parent = leader
		if s.set_culture != "":  # a map file has settled who they are
			culture = _worship(s.set_culture)
			var theirs := leader.set_culture if leader.set_culture != "" else same
			if s.set_culture == theirs:
				s.status = Settlement.Status.COLONY
			else:
				s.status = Settlement.Status.MUNICIPAL if roll < 0.6 else Settlement.Status.FEDERATED_ALLY
		elif roll < 0.35:
			s.status = Settlement.Status.COLONY
		elif roll < 0.6:
			s.status = Settlement.Status.FEDERATED_ALLY
			culture = other
		elif roll < 0.85:
			s.status = Settlement.Status.MUNICIPAL
			culture = other
		else:
			culture = other
			s.holder = leader
			s.status = Settlement.Status.OCCUPIED_CITY_STATE
			# It may have been some other city's colony before it was taken.
			var mothers := states.filter(func(c: Settlement) -> bool:
				return c != leader and c.type > s.type and _culture_of(c.religion) == other)
			if not mothers.is_empty() and rng.randf() < 0.4:
				s.status = Settlement.Status.OCCUPIED_COLONY
				s.parent = _nearest(s, mothers)
		s.religion = _cult_for(culture, leader.religion, rng)

	# The rest are satellites of the nearest town in their zone, or of the
	# village that heads it. Places in no zone look to the nearest free town or village.
	for s: Settlement in biggest_first:
		if s.type >= Config.TOWN_TYPE or _heads_zone(s):
			continue
		var centre := s.overlord if s.overlord != null else s
		var local := towns.filter(func(t: Settlement) -> bool: return t == centre or t.overlord == centre)
		var home: Settlement = s.overlord
		if not local.is_empty():
			home = _nearest(s, local)
		elif home == null:
			home = _nearest(s, states)
		if home == null:  # a world with no villages or towns at all
			s.status = Settlement.Status.INDEPENDENT
			s.religion = cults[rng.randi() % cults.size()]
			continue
		s.parent = home
		s.status = Settlement.Status.SATELLITE
		if home.is_occupied():
			s.status = Settlement.Status.OCCUPIED_SATELLITE
			s.holder = home.holder
		s.religion = _cult_for(_culture_of(home.religion), home.religion, rng)
		if s.set_culture == "":
			s.set_culture = home.set_culture

# True for villages and towns outside every other zone.
func _heads_zone(s: Settlement) -> bool:
	return s.overlord == null and s.type >= Config.VILLAGE_TYPE

func _nearest(s: Settlement, others: Array) -> Settlement:
	var best: Settlement = null
	for c: Settlement in others:
		if best == null or Vector2(s.pos - c.pos).length_squared() < Vector2(s.pos - best.pos).length_squared():
			best = c
	return best

# Usually the preferred cult, otherwise another from the culture's tradition.
func _cult_for(culture: String, preferred: String, rng: RandomNumberGenerator) -> String:
	if _culture_of(preferred) == culture and rng.randf() < 0.7:
		return preferred
	var fitting := Array(Religion.all_cults()).filter(func(c: String) -> bool: return _culture_of(c) == culture)
	return fitting[rng.randi() % fitting.size()]

# ---------- Starting pops ----------

func _culture_of(cult: String) -> String:
	return "Roman" if Religion.belongs_to(cult, "Roman") else "Hellenic"

# Splits the people into classes. At least 90% of the free people share the
# settlement's culture; slaves may come from anywhere.
func _make_pops(s: Settlement, rng: RandomNumberGenerator) -> void:
	var town := s.type >= 3
	var outpost := s.type == 0
	var share := {
		Pop.SocialClass.HIGH: 0.01 if outpost else rng.randf_range(0.02, 0.05),
		Pop.SocialClass.MIDDLE: rng.randf_range(0.15, 0.25) if town else rng.randf_range(0.05, 0.15),
		Pop.SocialClass.SLAVE: rng.randf_range(0.3, 0.5) if outpost  # mines and quarries
			else (rng.randf_range(0.15, 0.3) if town else rng.randf_range(0.03, 0.12)),
		Pop.SocialClass.REFUGEE: rng.randf_range(0.01, 0.05) if rng.randf() < 0.1 else 0.0,
	}
	var habit: Array = Races.named(s.race).slave_share
	if not habit.is_empty():
		share[Pop.SocialClass.SLAVE] = rng.randf_range(habit[0], habit[1])
	var mood := {Pop.SocialClass.HIGH: 70.0, Pop.SocialClass.MIDDLE: 62.0, Pop.SocialClass.LOW: 50.0,
		Pop.SocialClass.SLAVE: 25.0, Pop.SocialClass.REFUGEE: 30.0}
	var count := {}
	var left := s.population
	for c in share:
		count[c] = int(s.population * share[c])
		left -= count[c]
	count[Pop.SocialClass.LOW] = left  # everyone else

	var cults := Religion.all_cults()
	var home := s.set_culture if s.set_culture != "" else _culture_of(s.religion)
	s.pops.clear()
	# The most free people who may be foreign. Refugees count first.
	var allowed := int((s.population - count[Pop.SocialClass.SLAVE]) * Config.MAX_MINORITY_SHARE)
	var refugees := mini(count[Pop.SocialClass.REFUGEE], allowed)
	count[Pop.SocialClass.LOW] += count[Pop.SocialClass.REFUGEE] - refugees
	count[Pop.SocialClass.REFUGEE] = refugees
	allowed -= refugees
	for c in Pop.SocialClass.values():
		var strangers := 0
		match c:
			Pop.SocialClass.SLAVE, Pop.SocialClass.REFUGEE:
				strangers = count[c]
			Pop.SocialClass.LOW, Pop.SocialClass.MIDDLE:
				if town:
					strangers = mini(int(count[c] * rng.randf_range(0.0, 0.1)), allowed)
					allowed -= strangers
		var locals: int = count[c] - strangers
		var feeling: float = mood[c] + rng.randf_range(-10.0, 10.0)
		if locals > 0:
			s.pops.append(Pop.new(c, home, s.race, s.religion, locals, feeling))
		if strangers > 0:
			var culture: String = Pop.CULTURES[rng.randi() % Pop.CULTURES.size()]
			while culture == home:
				culture = Pop.CULTURES[rng.randi() % Pop.CULTURES.size()]
			# Foreigners keep a faith of their own.
			var faith: String = cults[rng.randi() % cults.size()]
			s.pops.append(Pop.new(c, culture, s.race, faith, strangers, feeling - 5.0))
	s.recount()

# ---------- Newcomers ----------

# Says where foreigners came from, and brings in other races: merchant
# quarters in the big cities, some of the slaves, and small communities of
# races that live inside other peoples' towns.
func _add_newcomers(rng: RandomNumberGenerator, mixed: bool) -> void:
	var by_culture := {}  # culture -> towns that could send people
	var by_race := {}
	for s in list:
		if s.type >= Config.TOWN_TYPE:
			by_culture.get_or_add(s.main_culture(), []).append(s)
			by_race.get_or_add(s.race, []).append(s)
	for s in list:
		for p in s.pops:
			if p.culture != s.main_culture() and rng.randf() < 0.7:
				p.origin = _origin(s, by_culture.get(p.culture, []).filter(
					func(c: Settlement) -> bool: return c.race == p.race), rng)
	if not mixed:
		return
	for s in list:
		_foreign_slaves(s, by_race, rng)
		if s.type >= Config.MERCHANT_TYPE:
			_merchants(s, by_race, rng)
		if s.type >= Config.TOWN_TYPE:
			_enclaves(s, rng)
		s.recount()

# The name of one of these places, favouring the nearer ones, or "".
func _origin(s: Settlement, from: Array, rng: RandomNumberGenerator) -> String:
	var best: Settlement = null
	for n in 3:
		if from.is_empty():
			break
		var c: Settlement = from[rng.randi() % from.size()]
		if c != s and (best == null or Vector2(c.pos - s.pos).length_squared() < Vector2(best.pos - s.pos).length_squared()):
			best = c
	return "" if best == null else best.title

# A race other than the town's own, weighted by how often it turns up as such.
func _other_race(s: Settlement, by_race: Dictionary, weight: String, rng: RandomNumberGenerator) -> Race:
	var choices: Array = Races.all().filter(func(r: Race) -> bool:
		return r.name != s.race and r.get(weight) > 0.0 and (by_race.has(r.name) or r.homeland.is_empty()))
	var total := 0.0
	for r: Race in choices:
		total += r.get(weight)
	var roll := rng.randf() * total
	for r: Race in choices:
		roll -= r.get(weight)
		if roll <= 0.0:
			return r
	return null

# Moves some of a group into a new group of another race.
func _split(s: Settlement, from: Pop, number: int, race: String, culture: String,
		faith: String, origin: String) -> void:
	number = mini(number, from.number - 1)
	if number <= 0:
		return
	from.number -= number
	s.pops.append(Pop.new(from.social_class, culture, race, faith, number, from.satisfaction - 3.0, origin))

func _foreign_slaves(s: Settlement, by_race: Dictionary, rng: RandomNumberGenerator) -> void:
	for p in s.pops.duplicate():
		if p.social_class != Pop.SocialClass.SLAVE:
			continue
		var race := _other_race(s, by_race, "slaves", rng)
		if race == null:
			continue
		var origin := _origin(s, by_race.get(race.name, []), rng)
		var home := _find(by_race.get(race.name, []), origin)
		_split(s, p, int(p.number * rng.randf_range(0.0, Config.FOREIGN_SLAVE_SHARE)), race.name,
			home.main_culture() if home != null else p.culture,
			home.religion if home != null else p.religion, origin)

# Small trading quarters, some newly arrived and some born here.
func _merchants(s: Settlement, by_race: Dictionary, rng: RandomNumberGenerator) -> void:
	var trading := s.pops.filter(func(p: Pop) -> bool:
		return p.social_class == Pop.SocialClass.MIDDLE and p.race == s.race and p.culture == s.main_culture())
	if trading.is_empty():
		return
	for n in rng.randi_range(1, 3):
		var race := _other_race(s, by_race, "merchants", rng)
		if race == null:
			continue
		var origin := _origin(s, by_race.get(race.name, []), rng)
		var home := _find(by_race.get(race.name, []), origin)
		if home == null:
			continue
		var born_here := rng.randf() < 0.3
		_split(s, trading[0], int(s.population * rng.randf_range(0.004, 0.015)), race.name,
			home.main_culture(), home.religion, "" if born_here else origin)

# Races that cannot found towns of their own, living quietly in other people's.
func _enclaves(s: Settlement, rng: RandomNumberGenerator) -> void:
	for race: Race in Races.all():
		if race.name == s.race or race.enclave_share <= 0.0 or rng.randf() >= race.enclave_chance:
			continue
		var common := s.pops.filter(func(p: Pop) -> bool:
			return p.social_class == Pop.SocialClass.LOW and p.race == s.race)
		if not common.is_empty():
			_split(s, common[0], int(s.population * race.enclave_share * rng.randf_range(0.5, 1.5)),
				race.name, common[0].culture, common[0].religion, "")

func _find(places: Array, title: String) -> Settlement:
	for s: Settlement in places:
		if s.title == title:
			return s
	return null
