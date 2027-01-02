class_name Household
extends RefCounted
## The player's side of things: coin, standing in the city, offices, orders on
## their way, and the record of what has happened. Times are in days, since an
## order can arrive part way through a week.

## Emitted with news the player should see.
signal reported(text: String)

## The house's drachmae.
var treasury := 300.0
var favour := 20.0          ## standing in the city, 0 to 100
var log: Array = []         ## newest first: {day, text}
var orders: Array = []      ## plain data, so they save as they are
var duty := {}             ## a public duty or levy awaiting your answer (see Taxes)
var levied := -100         ## the week of the last war levy
var ledger: Array = []      ## your own spending, newest first: {day, amount, what}
var last_change := 0        ## what last week brought in or took, orders aside
var offices := {}           ## office -> index of the house holding it
var posts := {}             ## your own offices: office -> {person, until} (week; 0 = for life)
var campaigns: Array = []   ## candidacies not yet decided: {office, person, day}
var heir := ""              ## name of the child chosen to follow the head
var last_held := {}         ## event kind -> week you last held one
var taken: Array = []        ## people married into or out of the world, by Matches.key
var retinue := 0            ## armed men your house keeps
var retinue_type := "Medium retainers"  ## how they are armed (see Units.RETAINERS)
var arms := 0               ## sets of arms in your own storerooms
var larder := -1.0          ## tonnes of your own grain (see Larder); -1 not yet stocked
var renown := {}            ## rival house index (as text) -> fame from their own events
var intrigue := {}          ## glory, wounds and quarrels (see Intrigue)
var auto_pause := true      ## stop the clock when a report comes in
var quiet: Array = []       ## kinds of report that don't stop it (see PAUSE_KINDS)
var standing := {}          ## standing orders (see StandingOrders)
var bookmarks := {}         ## "1".."9" -> [x, y, zoom] of a kept view
var summary := true         ## show the account at the end of each season
var stock := {}             ## how things stood when the season began
## The running game.
var _game: TerrainGame
## Random numbers for the house's fortunes.
var _rng := RandomNumberGenerator.new()

## Remembers the game.
func setup(game: TerrainGame) -> void:
	_game = game
	_rng.seed = hash([game.world_seed, "household"])

## The player's home city.
func home() -> Settlement:
	return _game.family.home

## Kinds of report that can stop the clock -> what they are called.
const PAUSE_KINDS := {"war": "War", "house": "Your house and its orders", "family": "Family",
	"politics": "Politics", "city": "Your city"}

## Number of the player's house among the city's families.
func player_index() -> int:
	return _game.families.find(_game.family)

## Whether the player's house holds an office.
func holds(office: String) -> bool:
	return offices.get(office, -1) == player_index()

## kind says where it goes in the event log; "" leaves it out of there.
## "stops" false shows an important note without stopping the clock.
func note(text: String, important := false, kind := "house", stops := true) -> void:
	if _game.chronicle != null and kind not in ["", "war"]:
		_game.chronicle.add(kind, text)
	log.push_front({"day": _game.clock.day(), "text": text})
	if log.size() > 80:
		log.pop_back()
	GameLog.write("HOUSE", text)
	if important:
		if stops and auto_pause and ("house" if kind == "" else kind) not in quiet:
			_game.clock.stop_for(text, "house" if kind == "" else kind)
		reported.emit(text)

## Stops the clock for something that has come to your door, unless you have
## said not to for its kind.
func stop(why: String, kind: String) -> void:
	if kind not in quiet:
		_game.clock.stop_for(why, kind)

# ---------- Money and standing ----------

## What comes in and goes out every week without your doing anything:
## [label, drachmae, what to open when the name is clicked (or null)].
func income() -> Array:
	var house: Family = _game.family
	var lines := [["Estates", roundi((30 + house.members().size() * 2) / 4.0), null],
		["Share of the city's business", roundi(home().population / 16000.0), home()]]
	for office: String in posts:
		var holder := member(posts[office].person)
		lines.append(["%s's stipend, %s" % [posts[office].person, Offices.title(office, home(),
			holder != null and holder.female).to_lower()], Offices.INFO[office].stipend,
			[holder, house] if holder != null else null])
	for other: Family in _game.families:
		if other != house and other.allied:
			lines.append(["Trade with %s, kin by marriage" % other.title(), 3, other])
	if retinue > 0:
		lines.append(["Pay for %d %s" % [retinue, retinue_type.to_lower()], -ceili(retinue * retinue_upkeep()), null])
	var upkeep: int = _game.fleets.upkeep()
	if upkeep > 0:
		lines.append(["Keeping the fleet", -upkeep, null])
	for person: Person in house.members():
		lines.append(["Keeping " + person.name, -1, [person, house]])
	return lines

