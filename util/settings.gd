class_name Settings
extends RefCounted
## Choices remembered between runs.

## File the choices are kept in.
const PATH := "user://settings.cfg"

## A saved choice, or the fallback given.
static func get_value(key: String, otherwise: Variant) -> Variant:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return otherwise
	return file.get_value("game", key, otherwise)

## Saves a choice.
static func set_value(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("game", key, value)
	file.save(PATH)
