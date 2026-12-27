extends SceneTree
## Lists all the game's art: every drawing under assets/art and every place still shown as a labelled box, each as
## missing, Claude's or the owner's (tools/art/claude_art.txt, see art_ownership.gd), with its size, the file to save
## and where it is set.
##   $GODOT --headless --path . -s tools/art/art_report.gd [-- --missing] [--palette]
## `--missing` lists what the owner has not drawn: the missing and Claude's. Under the table it warns about a drawing
## of another size than expected, colours outside the palette (older art outside the dungeon and the characters is
## summed per folder; `--palette` lists its files) and an import that would blur pixel art.
## Boxes made by code (guests, gathering spots, centrepieces) have no place to set a drawing and are not listed.

const Palette := preload("res://tools/art/art_palette.gd")
const Ownership := preload("res://tools/art/art_ownership.gd")
const PIXELS_PER_METRE := 32
const ART_ROOT := "res://assets/art/dungeon"
const GATE_SET := "res://data/dungeon/scenery/gate_set.tres"
const FLOOR_SET := "res://data/dungeon/scenery/floor_tile_set.tres"
const GLOW_DIR := "res://data/dungeon/scenery/glows"
const WALL_SET := "res://data/dungeon/scenery/inner_wall_set.tres"
const PROP_LIBRARY := "res://data/dungeon/props/prop_library.tres"
## The effects on the platform: resource, and its properties that hold a strip or an array of strips.
const EFFECTS: Dictionary[String, Array] = {
	"res://data/combat/cast_settings.tres": [&"ward_strip", &"ward_spark_strip", &"tier_glow_textures", &"flame_strip", &"firework_strips"],
	"res://data/dungeon/gather_fx_settings.tres": [&"bush:bolt_strip", &"bush:particle_strip", &"tree:bolt_strip",
			&"tree:particle_strip", &"barrel:particle_strip", &"poof_strip"],
}
const ENEMY_DIR := "res://data/enemies"
## The block an enemy is drawn on, in metres, before its `sprite_scale`.
const ENEMY_BLOCK := Vector2(0.8, 1.0)
const GATES: Array[StringName] = [&"front_closed", &"front_open"]
## Data with one picture each: folder -> the property that holds it (and the folder of assets/art it goes in).
const ICON_DATA: Dictionary[String, Array] = {
	"res://data/ingredients": [&"icon", "ingredients"],
	"res://data/recipes": [&"icon", "pastries"],
	"res://data/drinks": [&"icon", "drinks"],
	"res://data/statuses": [&"icon", "statuses"],
	"res://data/familiars": [&"portrait", "familiars"],
}
## The size every drawing of a folder of assets/art has (a portrait is 64x80, wherever it is).
const FOLDER_SIZES: Dictionary[String, Vector2i] = {
	"ingredients": Vector2i(128, 128), "pastries": Vector2i(128, 128), "drinks": Vector2i(128, 128),
	"statuses": Vector2i(128, 128), "portraits": Vector2i(64, 80),
}
const PORTRAIT_SIZE := Vector2i(64, 80)
const CHARACTER_FRAME := Vector2i(24, 32)
const DIALOGUE_DIR := "res://features/dialogue/characters"
const BILLBOARD := "res://core/world/placeholder_billboard.tscn"
const SCENE_DIRS: PackedStringArray = ["res://core", "res://features", "res://data"]
const REFERENCE_DIRS: PackedStringArray = ["res://core", "res://features", "res://data"]
## Pixel art, shown sharp: warned about one by one, and about its import.
const PIXEL_ART: PackedStringArray = ["dungeon/", "enemies/", "characters/"]
const HEADER: PackedStringArray = ["GROUP", "PIECE", "SIZE PX", "STATUS", "FILE TO SAVE", "SET ON (resource : property)"]

var _rows: Array[PackedStringArray] = []
var _warnings: PackedStringArray = []
var _palette := Palette.new()
var _art := Ownership.new()
var _counts: Dictionary[String, int] = {"missing": 0, "Claude": 0, "owner": 0}
var _missing_only: bool = false
var _list_palette: bool = false
## Files under assets/art that already have a row.
var _listed_files: Dictionary[String, bool] = {}
## Files already checked for colours and import.
var _checked: Dictionary[String, bool] = {}
## Folder of older art -> its files with colours outside the palette.
var _old_palette: Dictionary[String, PackedStringArray] = {}