## The weekly balance of the above.
func balance() -> int:
	var total := 0
	for line: Array in income():
		total += line[1]
	return total

## Money you chose to spend, or got back from it. Kept apart from the weekly
## figures so those show what next week is likely to bring.
func _spend(amount: int, what: String) -> void:
	treasury += amount
	var day := _game.clock.day()
	# The same thing again on the same day is one line.
	if not ledger.is_empty() and ledger[0].what == what and int(ledger[0].day) == int(day):
		ledger[0].amount = int(ledger[0].amount) + amount
		return
	ledger.push_front({"day": day, "amount": amount, "what": what})
	if ledger.size() > 40:
		ledger.pop_back()

## Runs everything about your house and the city for one week.
func week_passed(week: int) -> void:
	for job in jobs(week):
		job.call()

## The week's business in parts, to be run in this order.
func jobs(week: int) -> Array[Callable]:
	return [_records_and_events.bind(week), _senates.bind(week), _computer_cities.bind(week), _own_week.bind(week)]

## The books, then feasts and happenings.
func _records_and_events(week: int) -> void:
	var part := Time.get_ticks_usec()
	Records.week(_game)
	part = Profiler.lap("    records", part)
	Events.week(_game, week, _rng)
	Profiler.lap("    feasts and events", part)

## Demes and the business before each government.
func _senates(week: int) -> void:
	var part := Time.get_ticks_usec()
	Demes.week(_game, week)
	Politics.week(_game, week, _rng)
	Profiler.lap("    senates and demes", part)

## What computer rulers decide.
func _computer_cities(week: int) -> void:
	var part := Time.get_ticks_usec()
	CityAI.week(_game, week, _rng)
	Profiler.lap("    computer cities", part)

## Your offices and purse, the families, and a share of the governments.
func _own_week(week: int) -> void:
	var part := Time.get_ticks_usec()
	_check_posts(week)
	StandingOrders.week(_game)
	last_change = balance()
	treasury = maxf(treasury + last_change, 0.0)
	if week % 4 == 0:
		_rivalry()
	Intrigue.week(_game, _rng)
	Larder.week(_game)
	Profiler.lap("    your house and intrigue", part)
	for i in _game.families.size():
		var house: Family = _game.families[i]
		var mine := house == _game.family
		var others: Array[Family] = []
		if not mine:
			others = _game.families
		for item in Dynasty.tick(week, house, others, heir if mine else "", _rng):
			note(item, mine, "family")
	if week % 52 == 0:
		_election()
	for n in _game.settlements.size():
		if n % 52 == week % 52:
			var s: Settlement = _game.settlements[n]
			if s.gone:
				continue
			var news := PackedStringArray()
			Government.tick(week, s, _rng, news, _seated(s))
			if s == home() or s.overlord == home() or home().overlord == s:
				for item in news:
					note(item, s == home(), "politics")

## Rivals envy an office holder, and those who dislike you talk.
func _rivalry() -> void:
	var base := 20.0 + (10.0 if posts.has(Offices.SEAT) else 0.0) + (20.0 if posts.has(Offices.HEAD) else 0.0)
	favour = move_toward(favour, base, 0.5 if favour > base else 2.0 if base > 20.0 else 0.5)
	var held := not posts.is_empty()
	for house: Family in _game.families:
		if house == _game.family:
			continue
		if not house.allied:
			house.opinion = move_toward(house.opinion, 0.0, 0.5)
			if held and house.head.has_trait("Ambitious"):
				house.opinion = maxf(house.opinion - 1.5, -100.0)
		if house.opinion < -30.0 and _rng.randf() < (0.08 if holds("Magistrate") else 0.2):
			favour = maxf(favour - 4.0, 0.0)
			note("%s are speaking against you in the city." % house.title(), false, "politics")

## How each house would fare if the city voted today, before luck.
func standing_of(i: int) -> float:
	var house: Family = _game.families[i]
	var score := 0.0
	if house == _game.family:
		score = favour + float(intrigue.get("glory", 0.0)) * 0.5
		for other: Family in _game.families:
			if other != house:
				score += 8.0 if other.allied or other.opinion > 40.0 else (-8.0 if other.opinion < -30.0 else 0.0)
	else:
		score = 15.0 + absi(hash([_game.world_seed, house.name])) % 25 + renown.get(str(i), 0.0)
	for pair: Array in [["Charming", 8], ["Ambitious", 6], ["Honest", 3], ["Intelligent", 4], ["Blunt", -4], ["Lazy", -6]]:
		if house.head.has_trait(pair[0]):
			score += pair[1]
	return score

