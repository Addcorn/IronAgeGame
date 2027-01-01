class_name BattleReports
extends RefCounted
## The pop-up that says how a battle, raid or siege went, and the wording it
## shares with an army's own window. Reports are made by Battles.

## Lines of an army's story kept on screen.
const STORY := 12
## Window headings for the kinds of report, used when one has no title.
const HEADINGS := {"sea": "Battle at sea", "battle": "Battle", "sack": "A town is taken", "siege": "Siege", "raid": "Raid", "field": "Battle in the field"}

## A day number written as the calendar shows it.
static func date_of(day: float) -> String:
	var week := int(day / 7.0)
	return "%s, %s, week %d" % [Scenario.year_words(week / 52 + 1), GameClock.SEASONS[week % 52 / 13], week % 52 % 13 + 1]

## "12 Hoplites, 3 Levies", or "none".
static func list_of(amounts: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind: String in amounts:
		if int(amounts[kind]) > 0:
			parts.append("%s %s" % [Settlement.commas(int(amounts[kind])), kind])
	return "none" if parts.is_empty() else ", ".join(parts)

## What was carried off, in words.
static func loot_of(coin: float, food: float, goods: Dictionary) -> String:
	var parts := PackedStringArray()
	if coin >= 1.0:
		parts.append("%s drachmae" % Settlement.commas(int(coin)))
	if food >= 0.05:
		parts.append("%.1f tonnes of food" % food)
	var rest := list_of(goods)
	if rest != "none":
		parts.append(rest)
	return "nothing" if parts.is_empty() else ", ".join(parts)

## The whole report as text.
static func text_of(found: Dictionary) -> String:
	var lines := PackedStringArray([date_of(found.day)])
	for line: String in found.lines:
		lines.append(line)
	for one: Dictionary in found.sides:
		lines.append("")
		var sea: bool = found.kind == "sea"
		lines.append("%s: %s %s, %s %s." % [one.name, Settlement.commas(int(one.men)), "ships" if sea else "men",
			Settlement.commas(int(one.lost)), "sunk" if sea else "dead"])
		if int(one.lost) > 0 and not sea:
			lines.append("Fallen: %s." % list_of(one.types))
	lines.append("")
	lines.append("Named dead: %s" % ("none." if found.names.is_empty() else " ".join(PackedStringArray(found.names))))
	var loot: Dictionary = found.loot
	lines.append("Taken: %s." % loot_of(loot.coin, loot.food, loot.goods))
	return "\n".join(lines)

## Whether the player should be told about this one straight away.
static func wanted(game: TerrainGame, found: Dictionary) -> bool:
	return found.mine or found.ids.any(func(id: Variant) -> bool:
		return int(id) >= 0 and int(id) == game.hud.selected)  # sea fights have no army

## Opens the window for a report. One is kept open for each army.
static func open(game: TerrainGame, found: Dictionary) -> EventWindow:
	var title: String = found.title if found.title != "" else HEADINGS[found.kind]
	var w := EventWindow.new(title, found.kind)
	w.kind = "report %d" % int(found.ids[0])
	w.key = "%s %s" % [found.day, found.kind]
	w.text(text_of(found))
	var id := int(found.ids[0])
	if not game.war.find(id).is_empty():
		w.choice("Show me the army", func() -> void: game.hud.army_list.go_to(id))
	w.choice("Close", Callable())
	return game.hud.popup(w)

## What an army is made of, what it carries and what it has done.
static func army_lines(army: Dictionary, home: Settlement = null, units := true) -> PackedStringArray:
	var lines := PackedStringArray()
	if units and not army.get("kinds", {}).is_empty():
		lines.append("Made up of: %s" % list_of(army.kinds))
		if home != null:  # each part's tier, from 1 (levy) to 5 (elite)
			lines.append("%s: %s" % [Scenario.made_up("Quality"), ", ".join(PackedStringArray(army.kinds.keys().map(
				func(kind: String) -> String: return "%s %d" % [kind.to_lower(), Tiers.of(home, kind)])))])
			if Tiers.unbeaten(home):
				lines.append("Spartans who have never been beaten: they fight %d%% better." % roundi((Tiers.UNBEATEN - 1.0) * 100.0))
	if home != null and Battles.holds_ranks(home):
		lines.append("Ordered to pursue a beaten enemy." if army.get("pursue", false)
			else "They keep their ranks after a victory and do not pursue.")
	lines.append("Carrying: %s" % loot_of(army.get("loot", 0), army.get("food", 0.0), army.get("spoils", {})))
	var history: Array = army.get("history", [])
	if not history.is_empty():
		lines.append("")
		lines.append("What has happened:")
		for i in range(history.size() - 1, maxi(history.size() - STORY, 0) - 1, -1):
			lines.append("%s - %s" % [date_of(history[i].day), history[i].text])
	return lines
