class_name WarTalk
extends RefCounted
## The windows for ending wars: offering peace, hearing an enemy's offer, and
## what to do about prisoners.

## Words for each kind of terms.
const TERMS := {"even": "Peace as things stand", "they_pay": "Demand tribute", "we_pay": "Pay them to stop"}

## Offers your choice of terms to a town.
static func peace(game: TerrainGame, to: int) -> EventWindow:
	var war := game.war
	var town := war.town(to)
	var here := game.settlements.find(game.family.home)
	var w := EventWindow.new("Peace with %s" % town.title, "war")
	w.kind = "peace"
	w.key = str(to)
	var lead := Peace.score(war, here, to)
	w.text("%s. A truce lasts two years; breaking it is not forgotten." % (
		"You have the upper hand" if lead > 0.5 else "They have the upper hand" if lead < -0.5 else "Neither side is clearly ahead"))
	for terms: String in TERMS:
		var coin := "" if terms == "even" else " (%d drachmae)" % Peace.tribute(war, to if terms == "they_pay" else here)
		w.choice("%s%s: %d%% likely" % [TERMS[terms], coin, roundi(Peace.chance(war, to, terms) * 100.0)], func() -> void:
			var days := Peace.offer(war, to, terms, game.clock.day())
			game.household.note("Envoys ride to %s; an answer is due in %s." % [town.title, Words.days(ceili(days))], true, "war"))
	w.choice("Close", Callable())
	return game.hud.popup(w)

## An enemy asks for peace.
static func sued(game: TerrainGame, from: int, coin: int) -> EventWindow:
	var war := game.war
	var w := EventWindow.new("%s asks for peace" % war.town(from).title, "war")
	w.kind = "sued"
	w.key = str(from)
	w.text("Envoys from %s offer %d drachmae to your city's treasury if the fighting stops." % [war.town(from).title, coin])
	w.choice("Accept", func() -> void: Peace.accept(war, from, coin, game.clock.day()))
	w.choice("Send them away", Callable())
	return game.hud.popup(w)

## A prisoner has been taken, by them or by you.
static func captive(game: TerrainGame, held: Dictionary) -> EventWindow:
	var war := game.war
	var name: String = held.name
	var w := EventWindow.new("%s is a prisoner" % name, "war")
	w.kind = "captive"
	w.key = name
	if held.ours:
		w.text("%s holds %s and asks %d drachmae. Unransomed, they are let go after two years." % [
			war.town(held.holder).title, name, int(held.price)])
		w.choice("Pay the ransom", func() -> void: Peace.pay_ransom(war, name),
			"" if game.household.treasury >= int(held.price) else "You can't afford it.")
		w.choice("Not now", Callable())
	else:
		w.text("Your men have taken %s of %s." % [name, war.town(held.home).title])
		w.choice("Ransom them for %d drachmae" % int(held.price), func() -> void: Peace.release(war, name, true))
		w.choice("Send them home unharmed", func() -> void: Peace.release(war, name, false))
		w.choice("Keep them for now", Callable())
	return game.hud.popup(w)

## Your army has taken a town: what is to become of its people?
static func conquered(game: TerrainGame, army: Dictionary) -> void:
	var war := game.war
	var target := war.town(army.target)
	var home := war.town(army.home)
	var window := EventWindow.new("%s is taken" % target.title, "war")
	window.kind = "conquest"
	window.key = str(army.id)
	window.text(("Your men hold %s. What is to become of its people?\n\n" % target.title) \
		+ "Mercy wins goodwill. Slaves (%d%% of the free) go to %s and are sold for coin. " % [
			roundi(Conquest.ENSLAVED * 100.0), home.title] \
		+ "Driving out %d%% leaves their goods for your men. Both will be remembered." % roundi(Conquest.EXPELLED * 100.0))
	for fate: String in Conquest.FATES:
		window.choice(Conquest.FATES[fate], func() -> void: Conquest.apply(war, army, target, fate))
	game.hud.popup(window)