## Each spring the rival houses share out whatever posts you don't hold.
func _election() -> void:
	var rivals: Array = range(_game.families.size())
	rivals.erase(player_index())
	var scores := {}
	for i: int in rivals:
		scores[i] = standing_of(i) + _rng.randf_range(0.0, 20.0)
	rivals.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b])
	offices.clear()
	for office: String in posts:
		offices[office] = player_index()
	var next := 0
	for office: String in Offices.open_in(home()):
		if not posts.has(office) and office != Offices.SEAT and office != Offices.HEAD:
			offices[office] = rivals[next % rivals.size()]
			next += 1
	note("The rival houses of %s have shared out the year's offices." % home().title, false, "politics")

# ---------- Standing for office ----------

## The family member of this name, or null.
func member(name: String) -> Person:
	for person: Person in _game.family.members():
		if person.name == name:
			return person
	return null

## Those grown, holding nothing and not already standing.
func candidates() -> Array:
	var house: Family = _game.family
	var adult := Races.named(house.race).adult_age
	var busy := posts.values().map(func(p: Dictionary) -> String: return p.person)
	busy.append_array(campaigns.map(func(c: Dictionary) -> String: return c.person))
	return house.members().filter(func(p: Person) -> bool:
		return p.age(_game.clock.week) >= adult and p.name not in busy)

## How likely this person is to get this office, 0 to 1.
func chance(office: String, person: Person) -> float:
	var city := home()
	var total: float = Offices.INFO[office].base + favour / 200.0 + float(intrigue.get("glory", 0.0)) / 300.0
	if Offices.is_claim(office, city):
		total = (favour - 40.0) / 100.0 + city.government.regard / 400.0
	var likes := Offices.INFO[office].traits as Dictionary
	for tag: String in person.traits:
		total += likes.get(tag, 0.0)
	total += 0.08 if person.has_trait("Charming") else (-0.04 if person.has_trait("Blunt") else 0.0)
	match Offices.decided_by(city):
		"vote":
			var best := 0.0
			for i in _game.families.size():
				if i != player_index():
					best = maxf(best, standing_of(i))
			total += (standing_of(player_index()) - best) / 200.0
		"council":
			for other: Family in _game.families:
				if other != _game.family:
					total += other.opinion / 600.0 + (0.08 if other.allied else 0.0)
		"ruler":
			if not Offices.is_claim(office, city):
				total += city.government.regard / 150.0
	total += _game.institutions.vote_bonus()
	return 1.0 if Cheats.yes_man else clampf(total, 0.02, 0.95)

## Why they can't stand, or "".
func why_not(office: String, person: Person) -> String:
	if posts.has(office):
		return "Your house already holds it."
	for bid: Dictionary in campaigns:
		if bid.office == office:
			return "%s is already standing for it." % bid.person
	if Terms.barred(home(), person.name, _game.family.name, office):
		return "A treaty bars them from it."
	var bar := Offices.bar(office, home(), person, _game.clock.week, favour)
	if bar == "" and treasury < Offices.cost(office, home()):
		return "Your house cannot afford it."
	return bar

## Puts a family member forward for an office; false if not allowed.
func stand(office: String, person: Person) -> bool:
	if office not in Offices.open_in(home()) or person not in candidates() or why_not(office, person) != "":
		return false
	var what := Offices.title(office, home(), person.female).to_lower()
	_spend(-Offices.cost(office, home()), "%s stands for %s" % [person.name, what])
	campaigns.append({"office": office, "person": person.name, "day": _game.clock.day() + Config.CAMPAIGN_DAYS})
	note("%s is standing for %s." % [person.name, what], false, "politics")
	return true

## Settles a campaign for office.
func _decide(bid: Dictionary) -> void:
	var office: String = bid.office
	var person := member(bid.person)
	var city := home()
	if person == null:
		note("%s's candidacy lapses." % bid.person, true, "politics")
		return
	var what := Offices.title(office, city, person.female).to_lower()
	if _rng.randf() < chance(office, person):
		_take(office, person)
		note("%s is now %s of %s." % [person.name, what, city.title] if office != Offices.SEAT
			else "%s has won a %s." % [person.name, what], true, "politics")
	elif Offices.is_claim(office, city):
		favour = maxf(favour - 25.0, 0.0)
		city.government.regard = maxf(city.government.regard - 50.0, -100.0)
		note("%s's bid to be %s has failed, and the city remembers it." % [person.name, what], true, "politics")
	else:
		favour = maxf(favour - 3.0, 0.0)
		note("%s was passed over for %s." % [person.name, what], true, "politics")

## Gives your family member the post.
func _take(office: String, person: Person) -> void:
	var city := home()
	var years: int = 1
	if office == Offices.HEAD:
		years = Government.FORMS[city.government.form][2]
	elif office == Offices.SEAT:
		years = 0 if city.government.form in ["Council of elders", "Aristocratic council"] else 3
	posts[office] = {"person": person.name, "born": person.born,
		"until": _game.clock.week + years * 52 if years > 0 else 0}
	offices[office] = player_index()
	var seat := _seat_of(office)
	if seat >= 0:
		var data := person.to_data()
		data[5] = [_game.family.name]
		city.government.rulers[seat] = data

