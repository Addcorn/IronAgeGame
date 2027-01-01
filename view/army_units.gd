class_name ArmyUnits
extends VBoxContainer
## The units of an army, one row each, as shown in its window: how many of the
## men it set out with are left, their morale and the bread they carry. Hover
## over a row for what that kind of soldier is good at.

const NAME_WIDE := 150.0  ## column widths, in pixels
const BAR_WIDE := 74.0    ## a bar
## Bar colours for strength, morale and supplies.
const COLOURS := {"men": Color(0.72, 0.56, 0.26), "morale": Color(0.33, 0.62, 0.35),
	"bread": Color(0.55, 0.45, 0.75)}  ## fill of each bar

## Builds the table for "army".
func _init(war: War, army: Dictionary) -> void:
	add_theme_constant_override("separation", 3)
	var home := war.town(army.home)
	var head := _row()
	for words: Array in [["Unit", NAME_WIDE], ["Strength", BAR_WIDE], ["Morale", BAR_WIDE], ["Supplies", BAR_WIDE]]:
		_cell(head, words[0], words[1]).modulate.a = 0.7
	var morale := Units.morale(war, army)
	var bread := Supply.stock(army)
	var raised: Dictionary = army.get("raised_kinds", {})
	var kinds: Dictionary = army.get("kinds", {})
	for kind: String in kinds:
		var men := int(kinds[kind])
		var full := maxi(int(raised.get(kind, men)), men)
		var tier := Tiers.of(home, kind)
		var tip := "%s\nQuality: %s%s\n%d of %d men\nMorale %d%%\nBread for %d days" % [Units.words(kind),
			Tiers.words(tier), Scenario.made_up(""), men, full, roundi(morale * 100), int(bread)]
		var row := _row()
		row.tooltip_text = tip
		_cell(row, kind, NAME_WIDE)
		_bar(row, float(men) / maxf(full, 1.0), "%d" % men, COLOURS.men)
		_bar(row, morale, "%d%%" % roundi(morale * 100), COLOURS.morale)
		_bar(row, bread / Supply.CARRY_DAYS, "%d d" % int(bread), COLOURS.bread)
	var total := Label.new()
	total.text = "%s men in all. Attack %d%%, defence %d%%, storming %d%%." % [Settlement.commas(int(army.men)),
		roundi(Units.factor(kinds, "attack") * 100), roundi(Units.factor(kinds, "defence") * 100),
		roundi(Units.factor(kinds, "assault") * 100)]
	total.add_theme_font_size_override("font_size", 13)
	add_child(total)

## A new line of the table that can be hovered over.
func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	return row

## A plain cell.
func _cell(row: HBoxContainer, words: String, wide: float) -> Label:
	var label := Label.new()
	label.text = words
	label.custom_minimum_size.x = wide
	label.add_theme_font_size_override("font_size", 14)
	row.add_child(label)
	return label

## A filled bar with its figure written over it.
func _bar(row: HBoxContainer, share: float, words: String, colour: Color) -> void:
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.35)
	back.custom_minimum_size = Vector2(BAR_WIDE, 18)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = colour
	fill.size = Vector2(BAR_WIDE * clampf(share, 0.0, 1.0), 18)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	var label := Label.new()
	label.text = words
	label.size = Vector2(BAR_WIDE, 18)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	back.add_child(label)
	row.add_child(back)
