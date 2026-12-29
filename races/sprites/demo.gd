extends Control
### Run this scene with F6. One row per race: healthy men and women, then
### injuries. Space or a click rolls new ones; hover to see a code.

## Races shown, one to a row.
const RACES := ["Human", "Goblin", "Triton", "Centaur", "Minotaur"]

## Draws the first set of figures.
func _ready() -> void:
	_roll()

## Rolls a new set on Space or a click.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
		_roll()

## Fills the grid with random figures.
func _roll() -> void:
	for c in $Grid.get_children():
		c.queue_free()
	for race: String in RACES:
		for i in $Grid.columns:
			var code := RaceSprites.random_code(race)
			match i:
				5: code = RaceSprites.with_trait(race, code, "arm_injury", RaceSprites.Arm.LOST_HAND)
				6: code = RaceSprites.with_trait(race, code, "arm_injury", RaceSprites.Arm.LOST_ARM)
				7: code = RaceSprites.with_trait(race, code, "leg_injury", RaceSprites.Leg.LOST_LEFT)
				8: code = RaceSprites.with_trait(race, code, "wounds", RaceSprites.Wound.BANDAGES)
				9: code = RaceSprites.with_trait(race, code, "arm_injury", RaceSprites.Arm.LOST_WEAPON_ARM)
			var r := TextureRect.new()
			r.texture = RaceSprites.texture(race, code)
			r.custom_minimum_size = Vector2(144, 144)
			r.stretch_mode = TextureRect.STRETCH_SCALE
			r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			r.tooltip_text = "%s %s" % [race, code]
			$Grid.add_child(r)
