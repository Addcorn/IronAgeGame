class_name TermsWindow
extends RefCounted
## The windows where a besieger and a city bargain. The besieger names a price,
## the city may answer with another, and any number of clauses can be ticked.

## The besieger of your city has named his price. If the city is yours to lead
## you answer it; if not, its rulers do and you are told.
static func demanded(game: TerrainGame, army: Dictionary) -> EventWindow:
	if game.household.commands_city():
		return answer(game, army)
	var war := game.war
	var day := game.clock.day()
	var taker := war.town(army.home).title
	var giver := war.town(army.target).title
	var deal := Terms.demand(war, army, day)
	var w := EventWindow.new("Envoys of %s" % taker, "war")
	w.kind = "terms"
	w.key = str(army.id)
	if war._rng.randf() < Terms.giver_chance(war, army, deal, day):
		var done := Terms.apply(war, army, deal, day)
		w.text("The rulers of %s have accepted the terms of %s:\n- %s" % [giver, taker, "\n- ".join(done)])
	else:
		var lines := PackedStringArray()
		for term: Dictionary in deal:
			lines.append("- " + Terms.words(war, war.town(army.target), term))
		w.text("%s asked this of %s, and the city's rulers refused:\n%s" % [taker, giver, "\n".join(lines)])
	w.choice("Close", Callable())
	return game.hud.popup(w)

## Your answer to a besieger's demand: accept it, answer it or refuse.
static func answer(game: TerrainGame, army: Dictionary) -> EventWindow:
	var war := game.war
	var day := game.clock.day()
	var taker := war.town(army.home)
	var giver := war.town(army.target)
	var id := int(army.id)
	if not army.has("demand") or day >= army.get("demand_until", 0.0):
		army.demand = Terms.demand(war, army, day)
		army.demand_until = day + Siege.ASKS_EVERY
	var deal: Array = army.demand
	var w := EventWindow.new("Envoys of %s" % taker.title, "war")
	w.kind = "terms"
	w.key = str(id)
	var lines := PackedStringArray(["To lift the siege of %s, %s asks:" % [giver.title, taker.title]])
	for term: Dictionary in deal:
		lines.append("- " + Terms.words(war, giver, term))
	if not game.household.commands_city():
		lines.append("Only the city's leader or general may answer.")
	w.text("\n".join(lines))
	var only := "" if game.household.commands_city() else "Only the city's leader or general may answer."
	w.choice("Accept", func() -> void:
		var camp := war.find(id)
		if not camp.is_empty():
			Terms.apply(war, camp, deal, game.clock.day()), only)
	w.choice("Offer something else...", func() -> void: propose(game, war.find(id)), only, true)
	w.choice("Refuse", Callable())
	return game.hud.popup(w)

