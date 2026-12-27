extends RefCounted
## The complete list of what a request may ask for (commands.json) and the check of its parameters. A command or a
## parameter that is not in the list is refused, so there is nothing here that runs code, a script or a program.

const ArtPaths := preload("art_paths.gd")
const Palette := preload("palette.gd")

var _commands: Dictionary = {}


func _init(json_path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if parsed is Dictionary:
		_commands = parsed


## {"command", "params"} with every value checked and converted, or {"error"}.
func check(body: PackedByteArray, project_root: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {"error": "the body must be a JSON object"}
	var request: Dictionary = json.data
	for key: Variant in request:
		if key not in ["command", "params"]:
			return {"error": "unknown field"}
	if not request.get("command") is String or not _commands.has(request.command):
		return {"error": "unknown command"}
	var given: Variant = request.get("params", {})
	if not given is Dictionary:
		return {"error": "params must be an object"}
	var spec: Dictionary = _commands[request.command].params
	for key: Variant in given:
		if not spec.has(key):
			return {"error": "unknown parameter"}
	var params: Dictionary = {}
	for key: String in spec:
		if not given.has(key):
			if spec[key].get("required", false):
				return {"error": "missing parameter: %s" % key}
			continue
		var checked: Dictionary = _check_value(given[key], spec[key], project_root)
		if checked.has("error"):
			return {"error": "%s: %s" % [key, checked.error]}
		params[key] = checked.value
	return {"command": request.command, "params": params}


func _check_value(value: Variant, spec: Dictionary, root: String) -> Dictionary:
	match spec.type:
		"integer":
			if not (value is float or value is int) or float(value) != floorf(float(value)) \
					or value < spec.min or value > spec.max:
				return {"error": "must be a whole number from %d to %d" % [spec.min, spec.max]}
			return {"value": int(value)}
		"boolean":
			return {"value": value} if value is bool else {"error": "must be true or false"}
		"name", "handle":
			var plain := RegEx.create_from_string("\\A[A-Za-z0-9_-]{1,64}\\z")
			if not value is String or plain.search(value) == null:
				return {"error": "letters, digits, _ and - only, at most 64"}
			return {"value": value}
		"read_path", "write_path":
			if not value is String:
				return {"error": "must be a path"}
			var found: Dictionary = ArtPaths.resolve(root, value, spec.extensions, spec.type == "write_path")
			return found if found.has("error") else {"value": found.path}
		"colour":
			var colour: Variant = Palette.new(root).find(value) if value is String else null
			return {"error": "not a colour of the palette file"} if colour == null else {"value": colour}
		"colour_map":
			if not value is Dictionary or value.is_empty() or value.size() > 64:
				return {"error": "must map 1 to 64 characters to colours"}
			var palette := Palette.new(root)
			var out: Dictionary = {}
			for key: String in value:
				var found: Variant = palette.find(value[key]) if value[key] is String else null
				if key.length() != 1 or key == " " or found == null:
					return {"error": "'%s' must be one character with a colour of the palette file" % key.left(8)}
				out[key] = found
			return {"value": out}
		"rows":
			if not value is Array or value.is_empty() or value.size() > spec.max:
				return {"error": "must be 1 to %d rows" % spec.max}
			for row: Variant in value:
				if not row is String or row.length() > spec.max:
					return {"error": "every row must be a string of at most %d characters" % spec.max}
			return {"value": value}
	return {"error": "unknown kind of parameter"}
