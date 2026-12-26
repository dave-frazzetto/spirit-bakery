extends SceneTree
## Exports a walking character's frames from its Pixelorama projects, one per drawn direction, into one strip per
## animation and direction plus the SpriteFrames the game plays. It only READS the .pxo files (they are retouched by
## hand). See README.md. Run (build.sh does all three): this script, --import, this script again for the .tres.

const ART_DIR := "res://assets/art/characters/%s/"
const TRES_DIR := "res://data/world/sprites/"
## Project file (without .pxo, "%s" is the character id) -> drawn direction name.
const PROJECTS: Dictionary[String, StringName] = {
	"%s_main": &"front",
	"%s_front_side": &"front_side",
	"%s_side": &"side",
	"%s_back_side": &"back_side",
	"%s_back": &"back",
}
const ANIMS: Array[StringName] = [&"idle", &"walk"]
const ArtPalette := preload("res://tools/art/art_palette.gd")


## One animation of one direction: its frames and each frame's duration (Pixelorama's, relative to the project fps).
class Strip:
	var frames: Array[Image] = []
	var durations: Array[float] = []
	var fps: float = 0.0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var id: String = args[0] if args.size() > 0 else "witch"
	var dir: String = ART_DIR % id
	var palette := ArtPalette.new()
	var strips: Dictionary[StringName, Strip] = {}
	var size := Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "frames"))
	for project: String in PROJECTS:
		var path: String = dir + project % id + ".pxo"
		var found: Dictionary[StringName, Strip] = _read_project(path)
		if found.size() != ANIMS.size():
			push_error("%s: cannot read it, or it has no tag for each of %s" % [path, ANIMS])
			quit(1)
			return
		var foreign: int = 0
		for anim: StringName in found:
			var strip: Strip = found[anim]
			if size == Vector2i.ZERO:
				size = strip.frames[0].get_size()
			elif size != strip.frames[0].get_size():
				push_error("%s: canvas %s, the others are %s" % [path, strip.frames[0].get_size(), size])
				quit(1)
				return
			for frame: Image in strip.frames:
				foreign += palette.foreign_pixels(frame)
			var name := StringName("%s_%s" % [anim, PROJECTS[project]])
			strips[name] = strip
			_save_strip(strip.frames, dir + "frames/%s.png" % name)
		if foreign > 0:
			print("WARNING: %s: %d pixels (over all frames) are outside the palette" % [path.get_file(), foreign])
	print("frames: %d animations -> %sframes/" % [strips.size(), dir])
	if _write_sprite_frames(id, dir, strips, size):
		print("sprite frames -> %s%s_frames.tres" % [TRES_DIR, id])
	else:
		print("strips not imported yet: run --import, then this build again for the .tres")
	quit(0)


## The project's strips by animation name (its tags "idle" and "walk"). Visible pixel layers are flattened per
## frame; hidden ones (the reference drawing) are left out.
func _read_project(path: String) -> Dictionary[StringName, Strip]:
	var out: Dictionary[StringName, Strip] = {}
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return out
	var data: Dictionary = JSON.parse_string(zip.read_file("data.json").get_string_from_utf8())
	var size := Vector2i(int(data.size_x), int(data.size_y))
	for tag: Dictionary in data.tags:
		var anim := StringName(String(tag.name))
		if anim not in ANIMS:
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
	strip.save_png(path)


## One looping animation per strip, cut into atlas frames. Only once the strips are imported.
func _write_sprite_frames(id: String, dir: String, strips: Dictionary[StringName, Strip], size: Vector2i) -> bool:
	var sf := SpriteFrames.new()
	for name: StringName in strips:
		var strip: Strip = strips[name]
		var path: String = dir + "frames/%s.png" % name
		if not ResourceLoader.exists(path):
			return false
		var texture: Texture2D = load(path)
		if texture.get_width() != size.x * strip.frames.size() or texture.get_height() != size.y:
			return false
		sf.add_animation(name)
		sf.set_animation_speed(name, strip.fps)
		sf.set_animation_loop(name, true)
		for i: int in strip.frames.size():
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(i * size.x, 0, size.x, size.y)
			frame.filter_clip = true
			sf.add_frame(name, frame, strip.durations[i])
	sf.remove_animation(&"default")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TRES_DIR))
	return ResourceSaver.save(sf, TRES_DIR + "%s_frames.tres" % id) == OK
