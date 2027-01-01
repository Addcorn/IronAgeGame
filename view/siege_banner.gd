class_name SiegeBanner
extends Button
## A red banner across the top of the screen while your city is besieged. Click
## it for all there is to know.

## The running game.
var _game: TerrainGame

## Remembers the game and sets the banner's look.
func setup(game: TerrainGame) -> void:
	_game = game
	focus_mode = Control.FOCUS_NONE
	visible = false
	position = Vector2(0, TopBar.HEIGHT + AlertBar.FLAG.y + 8.0)
	var red := StyleBoxFlat.new()
	red.bg_color = Color("8f221c")
	red.border_color = UiTheme.GOLD
	red.set_border_width_all(2)
	red.set_content_margin_all(8)
	for state: String in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(state, red)
	add_theme_color_override("font_color", UiTheme.PARCHMENT)
	add_theme_font_size_override("font_size", 18)
	pressed.connect(func() -> void: SiegeWindow.open(_game))

## Called every frame.
func refresh() -> void:
	var camps: Array = [] if _game.war == null or _game.family == null \
		else Siege.besiegers(_game.war, _game.family.home)
	visible = not camps.is_empty()
	if not visible:
		return
	var men := 0
	for army: Dictionary in camps:
		men += int(army.men)
	var words := "SIEGE OF %s: %s men of %s outside the walls. Click for details." % [
		_game.family.home.title.to_upper(), Settlement.commas(men), _game.war.town(camps[0].home).title]
	if words != text:
		text = words
		reset_size()
	position.x = (get_viewport_rect().size.x - size.x) / 2.0
