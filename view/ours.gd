class_name Ours
extends RefCounted
## The star put beside names that are your own: your house and its members, and
## your home city.

## The mark itself.
const STAR := "★ "

## The running game, set by the HUD.
static var game: TerrainGame

## Whether this is your house, one of it, or your home city. Takes a
## Settlement, Family or Person, or what a page is about.
static func is_ours(subject: Variant) -> bool:
	if game == null or not is_instance_valid(game) or game.family == null:
		return false
	var who: Variant = Opinions.party(subject)
	if who is Settlement:
		return who == game.family.home
	if who is Family:
		return who == game.family
	if who is Person:
		return game.family.members().any(func(p: Person) -> bool:
			return p.name == who.name and p.born == who.born)
	return false

## The text, starred if it is about something of yours.
static func mark(text: String, subject: Variant) -> String:
	return STAR + text if is_ours(subject) and not text.begins_with(STAR) else text
