extends GutTest
## The pixel-art UI set (guide: core/ui/UI_SET.md): baked, complete and used by its names.

const THEME: Theme = preload("res://data/ui/base_theme.tres")
const Palette := preload("res://tools/art/art_palette.gd")


func test_the_theme_is_baked_from_the_set() -> void:
	var fresh := Theme.new()
	TextStyle.current().apply_to_theme(fresh)
	UiSetBaker.new().apply_to_theme(fresh)
	assert_gt(fresh.get_stylebox_type_list().size(), 10)
	for type: String in fresh.get_stylebox_type_list():
		for item: String in fresh.get_stylebox_list(type):
			_assert_same_box(THEME.get_stylebox(item, type), fresh.get_stylebox(item, type), "%s/%s: run tools/ui_set/bake.sh" % [type, item])
	for id: String in UiSetBaker.sets():
		if id != UiSetBaker.BAKERY:
			for type: String in UiSetBaker.FIGHT_ICONS:
				for icon: String in UiSetBaker.FIGHT_ICONS[type]:
					assert_true(FamiliarColours.theme_of(id).has_icon(icon, type), "%s has no %s/%s: run tools/ui_set/bake.sh" % [id, type, icon])
	for type: String in fresh.get_color_type_list():
		for item: String in fresh.get_color_list(type):
			assert_eq(THEME.get_color(item, type), fresh.get_color(item, type), "%s/%s: run tools/ui_set/bake.sh" % [type, item])


## Screens that wear the set have no flat boxes of their own.
func test_the_bakery_screens_have_no_boxes_of_their_own() -> void:
	for folder: String in ["res://features/bakery", "res://features/shop_front", "res://features/pastry_time"]:
		var checked: int = _check_no_flat_boxes(folder)
		assert_gt(checked, 0, folder)


func _check_no_flat_boxes(folder: String) -> int:
	var checked: int = 0
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in ["tscn", "tres", "gd"]:
			checked += 1
			assert_false(FileAccess.get_file_as_string(folder.path_join(file)).contains("StyleBoxFlat"), folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		checked += _check_no_flat_boxes(folder.path_join(sub))
	return checked


func test_the_book_takes_its_ink_from_the_palette() -> void:
	var book: Theme = load(UiSetBaker.BOOK_PATH)
	var palette := Palette.new()
	for type: String in UiSetBaker.BOOK_INKS:
		assert_eq(book.get_color(&"font_color", type), palette.named(UiSetBaker.BOOK_INKS[type]), "%s: run tools/ui_set/bake.sh" % type)
	for colour: String in palette.names():
		assert_eq(PixelBatch.colour(colour), palette.named(colour), colour)


## A see-through kind never fades the solid kind drawn from the same piece.
func test_a_faded_box_leaves_the_solid_one_solid() -> void:
	assert_lt((THEME.get_stylebox(&"panel", &"PanelBadge") as StyleBoxTexture).modulate_color.a, 1.0)
	assert_eq((THEME.get_stylebox(&"panel", &"PanelBadgeSolid") as StyleBoxTexture).modulate_color.a, 1.0)


## The pictures of every set of colours hold what the pieces look like now.
func test_the_atlases_are_packed_from_the_pieces() -> void:
	var baker := UiSetBaker.new()
	for colours: String in UiSetBaker.sets():
		var atlas: Image = (load("%s/%s.png" % [UiSetBaker.ATLAS_FOLDER, colours]) as Texture2D).get_image()
		var panel := Image.load_from_file(ProjectSettings.globalize_path(UiSetBaker.SET_FOLDER + "/panel.png"))
		panel.convert(Image.FORMAT_RGBA8)
		panel = baker.recoloured(panel, baker.ramp_of(colours))
		var type: StringName = &"PanelContainer" if colours == UiSetBaker.BAKERY else &"PanelFamiliar"
		var theme: Theme = THEME if colours == UiSetBaker.BAKERY else FamiliarColours.theme_of(colours)
		var box := theme.get_stylebox(&"panel", type) as StyleBoxTexture
		for y: int in panel.get_height():
			for x: int in panel.get_width():
				var at: Vector2i = Vector2i(box.region_rect.position) + Vector2i(x, y) * UiSetBaker.PIXEL
				assert_eq(atlas.get_pixelv(at).to_rgba32() if panel.get_pixel(x, y).a > 0.0 else 0, panel.get_pixel(x, y).to_rgba32(),
						"%s panel at %d, %d" % [colours, x, y])


func test_pieces_use_palette_colours_and_no_half_clear_pixels() -> void:
	var palette := Palette.new()
	for folder: String in [UiSetBaker.SET_FOLDER, UiSetBaker.ICON_FOLDER]:
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() != "png":
				continue
			var image := Image.load_from_file(ProjectSettings.globalize_path(folder.path_join(file)))
			assert_eq(palette.foreign_pixels(image), 0, file)
			for y: int in image.get_height():
				for x: int in image.get_width():
					if image.get_pixel(x, y).a8 not in [0, 255]:
						fail_test("%s: half clear pixel at %d, %d" % [file, x, y])


## Another familiar is one file: every one has a baked theme that fills in every kind named after a familiar.
func test_every_familiar_fills_in_all_its_kinds() -> void:
	var kinds: Array[String] = []
	for type: String in THEME.get_type_list():
		if type.ends_with("Familiar"):
			kinds.append(type)
	assert_gt(kinds.size(), 5)
	for id: String in UiSetBaker.sets():
		if id == UiSetBaker.BAKERY:
			continue
		var theme: Theme = FamiliarColours.theme_of(id)
		for kind: String in kinds:
			assert_gt(theme.get_stylebox_list(kind).size(), 0, "%s has no %s: run tools/ui_set/bake.sh" % [id, kind])
	assert_eq(FamiliarColours.theme_of(&"nobody"), FamiliarColours.theme_of(FamiliarColours.DEFAULT_ID))


func test_every_kind_used_exists() -> void:
	var used := RegEx.create_from_string("theme_type_variation = &\"((Panel|Bar)[A-Z]\\w*)\"")
	var found: int = 0
	for folder: String in ["res://core", "res://features"]:
		for path: String in _files(folder):
			for hit: RegExMatch in used.search_all(FileAccess.get_file_as_string(path)):
				found += 1
				assert_ne(THEME.get_type_variation_base(hit.get_string(1)), &"", "%s uses %s" % [path, hit.get_string(1)])
	assert_gt(found, 5)


func _assert_same_box(is_now: StyleBox, wanted: StyleBox, text: String) -> void:
	assert_eq(is_now.get_class(), wanted.get_class(), text)
	if wanted is StyleBoxTexture and is_now is StyleBoxTexture:
		var a := is_now as StyleBoxTexture
		var b := wanted as StyleBoxTexture
		assert_eq([a.region_rect, a.texture.resource_path, a.modulate_color, a.get_minimum_size()],
				[b.region_rect, b.texture.resource_path, b.modulate_color, b.get_minimum_size()], text)


func _files(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "tscn"]:
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(sub)))
	return found