## A house that already rules when the story opens holds its city's head office.
func start_in_power() -> void:
	var rulers: Array = home().government.get("rulers", [])
	if rulers.is_empty() or rulers[0][5].is_empty():
		return
	if str(rulers[0][5][0]).trim_suffix(Scenario.MADE_UP) == _game.family.name and rulers[0][0] == _game.family.head.name:
		_take(Offices.HEAD, _game.family.head)

## Which place among the rulers an office fills, or -1.
func _seat_of(office: String) -> int:
	var council: bool = home().government.form in ["Council of elders", "Aristocratic council"]
	if office == Offices.HEAD:
		return 0
	return home().government.rulers.size() - 1 if office == Offices.SEAT and council else -1

## Rulers that are your own people, whom the yearly turnover must leave alone.
func _seated(s: Settlement) -> Array:
	if s != home():
		return []
	return posts.values().map(func(p: Dictionary) -> Array: return [p.person, p.born])

## Ends terms, and empties the posts of those who have died or left.
func _check_posts(week: int) -> void:
	for office: String in posts.keys():
		var post: Dictionary = posts[office]
		var person := member(post.person)
		var ended: bool = post.until > 0 and week >= post.until
		if person != null and not ended:
			continue
		var city := home()
		var seat := _seat_of(office)
		posts.erase(office)
		offices.erase(office)
		# A crown passes to whoever now leads the house.
		if office == Offices.HEAD and person == null and city.government.form == "Monarchy":
			_take(office, _game.family.head)
			note("The crown of %s passes to %s." % [city.title, _game.family.head.name], true, "politics")
			continue
		if seat >= 0:
			city.government.rulers[seat] = Government._someone(city, _rng, week, "", [post.person]).to_data()
		note("%s's time as %s has ended." % [post.person, Offices.title(office, city,
			person != null and person.female).to_lower()], true, "politics")

# ---------- War ----------

## Men of the retinue who are at home.
func retinue_free() -> int:
	var away := 0
	for army: Dictionary in _game.war.armies:
		for part: Dictionary in army.get("parts", []):
			if part.lord == War.HOUSE:
				away += int(part.men)
	return maxi(retinue - away, 0)

## Arms more retainers; false if too many or too costly.
func raise_retinue(men: int) -> bool:
	if retinue + men > War.RETINUE_MAX or treasury < men * retinue_price():
		return false
	retinue += men
	_spend(-men * retinue_price(), "arming %d retainers" % men)
	return true

## Drachmae to arm one more retainer of the kind you keep.
func retinue_price() -> int:
	return Units.RETAINERS[retinue_type][0]

## Drachmae a week to keep one.
func retinue_upkeep() -> float:
	return Units.RETAINERS[retinue_type][1]

## Why your retainers can't be armed as "kind", or "".
func retype_problem(kind: String) -> String:
	if kind == retinue_type:
		return "They are armed that way already."
	if retinue_free() < retinue:
		return "Wait until all your men are home."
	var cost := retype_cost(kind)
	return "" if treasury >= cost else "It costs %d drachmae." % cost

## What it costs to re-arm them all.
func retype_cost(kind: String) -> int:
	return maxi(Units.RETAINERS[kind][0] - retinue_price(), 0) * retinue

## Arms all your retainers as another kind.
func retype(kind: String) -> void:
	if retype_problem(kind) != "":
		return
	if retype_cost(kind) > 0:
		_spend(-retype_cost(kind), "new arms for your retainers")
	retinue_type = kind

## Sends home retainers who are not away.
func dismiss_retinue(men: int) -> void:
	retinue -= mini(men, retinue_free())

## The city's army answers to its strategos and its head.
func commands_city() -> bool:
	return posts.has("Strategos") or posts.has(Offices.HEAD)

## Sends the retinue, or a share of the city's muster. Returns why not, or "".
func campaign(lord: String, share: float, target: Settlement, aim: String) -> String:
	var war: War = _game.war
	var city := home()
	var men := retinue_free() if lord == War.HOUSE else int(war.available(city) * share)
	if target == city:
		return "Not against your own city."
	if lord == War.CITY and not commands_city():
		return "Only the strategos or the head of the city may lead its army."
	if lord == War.HOUSE and aim != "raid":
		return "A retinue can raid, but it can't hold a town."
	if men < 10:
		return "There are too few men."
	if _game.omens.forbidden(city) != "":
		return _game.omens.forbidden(city)
	var army := war.march(city, lord, men, target, aim, _game.clock.day(), 1.0 if lord == War.HOUSE else -1.0)
	if army.is_empty():
		return "There is no way there."
	note("%d men march from %s to %s %s." % [men, city.title, War.AIMS[aim].to_lower(), target.title], false, "war")
	return ""

