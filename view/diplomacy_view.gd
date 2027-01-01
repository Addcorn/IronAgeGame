class_name DiplomacyView
extends RefCounted
## The Diplomacy screen: where your city stands at a glance, then wars, friends
## and leagues. Long lists show only those worth your attention; the rest are
## behind a button, in columns, with a box to search them.

const CARD := 590.0   ## width of a column, in pixels
const FEW := 6        ## names shown before a list is folded away

## Which long lists are open, by name.
static var _open := {}

## Fills the screen.
static func fill(screen: Screens, game: TerrainGame, city: Settlement) -> void:
	var centre := city.overlord if city.overlord != null else city
	var leagues := game.leagues
	var enemies := leagues.enemies(leagues.nation(city))
	var vassals: Array = game.diplomacy.vassals_of(centre)
	var allies: Array = Alliances.of(game, centre)

	var top := _card(screen, "Where %s stands" % centre.title, CARD * 3 + 28)
	var lines := PackedStringArray()
	if centre != city:
		lines.append("%s lies in the zone of %s." % [city.title, centre.title])
	lines.append("%s is a vassal of %s: loyalty %d%% (%s)." % [centre.title, centre.suzerain.title,
		roundi(centre.loyalty), Diplomacy.mood(centre.loyalty)] if centre.suzerain != null
		else "%s answers to no one." % centre.title)
	lines.append("At war with %d.  Vassals: %d.  Allies: %d.  Leagues and pacts: %d." % [enemies.size(),
		vassals.size(), allies.size(), leagues.entries_of(leagues.nation(city)).size()])
	_words(top, "\n".join(lines), CARD * 3)

	var war := _card(screen, "At war with", CARD)
	_folded(screen, game, war, "enemies", _nearest(enemies, centre), "No one. The peace holds.",
		func(s: Settlement) -> String: return "%s  (%d fighting men)" % [s.title, game.war.available(s)])
	vassals.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.loyalty < b.loyalty)
	var sworn := _card(screen, "Vassals, least loyal first", CARD)
	_folded(screen, game, sworn, "vassals", vassals, "None.",
		func(s: Settlement) -> String: return "%s  %d%% (%s)" % [s.title, roundi(s.loyalty), Diplomacy.mood(s.loyalty)])
	var friends := _card(screen, "Allies", CARD)
	_folded(screen, game, friends, "allies", _nearest(allies, centre), "None.",
		func(s: Settlement) -> String: return s.title)

	var nation := leagues.nation(city)
	for entry: Dictionary in leagues.entries_of(nation):
		var head := leagues.town(entry.leader)
		var card := _card(screen, entry.name, CARD)
		var about := PackedStringArray(["%s led by %s, %d members." % [Leagues.KINDS[entry.kind][0], head.title,
			leagues.members(entry).size()]])
		if entry.kind == "league":
			about.append("Treasury: %s drachmae at %s%s." % [Settlement.commas(int(entry.coin)),
				leagues.treasury_site(entry), Scenario.MADE_UP if Scenario.debug and entry.get("guessed", false) else ""])
		_words(card, "\n".join(about), CARD - 40)
		card.add_child(DetailPage.link("Head: " + head.title, head, screen.subject_pressed.emit, game.hud.quick_view))
		var rules := screen._button("Rules of the %s..." % Leagues.KINDS[entry.kind][0].to_lower(), true,
			func() -> void: LeagueWindow.open(game, entry))
		card.add_child(rules)
		_words(card, "Members nearest you:", CARD - 40)
		var others := leagues.members(entry).filter(func(s: Settlement) -> bool: return s != nation and s != head)
		_folded(screen, game, card, "league %s" % entry.id, _nearest(others, centre), "No others.",
			func(s: Settlement) -> String: return s.title)
	if leagues.entries_of(nation).is_empty():
		LeagueWindow.section(screen, game, city)

	var tribute := _card(screen, "Latest tribute", CARD)
	if city.tribute_log.is_empty():
		_words(tribute, "None yet.", CARD - 40)
	for d: Dictionary in city.tribute_log.slice(0, FEW):
		var link := DetailPage.link(d.text, d["with"], screen.subject_pressed.emit, game.hud.quick_view)
		link.clip_text = true
		link.custom_minimum_size.x = CARD - 40
		link.tooltip_text = d.text
		tribute.add_child(link)

## Towns, the nearest to "from" first.
static func _nearest(towns: Array, from: Settlement) -> Array:
	var out := towns.duplicate()
	out.sort_custom(func(a: Settlement, b: Settlement) -> bool:
		return a.pos.distance_squared_to(from.pos) < b.pos.distance_squared_to(from.pos))
	return out

## The first few of a list as links, and a button for the rest.
static func _folded(screen: Screens, game: TerrainGame, card: VBoxContainer, key: String, towns: Array,
		none: String, words: Callable) -> void:
	if towns.is_empty():
		_words(card, none, CARD - 40)
		return
	for s: Settlement in towns.slice(0, FEW):
		card.add_child(DetailPage.link(words.call(s), s, screen.subject_pressed.emit, game.hud.quick_view))
	if towns.size() <= FEW:
		return
	var showing: bool = _open.get(key, false)
	var more := Button.new()
	more.text = "Hide the full list" if showing else "Show all %d" % towns.size()
	more.focus_mode = Control.FOCUS_NONE
	more.pressed.connect(func() -> void:
		_open[key] = not showing
		screen.refresh.call_deferred())
	card.add_child(more)
	if not showing:
		return
	var search := LineEdit.new()
	search.placeholder_text = "Search by name..."
	card.add_child(search)
	var grid := GridContainer.new()
	grid.columns = 3
	var rest := towns.duplicate()
	rest.sort_custom(func(a: Settlement, b: Settlement) -> bool: return a.title < b.title)
	for s: Settlement in rest:
		var link := DetailPage.link(s.title, s, screen.subject_pressed.emit, game.hud.quick_view)
		link.clip_text = true
		link.custom_minimum_size.x = (CARD - 60) / 3.0
		grid.add_child(link)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(CARD - 30, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(grid)
	card.add_child(scroll)
	search.text_changed.connect(func(typed: String) -> void:
		for i in rest.size():
			grid.get_child(i).visible = typed == "" or rest[i].title.containsn(typed))

## A panel with a heading, added to the screen.
static func _card(screen: Screens, heading: String, wide: float) -> VBoxContainer:
	var box := screen._section(heading, [])
	(box.get_parent() as Control).custom_minimum_size.x = wide
	return box

## A wrapped paragraph.
static func _words(card: VBoxContainer, words: String, wide: float) -> void:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = wide
	card.add_child(label)
