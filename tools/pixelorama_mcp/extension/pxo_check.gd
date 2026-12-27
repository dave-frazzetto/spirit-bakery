extends RefCounted
## Judges a .pxo before Pixelorama may open it. Pixelorama turns many of a project's strings into values with
## `str_to_var`, which can build objects and run the scripts inside them, so this is a list of what is allowed: a string
## is either one of the few texts Pixelorama only shows, or a literal of numbers, quoted text and harmless types. A field
## this file does not know is judged as the second kind.

const MAX_LAYERS := 64
const MAX_FRAMES := 200
const MAX_SIDE := 1024
const MAX_BYTES := 20971520
const DRAWING_ENTRIES: PackedStringArray = ["data.json", "mimetype", "preview.png"]
## Every word a literal may use. No escapes, comments or control characters: Pixelorama never writes them.
const LITERAL := "\\A(?:\"[^\"\\\\]*+\"|-?\\d++(?:\\.\\d++)?(?:e[+-]?\\d++)?|[{}\\[\\]():, \\n\\t]" \
		+ "|(?:Dictionary|Array|StringName|String|Vector2i|Vector2|Color|float|bool|int|true|false|null)\\b)*+\\z"
## Fields Pixelorama keeps as plain text.
const TEXTS: PackedStringArray = ["name", "user_data", "license", "author_display_name", "author_real_name",
	"author_contact", "author_company", "pixelorama_version", "project_current_palette_name"]
## The parts whose texts are others. Every field of the export profile is turned into a value, whatever its name.
const TEXTS_OF: Dictionary[String, PackedStringArray] = {
	"tags": ["name", "user_data", "color"], "vanishing_points": ["color"], "export_profile": []}
const PALETTE_TEXTS: PackedStringArray = ["comment"]


## {"plain": true} or {"error": <why>}. Anything else, as after a script error on a malformed file, means refused.
static func check(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {"error": "the file cannot be read or is too large"}
	file.close()
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return {"error": "not a Pixelorama 1.x project"}
	for entry: String in zip.get_files():
		if entry not in DRAWING_ENTRIES and not entry.begins_with("image_data/"):
			zip.close()
			return {"error": "the project holds more than drawings (%s)" % entry.left(40)}
	var json := JSON.new()
	var parsed: Error = json.parse(zip.read_file("data.json").get_string_from_utf8())
	zip.close()
	if parsed != OK or not json.data is Dictionary:
		return {"error": "not a Pixelorama 1.x project"}
	var data: Dictionary = json.data
	if not data.get("layers") is Array or not data.get("frames") is Array:
		return {"error": "not a Pixelorama 1.x project"}
	if int(data.get("size_x", 0)) not in range(1, MAX_SIDE + 1) or int(data.get("size_y", 0)) not in range(1, MAX_SIDE + 1) \
			or data.layers.size() > MAX_LAYERS or data.frames.size() > MAX_FRAMES:
		return {"error": "the project is too large"}
	if int(data.get("color_mode", -1)) != Image.FORMAT_RGBA8:
		return {"error": "only RGBA projects"}
	for layer: Variant in data.layers:
		# 0 is a pixel layer, 1 a group.
		if not layer is Dictionary or int(layer.get("type", 0)) not in [0, 1] or not layer.get("effects", []).is_empty():
			return {"error": "only pixel and group layers without effects"}
	if not data.get("tilesets", []).is_empty():
		return {"error": "no projects with tilesets"}
	var literal := RegEx.create_from_string(LITERAL)
	for key: String in data:
		var plain: bool = false
		if key == "palettes":
			plain = _palettes_plain(data[key], literal)
		elif key in TEXTS and data[key] is String:
			plain = true
		else:
			plain = _is_plain(data[key], TEXTS_OF.get(key, TEXTS), literal)
		if not plain:
			return {"error": "'%s' holds something that is not plain data" % key.left(40)}
	return {"plain": true}


static func _is_plain(value: Variant, texts: PackedStringArray, literal: RegEx) -> bool:
	if value is String:
		return literal.search(value) != null
	if value is Array:
		for item: Variant in value:
			if not _is_plain(item, texts, literal):
				return false
	elif value is Dictionary:
		for key: String in value:
			if not (key in texts and value[key] is String) and not _is_plain(value[key], texts, literal):
				return false
	return true


## A palette is JSON in a string of its own, so its strings are only seen after reading it like Pixelorama does.
static func _palettes_plain(palettes: Variant, literal: RegEx) -> bool:
	if not palettes is Array:
		return false
	for entry: Variant in palettes:
		if not entry is Dictionary:
			return false
		for text: Variant in entry.values():
			var json := JSON.new()
			if not text is String or json.parse(text) != OK or not _is_plain(json.data, PALETTE_TEXTS, literal):
				return false
	return true
