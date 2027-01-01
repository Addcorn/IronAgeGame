class_name WarStory
extends RefCounted
## What happened in the Peloponnesian War beyond battles: the forts planted in
## enemy country at Pylos and Decelea, the Spartans cut off on Sphacteria,
## helot risings, and Sparta's two ways up out of bondage, the neodamodeis and
## the mothakes. Risings and freeings work wherever a town holds helots; the
## forts and Sphacteria belong to the scenario.
##
## The sizes and chances here are the game's own (see TODO.md).

## The places a fort can be planted: whose country it is in, who held the
## place in history, and the year BC they fortified it.
const SITES := {
	"Pylos": {"against": "Sparta", "by": "Athens", "year": 425},
	"Decelea": {"against": "Athens", "by": "Sparta", "year": 413},
}
## Drachmae it costs your house to lead the building of such a fort.
const FORT_COST := 200
## How near an enemy fort or army must be to stir helots, in real km.
const STIR_KM := 90.0
const ARMY_KM := 35.0  ## how near an enemy army stirs them
## Men of the owner's side at the site that are enough to drive the fort out.
const STORM_MEN := 800
## Chance each month of a rising: left alone, with an enemy army near, and with
## an enemy fort near.
const RISE_ALONE := 0.003
const RISE_ARMY := 0.03  ## with an enemy army near
const RISE_FORT := 0.08  ## with an enemy fort near
## Helots rise only when less content than this.
const RISE_BELOW := 45.0
## Weeks of quiet after a rising.
const RISE_REST := 52
## Share of the slaves of a town that slip away each week to an enemy fort.
const FLIGHT := 0.004
## Weeks after Pylos is fortified that the Spartans are cut off on Sphacteria.
const SPHACTERIA_AFTER := 8
## Spartiates taken there.
const TAKEN := 300
## Helots freed at a time to serve as hoplites.
const FREED := 700
## Young men raised up beside the Spartiates each year.
const RAISED := 30
## Order names, as shown among a city's classes.
const NEODAMODEIS := "Neodamodeis"
const MOTHAKES := "Mothakes"  ## boys raised beside Spartiates' sons

## The game these events happen in.
var _game: TerrainGame
var forts := {}            ## site name -> {"by": town number, "week": int}
var sphacteria_done := false  ## the surrender has been offered
var quiet_until := 0       ## no rising before this week
var done := {}             ## dated events already offered
var sacred: Sacred         ## the religious events of the war
var sybota := ""           ## who had the better of Sybota, or ""
var _rng := RandomNumberGenerator.new()  ## decides risings

## Ties the story to a game.
func _init(game: TerrainGame) -> void:
	_game = game
	_rng.seed = game.world_seed + 431
	sacred = Sacred.new(game)

## The town of this name, or null.
func _named(title: String) -> Settlement:
	for s: Settlement in _game.settlements:
		if not s.gone and s.title == title:
			return s
	return null

## Who holds the fort at this site, or null if there is none.
func holder(site: Settlement) -> Settlement:
	if site == null or not forts.has(site.title):
		return null
	return _game.leagues.town(forts[site.title].by)

## The year BC, or 0 outside the scenario.
func _year() -> int:
	if not Scenario.active():
		return 0
	return int(Scenario.info().year) - _game.clock.year() + 1

## Why "by" can't fortify this site now, or "".
func fortify_problem(site: Settlement, by: Settlement) -> String:
	if site == null or not SITES.has(site.title) or not Scenario.active():
		return "No fort can be planted there."
	if forts.has(site.title):
		return "There is a fort there already."
	if not _game.leagues.hostile(_game.leagues.nation(by), _game.leagues.nation(site)):
		return "You are not at war with those who hold it."
	return ""

