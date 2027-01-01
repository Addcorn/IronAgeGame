class_name DistrictMap
extends Control
## A town drawn as its districts, each showing the bodies that live there and
## coloured by who is their patron. A plan, not to scale.

## district -> [name, place and size on the plan]
const DISTRICTS := {
	"acropolis": ["High town", Rect2(330, 0, 240, 110)],
	"great_houses": ["Great houses", Rect2(0, 20, 300, 150)],
	"sanctuary": ["Sanctuaries", Rect2(600, 20, 300, 150)],
	"agora": ["Agora", Rect2(310, 125, 280, 165)],
	"craft": ["Craft quarter", Rect2(0, 190, 230, 150)],
	"fields": ["Fields", Rect2(670, 190, 230, 150)],
	"harbour": ["Harbour and lower town", Rect2(240, 310, 420, 110)],
}
const YOURS := Color("6b5a1e")   ## where your house is patron
const RIVAL := Color("5a2a22")   ## where a rival is
const OPEN := Color("35291e")    ## where nobody is

## A district was pressed.
signal picked(district: String)

## Draws the plan of a town. Ties are shown only for your own city.
func setup(game: TerrainGame, city: Settlement, chosen: String) -> void:
	custom_minimum_size = Vector2(900, 420)
	var home := game.family != null and city == game.family.home
	var bodies := Institutions.of(city)
	for district: String in DISTRICTS:
		var lines := PackedStringArray([DISTRICTS[district][0]])
		var colour := OPEN
		var mine := 0
		var theirs := 0
		for b: Dictionary in bodies:
			if b.district != district:
				continue
			lines.append(str(b.name).trim_prefix("The "))
			if not home:
				continue
			var who := game.institutions.patron(b.id)
			if who == game.household.player_index():
				mine += 1
			elif who >= 0:
				theirs += 1
		if mine > 0 and mine >= theirs:
			colour = YOURS
		elif theirs > 0:
			colour = RIVAL
		var button := Button.new()
		button.text = "\n".join(lines)
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.tooltip_text = "Click for the bodies based in this district."
		button.position = DISTRICTS[district][1].position
		button.size = DISTRICTS[district][1].size
		var back := UiTheme.box(colour, UiTheme.PARCHMENT if district == chosen else UiTheme.BRONZE,
			3 if district == chosen else 1, 6.0, 6)
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, back)
		button.pressed.connect(func() -> void: picked.emit(district))
		add_child(button)
