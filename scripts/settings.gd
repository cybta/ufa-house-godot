class_name Settings
## Choices that survive a restart (user://settings.cfg), like the web app's localStorage.

const PATH := "user://settings.cfg"

static func read(key: String, fallback: String) -> String:
	var file := ConfigFile.new()
	file.load(PATH)
	return file.get_value("house", key, fallback)

static func write(key: String, value: String) -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("house", key, value)
	file.save(PATH)
