extends RefCounted
## The game's colours, read from the palette file: the only ones that can be drawn.

const FILE := "concept_art/color_palette/spirit-bakery.gpl"
const ERASE := "erase"

var _by_name: Dictionary[String, Color] = {}
var _known: Dictionary[int, bool] = {}


func _init(root: String) -> void:
	var file := FileAccess.open(root.path_join(FILE), FileAccess.READ)
	while file != null and not file.eof_reached():
		var parts: PackedStringArray = file.get_line().strip_edges().split("\t", false)
		var rgb: PackedStringArray = parts[0].split(" ", false) if parts.size() == 2 else PackedStringArray()
		if rgb.size() == 3 and rgb[0].is_valid_int():
			var colour := Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))
			_by_name[parts[1].strip_edges().to_lower()] = colour
			_known[colour.to_rgba32() >> 8] = true


## The colour [param text] stands for, or null when it is not one of the palette's.
func find(text: String) -> Variant:
	if text == ERASE:
		return Color.TRANSPARENT
	if _by_name.has(text.to_lower()):
		return _by_name[text.to_lower()]
	if not text.begins_with("#") or text.length() not in [7, 9] or not Color.html_is_valid(text):
		return null
	var colour := Color.html(text)
	return colour if _known.has(colour.to_rgba32() >> 8) and colour.a8 > 0 else null
