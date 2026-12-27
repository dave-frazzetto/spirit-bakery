extends SceneTree
## Exports the frames of hand-drawn Pixelorama projects into one strip per animation plus the SpriteFrames the game
## plays. Two kinds of drawing, told apart by where the id's folder is:
## - a walking character (assets/art/characters/<id>/): one project per direction, tags idle and walk, looping
##   animations "<tag>_<direction>" at the project's fps;
## - an enemy (assets/art/enemies/<id>/<id>.pxo): one project whose tags are the animation names, speeds and loops
##   from data/enemies/sprites/<id>_export.tres ([FrameExportSettings]), plus the still <id>.png.
## It only READS the .pxo files (they are retouched by hand), and writes each PNG through art_ownership.gd. See README.md. Run (build.sh does all three): this
## script, --import, this script again for the .tres.

const CHARACTER_DIR := "res://assets/art/characters/%s/"
const CHARACTER_TRES_DIR := "res://data/world/sprites/"
const ENEMY_DIR := "res://assets/art/enemies/%s/"
const ENEMY_TRES_DIR := "res://data/enemies/sprites/"
## The enemy animation whose first frame is also the still.
const STILL_ANIM := &"idle"
## A character's project file (without .pxo, "%s" is the id) -> drawn direction name.
const PROJECTS: Dictionary[String, StringName] = {
	"%s_main": &"front",
	"%s_front_side": &"front_side",
	"%s_side": &"side",
	"%s_back_side": &"back_side",
	"%s_back": &"back",
	"%s_back_side_left": &"back_side_left",
	"%s_side_left": &"side_left",
	"%s_front_side_left": &"front_side_left",
}
const CHARACTER_ANIMS: Array[StringName] = [&"idle", &"walk"]
const ArtPalette := preload("res://tools/art/art_palette.gd")
const Ownership := preload("res://tools/art/art_ownership.gd")


## One animation of one direction: its frames and each frame's duration (Pixelorama's, relative to the project fps).
class Strip:
	var frames: Array[Image] = []
	var durations: Array[float] = []
	var fps: float = 0.0
	var loops: bool = true


## Palette pixel check of the run.
var _palette := ArtPalette.new()


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var id: String = args[0] if args.size() > 0 else "witch"
	var enemy: bool = FileAccess.file_exists(ENEMY_DIR % id + id + ".pxo")
	var dir: String = (ENEMY_DIR if enemy else CHARACTER_DIR) % id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "frames"))
	var strips: Dictionary[StringName, Strip] = _enemy_strips(id, dir) if enemy else _character_strips(id, dir)
	if strips.is_empty():
		quit(1)
		return
	for name: StringName in strips:
		_save_strip(strips[name].frames, dir + "frames/%s.png" % name)
	if enemy:
		Ownership.new().export_png(strips[STILL_ANIM].frames[0], dir + id + ".png")
	print("frames: %d animations -> %sframes/" % [strips.size(), dir])
	var tres: String = (ENEMY_TRES_DIR if enemy else CHARACTER_TRES_DIR) + "%s_frames.tres" % id
	if _write_sprite_frames(dir, strips, tres):
		print("sprite frames -> %s" % tres)
	else:
		print("strips not imported yet: run --import, then this build again for the .tres")
	quit(0)


## Every direction's "<tag>_<direction>" strips; empty (with the reason reported) when one cannot be read.
func _character_strips(id: String, dir: String) -> Dictionary[StringName, Strip]:
	var strips: Dictionary[StringName, Strip] = {}
	var size := Vector2i.ZERO
	for project: String in PROJECTS:
		var path: String = dir + project % id + ".pxo"
		var found: Dictionary[StringName, Strip] = _read_project(path, CHARACTER_ANIMS)
		if found.size() != CHARACTER_ANIMS.size():
			push_error("%s: cannot read it, or it has no tag for each of %s" % [path, CHARACTER_ANIMS])
			return {}
		for anim: StringName in found:
			var strip: Strip = found[anim]
			if size == Vector2i.ZERO:
				size = strip.frames[0].get_size()
			elif size != strip.frames[0].get_size():
				push_error("%s: canvas %s, the others are %s" % [path, strip.frames[0].get_size(), size])
				return {}
			strips[StringName("%s_%s" % [anim, PROJECTS[project]])] = strip
		_warn_palette(path, found)
	return strips


