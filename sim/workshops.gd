class_name Workshops
extends RefCounted
## Towns look after their own buildings. A workshop that stands idle for a year
## closes, one is set up where something is dear and the materials are to hand,
## and a kind that is always busy is improved with new tools. Building anything
## uses timber and stone from the town's stores.

## Adds what a building is made of to the question: {resource: units missing}.
static func missing(s: Settlement, what: String) -> Dictionary:
	var out := {}
	var cartloads := s.construction_materials
	for good: String in Config.MATERIALS.get(what, {}):
		var short: float = Config.MATERIALS[what][good] - floorf(s.goods.get(good, 0.0))
		var carted := mini(maxi(ceili(short), 0), cartloads)  # loose supplies already in town
		cartloads -= carted
		if short - carted > 0.0:
			out[good] = short - carted
	return out

## Drachmae it would take to buy in the materials a town lacks for a building.
static func shortfall_cost(s: Settlement, what: String) -> int:
	var total := 0.0
	var short := missing(s, what)
	for good: String in short:
		total += short[good] * Market.price(s, good)
	return ceili(total)

## Takes a building's materials from the town: stores first, then loose supplies.
static func use_materials(s: Settlement, what: String) -> void:
	for good: String in Config.MATERIALS.get(what, {}):
		var amount: float = Config.MATERIALS[what][good]
		var taken := minf(amount, floorf(s.goods.get(good, 0.0)))
		if taken > 0.0:
			s.goods[good] -= taken
		s.construction_materials = maxi(s.construction_materials - ceili(amount - taken), 0)

## Adds a finished building. "what" is an industry's name, "Warehouse",
## "Granary" or "Market".
static func put_up(s: Settlement, what: String) -> void:
	match what:
		"Warehouse": s.warehouses += 1
		"Granary": s.granaries += 1
		"Market": s.market_hall = true
		_: s.buildings[what] = s.buildings.get(what, 0) + 1
	use_materials(s, what if what in Config.MATERIALS else "Workshop")

## Whether an industry could stand here at all.
static func suits(s: Settlement, industry: Dictionary) -> bool:
	if s.type < industry.min_type or s.type > industry.max_type:
		return false
	var needs: String = industry.get("needs", "")
	if needs == "coast":
		return s.coastal
	if needs == "fields":
		return s.sources.has(industry.makes) or s.fertility >= 0.9
	return true

## The workshop a town would most like to set up now, or "".
static func wanted(s: Settlement) -> String:
	var best := ""
	var most := 1.5  # worth it only for something short, or well above its usual price
	var staff := Market.staffing(s)
	for industry: Dictionary in Goods.industries():
		if not suits(s, industry) or staff[industry.labour] < 0.9:
			continue
		var good: String = industry.makes
		var worth: float = Market.price(s, good) / Goods.info(good).value
		if s.lacking.has(good):
			worth = maxf(worth, 1.5 + s.lacking[good])
		if worth <= most:
			continue
		var stocked: bool = industry.uses.keys().all(func(input: String) -> bool:
			return s.goods.get(input, 0.0) >= industry.uses[input] * industry.per_week * 2.0)
		if stocked:
			best = industry.name
			most = worth
	return best

## A town looks over its workshops. Returns a line of news, or "".
static func review(s: Settlement, rng: RandomNumberGenerator) -> String:
	var news := ""
	var idlest := ""
	for name: String in s.buildings.keys():
		var made: Array = s.industry_report.get(name, [0.0, 0.0])
		var record: Array = s.shop_record.get(name, [0, 0])
		record = [int(record[0]) + 1 if made[1] < Config.WORKSHOP_IDLE else 0,
			int(record[1]) + 1 if made[1] >= 0.9 else 0]
		s.shop_record[name] = record
		var industry := Goods.industry(name)
		if record[0] >= Config.WORKSHOP_CLOSE_AFTER and idlest == "" \
				and (s.type < Config.TOWN_TYPE or s.buildings[name] > 1):  # towns keep one
			idlest = name
		elif record[1] >= Config.WORKSHOP_BETTER_AFTER and s.improved.get(name, 0) < Config.WORKSHOP_LEVELS:
			var tools: float = s.buildings[name] * 2.0
			if industry.makes != "Tools" and s.goods.get("Tools", 0.0) >= tools:
				s.goods["Tools"] -= tools
				s.improved[name] = s.improved.get(name, 0) + 1
				s.shop_record[name] = [0, 0]
				news = "%s has better %s workshops." % [s.title, name.to_lower()]
	if idlest != "":
		s.buildings[idlest] -= 1
		s.shop_record[idlest] = [0, 0]
		if s.buildings[idlest] <= 0:
			s.buildings.erase(idlest)
			s.shop_record.erase(idlest)
			s.improved.erase(idlest)
		return "A %s closes in %s for want of work." % [idlest.to_lower(), s.title]
	var new_one := wanted(s)
	if new_one != "" and missing(s, "Workshop").is_empty() and rng.randf() < 0.5:
		put_up(s, new_one)
		return "A new %s is set up in %s." % [new_one.to_lower(), s.title]
	return news

## Luxuries are used up by the well-off, and replaced from fine goods in store.
static func luxuries(s: Settlement) -> void:
	var rich := s.class_total(Pop.SocialClass.HIGH)
	if rich <= 0:
		return
	for good: String in ["Purple cloth", "Jewellery", "Statues"]:
		var spare := floorf(Market.surplus(s, good))
		if spare >= 1.0:
			s.goods[good] -= spare
			s.luxury_goods += int(spare) * 5
	var used := mini(ceili(rich / 500.0), s.luxury_goods)
	if used > 0:
		s.luxury_goods -= used
		for p in s.pops:
			if p.social_class == Pop.SocialClass.HIGH:
				p.satisfaction = minf(p.satisfaction + 1.0, 100.0)

## A share of the towns look over their workshops each week. Returns
## [town, news] for each change.
static func week(list: Array[Settlement], week_number: int, rng: RandomNumberGenerator) -> Array:
	var changes := []
	for n in range(week_number % Config.WORKSHOP_REVIEW, list.size(), Config.WORKSHOP_REVIEW):
		var s := list[n]
		if s.gone or s.type < 1:
			continue
		luxuries(s)
		var news := review(s, rng)
		if news != "":
			changes.append([s, news])
	return changes