## Plants a fort at a site. Returns false if it can't be done.
func fortify(site: Settlement, by: Settlement) -> bool:
	if fortify_problem(site, by) != "":
		return false
	by = _game.leagues.nation(by)
	forts[site.title] = {"by": _game.leagues._index(by), "week": _game.clock.week}
	_tell("%s has fortified %s, in enemy country." % [by.title, site.title], [by, _game.leagues.nation(site)])
	_game.hud.towns_changed()
	return true

## Gives up or loses the fort at a site.
func abandon(title: String, why: String) -> void:
	if not forts.has(title):
		return
	var by: Settlement = _game.leagues.town(forts[title].by)
	forts.erase(title)
	_tell("The fort of %s at %s %s." % [by.title, title, why], [by])
	_game.hud.towns_changed()

## Notes news for the player if it touches their side, and logs it for all.
func _tell(text: String, concerned: Array) -> void:
	GameLog.write("NEWS", text)
	if _game.household == null or _game.family == null:
		return
	if _game.leagues.nation(_game.family.home) in concerned:
		_game.household.note(text, true, "war")

## Whether the player speaks for this power.
func _players(power: Settlement) -> bool:
	return _game.family != null and _game.leagues.nation(_game.family.home) == power

## One week of the story.
func week(week_number: int) -> void:
	for title: String in SITES:
		_history(title)
		_fort_week(title)
	_sphacteria(week_number)
	if week_number % 4 == 0:
		_risings(week_number)
	if week_number % 52 == 0:
		_ranks()
	sacred.week(week_number)

## In the year history gives, the fort is planted, or offered to the player.
func _history(title: String) -> void:
	var plan: Dictionary = SITES[title]
	if not Scenario.active() or done.has(title) or _year() > plan.year:
		return
	var site := _named(title)
	var by := _named(plan.by)
	if fortify_problem(site, by) != "":
		return  # at peace: the chance comes if war returns
	done[title] = true
	if not _players(by):
		fortify(site, by)
		return
	var w := EventWindow.new("A fort at %s?" % title, "war")
	w.text("It is %d BC. A fort at %s, in the country of %s, would hurt her where she is weakest. In history %s built one this year." % [
		plan.year, title, plan.against, plan.by])
	w.choice("Fortify it", func() -> void: fortify(site, by))
	w.choice("Not now", Callable())
	_game.hud.popup(w)

## What a standing fort does in a week, and how it comes to an end.
func _fort_week(title: String) -> void:
	if not forts.has(title):
		return
	var site := _named(title)
	var by := holder(site)
	if site == null or by == null:
		forts.erase(title)
		return
	var owner := _game.leagues.nation(site)
	if not _game.leagues.hostile(by, owner):
		abandon(title, "has been given up with the peace")
		return
	for army: Dictionary in _game.war.armies:
		var from: Settlement = _game.war.town(army.home)
		if army.men >= STORM_MEN and _game.leagues.nation(from) == owner \
				and Household._km(Vector2(army.at[0], army.at[1]), Vector2(site.pos)) < 5.0:
			abandon(title, "has been stormed")
			return
	if title == "Decelea":
		_flight(owner)

## Slaves desert to the enemy and the herds are driven off.
func _flight(owner: Settlement) -> void:
	for s: Settlement in _game.settlements:
		if s.gone or (s != owner and s.deme_of != owner):
			continue
		for p: Pop in s.pops.duplicate():
			if p.social_class == Pop.SocialClass.SLAVE:
				var gone := ceili(p.number * FLIGHT)
				if gone > 0:
					_game.manager.change_pop(s, p, -gone)
		for animal: String in s.farm_animals:
			s.farm_animals[animal] = int(s.farm_animals[animal] * (1.0 - FLIGHT))