## One strip per animation of the enemy's export settings, from the tag of the same name.
func _enemy_strips(id: String, dir: String) -> Dictionary[StringName, Strip]:
	var settings_path: String = ENEMY_TRES_DIR + "%s_export.tres" % id
	var settings := load(settings_path) as FrameExportSettings if ResourceLoader.exists(settings_path) else null
	if settings == null or not settings.animation_fps.has(STILL_ANIM):
		push_error("%s: missing, or it lists no \"%s\" animation" % [settings_path, STILL_ANIM])
		return {}
	var anims: Array[StringName] = settings.animation_fps.keys()
	var path: String = dir + id + ".pxo"
	var strips: Dictionary[StringName, Strip] = _read_project(path, anims)
	if strips.size() != anims.size():
		push_error("%s: cannot read it, or it has no tag for each of %s" % [path, anims])
		return {}
	for anim: StringName in strips:
		strips[anim].fps = settings.animation_fps[anim]
		strips[anim].loops = anim in settings.looping
	_warn_palette(path, strips)
	return strips


func _warn_palette(path: String, strips: Dictionary[StringName, Strip]) -> void:
	var foreign: int = 0
	for anim: StringName in strips:
		for frame: Image in strips[anim].frames:
			foreign += _palette.foreign_pixels(frame)
	if foreign > 0:
		print("WARNING: %s: %d pixels (over all frames) are outside the palette" % [path.get_file(), foreign])


## The project's strips by animation name (its tags named in [param anims]), at the project's fps. Visible pixel
## layers are flattened per frame; hidden ones (the reference drawing) are left out.
func _read_project(path: String, anims: Array[StringName]) -> Dictionary[StringName, Strip]:
	var out: Dictionary[StringName, Strip] = {}
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return out
	var data: Dictionary = JSON.parse_string(zip.read_file("data.json").get_string_from_utf8())
	var size := Vector2i(int(data.size_x), int(data.size_y))
	for tag: Dictionary in data.tags:
		var anim := StringName(String(tag.name))
		if anim not in anims:
			continue
		var strip := Strip.new()
		strip.fps = float(data.fps)
		for index: int in range(int(tag.from) - 1, int(tag.to)):
			var frame: Image = _flatten(zip, data, index, size)
			if frame == null:
				zip.close()
				return {}
			strip.frames.append(frame)
			strip.durations.append(float(data.frames[index].get("duration", 1.0)))
		if not strip.frames.is_empty():
			out[anim] = strip
	zip.close()
	return out


func _flatten(zip: ZIPReader, data: Dictionary, index: int, size: Vector2i) -> Image:
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var layers: Array = data.layers
	var cels: Array = data.frames[index].cels
	for i: int in layers.size():
		var layer: Dictionary = layers[i]
		if int(layer.get("type", 0)) != 0 or not _is_shown(layers, i):
			continue
		var cel: Dictionary = cels[i]
		var cel_size: Vector2i = size
		if cel.has("image_size"):
			cel_size = str_to_var(cel.image_size)
		var offset := Vector2i.ZERO
		if cel.has("offset"):
			var nums: PackedStringArray = String(cel.offset).trim_prefix("(").trim_suffix(")").split(",")
			offset = Vector2i(int(nums[0].to_float()), int(nums[1].to_float()))
		var bytes: PackedByteArray = zip.read_file("image_data/frames/%d/layer_%d" % [index + 1, i + 1])
		if bytes.size() != cel_size.x * cel_size.y * 4:
			push_error("frame %d, layer %d: unexpected image size" % [index + 1, i + 1])
			return null
		var img := Image.create_from_data(cel_size.x, cel_size.y, false, Image.FORMAT_RGBA8, bytes)
		var opacity: float = float(layer.get("opacity", 1.0)) * float(cel.get("opacity", 1.0))
		if opacity < 1.0:
			for y: int in cel_size.y:
				for x: int in cel_size.x:
					var c: Color = img.get_pixel(x, y)
					img.set_pixel(x, y, Color(c, c.a * opacity))
		out.blend_rect(img, Rect2i(Vector2i.ZERO, cel_size), offset)
	return out