func _initialize() -> void:
	# Deferred, so the project's autoloads exist by the time the resources (and their scripts) are loaded.
	_report.call_deferred()


func _report() -> void:
	_missing_only = "--missing" in OS.get_cmdline_user_args()
	_list_palette = "--palette" in OS.get_cmdline_user_args()
	var files: PackedStringArray = _files_under(Ownership.ROOT, ["png", "pxo"])
	for file: String in files:
		if _art.is_lfs_pointer(_art.relative(file)):
			printerr("ART_REPORT_STOPPED: %s: %s" % [file, Ownership.LFS_HELP])
			quit(1)
			return
	_add_gates()
	_add_floor()
	_add_glows()
	_add_walls()
	_add_props()
	_add_effects()
	_add_enemies()
	_add_icons()
	_add_portraits()
	_add_billboards()
	_add_other_files(files)
	for lost: String in _art.gone():
		_warnings.append("%s: listed in %s but gone" % [lost, Ownership.LIST_PATH])
	_print_table()
	quit(0)


func _add_gates() -> void:
	var gates: Resource = _load(GATE_SET)
	if gates == null:
		return
	for property: StringName in GATES:
		_add_scenery("gate", "gates", gates.get(property) as Resource, "gate_%s" % property)


func _add_floor() -> void:
	var tiles: Resource = _load(FLOOR_SET)
	if tiles == null:
		return
	for group: Resource in tiles.get(&"groups"):
		for piece: Resource in group.get(&"tiles"):
			_add_scenery("floor", "floor", piece, "")
	_add_scenery("floor", "floor", tiles.get(&"lip") as Resource, "floor_lip")
	for piece: Resource in tiles.get(&"overlays"):
		_add_scenery("floor", "floor", piece, "")


func _add_walls() -> void:
	var walls: Resource = _load(WALL_SET)
	if walls == null:
		return
	if not walls.call(&"is_complete"):
		_warnings.append("%s: a piece or the see-through settings are missing" % WALL_SET)
	for piece: Resource in walls.call(&"pieces"):
		_add_scenery("wall", "walls", piece, "")


func _add_scenery(group: String, folder: String, art: Resource, fallback_id: String) -> void:
	if art == null:
		_warnings.append("%s: a set names no piece for '%s'" % [group, fallback_id])
		return
	var id: String = String(art.get(&"id"))
	if id.is_empty():
		id = art.resource_path.get_file().get_basename()
	var expected: Vector2i = art.get(&"size_px")
	var texture: Texture2D = art.get(&"texture") as Texture2D
	_check_size(id, texture, expected)
	_add(group, id, expected, texture, "%s/%s/%s.png" % [ART_ROOT, folder, id], "%s : texture" % art.resource_path)


## A glow's size is free: its strips are listed as they are, all frames together.
func _add_glows() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(GLOW_DIR)
	files.sort()
	for file: String in files:
		var look: Resource = _load("%s/%s" % [GLOW_DIR, file]) if file.get_extension() == "tres" else null
		if look == null:
			continue
		for property: StringName in [&"halo", &"pool"]:
			var strip: Texture2D = look.get(property) as Texture2D
			if strip != null:
				var id: String = "%s_%s" % [file.get_basename(), property]
				_add("glow", id, Vector2i(strip.get_size()), strip, "%s/glow/%s.png" % [ART_ROOT, id],
						"%s : %s" % [look.resource_path, property])


func _add_props() -> void:
	var library: Resource = _load(PROP_LIBRARY)
	if library == null:
		return
	for prop: Resource in library.get(&"props"):
		var id: String = String(prop.get(&"id"))
		var expected := Vector2i(roundi(float(prop.get(&"width")) * PIXELS_PER_METRE),
				roundi(float(prop.get(&"height")) * PIXELS_PER_METRE))
		var texture: Texture2D = prop.get(&"texture") as Texture2D
		_check_size(id, texture, expected)
		_add("prop", id, expected, texture, "%s/props/%s.png" % [ART_ROOT, id], "%s : texture" % prop.resource_path)