## The Spartan force cut off on the island off Pylos, once.
func _sphacteria(week_number: int) -> void:
	if sphacteria_done or not forts.has("Pylos") or week_number - int(forts.Pylos.week) < SPHACTERIA_AFTER:
		return
	var by := holder(_named("Pylos"))
	var sparta := _named("Sparta")
	if by == null or sparta == null or not _game.leagues.hostile(by, sparta):
		return
	sphacteria_done = true
	if not _players(by):
		take_prisoners(by, sparta)
		return
	var w := EventWindow.new("Spartans cut off on Sphacteria", "war")
	w.text("Sparta landed hoplites on the island of Sphacteria to take back Pylos, and your ships have cut them off. Sparta will make peace to have them back.")
	w.choice("Take them prisoner and fight on", func() -> void: take_prisoners(by, sparta))
	w.choice("Accept Sparta's peace", func() -> void:
		_game.leagues.end_between(by, sparta)
		_tell("%s and %s have made peace over the men of Sphacteria." % [by.title, sparta.title], [by, sparta]))
	_game.hud.popup(w)

## The men of Sphacteria surrender: Sparta loses citizens it cannot spare.
func take_prisoners(by: Settlement, sparta: Settlement) -> void:
	_game.war.town_beaten(sparta)  # Spartans who surrender are no longer feared
	var left := TAKEN
	for p: Pop in sparta.pops.duplicate():
		if left > 0 and p.social_class == Pop.SocialClass.MIDDLE and p.order == "":
			var gone := mini(left, p.number)
			left -= gone
			_game.manager.change_pop(sparta, p, -gone)
	for p: Pop in by.pops:
		p.satisfaction = minf(p.satisfaction + 6.0, 100.0)
	_tell("%d Spartiates have surrendered on Sphacteria. Greece did not think Spartans would." % (TAKEN - left), [by, sparta])

## The helot groups of a town.
func _helots(s: Settlement) -> Array:
	if not ClassSystems.has_helots(s):
		return []
	return s.pops.filter(func(p: Pop) -> bool: return p.social_class == Pop.SocialClass.SLAVE)

## The nearest enemy fort to a town within reach, as a site name, or "".
func _fort_near(s: Settlement) -> String:
	var owner := _game.leagues.nation(s)
	for title: String in forts:
		var site := _named(title)
		if site != null and _game.leagues.hostile(holder(site), owner) \
				and Household._km(Vector2(site.pos), Vector2(s.pos)) <= STIR_KM:
			return title
	return ""

## Whether an enemy army stands near a town.
func _army_near(s: Settlement) -> bool:
	var owner := _game.leagues.nation(s)
	for army: Dictionary in _game.war.armies:
		var from: Settlement = _game.war.town(army.home)
		if _game.leagues.hostile(_game.leagues.nation(from), owner) \
				and Household._km(Vector2(army.at[0], army.at[1]), Vector2(s.pos)) <= ARMY_KM:
			return true
	return false

## Once a month the helots may rise. Messenians are far likelier to than
## Laconians, and an enemy fort near makes all the difference.
func _risings(week_number: int) -> void:
	if week_number < quiet_until:
		return
	for s: Settlement in _game.settlements:
		if s.gone:
			continue
		var bound := _helots(s)
		if bound.is_empty() or bound[0].satisfaction >= RISE_BELOW:
			continue
		var fort := _fort_near(s)
		var chance := RISE_FORT if fort != "" else (RISE_ARMY if _army_near(s) else RISE_ALONE)
		if not bound.any(func(p: Pop) -> bool: return p.culture == "Messenian Helot"):
			chance *= 0.25
		if _rng.randf() < chance:
			rise(s, fort)
			return