# ---------- Getting there ----------

## Distance between two tile positions in km.
static func _km(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) * Config.TILE_METRES / 1000.0 * Config.km_scale

## The quickest way for a messenger: by road and track, or by ship.
## {days, by, path (tile positions)}; days is -1 if there is no way.
func travel(from: Settlement, to: Settlement) -> Dictionary:
	var _p := Profiler.fn("Household.travel")
	if from == to:
		return {"days": 0.0, "by": "on foot", "path": [from.pos, to.pos]}
	return between(_game.sea_lanes, from.pos, from.island, from.coastal, to.pos, to.island, to.coastal)

## The same from plain facts about the two ends, so it can also be worked out
## away from the main thread (see RouteFinder).
static func between(lanes: SeaLanes, from_pos: Vector2i, from_island: int, from_coastal: bool,
		to_pos: Vector2i, to_island: int, to_coastal: bool) -> Dictionary:
	var best := {"days": -1.0, "by": "", "path": []}
	if from_island == to_island:
		best = {"days": _km(from_pos, to_pos) * Config.ROAD_DETOUR / Config.RIDER_KM_PER_DAY,
			"by": "rider", "path": [from_pos, to_pos]}
	if from_coastal and to_coastal or from_island != to_island:
		var a := lanes.nearest_water(from_pos)
		var b := lanes.nearest_water(to_pos)
		if a.x >= 0 and b.x >= 0:
			var cells := lanes.route(a, b)
			if not cells.is_empty():
				var path := [from_pos]
				for cell in cells:
					path.append(lanes.tile_of(cell))
				path.append(to_pos)
				var sea := 0.0
				var shore := 0.0
				for i in path.size() - 1:
					if i == 0 or i == path.size() - 2:
						shore += _km(path[i], path[i + 1])
					else:
						sea += _km(path[i], path[i + 1])
				var days: float = sea / Config.BOAT_KM_PER_DAY + shore / Config.RIDER_KM_PER_DAY + Config.HARBOUR_DAYS
				if best.days < 0.0 or days < best.days:
					best = {"days": days, "by": "ship", "path": path}
	return best

# ---------- Orders ----------

## Where you may build: your city, the places in its zone and its vassals.
func building_places() -> Array[Settlement]:
	var found: Array[Settlement] = [home()]
	for s: Settlement in _game.settlements:
		if s != home() and (s.overlord == home() or s.suzerain == home()):
			found.append(s)
	return found

## Industries that could be built in a place.
func buildable(place: Settlement) -> Array:
	return Goods.industries().filter(func(i: Dictionary) -> bool:
		return place.type >= i.min_type and place.type <= i.max_type \
			and (i.get("needs", "") != "coast" or place.coastal))

## The nearest places with a resource to spare.
func sellers(good: String) -> Array:
	var found := _game.settlements.filter(func(s: Settlement) -> bool:
		return s != home() and not s.gone and Market.surplus(s, good) >= 1.0 and (Cheats.yes_man or Diplomacy.will_trade(home(), s)))
	found.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(home().pos) < b.pos.distance_squared_to(home().pos))
	return found.slice(0, 10)

## Those of the house old enough and free to marry.
func unmarried() -> Array:
	var house: Family = _game.family
	var adult := Races.named(house.race).adult_age
	var found := house.children.filter(func(p: Person) -> bool:
		return p.spouse == null and p.age(_game.clock.week) >= adult)
	if house.partner == null:
		found.push_front(house.head)
	return found

## A good the town would sell you, or "".
func sellers_include(s: Settlement) -> String:
	if s != home() and (Cheats.yes_man or Diplomacy.will_trade(home(), s)):
		for good: String in Goods.traded():
			if Market.surplus(s, good) >= 1.0:
				return good
	return ""

