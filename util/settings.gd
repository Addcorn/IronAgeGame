class_name Settings
extends RefCounted
# Choices remembered between runs.

const PATH := "user://settings.cfg"

static func get_value(key: String, otherwise: Variant) -> Variant:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return otherwise
	return file.get_value("game", key, otherwise)

static func set_value(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("game", key, value)
	file.save(PATH)
