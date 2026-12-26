class_name Settings
## Choices that survive a restart (user://settings.cfg), like the web app's localStorage.

static var path := "user://settings.cfg"

static func read(key: String, fallback: String) -> String:
	var file := ConfigFile.new()
	file.load(path)
	return file.get_value("house", key, fallback)

static func write(key: String, value: String) -> Error:
	return write_many({key: value})

static func write_many(values: Dictionary) -> Error:
	var file := ConfigFile.new()
	var error := file.load(path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		return error
	for key in values:
		file.set_value("house", key, values[key])
	return file.save(path)