## Draws up a deal to send: as besieger, what you ask; as the city, what you offer.
static func propose(game: TerrainGame, army: Dictionary) -> EventWindow:
	if army.is_empty():
		return null
	var war := game.war
	var day := game.clock.day()
	var taker := war.town(army.home)
	var giver := war.town(army.target)
	var asking := not (game.family != null and giver == game.family.home)  # you are the besieger
	var id := int(army.id)
	var w := EventWindow.new("Terms at %s" % giver.title, "war")
	w.kind = "terms_draft"
	w.key = str(id)
	w.text(("Tick everything you will have from %s in return for lifting the siege." % giver.title) if asking
		else "Tick what %s will give %s to go away. A truce comes with any agreement." % [giver.title, taker.title])
	var list := VBoxContainer.new()
	var boxes := {}   # clause -> tick box
	var choices := {} # clause -> its drop-down
	var offices := {} # clause -> the drop-down of posts, for a ban
	var likely := Label.new()
	var deal := func() -> Array:
		var found: Array = []
		for clause: String in boxes:
			if boxes[clause].button_pressed:
				var pick: Variant = null
				if choices.has(clause):
					var box: OptionButton = choices[clause]
					pick = box.get_item_metadata(box.selected)
				var term := {"k": clause, "pick": pick}
				if offices.has(clause):
					var box: OptionButton = offices[clause]
					term.post = box.get_item_metadata(box.selected)
				found.append(term)
		return found
	var show_chance := func() -> void:
		var chosen: Array = deal.call()
		var chance := Terms.giver_chance(war, army, chosen, day) if asking else Terms.taker_chance(war, army, chosen, day)
		likely.text = "Nothing is ticked yet." if chosen.is_empty() \
			else "%s: chance they agree %d%%" % [Scenario.made_up("Their answer"), roundi(chance * 100.0)]
	for clause: String in Terms.CLAUSES:
		if Terms.problem(war, taker, giver, clause) != "":
			continue
		var row := HBoxContainer.new()
		var box := CheckBox.new()
		var picks := Terms.picks(war, giver, clause)
		box.text = Terms.words(war, giver, {"k": clause, "pick": null}) if picks.is_empty() else Terms.CLAUSES[clause][0]
		box.focus_mode = Control.FOCUS_NONE
		box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long terms take two lines
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boxes[clause] = box
		row.add_child(box)
		if not picks.is_empty():
			var options := OptionButton.new()
			_fill(options, picks)
			choices[clause] = options
			row.add_child(options)
		if clause == "bar":
			var posts := OptionButton.new()
			_fill(posts, Terms.posts(giver))
			offices[clause] = posts
			row.add_child(posts)
		list.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	w.add(scroll)
	for clause: String in boxes:
		boxes[clause].toggled.connect(func(on: bool) -> void:
			if on:
				for other: String in boxes:
					if Terms.clash(clause, other):
						boxes[other].set_pressed_no_signal(false)
			show_chance.call())
	w.add(likely)
	show_chance.call()
	var wait := "" if day >= army.get("terms_after", 0.0) else "They will not hear more for a few days."
	w.choice("Send the envoys", func() -> void: _send(game, id, deal.call(), asking), wait)
	w.choice("Close", Callable())
	return game.hud.popup(w)

## Fills a drop-down from [[words, value]].
static func _fill(box: OptionButton, picks: Array) -> void:
	box.focus_mode = Control.FOCUS_NONE
	box.fit_to_longest_item = false
	box.custom_minimum_size.x = 260
	box.clip_text = true
	for pick: Array in picks:
		box.add_item(pick[0])
		box.set_item_metadata(box.item_count - 1, pick[1])

## Puts a deal to the other side and reports the answer.
static func _send(game: TerrainGame, id: int, deal: Array, asking: bool) -> void:
	var war := game.war
	var day := game.clock.day()
	var army := war.find(id)
	if army.is_empty() or army.phase != "siege" or deal.is_empty():
		return
	var giver := war.town(army.target)
	var chance := Terms.giver_chance(war, army, deal, day) if asking else Terms.taker_chance(war, army, deal, day)
	if war._rng.randf() < chance:
		Terms.apply(war, army, deal, day)
		return
	army.terms_after = day + Terms.ASK_AGAIN
	var other := giver.title if asking else war.town(army.home).title
	var w := EventWindow.new("%s refuses" % other, "war")
	w.kind = "terms_refused"
	var offered := Terms.counter(war, army, day) if asking else []
	if offered.is_empty():
		w.text("%s will not agree to that. The siege goes on." % other)
	else:
		var lines := PackedStringArray(["%s will not agree to that, but offers this instead:" % other])
		for term: Dictionary in offered:
			lines.append("- " + Terms.words(war, giver, term))
		w.text("\n".join(lines))
		w.choice("Accept their offer", func() -> void:
			var camp := war.find(id)
			if not camp.is_empty():
				Terms.apply(war, camp, offered, game.clock.day()))
	w.choice("Close", Callable())
	game.hud.popup(w)