## What an order would cost and how long it would take, or why it can't be given.
## kind: "build" {to, industry}, "buy" {to, good, amount}, "gift" {to, house, amount},
## "marry" {to, house, person}. "house" is -1 when dealing with a town's ruler.
func quote(kind: String, order: Dictionary) -> Dictionary:
	var to: Settlement = order.to
	var way := travel(home(), to)
	var q := {"ok": false, "why": "", "cost": 0, "days": way.days, "work": 0.0, "back": way.days,
		"by": way.by, "path": way.path}
	if way.days < 0.0:
		q.why = "There is no way there."
		return q
	match kind:
		"feast", "banquet", "festival":
			var event: Dictionary = Events.KINDS[kind]
			q.cost = Events.cost(kind, to)
			q.work = event.days
			q.back = 0.0
			var since: int = _game.clock.week - int(last_held.get(kind, -999))
			if since < event.wait:
				q.why = "Too soon after the last one (one every %d weeks): ready in %d weeks." % [event.wait, event.wait - since]
				return q
		"build":
			var plain := {"Warehouse": Config.WAREHOUSE_COST, "Granary": Config.GRANARY_COST,
				"Market": Config.MARKET_COST}
			q.cost = plain[order.industry] if order.industry in plain \
				else 60 + int(Goods.industry(order.industry).workers) * 10
			if holds("Master of works"):
				q.cost /= 2
			# Timber and stone the town hasn't got must be bought in.
			q.cost += Workshops.shortfall_cost(to, order.industry if order.industry in Config.MATERIALS else "Workshop")
			if order.industry == "Granary" and to.granaries >= Config.GRANARIES_MOST:
				q.why = "It has all the granaries it can use."
				return q
			if order.industry == "Market" and to.market_hall:
				q.why = "It has a market hall already."
				return q
			q.work = Config.BUILD_DAYS
		"buy":
			q.unit = Market.price(to, order.good)
			q.cost = ceili(order.amount * q.unit * (1.0 + Config.CARRIAGE_SHARE))
			q.work = 2.0
			q.back = way.days * (1.0 if way.by == "ship" else Config.RIDER_KM_PER_DAY / Config.CART_KM_PER_DAY)
		"gift":
			q.cost = order.amount
		"marry":
			q.cost = Config.DOWRY
			q.work = 7.0
			if order.person not in unmarried().map(func(p: Person) -> String: return p.name):
				q.why = "No one of that name is free to marry."
				return q
			if order.has("match"):
				var wanted := Matches.key(Person.from_data(order.match))
				if wanted in taken or orders.any(func(o: Dictionary) -> bool:
						return o.kind == "marry" and o.has("match") and Matches.key(Person.from_data(o.match)) == wanted):
					q.why = "They are already spoken for."
					return q
	if treasury < q.cost:
		q.why = "Your house cannot afford it."
		return q
	q.ok = true
	return q

## Pays for an order and sends it on its way.
func send(kind: String, order: Dictionary) -> bool:
	var _p := Profiler.fn("Household.send")
	var q := quote(kind, order)
	if not q.ok:
		return false
	if kind in Events.KINDS:
		last_held[kind] = _game.clock.week
	var data := order.duplicate()
	data.to = _game.settlements.find(order.to)
	data.kind = kind
	data.cost = q.cost
	if q.has("unit"):
		data.unit = q.unit  # the price agreed when the order was given
	data.by = q.by
	data.work = q.work
	data.days = q.days
	data.back = q.back
	data.path = q.path.map(func(p: Vector2) -> Array: return [p.x, p.y])
	data.phase = 0
	data.from = _game.clock.day()
	data.until = data.from + maxf(q.days, 0.01)
	data.title = describe(kind, order)
	data.result = ""
	orders.append(data)
	_spend(-q.cost, data.title)
	note("Sent by %s: %s (%.0f days there)" % [q.by, data.title, ceilf(q.days)])
	return true

## An order in words.
func describe(kind: String, order: Dictionary) -> String:
	var to: Settlement = order.to
	var who: String = "the ruler of " + to.title
	if order.get("house", -1) >= 0:
		who = "the " + _game.families[order.house].name
	if order.has("match"):
		who = "%s of %s" % [order.match[0], to.title]
	match kind:
		"feast": return "a public feast in %s" % to.title
		"banquet": return "a banquet for the %s" % _game.families[order.house].name
		"festival": return "a festival in %s, at your expense" % to.title
		"build": return "build a %s in %s" % [order.industry.to_lower(), to.title]
		"buy": return "buy %d %s from %s" % [order.amount, order.good.to_lower(), to.title]
		"gift": return "a gift of %d drachmae to %s" % [order.amount, who]
	return "offer %s in marriage to %s" % [order.person, who]

## Moves every order on as far as the day allows.
func advance(day: float) -> void:
	var _p := Profiler.fn("Household.advance")
	for bid: Dictionary in campaigns.duplicate():
		if day >= bid.day:
			campaigns.erase(bid)
			_decide(bid)
	for order: Dictionary in orders.duplicate():
		while order in orders and day >= order.until:
			match int(order.phase):
				0:
					_arrive(order)
					order.phase = 1
					order.from = order.until
					order.until += maxf(order.work, 0.01)
				1:
					_finish(order)
					order.phase = 2
					order.from = order.until
					order.until += maxf(order.back, 0.01)
				2:
					orders.erase(order)
					_report(order)

