extends SceneTree
## Checks the economy and save/load. Run from the project folder:
##   godot --headless --path . -s res://tests/economy_test.gd

## Number of checks that failed.
var fails := 0
## Counts and prints a failed check.
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		if fails < 20: print("FAIL: ", what)
## Units of a resource held by all these places together.
func total(list, name) -> float:
	var t := 0.0
	for s in list: t += s.goods.get(name, 0.0)
	return t
## Runs the checks.
func _init() -> void:
	Races.all()
	check(Races.problems.is_empty(), str(Races.problems))
	SaveGame.path = "user://test_save.json"  # never the player's own save
	SaveGame.folder = "user://test_saves"
	for case in [[0, 1001], [11, 8]]:
		var game := TerrainGame.new()
		Config.set_world_side(Config.STANDARD_SIDE)
		game._generate(case[0], case[1])
		var list := game.settlements
		var money0 := total(list, Goods.MONEY)
		var ms := []
		var deals := 0
		var swaps := 0
		var minted := 0
		for week in range(Config.START_WEEK + 1, Config.START_WEEK + 157):
			var t := Time.get_ticks_usec()
			game.economy.market.tick(game.economy.network, week)
			ms.append((Time.get_ticks_usec() - t) / 1000.0)
			for s in list:
				for d in s.deals:
					if d.has("counted"):  # deals stay listed until the town next shops
						continue
					d["counted"] = true
					if d.text.begins_with("Bought") and not "foreign" in d.text:
						deals += 1
						if not d.text.ends_with("drachmas") or " and " in d.text: swaps += 1
					if d.text.begins_with("Struck"): minted += int(d.text.split(" ")[1])
				for n in s.goods:
					check(s.goods[n] >= -0.001, "negative %s in %s" % [n, s.title])
		var abroad := game.economy.market.abroad_coin
		check(absf(total(list, Goods.MONEY) - money0 - minted - abroad) < 1.0,
			"coin appears or vanishes: %f %f %d %f" % [total(list, Goods.MONEY), money0, minted, abroad])
		var slowest := 0.0
		for week in range(Config.START_WEEK + 157, Config.START_WEEK + 181):
			game.economy.market.tick(game.economy.network, week, true)
			while not game.economy.market._queue.is_empty():
				var t := Time.get_ticks_usec()
				game.economy.market.step()
				slowest = maxf(slowest, (Time.get_ticks_usec() - t) / 1000.0)
		print("  slowest single frame of market work, ms ", slowest)
		var made := {}
		var built := {}
		var relayed := 0
		var demands := 0
		for s in list:
			for b in s.buildings: built[b] = built.get(b, 0) + s.buildings[b]
			for b in s.industry_report: made[b] = made.get(b, 0.0) + s.industry_report[b][0]
			relayed += s.relay.size()
			demands += s.tribute_log.size()
			for b in s.buildings:
				var i := Goods.industry(b)
				check(s.type >= 0 and i.size() > 0, "industry " + b)
		print("  buildings ", built)
		print("  made last week ", made)
		print("  relay requests ", relayed, " tribute notes ", demands)
		ms.sort()
		var short := {}
		for s in list:
			for n in Goods.traded():
				if Market.need(s, n) >= 0.5 and s.goods[n] < Market.need(s, n): short[n] = short.get(n, 0) + 1
		print(case, " deals %d swaps %d minted %d coin %d->%d | market ms med %.1f max %.1f" % [deals, swaps, minted, money0, total(list, Goods.MONEY), ms[ms.size()/2], ms[-1]])
		print("  run out (places): ", short, " of ", list.size())
		# women called up
		var city: Settlement = null
		for s in list:
			if s.type >= 3 and s.race == "Human": city = s; break
		var off := Military.muster(city, list, game.world.deposits)
		city.women_fight = true
		var on := Military.muster(city, list, game.world.deposits)
		check(off.women_fighting == 0 and on.women_fighting > 0 and on.fighting > off.fighting, "women toggle")
		check(absf(on.strength - (on.fighting - on.women_fighting * 0.8)) < 0.01, "strength")
		var sum := 0
		for u in on.units: sum += on.units[u]
		check(sum == on.fighting and on.fighting + on.young + on.old + on.unfit + on.women == on.citizens, "muster adds up")
		# save and load keep stocks and the law
		var keep: Dictionary = city.goods.duplicate()
		game.director = Director.new(game)
		check(SaveGame.save(game), "save")
		city.goods = {}; city.women_fight = false
		check(SaveGame.apply(game, SaveGame.read()), "apply")
		check(city.women_fight, "law saved")
		for n in keep: check(absf(city.goods.get(n, -9.0) - keep[n]) < 0.001, "stock saved " + n)
		var eco := []
		for week in range(Config.START_WEEK + 1, Config.START_WEEK + 27):
			var t := Time.get_ticks_usec()
			game.economy.tick(week)
			eco.append((Time.get_ticks_usec() - t) / 1000.0)
		eco.sort()
		print("  whole weekly tick ms med %.1f max %.1f" % [eco[13], eco[-1]])
		game.hud.free()
		game.renderer.mode_layer.free()
		game.free()
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
