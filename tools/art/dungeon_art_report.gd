extends SceneTree
## Lists every replaceable drawing of the dungeon: its size in pixels at 32 px per metre, whether it is still a
## placeholder (derived from having no drawing, never a flag), the PNG to save and the resource property to set it on.
##   $GODOT --headless --path . -s tools/art/dungeon_art_report.gd [-- --missing]
## `--missing` lists only the placeholders. Under the table it warns about a drawing of another size than expected and
## about an import that would blur it (VRAM compressed, or set to be on first 3D use).

const Palette := preload("res://tools/art/art_palette.gd")
const PIXELS_PER_METRE := 32
## A drawing in a folder of this name is a stand-in made by script (see SceneryArt).
const STAND_IN_FOLDER := "/placeholder/"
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
const HEADER: PackedStringArray = ["GROUP", "PIECE", "SIZE PX", "STATUS", "PNG TO SAVE", "SET ON (resource : property)"]

var _rows: Array[PackedStringArray] = []
var _warnings: PackedStringArray = []
var _palette := Palette.new()
var _total: int = 0
var _placeholders: int = 0
var _missing_only: bool = false


func _initialize() -> void:
	# Deferred, so the project's autoloads exist by the time the resources (and their scripts) are loaded.
	_report.call_deferred()


func _report() -> void:
	_missing_only = "--missing" in OS.get_cmdline_user_args()
	_add_gates()
	_add_floor()
	_add_glows()
	_add_walls()
	_add_props()
	_add_effects()
	_add_enemies()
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


func _add(group: String, id: String, expected: Vector2i, texture: Texture2D, png: String, set_on: String) -> void:
	_total += 1
	var status: String = "placeholder"
	if texture == null:
		_placeholders += 1
	elif texture.resource_path.contains(STAND_IN_FOLDER):
		# A drawing made by script: shown in the game, still to be drawn by hand.
		_placeholders += 1
		status = "placeholder drawing"
		_check_import(id, texture)
		_check_palette(id, texture)
	else:
		_check_palette(id, texture)
		status = "drawn %dx%d" % [roundi(texture.get_width()), roundi(texture.get_height())]
		_check_import(id, texture)
		if _missing_only:
			return
	_rows.append(PackedStringArray([group, id, "%dx%d" % [expected.x, expected.y], status, png, set_on]))


## Project rule: every art asset uses only the colours of the game's palette.
func _check_palette(id: String, texture: Texture2D) -> void:
	var image: Image = texture.get_image()
	if image == null:
		return
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var foreign: int = _palette.foreign_pixels(image)
	if foreign > 0:
		_warnings.append("%s: %d pixels use a colour outside the palette (%s)" % [id, foreign, Palette.PATH])


func _check_size(id: String, texture: Texture2D, expected: Vector2i) -> void:
	if texture != null and Vector2i(texture.get_size()) != expected:
		_warnings.append("%s: the drawing is %dx%d, expected %dx%d (pixel art is never rescaled)"
				% [id, texture.get_width(), texture.get_height(), expected.x, expected.y])


func _check_import(id: String, texture: Texture2D) -> void:
	var source: Texture2D = texture
	if source is AtlasTexture:
		source = (source as AtlasTexture).atlas
	if source == null or source.resource_path.is_empty() or source.resource_path.contains("::"):
		return
	var path: String = source.resource_path + ".import"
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
	if _missing_only:
		print("Size at %d px per metre. Boss and miniboss enemies are drawn larger in the room." % PIXELS_PER_METRE)
	else:
		print("Size at %d px per metre (enemies: boss and miniboss are drawn larger in the room)." % PIXELS_PER_METRE)
	print("Total: %d drawings, %d placeholders, %d drawn." % [_total, _placeholders, _total - _placeholders])
	if not _warnings.is_empty():
		print("")
		for warning: String in _warnings:
			print("WARNING: ", warning)


static func _line(cells: PackedStringArray, widths: PackedInt32Array) -> String:
	var parts: PackedStringArray = []
	for column: int in cells.size():
		parts.append(cells[column].rpad(widths[column]))
	return "  ".join(parts).strip_edges(false, true)