## What happens when an order reaches its destination.
func _arrive(order: Dictionary) -> void:
	var _p := Profiler.fn("Household._arrive")
	var to: Settlement = _game.settlements[int(order.to)]
	match order.kind:
		"gift":
			var warmth := 5.0 if order.amount <= 25 else (12.0 if order.amount <= 100 else 25.0)
			if holds("High priest"):
				warmth *= 1.5
			var taker: Person
			if order.house >= 0:
				taker = _game.families[order.house].head
			else:
				taker = Person.from_data(to.government.rulers[0])
			warmth *= 1.5 if taker.has_trait("Greedy") else (0.7 if taker.has_trait("Proud") else 1.0)
			if order.house >= 0:
				var house: Family = _game.families[order.house]
				house.opinion = minf(house.opinion + warmth, 100.0)
			else:
				to.government.regard = minf(to.government.regard + warmth, 100.0)
				favour = minf(favour + warmth / 8.0, 100.0)
				_game.opinions.change(to, home(), warmth * 0.5)
				_game.opinions.change(to, _game.family, warmth * 0.5)
			order.result = "%s received your gift warmly (+%d)." % [taker.name, roundi(warmth)]
		"marry":
			_answer(order, to)

## Whether the other side says yes depends on what they think of you.
func _answer(order: Dictionary, to: Settlement) -> void:
	var regard: float = _game.families[order.house].opinion if order.house >= 0 else to.government.regard
	if to != home():
		regard += _game.opinions.of(to, home()) / 3.0
	var odds := clampf(0.35 + regard / 100.0 + favour / 200.0, 0.05, 0.95)
	order.accepted = _rng.randf() < odds or Cheats.yes_man
	order.result = "They agree to the match." if order.accepted else "They refuse the match."

## What happens when the work of an order is done.
func _finish(order: Dictionary) -> void:
	var to: Settlement = _game.settlements[int(order.to)]
	match order.kind:
		"feast", "banquet", "festival":
			order.result = Events.hold(self, _game, order.kind, int(order.get("house", -1)))
		"build":
			Workshops.put_up(to, order.industry)
			_game.institutions.paid_for(to, order.industry.to_lower() if order.industry in ["Warehouse", "Granary", "Market"]
				else "workshop", order.industry)
			match order.industry:
				"Warehouse": order.result = "The new warehouse is open."
				"Granary": order.result = "The new granary is filling."
				"Market": order.result = "The market hall is open to merchants."
				_: order.result = "The new %s is at work." % order.industry.to_lower()
			favour = minf(favour + 4.0, 100.0)
		"buy":
			var got := floorf(minf(order.amount, to.goods.get(order.good, 0.0)))
			to.goods[order.good] = to.goods.get(order.good, 0.0) - got
			var paid: float = got * float(order.get("unit", Goods.info(order.good).value))
			to.goods[Goods.MONEY] = to.goods.get(Goods.MONEY, 0.0) + paid
			order.got = got
			order.refund = order.cost - ceili(paid * (1.0 + Config.CARRIAGE_SHARE))

## Applies and announces an order's result when word gets back.
func _report(order: Dictionary) -> void:
	match order.kind:
		"buy":
			var got: float = order.got
			home().goods[order.good] = home().goods.get(order.good, 0.0) + got
			if order.refund > 0:
				_spend(order.refund, "unspent money from the purchase")
			favour = minf(favour + got / 20.0, 100.0)
			order.result = "%d %s reached the city's stores." % [int(got), order.good.to_lower()]
		"marry":
			if order.accepted:
				_wed(order)
			else:
				_spend(order.cost, "dowry returned")
	var kind := "family" if order.kind == "marry" else ("city" if order.kind in Events.KINDS else
		("" if order.kind == "build" else "house"))  # new buildings are spotted anyway
	note("Report: %s. %s" % [order.title.substr(0, 1).to_upper() + order.title.substr(1), order.result], true, kind,
		not order.get("standing", false))  # what your steward does never stops the clock

