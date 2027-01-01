class_name Chronicle
extends RefCounted
## What has happened in the world, for the event log. Wars and notes are added
## as they happen; changes of ownership, alliances and building are spotted by
## comparing the world with how it stood a week ago.

## Kinds of event and their names on the filter.
const KINDS := {"war": "War", "realm": "Realm", "family": "Family", "politics": "Politics",
	"building": "Building", "city": "City", "house": "Your house"}
const LOCAL := ["building", "city"]  ## elsewhere, shown only when asked for
const KEPT := 100                    ## of each kind

var entries: Array = []  ## newest first: {day, kind, text, place}
var changes := 0         ## goes up with every entry, so the log knows to redraw
## The running game.
var _game: TerrainGame
var _places: Array = []  ## [overlord, suzerain, holder, buildings, warehouses, granaries, market] a week ago
var _allies := {}        ## who counts your house a friend

## Remembers the game.
func _init(game: TerrainGame) -> void:
	_game = game

## Records an event.
func add(kind: String, text: String, place: Settlement = null) -> void:
	entries.push_front({"day": _game.clock.day(), "kind": kind, "text": text,
		"place": -1 if place == null else _game.settlements.find(place)})
	changes += 1
	Profiler.count("Event: " + kind)
	var same := 0
	for i in entries.size():
		if entries[i].kind == kind:
			same += 1
			if same > KEPT:
				entries.remove_at(i)
				return

## Your city or somewhere in its zone.
func is_local(entry: Dictionary) -> bool:
	var i := int(entry.place)
	if i < 0 or _game.family == null:
		return true
	var s: Settlement = _game.settlements[i]
	var home := _game.family.home
	return s == home or s.overlord == home or s.suzerain == home

## The entries to list: hidden is the kinds switched off.
func shown(hidden: Array, whole_world: bool) -> Array:
	return entries.filter(func(e: Dictionary) -> bool:
		return e.kind not in hidden and (whole_world or e.kind not in LOCAL or is_local(e)))

## The things about a settlement that are watched for changes.
func _snapshot(s: Settlement) -> Array:
	var _p := Profiler.fn("Chronicle._snapshot")
	return [s.overlord, s.suzerain, s.holder, s.buildings.duplicate(), s.warehouses,
		s.granaries, s.market_hall]

## Takes the world as it is, without reporting anything.
func baseline() -> void:
	_places = _game.settlements.map(_snapshot)
	_allies = _friends()

## Which alliances your house and city hold now.
func _friends() -> Dictionary:
	var found := {}
	for i in _game.families.size():
		var house: Family = _game.families[i]
		if house != _game.family and house.allied:
			found["house %d" % i] = true
	for i in _game.settlements.size():
		var s: Settlement = _game.settlements[i]
		if s.type >= Config.TOWN_TYPE and _game.family != null and s != _game.family.home:
			var regard: float = s.government.get("regard", 0.0)
			# A little slack, so a friendship doesn't flicker on the line.
			if regard >= 30.0 or (_allies.has("town %d" % i) and regard >= 20.0):
				found["town %d" % i] = true
	return found

## Reports what has changed since last time.
func watch() -> void:
	var _p := Profiler.fn("Chronicle.watch")
	if _places.size() != _game.settlements.size():
		baseline()
		return
	for i in _places.size():
		var s: Settlement = _game.settlements[i]
		var was: Array = _places[i]
		# Nothing is put into words, or copied, unless something has changed.
		if s.overlord == was[0] and s.suzerain == was[1] and s.holder == was[2] and s.buildings == was[3] \
				and s.warehouses == was[4] and s.granaries == was[5] and s.market_hall == was[6]:
			continue
		var what := "%s of %s" % [s.type_name(), s.title]
		what = what.substr(0, 1).to_upper() + what.substr(1).to_lower().replace(s.title.to_lower(), s.title)
		if s.suzerain != was[1]:
			if s.suzerain != null:
				add("realm", "%s is now a vassal of %s." % [what, s.suzerain.title], s)
			else:
				add("realm", "%s has broken free of %s." % [what, was[1].title], s)
		if s.overlord != was[0]:
			add("realm", "%s now answers to %s." % [what, s.overlord.title] if s.overlord != null
				else "%s no longer answers to %s." % [what, was[0].title], s)
		if s.holder != was[2]:
			add("realm", "%s is occupied by %s." % [what, s.holder.title] if s.holder != null
				else "%s is no longer occupied." % what, s)
		for name: String in s.buildings:
			if s.buildings[name] > was[3].get(name, 0):
				add("building", "%s has a new %s." % [s.title, name.to_lower()], s)
		if s.warehouses > was[4]:
			add("building", "%s has a new warehouse." % s.title, s)
		if s.granaries > was[5]:
			add("building", "%s has a new granary." % s.title, s)
		if s.market_hall and not was[6]:
			add("building", "%s has a new market hall." % s.title, s)
		_places[i] = _snapshot(s)

	var now := _friends()
	for key: String in now:
		if not _allies.has(key):
			_alliance(key, true)
	for key: String in _allies:
		if not now.has(key):
			_alliance(key, false)
	_allies = now

## Records an alliance being made or ended.
func _alliance(key: String, made: bool) -> void:
	var i := int(key.get_slice(" ", 1))
	if key.begins_with("house"):
		if i < _game.families.size():
			add("realm", "Your house and the %s are %s." % [_game.families[i].name,
				"now allies" if made else "no longer allies"])
		return
	var s: Settlement = _game.settlements[i]
	add("realm", "The ruler of %s %s your house a friend." % [s.title, "now counts" if made else "no longer counts"], s)

## Restores saved entries.
func from_data(data: Array) -> void:
	entries = data
	changes += 1