## An effect's drawing may have any size: it is shown as large as it is drawn (the frames of a strip are squares).
func _add_effects() -> void:
	for path: String in EFFECTS:
		var settings: Resource = _load(path)
		if settings == null:
			continue
		for property: StringName in EFFECTS[path]:
			var value: Variant = settings.get_indexed(NodePath(property))
			var strips: Array = value if value is Array else [value]
			for strip: Texture2D in strips:
				if strip == null:
					_warnings.append("%s : %s has no drawing, the effect is not shown" % [path, property])
					continue
				var id: String = strip.resource_path.get_file().get_basename()
				if strip.get_width() % strip.get_height() != 0:
					_warnings.append("%s: the frames of a strip are squares side by side" % id)
				_add("effect", id, Vector2i(strip.get_size()), strip, "%s/effects/%s.png" % [ART_ROOT, id],
						"%s : %s" % [path, property])


func _add_enemies() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(ENEMY_DIR)
	files.sort()
	for file: String in files:
		if file.get_extension() != "tres":
			continue
		var enemy: Resource = _load("%s/%s" % [ENEMY_DIR, file])
		if enemy == null:
			continue
		var id: String = file.get_basename()
		var scale: float = float(enemy.get(&"sprite_scale"))
		var expected := Vector2i(roundi(ENEMY_BLOCK.x * PIXELS_PER_METRE * scale),
				roundi(ENEMY_BLOCK.y * PIXELS_PER_METRE * scale))
		# The animated frames win over the still in the dungeon.
		var texture: Texture2D = _first_frame(enemy.get(&"sprite_frames") as SpriteFrames)
		if texture == null:
			texture = enemy.get(&"sprite") as Texture2D
		# A billboard is sized by its width: a drawing's height is its own.
		if texture != null:
			expected.y = texture.get_height()
			_check_size(id, texture, expected)
		_add("enemy", id, expected, texture, "res://assets/art/enemies/%s/%s.png" % [id, id],
				"%s : sprite" % enemy.resource_path)
		# Its frames and still come from the project: that is the file to save over (then character_frames/build.sh).
		var project: String = "res://assets/art/enemies/%s/%s.pxo" % [id, id]
		if FileAccess.file_exists(project):
			for png: String in _files_under(project.get_base_dir(), ["png"]):
				_listed_files[png] = true
				_check_file(id, png)
			if not _rows.is_empty() and _rows.back()[1] == id:
				_rows.back()[4] = project


func _add_icons() -> void:
	for folder: String in ICON_DATA:
		var property: StringName = ICON_DATA[folder][0]
		var kind: String = ICON_DATA[folder][1]
		for file: String in _files_under(folder, ["tres"]):
			var data: Resource = _load(file)
			# A folder may also hold a roster or a menu, which has no picture of its own.
			if data == null or not property in data:
				continue
			var id: String = file.get_file().get_basename()
			var texture: Texture2D = data.get(property) as Texture2D
			var expected: Vector2i = FOLDER_SIZES.get(kind, Vector2i.ZERO)
			_add(kind, id, expected, texture, "res://assets/art/%s/%s.png" % [kind, id], "%s : %s" % [file, property])


## Dialogue portraits: the ones with no `texture` override are drawn as coloured blocks.
func _add_portraits() -> void:
	for file: String in _files_under(DIALOGUE_DIR, ["dch"]):
		var character: Resource = _load(file)
		if character == null:
			continue
		var who: String = file.get_file().get_basename()
		var portraits: Dictionary = character.get(&"portraits")
		for portrait: String in portraits:
			var overrides: Dictionary = portraits[portrait].get("export_overrides", {})
			var found: RegExMatch = RegEx.create_from_string("res://[^\"]+\\.png").search(String(overrides.get("texture", "")))
			var texture: Texture2D = load(found.get_string()) if found != null else null
			_add("portrait", "%s_%s" % [who, portrait], PORTRAIT_SIZE, texture,
					"res://assets/art/characters/%s/portraits/%s_%s.png" % [who, who, portrait],
					"%s : portraits/%s/texture" % [file, portrait])