## A husband or wife joins the house, or one of the daughters leaves it.
func _wed(order: Dictionary) -> void:
	var mine: Family = _game.family
	var person: Person = null
	for p: Person in mine.members():
		if p.name == order.person:
			person = p
	if person == null or person.spouse != null or (person == mine.head and mine.partner != null):
		order.result = "But %s was no longer free." % order.person
		_spend(order.cost, "dowry returned")
		return
	var to: Settlement = _game.settlements[int(order.to)]
	var theirs: Family = _game.families[order.house] if order.house >= 0 else null
	var chosen: Person = null  # someone picked by name, on the other side
	if order.has("match"):
		chosen = Person.from_data(order.match)
		if theirs != null:  # still free in their own house?
			var still := theirs.children.filter(func(p: Person) -> bool:
				return p.name == chosen.name and p.born == chosen.born and p.spouse == null)
			if still.is_empty():
				order.result = "But %s was no longer free." % chosen.name
				_spend(order.cost, "dowry returned")
				return
			chosen = still[0]
		taken.append(Matches.key(chosen))
	if theirs != null:
		theirs.opinion = minf(theirs.opinion + 40.0, 100.0)
		theirs.allied = true
		_game.opinions.change(_game.family, theirs, 30.0)
	else:
		to.government.regard = minf(to.government.regard + 40.0, 100.0)
		favour = minf(favour + 6.0, 100.0)
		_game.opinions.change(to, home(), 15.0)
		_game.opinions.change(home(), to, 15.0)
	if person.female and person != mine.head:
		mine.children.erase(person)
		order.result = "%s has gone to live with her husband's people." % person.name
		if chosen != null:
			order.result = "%s has married %s and gone to live with his people." % [person.name, chosen.name]
			if theirs != null:
				chosen.spouse = person
		return
	if chosen != null:
		if theirs != null:
			theirs.children.erase(chosen)
		if person == mine.head:
			mine.partner = chosen
		else:
			person.spouse = chosen
		order.result = "%s has married %s." % [person.name, chosen.name]
		return
	var kin: String = theirs.name if theirs != null else Person.from_data(to.government.rulers[0]).parents[0]
	var spouse := Person.new("", not person.female,
		_game.clock.week - (Races.named(mine.race).adult_age + 2 + _rng.randi() % 8) * 52)
	spouse.race = mine.race
	spouse.name = FamilyGenerator.new_name(mine.culture, mine.race, spouse.female, kin, _rng,
		mine.members().map(func(p: Person) -> String: return p.name))
	spouse.give_traits(_rng.seed, _game.clock.week)
	if person == mine.head:
		mine.partner = spouse
	else:
		person.spouse = spouse
	order.result = "%s has married %s." % [person.name, spouse.name]

## Where a messenger is now, or Vector2(-1, -1) while busy at the far end.
func position_of(order: Dictionary) -> Vector2:
	if int(order.phase) == 1:
		return Vector2(-1, -1)
	var path: Array = order.path
	var share := clampf((_game.clock.day() - order.from) / maxf(order.until - order.from, 0.01), 0.0, 1.0)
	if int(order.phase) == 2:
		share = 1.0 - share
	var total := 0.0
	for i in path.size() - 1:
		total += Vector2(path[i][0], path[i][1]).distance_to(Vector2(path[i + 1][0], path[i + 1][1]))
	var along := share * total
	for i in path.size() - 1:
		var a := Vector2(path[i][0], path[i][1])
		var b := Vector2(path[i + 1][0], path[i + 1][1])
		var length := a.distance_to(b)
		if along <= length:
			return a.lerp(b, along / maxf(length, 0.001))
		along -= length
	return Vector2(path[-1][0], path[-1][1])

# ---------- Saving ----------

## The house as plain data for saving.
func to_data() -> Dictionary:
	return {"treasury": treasury, "favour": favour, "log": log, "orders": orders,
		"offices": offices, "posts": posts, "campaigns": campaigns, "ledger": ledger, "last_change": last_change, "heir": heir, "auto_pause": auto_pause, "quiet": quiet,
		"last_held": last_held, "renown": renown, "intrigue": intrigue, "retinue": retinue, "retinue_type": retinue_type, "arms": arms, "taken": taken, "larder": larder,
		"duty": duty, "levied": levied, "standing": standing, "bookmarks": bookmarks, "summary": summary, "stock": stock}

## Restores the house from saved data.
func from_data(data: Dictionary) -> void:
	last_held = data.get("last_held", {})
	renown = data.get("renown", {})
	intrigue = data.get("intrigue", {})
	taken = data.get("taken", [])
	retinue = int(data.get("retinue", 0))
	retinue_type = data.get("retinue_type", "Medium retainers")
	arms = int(data.get("arms", 0))
	duty = data.get("duty", {})
	levied = int(data.get("levied", -100))
	larder = data.get("larder", -1.0)
	treasury = data.treasury
	favour = data.favour
	log = data.log
	orders = data.orders
	offices = {}
	for office in data.offices:
		offices[office] = int(data.offices[office])
	for order: Dictionary in orders:
		for key in ["house", "amount", "to", "phase"]:
			if order.has(key):
				order[key] = int(order[key])
	heir = data.heir
	posts = data.get("posts", {})
	campaigns = data.get("campaigns", [])
	for post: Dictionary in posts.values():
		post.until = int(post.until)
		post.born = int(post.born)
	for office in offices.keys():  # older saves gave you offices without a holder
		if offices[office] == player_index() and not posts.has(office):
			offices.erase(office)
	ledger = data.get("ledger", [])
	last_change = int(data.get("last_change", balance()))
	auto_pause = data.auto_pause
	quiet = data.get("quiet", [])
	standing = data.get("standing", {})
	bookmarks = data.get("bookmarks", {})
	summary = data.get("summary", true)
	stock = data.get("stock", {})