## The helots of this town and its neighbours rise. With an enemy fort to run
## to, many go free; without one the Spartans put the rising down.
func rise(start: Settlement, fort: String) -> void:
	quiet_until = _game.clock.week + RISE_REST
	var lord: Settlement = _game.leagues.nation(start)
	var refuge := _named(fort) if fort != "" else null
	var freed := 0
	var dead := 0
	for s: Settlement in _game.settlements:
		if s.gone or Household._km(Vector2(s.pos), Vector2(start.pos)) > STIR_KM / 2.0:
			continue
		for p: Pop in _helots(s):
			if refuge == null:
				var lost := int(p.number * 0.08)
				dead += lost
				p.satisfaction = maxf(p.satisfaction - 8.0, 0.0)
				_game.manager.change_pop(s, p, -lost)
				continue
			var fled := int(p.number * 0.3)
			var fell := int(p.number * 0.05)
			freed += fled
			dead += fell
			p.satisfaction = minf(p.satisfaction + 10.0, 100.0)
			var culture := "Messenian" if p.culture == "Messenian Helot" else "Achaean"
			var free := Pop.new(Pop.SocialClass.LOW, culture, p.race, p.religion, fled, 70.0, s.title)
			_game.manager.change_pop(s, p, -fled - fell)
			_game.manager.add_pop(refuge, free)
	if refuge == null:
		_tell("The helots rose at %s and were put down; %s dead." % [start.title, Settlement.commas(dead)], [lord])
	else:
		_tell("The helots have risen at %s. %s have fled to the fort at %s, and %s are dead." % [
			start.title, Settlement.commas(freed), fort, Settlement.commas(dead)], [lord, holder(refuge)])

## Why Sparta can't free helots to serve just now, or "".
func free_problem(sparta: Settlement) -> String:
	if sparta.class_system != ClassSystems.SPARTAN:
		return "Only Sparta frees helots this way."
	var helots := 0
	for p: Pop in _helots(sparta):
		helots += p.number
	return "" if helots >= FREED * 4 else "There are too few helots to spare."

## Frees helots as neodamodeis, "new members of the people", who serve as
## hoplites. Those still bound take heart.
func free_helots(sparta: Settlement) -> bool:
	if free_problem(sparta) != "":
		return false
	var left := FREED
	for p: Pop in _helots(sparta):
		var go := mini(left, p.number - 1)
		if go <= 0:
			continue
		left -= go
		p.satisfaction = minf(p.satisfaction + 5.0, 100.0)
		var freed := Pop.new(Pop.SocialClass.LOW, p.culture.replace(" Helot", ""), p.race, p.religion, go, 65.0)
		freed.order = NEODAMODEIS
		_game.manager.change_pop(sparta, p, -go)
		_game.manager.add_pop(sparta, freed)
	_tell("%s has freed %d helots to serve as hoplites." % [sparta.title, FREED - left], [_game.leagues.nation(sparta)])
	return true

## Each year: a few boys are raised beside the Spartiates' sons as mothakes, and
## a computer Sparta at war frees more helots to fill its ranks.
func _ranks() -> void:
	for s: Settlement in _game.settlements:
		if s.gone or s.class_system != ClassSystems.SPARTAN:
			continue
		for p: Pop in s.pops.duplicate():
			var humble := p.social_class == Pop.SocialClass.LOW and p.order == ""
			if (humble or p.social_class == Pop.SocialClass.SLAVE) and p.number > RAISED * 4:
				var raised := Pop.new(Pop.SocialClass.MIDDLE, "Spartan", p.race, p.religion, RAISED, 70.0)
				raised.order = MOTHAKES
				_game.manager.change_pop(s, p, -RAISED)
				_game.manager.add_pop(s, raised)
				break
		var at_war := not _game.leagues.enemies(s).is_empty()
		if at_war and not _players(_game.leagues.nation(s)) and (not Scenario.active() or _year() <= 424):
			free_helots(s)

## For saving.
func to_data() -> Dictionary:
	return {"forts": forts, "sphacteria": sphacteria_done, "quiet": quiet_until, "done": done,
		"sacred": sacred.done, "sybota": sybota}

## For loading. Older saves have none of it.
func from_data(data: Dictionary) -> void:
	forts = data.get("forts", {})
	sphacteria_done = data.get("sphacteria", false)
	quiet_until = int(data.get("quiet", 0))
	done = data.get("done", {})
	sacred.done = data.get("sacred", {})
	sybota = data.get("sybota", "")
