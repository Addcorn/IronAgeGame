class_name Shame
extends RefCounted
## Marks whatever would lower your city's honour: a red skull and the price on
## the button, and the same in the question asked before it is done. A deed is
## [id, target, whether to ignore any justification].

const RED := Color("e0362c")  ## the skull
## The skull, drawn once: '#' is bone, '.' nothing.
const ART := [
	"....######....", "..##########..", ".############.", ".############.", "##..####..####",
	"##..####..####", "##############", "######..######", ".####....####.", "..##########..",
	"..#.##.##.#...", "..#.##.##.#...",
]

static var _skull: Texture2D  ## the skull once drawn

## The red skull.
static func skull() -> Texture2D:
	if _skull == null:
		var image := Image.create(14, ART.size(), false, Image.FORMAT_RGBA8)
		for y in ART.size():
			for x in 14:
				if ART[y][x] == "#":
					image.set_pixel(x, y, RED)
		_skull = ImageTexture.create_from_image(image)
	return _skull

## Honour your city would lose by these deeds.
static func loss(game: TerrainGame, deeds: Array) -> float:
	if deeds.is_empty() or game.family == null or game.repute == null:
		return 0.0
	return game.repute.honour_cost(game.family.home, deeds)

## " (honour -1)", or "".
static func tag(game: TerrainGame, deeds: Array) -> String:
	var lost := loss(game, deeds)
	return " (honour -%s)" % String.num(lost, 2) if lost > 0.005 else ""

## The words to add to an "are you sure" question, or "".
static func warning(game: TerrainGame, deeds: Array) -> String:
	var lost := loss(game, deeds)
	if lost <= 0.005:
		return ""
	var now := game.repute.honour(game.family.home)
	var why := PackedStringArray(deeds.map(func(d: Array) -> String: return str(Repute.DEEDS[d[0]][0]).to_lower()))
	return "\n\nThis is dishonourable (%s). Your city's honour falls by %s, from %s to %s." % [", ".join(why),
		String.num(lost, 2), String.num(now, 2), String.num(maxf(now - lost, 0.0), 2)]

## Puts the skull and the price on a button, if there is one to pay.
static func mark(game: TerrainGame, button: Button, deeds: Array) -> bool:
	var extra := tag(game, deeds)
	if extra == "":
		return false
	button.icon = skull()
	button.text += extra
	button.tooltip_text = (button.tooltip_text + warning(game, deeds)).strip_edges()
	return true
