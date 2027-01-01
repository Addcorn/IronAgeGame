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

## Draws up a deal to send: as besieger, what you ask; as the city, what you
## offer. Terms are added to a list, each with its price.
static func propose(game: TerrainGame, army: Dictionary) -> EventWindow:
	if army.is_empty():
		return null
	var war := game.war
	var day := game.clock.day()
	var taker := war.town(army.home)
	var giver := war.town(army.target)
	var asking := not (game.family != null and giver == game.family.home)  # you are the besieger
	var id := int(army.id)
	var w := EventWindow.new("Terms at %s" % giver.title)
	w.kind = "terms_draft"
	w.key = str(id)
	w.text(("Add everything you will have from %s in return for lifting the siege." % giver.title) if asking
		else "Add what %s will give %s to go away. A truce comes with any agreement." % [giver.title, taker.title])
	var deal: Array = []
	var offer := VBoxContainer.new()   # what can be added
	var chosen := VBoxContainer.new()  # what has been
	var total := Label.new()
	var likely := Label.new()
	var adders := {}  # clause -> [button, how to read its term]
	var refresh := [Callable()]  # in an array so the rows can call it
	for clause: String in Terms.CLAUSES:
		if Terms.problem(war, taker, giver, clause) != "":
			continue
		var row := HBoxContainer.new()
		var label := Label.new()
		var picks := Terms.picks(war, giver, clause)
		label.text = Terms.words(war, giver, {"k": clause, "pick": null}) if picks.is_empty() else Terms.CLAUSES[clause][0]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var options: OptionButton = null
		var posts: OptionButton = null
		if not picks.is_empty():
			options = OptionButton.new()
			_fill(options, picks)
			row.add_child(options)
		if clause == "bar":
			posts = OptionButton.new()
			_fill(posts, Terms.posts(giver))
			row.add_child(posts)
		var price := Label.new()
		price.text = "cost %d" % Terms.price({"k": clause})
		price.custom_minimum_size.x = 60.0
		row.add_child(price)
		var add := Button.new()
		add.text = "Add"
		add.focus_mode = Control.FOCUS_NONE
		row.add_child(add)
		offer.add_child(row)
		var read := func() -> Dictionary:
			var term := {"k": clause, "pick": null}
			if options != null:
				term.pick = options.get_item_metadata(options.selected)
			if posts != null:
				term.post = posts.get_item_metadata(posts.selected)
			return term
		adders[clause] = [add, read]
		add.pressed.connect(func() -> void:
			var term: Dictionary = read.call()
			if Terms.add_problem(war, giver, deal, term) == "":
				deal.append(term)
				refresh[0].call())
		for box: OptionButton in [options, posts]:
			if box != null:
				box.item_selected.connect(func(_i: int) -> void: refresh[0].call())
	var send: Array = [null]  # the button, once made
	refresh[0] = func() -> void:
		for clause: String in adders:
			var term: Dictionary = adders[clause][1].call()
			var why := Terms.add_problem(war, giver, deal, term)
			var button: Button = adders[clause][0]
			button.disabled = why != ""
			button.text = "Add"
			button.icon = null
			button.tooltip_text = why if why != "" else "Put this on the list. The more it costs, the likelier a refusal."
			if asking:
				Shame.mark(game, button, _deeds(game, giver, [term]))
		if send[0] != null:
			send[0].text = "Send the envoys"
			send[0].icon = null
			send[0].tooltip_text = send[0].get_meta("why", "")
			if asking:
				Shame.mark(game, send[0], _deeds(game, giver, deal))
		for old in chosen.get_children():
			chosen.remove_child(old)
			old.queue_free()
		for term: Dictionary in deal:
			var row := HBoxContainer.new()
			var label := Label.new()
			label.text = Terms.words(war, giver, term)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			var price := Label.new()
			price.text = "cost %d" % Terms.price(term)
			price.custom_minimum_size.x = 60.0
			row.add_child(price)
			var take := Button.new()
			take.text = "Remove"
			take.focus_mode = Control.FOCUS_NONE
			take.pressed.connect(func() -> void:
				deal.erase(term)
				refresh[0].call())
			row.add_child(take)
			chosen.add_child(row)
		total.text = "%s: %d" % [Scenario.made_up("Total cost"), roundi(Terms.weight(deal))]
		var chance := Terms.giver_chance(war, army, deal, day) if asking else Terms.taker_chance(war, army, deal, day)
		likely.text = "Nothing is on the list yet." if deal.is_empty() \
			else "Chance they agree: %d%%" % roundi(chance * 100.0)
	for part: Array in [[offer, 220.0], [null, 0.0], [chosen, 120.0]]:
		if part[0] == null:
			w.add(total)
			continue
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(680, part[1])
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		part[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(part[0])
		w.add(scroll)
	w.add(likely)
	var wait := "" if day >= army.get("terms_after", 0.0) else "They will not hear more for a few days."
	send[0] = w.choice("Send the envoys", func() -> void:
		var deeds: Array = _deeds(game, giver, deal) if asking else []
		if Shame.loss(game, deeds) <= 0.005:
			_send(game, id, deal.duplicate(true), asking)
			w.close()
			return
		game.hud.confirm("Send these terms", "If they agree, these will be remembered.%s" % Shame.warning(game, deeds),
			"war", "Send them", func() -> void:
				_send(game, id, deal.duplicate(true), asking)
				w.close()), wait, true)
	send[0].set_meta("why", wait)
	refresh[0].call()
	w.choice("Close", Callable())
	return game.hud.popup(w)

## The dishonourable deeds among the terms you would force on a city.
static func _deeds(game: TerrainGame, giver: Settlement, deal: Array) -> Array:
	var found: Array = []
	var them := game.repute.key(giver)
	for term: Dictionary in deal:
		match term.k:
			"rulers": found.append(["usurp", them])
			"bar": found.append(["proscribe", "n" + str(term.pick.name if term.pick is Dictionary else term.pick)])
			"enslave": found.append(["enslave", them])
			"destroy": found.append(["raze", them])
			"defect_vassal", "defect_free":
				if str(term.pick) == "theirs":
					found.append(["usurp", them])
	return found

## Fills a drop-down from [[words, value]].
static func _fill(box: OptionButton, picks: Array) -> void:
	box.focus_mode = Control.FOCUS_NONE
	box.fit_to_longest_item = false
	box.custom_minimum_size.x = 210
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
		var deeds: Array = _deeds(game, giver, offered) if asking else []
		var accept := func() -> void:
			var camp := war.find(id)
			if not camp.is_empty():
				Terms.apply(war, camp, offered, game.clock.day())
		if Shame.loss(game, deeds) <= 0.005:
			w.choice("Accept their offer", accept)
		else:
			Shame.mark(game, w.choice("Accept their offer...", func() -> void:
				game.hud.confirm("Accept their offer", "Take what they offer?%s" % Shame.warning(game, deeds), "war",
					"Accept", func() -> void:
						accept.call()
						w.close()), "", true), deeds)
	w.choice("Close", Callable())
	game.hud.popup(w)
