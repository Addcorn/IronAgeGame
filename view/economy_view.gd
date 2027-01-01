class_name EconomyView
extends RefCounted
## The Finances screen, set out like the economy screen of a grand strategy
## game: the balance along the top, income and spending side by side with a bar
## for each, the things you can change, your city's own books and the history.

const CARD := 590.0                       ## width of a column, in pixels
const GOOD := Color("7fc06a")             ## money coming in
const BAD := Color("e0735f")              ## money going out

## Fills the screen.
static func fill(screen: Screens, game: TerrainGame) -> void:
	var house := game.household
	var comes := {}  # group -> [amount, what is in it]
	var goes := {}
	for line: Array in house.income():
		var side := comes if line[1] >= 0 else goes
		var entry: Array = side.get_or_add(_group(line[0]), [0, PackedStringArray()])
		entry[0] += absi(line[1])
		entry[1].append("%s: %+d" % [line[0], line[1]])
	var earned := _total(comes)
	var spent := _total(goes)
	var balance := earned - spent

	var top := _card(screen, "", CARD * 3 + 28)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 60)
	top.add_child(strip)
	_figure(strip, "In your chests", "%s dr." % Settlement.commas(int(house.treasury)), UiTheme.GOLD)
	_figure(strip, "Each week", "%+d dr." % balance, GOOD if balance >= 0 else BAD)
	_figure(strip, "Last week", "%+d dr." % house.last_change, GOOD if house.last_change >= 0 else BAD)
	_figure(strip, "In a year at this rate", "%+d dr." % (balance * 52), GOOD if balance >= 0 else BAD)
	_figure(strip, "Arms in your stores", "%d men" % house.arms, UiTheme.PARCHMENT)

	_table(_card(screen, "Income each week", CARD), comes, earned, GOOD)
	_table(_card(screen, "Spending each week", CARD), goes, spent, BAD)
	_controls(screen, game, _card(screen, "What you can change", CARD))

	var city := game.family.home
	var books := _card(screen, "The books of %s" % city.title, CARD)
	var bills := {}
	for line: Array in Bills.weekly(game, city):
		bills[line[0]] = [line[1], PackedStringArray([line[2]])]
	_words(books, "The city holds %s drachmae. Your family does not pay these." % \
		Settlement.commas(int(city.goods.get(Goods.MONEY, 0.0))))
	_table(books, bills, _total(bills), BAD)

	var past := _card(screen, "Your drachmae over time", CARD)
	var graph := Graph.of(Records.series(game, "treasury"))
	graph.custom_minimum_size = Vector2(CARD - 20, 190)
	past.add_child(graph)

	var ledger := _card(screen, "Spent or got back by choice", CARD)
	if house.ledger.is_empty():
		_words(ledger, "Nothing yet.")
	# The same purchase week after week is one line.
	var seen := {}  # what -> [total, times, first day met (the latest)]
	for e: Dictionary in house.ledger:
		var entry: Array = seen.get_or_add(e.what, [0, 0, e.day])
		entry[0] += int(e.amount)
		entry[1] += 1
	for what: String in seen.keys().slice(0, 12):
		var entry: Array = seen[what]
		var week := int(entry[2] / 7.0)
		var when := "%s, week %d" % [Scenario.year_words(week / 52 + 1), week % 52 + 1]
		_row(ledger, "%s: %s%s" % [when, what, " (%d times)" % entry[1] if entry[1] > 1 else ""],
			"%+d" % entry[0], GOOD if entry[0] >= 0 else BAD)

## The heading a weekly line belongs under.
static func _group(label: String) -> String:
	if label.begins_with("Keeping the fleet"):
		return "Fleet"
	if label.begins_with("Keeping "):
		return "Household"
	if label.contains("stipend"):
		return "Offices"
	if label.begins_with("Trade with"):
		return "Kin by marriage"
	if label.begins_with("Pay for"):
		return "Retainers"
	return label

## The sum of a side.
static func _total(side: Dictionary) -> int:
	var total := 0
	for key: String in side:
		total += int(side[key][0])
	return total

## Rows with a bar showing each one's share, biggest first, then the total.
## Hovering over a row lists what is in it.
static func _table(card: VBoxContainer, side: Dictionary, total: int, colour: Color) -> void:
	var keys := side.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return side[a][0] > side[b][0])
	for key: String in keys:
		var row := _row(card, key, "%d" % int(side[key][0]), colour,
			float(side[key][0]) / maxf(total, 1.0))
		row.tooltip_text = "\n".join(side[key][1])
	if keys.is_empty():
		_words(card, "Nothing.")
	card.add_child(HSeparator.new())
	_row(card, "Total", "%d" % total, colour)

## The buttons that raise or lower what you earn and spend.
static func _controls(screen: Screens, game: TerrainGame, card: VBoxContainer) -> void:
	var house := game.household
	_words(card, "Retainers: %d %s (%d dr. to arm one, %.2f a week)." % [house.retinue,
		house.retinue_type.to_lower(), house.retinue_price(), house.retinue_upkeep()])
	if house.duty.has("kind"):
		_button(screen, card, "Answer the war levy..." if house.duty.kind == "levy" else "Answer the public duty...", "",
			func() -> void: Taxes.open(game))
	_button(screen, card, "Raise retainers...", "", func() -> void: Actions.retainers(game))
	_button(screen, card, "Change how they are armed...", "", func() -> void: Actions.retainer_kind(game))
	_button(screen, card, "Send 10 retainers home", "" if house.retinue_free() > 0 else "None are at home.",
		func() -> void: house.dismiss_retinue(10))
	_button(screen, card, "Lay in arms for 100 men", Armoury.stock_problem(game, 100),
		func() -> void: Armoury.stock_house(game, 100))
	_button(screen, card, "Lay in a year's grain (%d drachmae)" % Larder.lay_in_cost(game),
		Larder.lay_in_problem(game), func() -> void: Larder.lay_in(game))

## A panel with a heading, added to the screen.
static func _card(screen: Screens, heading: String, wide: float) -> VBoxContainer:
	var box := screen._section(heading if heading != "" else "Balance", [])
	(box.get_parent() as Control).custom_minimum_size.x = wide
	return box

## A large figure with its name above it.
static func _figure(strip: HBoxContainer, name: String, value: String, colour: Color) -> void:
	var column := VBoxContainer.new()
	var label := Label.new()
	label.text = name
	label.add_theme_font_size_override("font_size", 14)
	label.modulate.a = 0.75
	var big := Label.new()
	big.text = value
	big.add_theme_font_size_override("font_size", 28)
	big.add_theme_color_override("font_color", colour)
	column.add_child(label)
	column.add_child(big)
	strip.add_child(column)

## One line: a name, perhaps a bar, and an amount on the right.
static func _row(card: VBoxContainer, name: String, amount: String, colour: Color, share := -1.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var label := Label.new()
	label.text = name
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	row.add_child(label)
	if share >= 0.0:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.value = share
		bar.custom_minimum_size = Vector2(150, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
	var figure := Label.new()
	figure.text = amount
	figure.custom_minimum_size.x = 70.0
	figure.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	figure.add_theme_color_override("font_color", colour)
	row.add_child(figure)
	card.add_child(row)
	return row

## A wrapped paragraph.
static func _words(card: VBoxContainer, words: String) -> void:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = CARD - 40
	card.add_child(label)

## A button that redraws the screen after it is used.
static func _button(screen: Screens, card: VBoxContainer, words: String, why: String, run: Callable) -> void:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = why != ""
	button.tooltip_text = why
	button.pressed.connect(func() -> void:
		run.call()
		screen.refresh.call_deferred())
	card.add_child(button)
