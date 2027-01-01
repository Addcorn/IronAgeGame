class_name Taxes
extends RefCounted
## What people of the time paid, and what your house is asked for. Citizens paid
## no yearly tax on their persons. The rich were set public duties (liturgies),
## a war levy was raised on property when the chest ran low, ports took a duty
## on goods and resident foreigners a poll tax. All amounts are the game's own.

const HARBOUR_DUTY := 0.02     ## of the worth of goods passing a port with foreign ships
const METIC_TAX := 0.05        ## drachmae a year for each resident foreigner
const METIC_WEEK := 6          ## week of the year it is gathered
const DUTY_WEEK := 8           ## week of the year duties are handed out
const ANSWER_WEEKS := 4        ## how long you have to answer
const RICH := 800.0            ## a house with less is set no public duty
const LEVY_SHARE := 0.04       ## of your chest
const LEVY_WEEKS_LEFT := 13.0  ## the city levies when it cannot pay this long
## Public duties: [name, what it is, share of your chest, least cost].
const DUTIES := {
	"warship": ["the command of a warship", "Fit out and run one of the city's ships for the year.", 0.08, 150.0],
	"chorus": ["a festival chorus", "Train, dress and feed a chorus for the festival.", 0.04, 80.0],
}
const LAVISH := 1.5            ## how much more a splendid showing costs

## What the duty now laid on you would cost.
static func cost(game: TerrainGame, kind: String) -> int:
	var duty: Array = DUTIES[kind]
	return ceili(maxf(game.household.treasury * duty[2], duty[3]))

## Foreigners living in a town: free people not of its culture.
static func metics(s: Settlement) -> int:
	var culture := s.main_culture()
	var found := 0
	for p: Pop in s.pops:
		if p.culture != culture and p.social_class != Pop.SocialClass.SLAVE and p.social_class != Pop.SocialClass.REFUGEE:
			found += p.number
	return found

## Weekly: the poll tax in its season, duties handed out, levies raised, and
## anything left unanswered settled.
static func week(game: TerrainGame, week_no: int) -> void:
	var of_year := week_no % 52
	if of_year == METIC_WEEK:
		for s: Settlement in game.settlements:
			if s.gone or s.type < 3:
				continue
			var coins := floorf(metics(s) * METIC_TAX)
			if coins > 0.0:
				s.goods[Goods.MONEY] = s.goods.get(Goods.MONEY, 0.0) + coins
				Purse.note("foreigners' poll tax", coins)
	var house := game.household
	if house == null or game.family == null:
		return
	var due: Dictionary = house.duty
	if due.has("kind") and week_no >= int(due.by):
		answer(game, "perform" if due.kind != "levy" else "pay")
		return
	if due.has("kind"):
		return
	var home := game.family.home
	if of_year == DUTY_WEEK and house.treasury >= RICH:
		ask(game, "warship" if home.harbour else "chorus", week_no)
	elif week_no - int(house.levied) >= 52 and needs_levy(game) and house.treasury >= 100.0:
		house.levied = week_no
		ask(game, "levy", week_no)

## Whether your city is at war and short of coin.
static func needs_levy(game: TerrainGame) -> bool:
	var index := game.settlements.find(game.family.home)
	var fighting := game.war.armies.any(func(a: Dictionary) -> bool:
		return (int(a.home) == index and a.lord == War.CITY and a.phase != "hold") or game.war.threatened(index))
	if not fighting:
		return false
	var bills := 0.0
	for row: Array in Bills.weekly(game, game.family.home):
		bills += row[1]
	return game.family.home.goods.get(Goods.MONEY, 0.0) < bills * LEVY_WEEKS_LEFT

## Lays a duty or levy on you and puts it before you.
static func ask(game: TerrainGame, kind: String, week_no: int) -> void:
	game.household.duty = {"kind": kind, "by": week_no + ANSWER_WEEKS}
	var home := game.family.home.title
	game.household.note("%s %s. Answer within %d weeks." % [home,
		"raises a war levy on your house" if kind == "levy" else "asks your house to take on " + DUTIES[kind][0], ANSWER_WEEKS], false, "politics")
	open(game)

## The window for what is being asked of you, or null if nothing is.
static func open(game: TerrainGame) -> EventWindow:
	var due: Dictionary = game.household.duty
	if not due.has("kind"):
		return null
	var home := game.family.home.title
	var levy: bool = due.kind == "levy"
	var w := EventWindow.new("A war levy" if levy else "A public duty", "council")
	w.kind = "duty"
	if levy:
		var coins := ceili(game.household.treasury * LEVY_SHARE)
		w.text("%s is at war and its chest is low. The assembly levies the property of those who can pay. Your share is %d drachmae." % [home, coins])
		w.choice("Pay it (%d dr.)" % coins, func() -> void: answer(game, "pay"))
		w.choice("Plead poverty (the city thinks less of you)", func() -> void: answer(game, "plead"))
	else:
		var duty: Array = DUTIES[due.kind]
		var coins := cost(game, due.kind)
		w.text("%s asks your house to take on %s. %s If you do not answer, you perform it." % [home, duty[0], duty[1]])
		w.choice("Perform it (%d dr.)" % coins, func() -> void: answer(game, "perform"))
		w.choice("Perform it splendidly (%d dr., more standing)" % ceili(coins * LAVISH), func() -> void: answer(game, "lavish"),
			"" if game.household.treasury >= coins * LAVISH else "You have not the coin.")
		w.choice("Say a richer house should bear it (even chance)", func() -> void: answer(game, "challenge"))
		w.choice("Refuse (a disgrace)", func() -> void: answer(game, "refuse"))
	game.hud.popup(w)
	return w

## Your answer: "perform", "lavish", "challenge" or "refuse"; "pay" or "plead"
## for a levy. Returns what came of it.
static func answer(game: TerrainGame, how: String, luck := -1.0) -> String:
	var house := game.household
	var due: Dictionary = house.duty
	if not due.has("kind"):
		return ""
	var home := game.family.home
	var kind: String = due.kind
	house.duty = {}
	var text := ""
	var standing := 0.0
	var paid := 0
	match how:
		"pay":
			paid = mini(ceili(house.treasury * LEVY_SHARE), int(house.treasury))
			standing = 4.0
			text = "Your house pays the war levy of %d drachmae." % paid
		"plead":
			standing = -8.0
			text = "You plead poverty, and %s remembers it." % home.title
		"perform", "lavish":
			paid = mini(ceili(cost(game, kind) * (LAVISH if how == "lavish" else 1.0)), int(house.treasury))
			standing = 14.0 if how == "lavish" else 7.0
			text = "Your house takes on %s%s, at %d drachmae." % [DUTIES[kind][0], " and does it splendidly" if how == "lavish" else "", paid]
		"challenge":
			if (luck if luck >= 0.0 else randf()) < 0.5:
				text = "A richer house is made to take on %s in your place." % DUTIES[kind][0]
			else:
				house.duty = {"kind": kind, "by": int(due.by)}
				answer(game, "perform")
				house.favour = clampf(house.favour - 4.0, 0.0, 100.0)
				text = "Your challenge fails. You bear the duty and look grasping for having tried."
		"refuse":
			standing = -15.0
			text = "You refuse %s. It is spoken of as a disgrace." % DUTIES[kind][0]
	if paid > 0:
		house._spend(-paid, "war levy" if kind == "levy" else "public duty")
		home.goods[Goods.MONEY] = home.goods.get(Goods.MONEY, 0.0) + paid
	house.favour = clampf(house.favour + standing, 0.0, 100.0)
	house.note(text, false, "politics")
	return text