## Visible itself and in every group it sits in.
func _is_shown(layers: Array, index: int) -> bool:
	while index >= 0 and index < layers.size():
		var layer: Dictionary = layers[index]
		if not layer.get("visible", true):
			return false
		index = int(layer.get("parent", -1))
	return true


func _save_strip(frames: Array[Image], path: String) -> void:
	var frame_size: Vector2i = frames[0].get_size()
	var strip := Image.create_empty(frame_size.x * frames.size(), frame_size.y, false, Image.FORMAT_RGBA8)
	for i: int in frames.size():
		strip.blit_rect(frames[i], Rect2i(Vector2i.ZERO, frame_size), Vector2i(i * frame_size.x, 0))
	Ownership.new().export_png(strip, path)


## One animation per strip, cut into atlas frames. Only once the strips are imported.
func _write_sprite_frames(dir: String, strips: Dictionary[StringName, Strip], tres: String) -> bool:
	var sf := SpriteFrames.new()
	for name: StringName in strips:
		var strip: Strip = strips[name]
		var size: Vector2i = strip.frames[0].get_size()
		var path: String = dir + "frames/%s.png" % name
		if not ResourceLoader.exists(path):
			return false
		var texture: Texture2D = load(path)
		if texture.get_width() != size.x * strip.frames.size() or texture.get_height() != size.y:
			return false
		if not sf.has_animation(name):
			sf.add_animation(name)
		sf.set_animation_speed(name, strip.fps)
		sf.set_animation_loop(name, strip.loops)
		for i: int in strip.frames.size():
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(i * size.x, 0, size.x, size.y)
			frame.filter_clip = true
			sf.add_frame(name, frame, strip.durations[i])
	if not strips.has(&"default"):
		sf.remove_animation(&"default")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tres.get_base_dir()))
	# A rebuild keeps the file's uid: the resources that point at it do so by uid.
	var uid: int = _header_uid(tres)
	if ResourceSaver.save(sf, tres) != OK or not _write_texture_uids(tres):
		return false
	return uid == ResourceUID.INVALID_ID or ResourceSaver.set_uid(tres, uid) == OK


## Puts the strips' uids back into the saved .tres: a script run has no uid cache, so the saver leaves them out.
func _write_texture_uids(tres: String) -> bool:
	var text: String = FileAccess.get_file_as_string(tres)
	var link: RegEx = RegEx.create_from_string("\\[ext_resource type=\"Texture2D\" path=\"([^\"]+)\"")
	for found: RegExMatch in link.search_all(text):
		var import := ConfigFile.new()
		if import.load(found.get_string(1) + ".import") != OK:
			return false
		text = text.replace(found.get_string(), "[ext_resource type=\"Texture2D\" uid=\"%s\" path=\"%s\"" % [
				import.get_value("remap", "uid"), found.get_string(1)])
	var file := FileAccess.open(tres, FileAccess.WRITE)
	return file != null and file.store_string(text)


## The uid written in the header of the file at [param path] (INVALID_ID without one). Read from the text: a script
## run has no uid cache to ask.
func _header_uid(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ResourceUID.INVALID_ID
	var header: String = file.get_line()
	var from: int = header.find("uid://")
	if from < 0:
		return ResourceUID.INVALID_ID
	return ResourceUID.text_to_id(header.substr(from, header.find("\"", from) - from))