## Labelled boxes placed in the scenes: a PlaceholderBillboard with a name and no art.
func _add_billboards() -> void:
	for dir: String in SCENE_DIRS:
		for file: String in _files_under(dir, ["tscn"]):
			var scene: PackedScene = load(file) as PackedScene
			if scene == null:
				continue
			var state: SceneState = scene.get_state()
			for node: int in state.get_node_count():
				var instance: PackedScene = state.get_node_instance(node)
				if instance == null or instance.resource_path != BILLBOARD:
					continue
				var set_values: Dictionary[StringName, Variant] = {}
				for i: int in state.get_node_property_count(node):
					set_values[state.get_node_property_name(node, i)] = state.get_node_property_value(node, i)
				var label: String = set_values.get(&"label_text", "")
				if label.is_empty() or set_values.get(&"texture") != null or set_values.get(&"sprite_frames") != null:
					continue
				var block: Vector2 = set_values.get(&"block_size", Vector2(0.8, 1.0))
				var id: String = label.to_snake_case().replace(" ", "_")
				_add("box", id, Vector2i((block * PIXELS_PER_METRE).round()), null,
						"res://assets/art/%s/%s.png" % [file.get_file().get_basename(), id],
						"%s : %s : texture" % [file, state.get_node_path(node)])


## Every drawing no slot above has named.
func _add_other_files(files: PackedStringArray) -> void:
	var used: Dictionary[String, PackedStringArray] = _references()
	for file: String in files:
		if file.get_extension() != "png" or _listed_files.has(file):
			continue
		var relative: String = _art.relative(file)
		var folder: String = relative.get_base_dir()
		var image: Image = _image(file)
		var size: Vector2i = image.get_size()
		var id: String = file.get_file().get_basename()
		var expected: Vector2i = FOLDER_SIZES.get(folder.get_file(), FOLDER_SIZES.get(folder.get_slice("/", 0), size))
		if expected != size:
			_warnings.append("%s: the drawing is %dx%d, expected %dx%d" % [relative, size.x, size.y, expected.x, expected.y])
		if folder.begins_with("characters/") and folder.ends_with("/frames") \
				and (size.y != CHARACTER_FRAME.y or size.x % CHARACTER_FRAME.x != 0):
			_warnings.append("%s: a strip of %dx%d frames is expected" % [relative, CHARACTER_FRAME.x, CHARACTER_FRAME.y])
		var set_on: PackedStringArray = used.get(file, PackedStringArray())
		_row(folder, id, size, _status(file), file, ", ".join(set_on) if not set_on.is_empty() else "-")
		_check_file(relative, file)


## Drawing -> the files of the game that name it (by path: a scene, a resource, a script or a timeline).
func _references() -> Dictionary[String, PackedStringArray]:
	var out: Dictionary[String, PackedStringArray] = {}
	var path := RegEx.create_from_string("res://assets/art/[\\w/]+\\.png")
	for dir: String in REFERENCE_DIRS:
		for file: String in _files_under(dir, ["tres", "tscn", "gd", "dch", "dtl"]):
			for found: RegExMatch in path.search_all(FileAccess.get_file_as_string(file)):
				var names: PackedStringArray = out.get(found.get_string(), PackedStringArray())
				if not file in names:
					names.append(file)
				out[found.get_string()] = names
	return out


static func _files_under(dir: String, extensions: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	var files: PackedStringArray = DirAccess.get_files_at(dir)
	files.sort()
	for file: String in files:
		if file.get_extension() in extensions:
			out.append(dir.path_join(file))
	var folders: PackedStringArray = DirAccess.get_directories_at(dir)
	folders.sort()
	for folder: String in folders:
		if dir == Ownership.ROOT and folder == Ownership.DRAFTS:
			continue
		out.append_array(_files_under(dir.path_join(folder), extensions))
	return out


static func _image(file: String) -> Image:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(file))
	image.convert(Image.FORMAT_RGBA8)
	return image


static func _first_frame(frames: SpriteFrames) -> Texture2D:
	if frames == null:
		return null
	for anim: String in frames.get_animation_names():
		if frames.get_frame_count(anim) > 0:
			return frames.get_frame_texture(anim, 0)
	return null


func _load(path: String) -> Resource:
	var found: Resource = load(path) if ResourceLoader.exists(path) else null
	if found == null:
		_warnings.append("cannot load %s" % path)
	return found


