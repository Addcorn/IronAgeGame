class_name Intrigue
extends RefCounted
## The houses against one another, and what war and death do to yours: rivals'
## accusations and alliances, your own slanders and bribes, glory won or lost in
## battle, wounds, and quarrels over who leads the house. The state is kept in
## Household.intrigue: {glory, wounds: {name: day healed}, head, quiet}.

## Chance a week that a house which dislikes you brings a charge.
const ACCUSE_CHANCE := 0.02
## Weeks of peace after one charge or quarrel.
const QUIET_WEEKS := 26
## What it costs to answer a charge in court, and to buy the accuser off.
const COURT_COST := 40
## What it costs to buy the accuser off.
const HUSH_COST := 100
## Cost of spreading stories about a rival, and of buying votes.
const SLANDER_COST := 50
## What buying votes against a rival costs.
const BRIBE_COST := 80
## Share of your coin a rival claimant asks to stand aside.
const PORTION := 0.25
## Days a wound keeps a leader at home, and the chance of one in a lost battle.
const WOUND_DAYS := 120.0
## Chance a leader is wounded in a lost battle.
const WOUND_CHANCE := 0.25
## Glory won by a victory and lost by a defeat, under your house's leaders.
const WON := 8.0
## Glory lost by a defeat.
const LOST := 6.0

## One week of rivals and quarrels.
static func week(game: TerrainGame, rng: RandomNumberGenerator) -> void:
	var house := game.household
	var state := house.intrigue
	state.glory = move_toward(float(state.get("glory", 0.0)), 0.0, 0.1)
	var head := game.family.head.name
	var before: String = state.get("head", head)
	state.head = head
	if before != head:
		_quarrel(game, rng)
		return
	_rival_pact(game, rng)
	if game.clock.week < int(state.get("quiet", 0)):
		return
	for i in game.families.size():
		var rival: Family = game.families[i]
		if rival == game.family or rival.allied or rival.opinion > -20.0:
			continue
		if rng.randf() < ACCUSE_CHANCE * (2.0 if rival.head.has_trait("Ambitious") else 1.0):
			state.quiet = game.clock.week + QUIET_WEEKS
			var members := game.family.members()
			accuse(game, i, members[rng.randi() % members.size()].name)
			return

## Now and then two rival houses bind themselves together by marriage.
static func _rival_pact(game: TerrainGame, rng: RandomNumberGenerator) -> void:
	if rng.randf() >= 0.004:
		return
	var others := range(game.families.size()).filter(func(i: int) -> bool:
		return game.families[i] != game.family and not game.families[i].allied)
	if others.size() < 2:
		return
	var first: int = others[rng.randi() % others.size()]
	others.erase(first)
	var second: int = others[rng.randi() % others.size()]
	for i: int in [first, second]:
		game.household.renown[str(i)] = game.household.renown.get(str(i), 0.0) + 6.0
	game.household.note("%s and %s have bound their houses together; both stand taller in the city." % [
		game.families[first].title(), game.families[second].title()], false, "politics")

# ---------- Charges ----------

## A rival house brings a charge against one of yours.
static func accuse(game: TerrainGame, i: int, name: String) -> void:
	var rival: Family = game.families[i]
	game.household.note("%s accuse %s before the city." % [rival.title(), name], true, "politics")
	var w := EventWindow.new("A charge is brought", null)
	w.kind = "charge"
	w.key = "%d %s" % [i, name]
	w.text("%s accuse %s of taking public money. The city waits to see what you will do." % [rival.title(), name])
	var house := game.household
	w.choice("Answer it in court (%d drachmae, %d%% to clear the name)" % [COURT_COST, roundi(court_chance(game) * 100.0)],
		func() -> void: answer(game, i, "court"), "" if house.treasury >= COURT_COST else "You can't afford it.")
	w.choice("Pay them to drop it (%d drachmae)" % HUSH_COST, func() -> void: answer(game, i, "pay"),
		"" if house.treasury >= HUSH_COST else "You can't afford it.")
	w.choice("Ignore it", func() -> void: answer(game, i, "ignore"))
	if game.hud.visible:
		game.hud.popup(w)
	else:
		w.free()

## How likely your house is to win a case.
static func court_chance(game: TerrainGame) -> float:
	var head := game.family.head
	var found := 0.35 + game.household.favour / 200.0
	for pair: Array in [["Charming", 0.15], ["Intelligent", 0.15], ["Honest", 0.1], ["Blunt", -0.1], ["Lazy", -0.1]]:
		if head.has_trait(pair[0]):
			found += pair[1]
	return 1.0 if Cheats.yes_man else clampf(found, 0.1, 0.9)

