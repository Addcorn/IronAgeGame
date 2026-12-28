class_name AdvisorPanel
extends PanelContainer
# A window on what the advisor suggests for the player's city (I). In the
# finished game it would guide computer-run cities out of sight; this is for
# seeing what it says and testing it.

var _game: TerrainGame
var _title := Label.new()
var _list := VBoxContainer.new()
var _status := Label.new()
var _claude := Button.new()
var _llm := LlmAdvisor.new()
var _asked := {}           # the report the next reply answers
var _asked_city: Settlement

func setup(game: TerrainGame) -> void:
	_game = game
	add_child(_llm)
	_llm.answered.connect(func(reply: Dictionary) -> void: _take(reply, "Claude"))
	_llm.failed.connect(func(why: String) -> void: _status.text = "Claude: " + why)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var top := HBoxContainer.new()
	UiTheme.heading(_title, 22)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_button(top, "X", hide)
	column.add_child(top)
	var buttons := HBoxContainer.new()
	_button(buttons, "Built-in advice", _ask_rules)
	_claude = _button(buttons, "Ask Claude", _ask_claude)
	_button(buttons, "Copy request", _copy)
	_button(buttons, "Paste reply", _paste)
	column.add_child(buttons)
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", UiTheme.FADED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 520.0
	column.add_child(_status)
	column.add_child(HSeparator.new())
	column.add_child(_list)
	position = Vector2(10, TopBar.HEIGHT + 10.0)
	theme = UiTheme.theme()
	hide()

func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)
	return button

func toggle() -> void:
	if visible:
		hide()
	elif _game.family != null:
		_claude.disabled = not LlmAdvisor.available()
		_claude.tooltip_text = "Set ANTHROPIC_API_KEY to enable. Each question is billed to that key." \
			if _claude.disabled else "Billed to your API key."
		_status.text = ""
		refresh()
		show()

func _prepare() -> void:
	_asked_city = _game.family.home
	_asked = WorldReport.build(_game, _asked_city)

func _ask_rules() -> void:
	_prepare()
	_take(RuleAdvisor.advise(_asked.report), "the built-in advisor")

func _ask_claude() -> void:
	if _llm.busy:
		return
	_prepare()
	_status.text = "Asking Claude..."
	_llm.ask(_asked.report)

# For use with any chat window: no key needed.
func _copy() -> void:
	_prepare()
	DisplayServer.clipboard_set(LlmAdvisor.instructions() + "\n## The report\n\n" + JSON.stringify(_asked.report, "  "))
	_status.text = "Copied. Paste it into a Claude chat, copy the reply, then press Paste reply."

func _paste() -> void:
	if _asked.is_empty():
		_prepare()
	var reply := Advice.parse(DisplayServer.clipboard_get())
	if not reply.has("objectives"):
		_status.text = "The clipboard holds no advice. Copy the whole reply first."
		return
	_take(reply, "a pasted reply")

func _take(reply: Dictionary, source: String) -> void:
	var refused := _game.director.accept(_asked_city, reply, _asked, source)
	_status.text = "" if refused.is_empty() else "Not usable: " + "; ".join(refused)
	refresh()

func refresh() -> void:
	var city := _game.family.home
	_title.text = "Advisor: %s" % city.title
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	if not _game.director.advice.has(city.title):
		_say("No advice yet.")
		return
	var held: Dictionary = _game.director.advice[city.title]
	_say(held.assessment)
	_say("From %s, %s" % [held.source, held.get("date", "")], UiTheme.FADED)
	for aim: Dictionary in held.objectives:
		var row := HBoxContainer.new()
		var text := _label("%d. %s%s%s\n     %s" % [int(aim.priority), aim.type.replace("_", " ").capitalize(),
			"" if aim.target == "" else ": " + aim.target.replace("_", " "), "  (done)" if aim.done else "", aim.reason])
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		if aim.has("at"):
			_button(row, "Show", _show.bind(Vector2i(int(aim.at[0]), int(aim.at[1]))))
		_list.add_child(row)

func _say(text: String, colour := Color.TRANSPARENT) -> void:
	var label := _label(text)
	if colour != Color.TRANSPARENT:
		label.add_theme_color_override("font_color", colour)
	_list.add_child(label)

func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 450.0
	label.add_theme_font_size_override("font_size", 14)
	return label

func _show(tile: Vector2i) -> void:
	hide()
	_game.hud.world_map.visible = false
	_game._camera.zoom = Vector2.ONE * 0.12
	_game.move_camera(_game.map_to_local(tile))