## One slot: [param png] is where a missing drawing is to be saved; a drawn one shows the file it has.
func _add(group: String, id: String, expected: Vector2i, texture: Texture2D, png: String, set_on: String) -> void:
	var source: Texture2D = texture
	if source is AtlasTexture:
		source = (source as AtlasTexture).atlas
	var file: String = source.resource_path if source != null else ""
	var status: String = "missing"
	if texture != null:
		status = _status(file)
		if file.begins_with(Ownership.ROOT):
			_listed_files[file] = true
			png = file
		_check_file(id, file)
	_row(group, id, expected, status, png, set_on)


func _status(file: String) -> String:
	var relative: String = _art.relative(file)
	return "Claude" if not relative.is_empty() and _art.owner_of(relative) == Ownership.Owner.CLAUDE else "owner"


func _row(group: String, id: String, size: Vector2i, status: String, file: String, set_on: String) -> void:
	_counts[status] += 1
	if _missing_only and status == "owner":
		return
	var shown: String = "%dx%d" % [size.x, size.y] if size != Vector2i.ZERO else "any"
	_rows.append(PackedStringArray([group, id, shown, status, file, set_on]))


## Colours (project rule: every art asset uses only the game's palette) and, for pixel art, the import.
func _check_file(id: String, file: String) -> void:
	if _checked.has(file) or not file.begins_with(Ownership.ROOT):
		return
	_checked[file] = true
	var relative: String = _art.relative(file)
	var pixel_art: bool = false
	for folder: String in PIXEL_ART:
		pixel_art = pixel_art or relative.begins_with(folder)
	if pixel_art:
		_check_import(id, file)
	var foreign: int = _palette.foreign_pixels(_image(file))
	if foreign == 0:
		return
	if pixel_art or _list_palette:
		_warnings.append("%s: %d pixels use a colour outside the palette (%s)" % [relative, foreign, Palette.PATH])
	else:
		var folder: String = relative.get_base_dir()
		var names: PackedStringArray = _old_palette.get(folder, PackedStringArray())
		names.append(relative.get_file())
		_old_palette[folder] = names


func _check_size(id: String, texture: Texture2D, expected: Vector2i) -> void:
	if texture != null and Vector2i(texture.get_size()) != expected:
		_warnings.append("%s: the drawing is %dx%d, expected %dx%d (pixel art is never rescaled)"
				% [id, texture.get_width(), texture.get_height(), expected.x, expected.y])


func _check_import(id: String, file: String) -> void:
	var path: String = file + ".import"
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	if int(config.get_value("params", "compress/mode", 0)) != 0:
		_warnings.append("%s: %s has compress/mode != 0 (set it to Lossless)" % [id, path])
	if int(config.get_value("params", "detect_3d/compress_to", 0)) != 0:
		_warnings.append("%s: %s has detect_3d/compress_to != 0 (set it to Disabled)" % [id, path])


func _print_table() -> void:
	var widths: PackedInt32Array = []
	for column: int in HEADER.size():
		var width: int = HEADER[column].length()
		for row: PackedStringArray in _rows:
			width = maxi(width, row[column].length())
		widths.append(width)
	print(_line(HEADER, widths))
	for row: PackedStringArray in _rows:
		print(_line(row, widths))
	print("")
	print("Size in pixels (the dungeon's at %d px per metre; boss and miniboss enemies are drawn larger in the room)."
			% PIXELS_PER_METRE)
	print("Total: %d, %d missing, %d Claude's, %d the owner's." % [_counts.missing + _counts.Claude + _counts.owner,
			_counts.missing, _counts.Claude, _counts.owner])
	if not _warnings.is_empty():
		print("")
		for warning: String in _warnings:
			print("WARNING: ", warning)
	if not _old_palette.is_empty():
		print("")
		print("Older art with colours outside the palette, to bring over when redrawn (--palette lists the files):")
		for folder: String in _old_palette:
			print("  %s: %d files" % [folder, _old_palette[folder].size()])
	print("ART_REPORT_DONE")


static func _line(cells: PackedStringArray, widths: PackedInt32Array) -> String:
	var parts: PackedStringArray = []
	for column: int in cells.size():
		parts.append(cells[column].rpad(widths[column]))
	return "  ".join(parts).strip_edges(false, true)
