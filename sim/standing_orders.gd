class_name StandingOrders
extends RefCounted
## Things your steward does without being asked, once you have told him to.
## All are off to begin with, and none takes the purse below the reserve.

const DEFAULTS := {"festival": false, "arms": 0, "ransom": false, "reserve": 200}
const FESTIVAL_EVERY := 52           ## weeks between festivals held this way
const ARMS_LOT := 100                ## men's arms bought at a time
const ARMS_CHOICES := [0, 100, 200, 500]
const RESERVE_CHOICES := [0, 200, 500, 1000]

## What is set, whether or not it was ever saved.
static func of(house: Household, key: String) -> Variant:
	return house.standing.get(key, DEFAULTS[key])

## Whether the purse can bear this and still hold the reserve.
static func _affords(house: Household, cost: int) -> bool:
	return house.treasury - cost >= int(of(house, "reserve"))

## Carries out whatever is due this week.
static func week(game: TerrainGame) -> void:
	var house := game.household
	if house == null or game.family == null:
		return
	if of(house, "festival") and game.clock.week - int(house.last_held.get("festival", -999)) >= FESTIVAL_EVERY:
		var order := {"to": house.home(), "standing": true}
		var quote := house.quote("festival", order)
		if quote.ok and _affords(house, quote.cost):
			house.send("festival", order)
	var wanted := int(of(house, "arms"))
	if house.arms < wanted and Armoury.stock_problem(game, ARMS_LOT) == "" \
			and _affords(house, Armoury.stock_cost(game, ARMS_LOT)):
		Armoury.stock_house(game, ARMS_LOT)
	if of(house, "ransom"):
		var kin := game.family.members().map(func(p: Person) -> String: return p.name)
		for held: Dictionary in game.war.captives.duplicate():
			if held.ours and held.name in kin and _affords(house, int(held.price)):
				Peace.pay_ransom(game.war, held.name, false)

## The window where they are set.
static func open(game: TerrainGame) -> EventWindow:
	var house := game.household
	var w := EventWindow.new("Standing orders")
	w.kind = "standing"
	w.text("Your steward does these without asking, and without stopping the clock. He will not spend the purse below the reserve.")
	for entry: Array in [["festival", "Hold a festival in your city every year"], ["ransom", "Always ransom your own family"]]:
		var tick := CheckBox.new()
		tick.text = entry[1]
		tick.focus_mode = Control.FOCUS_NONE
		tick.button_pressed = of(house, entry[0])
		tick.toggled.connect(func(on: bool) -> void: house.standing[entry[0]] = on)
		w.add(tick)
	w.option("Keep arms", ARMS_CHOICES.map(func(n: int) -> Array:
		return ["Don't buy any" if n == 0 else "for %d men in your house" % n, n]),
		ARMS_CHOICES.find(int(of(house, "arms"))), func(i: int) -> void: house.standing["arms"] = ARMS_CHOICES[i])
	w.option("Reserve", RESERVE_CHOICES.map(func(n: int) -> Array: return ["%d drachmae" % n, n]),
		RESERVE_CHOICES.find(int(of(house, "reserve"))),
		func(i: int) -> void: house.standing["reserve"] = RESERVE_CHOICES[i])
	var summary := CheckBox.new()
	summary.text = "Show a summary at the end of each season"
	summary.focus_mode = Control.FOCUS_NONE
	summary.button_pressed = house.summary
	summary.toggled.connect(func(on: bool) -> void: house.summary = on)
	w.add(summary)
	w.choice("Close", Callable())
	return game.hud.popup(w)