## Deals with a charge: "court", "pay" or "ignore".
static func answer(game: TerrainGame, i: int, how: String) -> void:
	var house := game.household
	var rival: Family = game.families[i]
	match how:
		"court":
			house._spend(-COURT_COST, "a case in court")
			if house._rng.randf() < court_chance(game):
				house.favour = minf(house.favour + 8.0, 100.0)
				house.renown[str(i)] = house.renown.get(str(i), 0.0) - 5.0
				house.note("The court clears your house, and %s look foolish." % rival.title(), true, "politics")
			else:
				house.favour = maxf(house.favour - 12.0, 0.0)
				house.note("The court finds against your house.", true, "politics")
		"pay":
			house._spend(-HUSH_COST, "silence from %s" % rival.title())
			rival.opinion = minf(rival.opinion + 20.0, 100.0)
		_:
			house.favour = maxf(house.favour - 8.0, 0.0)
			house.note("The charge goes unanswered, and people talk.", true, "politics")

# ---------- Your own schemes ----------

## Spreads stories about a rival, or buys votes against them. "what" is
## "slander" or "bribe". Returns true if it worked.
static func scheme(game: TerrainGame, i: int, what: String) -> bool:
	var house := game.household
	var rival: Family = game.families[i]
	var cost := SLANDER_COST if what == "slander" else BRIBE_COST
	if house.treasury < cost:
		return false
	house._spend(-cost, "%s against %s" % ["stories" if what == "slander" else "bribes", rival.title()])
	var odds := 0.6 if what == "slander" else 0.8
	if Cheats.yes_man or house._rng.randf() < odds:
		house.renown[str(i)] = house.renown.get(str(i), 0.0) - (6.0 if what == "slander" else 10.0)
		house.note("%s lose standing in the city." % rival.title(), true, "politics")
		return true
	rival.opinion = maxf(rival.opinion - 30.0, -100.0)
	house.favour = maxf(house.favour - (8.0 if what == "slander" else 15.0), 0.0)
	house.note("It comes out that your house was behind it. %s will not forget." % rival.title(), true, "politics")
	return false

# ---------- War and death ----------

## Whether someone is still recovering from a wound.
static func wounded(game: TerrainGame, name: String) -> bool:
	return game.household != null and game.household.intrigue.get("wounds", {}).get(name, 0.0) > game.clock.day()

## A battle in which one of your house led has been won or lost.
static func fought(game: TerrainGame, name: String, won: bool) -> void:
	var house := game.household
	if house == null or not game.family.members().any(func(p: Person) -> bool: return p.name == name):
		return
	var state := house.intrigue
	state.glory = clampf(float(state.get("glory", 0.0)) + (WON if won else -LOST), -50.0, 50.0)
	if not won and house._rng.randf() < WOUND_CHANCE:
		var wounds: Dictionary = state.get("wounds", {})
		wounds[name] = game.clock.day() + WOUND_DAYS
		state.wounds = wounds
		house.note("%s is carried home wounded and cannot lead for some months." % name, true, "war")

## A new head of the house may be challenged by a brother or sister.
static func _quarrel(game: TerrainGame, rng: RandomNumberGenerator) -> void:
	var adult := Races.named(game.family.race).adult_age
	var grown := game.family.children.filter(func(p: Person) -> bool: return p.age(game.clock.week) >= adult)
	if grown.is_empty() or rng.randf() >= 0.5:
		return
	var claimant: String = grown[rng.randi() % grown.size()].name
	var house := game.household
	var portion := int(house.treasury * PORTION)
	house.note("%s disputes who should lead the house." % claimant, true, "family")
	var w := EventWindow.new("The inheritance is disputed", game.family)
	w.kind = "quarrel"
	w.key = claimant
	w.text("%s says the house should have been theirs." % claimant)
	w.choice("Give them a portion (%d drachmae)" % portion, func() -> void: house._spend(-portion, "%s's portion" % claimant))
	w.choice("Stand firm", func() -> void:
		house.favour = maxf(house.favour - 12.0, 0.0)
		house.note("The quarrel is carried on in public, to the house's shame.", true, "family"))
	if game.hud.visible:
		game.hud.popup(w)
	else:
		w.free()
