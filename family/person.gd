class_name Person
extends RefCounted
# One named person. More can be added here (traits, what they think of you)
# once the player can talk to people.

var name: String
var female := false
var born := 0  # week of birth on the game clock; negative for before the start

func _init(p_name := "", p_female := false, p_born := 0) -> void:
	name = p_name
	female = p_female
	born = p_born

# Age in whole years.
func age(week: int) -> int:
	return floori((week - born) / 52.0)

func to_data() -> Array:
	return [name, female, born]

static func from_data(data: Array) -> Person:
	return Person.new(data[0], data[1], int(data[2]))
