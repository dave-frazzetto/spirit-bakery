extends GutTest
## Fonts and text sizes live in one place ([TextStyle], edited in tools/text_style/text_style.tscn).

const FOLDERS: Array[String] = ["res://core", "res://features", "res://data", "res://tools"]
## What bypasses the style, in a scene or a theme.
const SCENE_PATTERNS: Array[String] = ["theme_override_font_sizes/", "theme_override_fonts/", "type=\"LabelSettings\"", "type=\"FontFile\"", "type=\"FontVariation\"", "type=\"SystemFont\""]
const CODE_PATTERN := "font_size(_override)?\\b.*[(,=] *[0-9]{2,3}\\b"
## The files the style is baked into, and labels of placeholder art that real art will replace.
const ALLOWED: Array[String] = [
	"res://data/ui/base_theme.tres", "res://features/bakery/grimoire/grimoire_theme.tres", "res://data/ui/text_style.tres", "res://core/data_types/text_style.gd",
	"res://core/ui/art_view.gd", "res://core/world/placeholder_billboard.gd",
	"res://features/dialogue/portraits/placeholder_portrait.gd", "res://features/dungeon/world/sacrificial_well.gd",
	"res://features/dungeon/world/centrepiece.gd", "res://features/dungeon/world/world_enemy.gd",
	"res://features/dungeon/world/gathering_spot.gd", "res://features/dungeon/world/world_combat_stage.gd",
]


func test_no_scene_or_script_sets_its_own_font_or_size() -> void:
	var code := RegEx.create_from_string(CODE_PATTERN)
	var checked: int = 0
	for folder: String in FOLDERS:
		for path: String in _files(folder):
			if path in ALLOWED or path.begins_with(FamiliarColours.THEME_FOLDER):
				continue
			var text: String = FileAccess.get_file_as_string(path)
			checked += 1
			if path.ends_with(".gd"):
				var found: RegExMatch = code.search(text)
				assert_null(found, "%s sets a font size by hand (%s): use TextStyle.label_type() or TextStyle.px()" % [path, found.get_string() if found else ""])
				continue
			for pattern: String in SCENE_PATTERNS:
				assert_false(text.contains(pattern), "%s has %s: use a theme type variation such as TextHeading" % [path, pattern])
	assert_gt(checked, 100, "the folders were scanned")


func test_the_theme_and_dialogic_are_baked_from_the_style() -> void:
	var style: TextStyle = TextStyle.current()
	var theme: Theme = load("res://data/ui/base_theme.tres")
	var fresh := Theme.new()
	style.apply_to_theme(fresh)
	assert_eq(theme.default_font, fresh.default_font, "save tools/text_style/text_style.tscn to bake")
	assert_eq(theme.default_font_size, fresh.default_font_size, "save tools/text_style/text_style.tscn to bake")
	for type: String in fresh.get_font_size_type_list():
		for item: String in fresh.get_font_size_list(type):
			assert_eq(theme.get_font_size(item, type), fresh.get_font_size(item, type), "%s/%s" % [type, item])
	for type: String in fresh.get_font_type_list():
		for item: String in fresh.get_font_list(type):
			assert_eq(theme.get_font(item, type), fresh.get_font(item, type), "%s/%s" % [type, item])
	var book: Theme = load(TextStyleBaker.GRIMOIRE_PATH)
	var book_fresh: Theme = book.duplicate()
	style.apply_to_screen_theme(book_fresh)
	for type: String in book_fresh.get_font_size_type_list():
		assert_eq(book.get_font_size(&"font_size", type), book_fresh.get_font_size(&"font_size", type), type)
		assert_ne(book.get_type_variation_base(type), &"", "%s names a role" % type)
	for type: String in book_fresh.get_font_type_list():
		assert_eq(book.get_font(&"font", type), book_fresh.get_font(&"font", type), type)
	var dialogic: Resource = load(TextStyleBaker.DIALOGIC_PATH)
	var expected: Dictionary = TextStyleBaker.dialogic_overrides(style)
	for layer: String in expected:
		var overrides: Dictionary = (dialogic.get(&"layer_info")[layer] as Resource).get(&"overrides")
		for key: String in expected[layer]:
			assert_eq(overrides.get(key), expected[layer][key], "Dialogic layer %s, %s" % [layer, key])


func test_every_text_variation_used_exists() -> void:
	var theme: Theme = load("res://data/ui/base_theme.tres")
	var used := RegEx.create_from_string("theme_type_variation = &\"((Text|Button|Rich)[A-Z]\\w*)\"")
	for path: String in _files("res://core") + _files("res://features"):
		for found: RegExMatch in used.search_all(FileAccess.get_file_as_string(path)):
			assert_ne(theme.get_type_variation_base(found.get_string(1)), &"", "%s uses %s" % [path, found.get_string(1)])


func test_the_fonts_have_the_characters_the_game_uses() -> void:
	var style: TextStyle = TextStyle.current()
	for font: Font in [style.regular, style.italic, style.bold, style.bold_italic]:
		assert_not_null(font)
		for character: String in "AZaz0189·→×+-/%'\"!?":
			assert_true(font.has_char(character.unicode_at(0)), "%s has '%s'" % [font.resource_path, character])


func test_roles_grow() -> void:
	var last: int = 0
	for role: TextStyle.Role in TextStyle.Role.values():
		assert_gt(TextStyle.px(role), last, "%s is bigger than the role below" % TextStyle.ROLE_NAMES[role])
		last = TextStyle.px(role)


func _files(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "tscn", "tres"]:
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(sub)))
	return found
