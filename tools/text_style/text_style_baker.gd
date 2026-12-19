@tool
class_name TextStyleBaker
extends RefCounted
## Writes the [TextStyle] into the files that cannot read it at runtime: the project theme and the Dialogic style
## (Dialogic takes font paths and sizes as layer overrides, not from a theme).

const THEME_PATH := "res://data/ui/base_theme.tres"
## The spell book: it names roles, the bake fills in their fonts and sizes.
const GRIMOIRE_PATH := "res://features/bakery/grimoire/grimoire_theme.tres"
const DIALOGIC_PATH := "res://features/dialogue/styles/spirit_vn_style.tres"
const TEXTBOX_LAYER := "13"
const CHOICES_LAYER := "15"
## Letters drawn at twice their size and shrunk with mipmaps stay sharp on tilted and enlarged cards, with any font and
## outline (MSDF drew specks round Alegreya's serifs). 1819178349 is the OpenType tag "lnum", digits of even height;
## fonts without it ignore it.
const IMPORT_OPTIONS: Dictionary[String, Variant] = {
	"multichannel_signed_distance_field": false,
	"oversampling": 2.0,
	"generate_mipmaps": true,
	"hinting": 0,
	"subpixel_positioning": 0,
	"opentype_features": {1819178349: 1},
	"preload": [],
}


## Saves the style and everything made from it.
static func bake(style: TextStyle) -> Error:
	var theme: Theme = load(THEME_PATH)
	style.apply_to_theme(theme)
	var grimoire: Theme = load(GRIMOIRE_PATH)
	style.apply_to_screen_theme(grimoire)
	var dialogic: Resource = load(DIALOGIC_PATH)
	var layers: Dictionary = dialogic.get(&"layer_info")
	for id: String in [TEXTBOX_LAYER, CHOICES_LAYER]:
		var layer: Resource = layers[id]
		var overrides: Dictionary = (layer.get(&"overrides") as Dictionary).duplicate()
		overrides.merge(dialogic_overrides(style)[id], true)
		layer.set(&"overrides", overrides)
	for pair: Array in [[style, TextStyle.PATH], [theme, THEME_PATH], [grimoire, GRIMOIRE_PATH], [dialogic, DIALOGIC_PATH]]:
		var error: Error = ResourceSaver.save(pair[0] as Resource, pair[1] as String)
		if error != OK:
			push_error("TextStyleBaker: cannot save %s (%s)" % [pair[1], error_string(error)])
			return error
	return OK


## Sets the import options the game needs on every font file of [param style] ([constant IMPORT_OPTIONS]). Returns the files whose
## options changed: they need a reimport.
static func prepare_fonts(style: TextStyle) -> PackedStringArray:
	var changed := PackedStringArray()
	for font: Font in [style.regular, style.italic, style.bold, style.bold_italic]:
		if font == null or not FileAccess.file_exists(font.resource_path + ".import"):
			continue
		var import := ConfigFile.new()
		if import.load(font.resource_path + ".import") != OK:
			continue
		var dirty: bool = false
		for key: String in IMPORT_OPTIONS:
			if import.get_value("params", key, null) != IMPORT_OPTIONS[key]:
				import.set_value("params", key, IMPORT_OPTIONS[key])
				dirty = true
		if dirty and import.save(font.resource_path + ".import") == OK:
			changed.append(font.resource_path)
	return changed


## Layer id -> the overrides Dialogic reads (its values are stored as text).
static func dialogic_overrides(style: TextStyle) -> Dictionary:
	var text_size: String = str(style.size_of(TextStyle.Role.HEADING))
	return {
		TEXTBOX_LAYER: {
			"text_use_global_size": "false",
			"text_size": text_size,
			"text_use_global_font": "false",
			"normal_font": _path(style.regular),
			"bold_font": _path(style.bold),
			"italics_font": _path(style.italic),
			"bold_italics_font": _path(style.bold_italic),
			"name_label_use_global_font": "false",
			"name_label_font": _path(style.bold),
			"name_label_use_global_font_size": "false",
			"name_label_custom_font_size": str(style.size_of(TextStyle.Role.BUTTON)),
		},
		CHOICES_LAYER: {
			"font_use_global": "false",
			"font_custom": _path(style.regular),
			"font_size_use_global": "false",
			"font_size_custom": str(style.size_of(TextStyle.Role.BUTTON)),
		},
	}


static func _path(font: Font) -> String:
	return var_to_str(font.resource_path if font != null else "")
