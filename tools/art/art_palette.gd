extends RefCounted
## The game's colour palette (`concept_art/color_palette/spirit-bakery.gpl`), read by name. Every art asset uses only
## these colours (project rule); a builder script takes its colours from here, never from a typed value.

const PATH := "res://concept_art/color_palette/spirit-bakery.gpl"

var _by_name: Dictionary[String, Color] = {}


func _init() -> void:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("ArtPalette: cannot read %s" % PATH)
		return
	while not file.eof_reached():
		var line: String = file.get_line().strip_edges()
		var parts: PackedStringArray = line.split("\t", false)
		var rgb: PackedStringArray = parts[0].split(" ", false) if parts.size() == 2 else PackedStringArray()
		if rgb.size() == 3 and rgb[0].is_valid_int():
			_by_name[parts[1].strip_edges()] = Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))


## The colour called [param colour_name] in the palette file ("Dungeon cold dark").
func named(colour_name: String) -> Color:
	if not _by_name.has(colour_name):
		push_error("ArtPalette: no colour '%s'" % colour_name)
		return Color.MAGENTA
	return _by_name[colour_name]


## How many pixels of [param image] that are not fully transparent use a colour outside the palette.
func foreign_pixels(image: Image) -> int:
	var known: Dictionary[int, bool] = {}
	for colour: Color in _by_name.values():
		known[colour.to_rgba32() >> 8] = true
	var foreign: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a8 > 0 and not known.has(pixel.to_rgba32() >> 8):
				foreign += 1
	return foreign
