class_name SettlementManager
extends RefCounted
# Owns the settlements during play. Change their information through here.

signal changed(settlement: Settlement)

const STOCKS := ["food", "construction_materials", "luxury_goods"]

var list: Array[Settlement]
var _ground := {}  # coarse cell -> the settlement built there

func _init(settlements: Array[Settlement]) -> void:
	list = settlements
	for s in list:
		for i in s.cells:
			_ground[i] = s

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

func set_population(s: Settlement, people: int) -> void:
	s.population = maxi(people, 0)
	changed.emit(s)

# stock is one of STOCKS. A negative amount uses it up; it stops at zero.
func add_stock(s: Settlement, stock: String, amount: int) -> void:
	assert(stock in STOCKS, "Unknown stock: " + stock)
	s.set(stock, maxi(int(s.get(stock)) + amount, 0))
	changed.emit(s)

func add_animals(s: Settlement, kind: String, amount: int) -> void:
	assert(s.farm_animals.has(kind), "Unknown animal: " + kind)
	s.farm_animals[kind] = maxi(s.farm_animals[kind] + amount, 0)
	changed.emit(s)

func set_religion(s: Settlement, cult: String) -> void:
	assert(not Religion.path_of(cult).is_empty(), "Unknown cult: " + cult)
	s.religion = cult
	changed.emit(s)

# ---------- A new world ----------

# Gives every settlement its starting religion, stores and herds.
func fill_starting_values(rng: RandomNumberGenerator) -> void:
	var cults := Religion.all_cults()
	var biggest_first := list.duplicate()
	biggest_first.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.population > b.population)
	var centres: Array[Settlement] = []  # towns and cities already given a religion
	for s: Settlement in biggest_first:
		# Smaller places usually follow the nearest town.
		var nearest: Settlement = null
		for c in centres:
			if nearest == null or Vector2(s.pos - c.pos).length() < Vector2(s.pos - nearest.pos).length():
				nearest = c
		if nearest != null and rng.randf() < 0.7:
			s.religion = nearest.religion
		else:
			s.religion = cults[rng.randi() % cults.size()]
		if s.type >= 3:
			centres.append(s)

		var people := float(s.population)
		var outpost := s.type == 0
		s.food = roundi(people * 0.25 * rng.randf_range(0.3, 0.9))
		s.construction_materials = roundi(people * (0.5 if outpost else 0.05) * rng.randf_range(0.6, 1.4))
		s.luxury_goods = roundi(people * (0.012 if s.type >= 3 else 0.003) * rng.randf_range(0.3, 1.7))
		var herd := {"Sheep": 0.6, "Goats": 0.25, "Cattle": 0.08, "Pigs": 0.12}
		for kind in herd:
			s.farm_animals[kind] = roundi(people * herd[kind] * rng.randf_range(0.6, 1.4) * (0.2 if outpost else 1.0))
