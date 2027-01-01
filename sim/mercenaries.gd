class_name Mercenaries
extends RefCounted
## Foreign soldiers for hire. A band joins an army for a season, is paid weekly,
## and takes its pay out of the country with it. Prices are the game's own.

## [name, name in the historical scenario, unit kind, men, drachmae a man to hire, a man a week]
const BANDS := [
	["Hired peltasts", "Thracian peltasts", "Skirmishers", 200, 0.5, 0.12],
	["Hired hoplites", "Arcadian hoplites", "Heavy infantry", 200, 1.5, 0.2],
	["Hired horse", "Thessalian horse", "Light cavalry", 100, 1.5, 0.25],
]
const LORD := "mercenary"     ## the lord of a hired part of an army
const SEASON_DAYS := 91.0     ## how long they sign on for
const RICH := 3000.0          ## a computer-run city hires when it holds this much

## A band's name in this game.
static func title(i: int) -> String:
	return BANDS[i][1] if Scenario.id != "" and not Scenario.fantasy else BANDS[i][0]

## Whether your house pays for an army's bands; otherwise its city does.
static func house_pays(game: TerrainGame, army: Dictionary) -> bool:
	return game.household != null and game.war.is_mine(army) \
		and (army.lord == War.HOUSE or not game.household.commands_city())

## What is in the chest that would pay.
static func chest(game: TerrainGame, army: Dictionary) -> float:
	if house_pays(game, army):
		return game.household.treasury
	return game.war.town(army.home).goods.get(Goods.MONEY, 0.0)

## Pays coin out of the country from the right chest.
static func _pay(game: TerrainGame, army: Dictionary, coins: float) -> void:
	if house_pays(game, army):
		game.household._spend(-ceili(coins), "mercenaries' pay")
	else:
		var home := game.war.town(army.home)
		home.goods[Goods.MONEY] = maxf(home.goods.get(Goods.MONEY, 0.0) - coins, 0.0)
	Purse.note("mercenaries' pay", -coins)

## Why a band cannot be hired for this army, or "".
static func problem(game: TerrainGame, army: Dictionary, i: int) -> String:
	if army.phase in ["battle", "return"]:
		return "Not while the army is fighting or on its way home."
	var fee: float = BANDS[i][3] * BANDS[i][4]
	if chest(game, army) < fee:
		return "Costs %d drachmae to hire." % ceili(fee)
	return ""

## Signs a band on to an army. Returns why not, or "".
static func hire(game: TerrainGame, army: Dictionary, i: int) -> String:
	var wrong := problem(game, army, i)
	if wrong != "":
		return wrong
	var band: Array = BANDS[i]
	var men: int = band[3]
	var kind: String = band[2]
	_pay(game, army, men * band[4])
	army.parts.append({"home": army.home, "lord": LORD, "men": men, "kind": kind, "wage": band[5],
		"name": title(i), "until": game.clock.day() + SEASON_DAYS})
	army.men = int(army.men) + men
	army.kinds[kind] = int(army.kinds.get(kind, 0)) + men
	var raised: Dictionary = army.get_or_add("raised_kinds", {})
	raised[kind] = int(raised.get(kind, 0)) + men
	return ""

## Sends a hired part home.
static func discharge(army: Dictionary, part: Dictionary) -> void:
	var men := mini(int(part.men), int(army.men))
	var kinds: Dictionary = army.get("kinds", {})
	var own := mini(men, int(kinds.get(part.kind, 0)))
	if own > 0:  # their own kind first
		kinds[part.kind] -= own
		if kinds[part.kind] == 0:
			kinds.erase(part.kind)
	if own < men:
		Battles.take(kinds, men - own)
	army.men = int(army.men) - men
	army.parts.erase(part)

## Sends home every band in an army.
static func discharge_all(army: Dictionary) -> void:
	for part: Dictionary in army.get("parts", []).duplicate():
		if part.lord == LORD:
			discharge(army, part)

## Weekly: pay the bands, send home those whose season is over or who cannot be
## paid, and let rich computer-run cities hire for an army on the march.
static func week(game: TerrainGame) -> void:
	var war := game.war
	for army: Dictionary in war.armies:
		var hired := false
		for part: Dictionary in army.get("parts", []).duplicate():
			if part.lord != LORD:
				continue
			hired = true
			var due: float = part.men * part.wage
			if game.clock.day() >= part.until or chest(game, army) < due:
				var text := "The %s of the army from %s %s." % [part.name.to_lower() if Scenario.id == "" else part.name,
					war.town(army.home).title, "have served their season and leave" if game.clock.day() >= part.until else "go unpaid and walk off"]
				discharge(army, part)
				war._say(army, text, false)
			else:
				_pay(game, army, due)
		if not hired and not army.get("hired", false) and army.phase == "march" and not war.is_mine(army) \
				and army.lord == War.CITY and war.town(army.home).goods.get(Goods.MONEY, 0.0) >= RICH:
			army.hired = true
			hire(game, army, war._rng.randi() % BANDS.size())
