extends SceneTree
## Makes a NEW Pixelorama project from PNG frames, so a drawing made by script can be retouched by hand. It never
## writes over a file: a .pxo that exists may hold the owner's work.
##   $GODOT --headless --path . -s tools/art/new_pxo.gd -- <new .pxo> <frame1.png> [frame2.png ...] [--tag=idle:1-4 ...]
## Good only when it ends with NEW_PXO_DONE. Paths from the project root or absolute.

const Ownership := preload("res://tools/art/art_ownership.gd")
const FPS := 6.0
const TAG_COLOUR := "808080"


func _init() -> void:
	var problem: String = _make()
	if problem.is_empty():
		print("NEW_PXO_DONE")
	else:
		printerr("NEW_PXO_REFUSED: " + problem)
	quit(0 if problem.is_empty() else 1)


func _make() -> String:
	var pngs: PackedStringArray = []
	var tags: Array[Dictionary] = []
	var target: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			var found: RegExMatch = RegEx.create_from_string("^--tag=([\\w-]+):(\\d+)-(\\d+)$").search(arg)
			if found == null:
				return "a tag is --tag=<name>:<first frame>-<last frame>, from 1"
			tags.append({"name": found.get_string(1), "color": TAG_COLOUR, "from": int(found.get_string(2)),
					"to": int(found.get_string(3)), "user_data": ""})
		elif target.is_empty():
			target = _absolute(arg)
		else:
			pngs.append(_absolute(arg))
	if target.get_extension() != "pxo" or pngs.is_empty():
		return "give the new .pxo and at least one PNG"
	if FileAccess.file_exists(target):
		return "%s exists and is never overwritten: choose another name" % target
	var frames: Array[Image] = []
	for png: String in pngs:
		var image: Image = Image.load_from_file(png) if FileAccess.file_exists(png) else null
		if image == null:
			return "cannot read %s" % png
		image.convert(Image.FORMAT_RGBA8)
		if not frames.is_empty() and image.get_size() != frames[0].get_size():
			return "%s has another size than the first frame" % png
		frames.append(image)
	for tag: Dictionary in tags:
		if tag.from < 1 or tag.from > tag.to or tag.to > frames.size():
			return "tag %s is outside the %d frames" % [tag.name, frames.size()]
	# A project under assets/art is listed as Claude's, unless it joins a drawing of the owner's.
	var art := Ownership.new()
	var list: bool = art.may_write(target)
	var problem: String = _write(target, frames, tags)
	if problem.is_empty() and list:
		art.record(target)
	return problem


func _write(target: String, frames: Array[Image], tags: Array[Dictionary]) -> String:
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var zip := ZIPPacker.new()
	if zip.open(target) != OK:
		return "cannot write %s" % target
	var size: Vector2i = frames[0].get_size()
	_add(zip, "data.json", JSON.stringify(_project(size, frames.size(), tags)).to_utf8_buffer())
	_add(zip, "mimetype", "application/x-pixelorama".to_utf8_buffer())
	_add(zip, "preview.png", frames[0].save_png_to_buffer())
	for i: int in frames.size():
		_add(zip, "image_data/frames/%d/layer_1" % (i + 1), frames[i].get_data())
	zip.close()
	return ""


func _project(size: Vector2i, count: int, tags: Array[Dictionary]) -> Dictionary:
	var cels: Array = [{"opacity": 1.0, "z_index": 0, "offset": "(0, 0)", "image_size": var_to_str(size)}]
	var frames: Array = []
	for _i: int in count:
		frames.append({"cels": cels, "duration": 1.0})
	return {
		"pixelorama_version": "v1.2.5-stable", "pxo_version": 8, "color_mode": Image.FORMAT_RGBA8,
		"size_x": size.x, "size_y": size.y, "fps": FPS, "frames": frames, "tags": tags,
		"layers": [{"name": "Layer 1", "type": 0, "visible": true, "locked": false, "opacity": 1.0, "parent": -1,
				"blend_mode": 0, "clipping_mask": false, "new_cels_linked": false}],
		"brushes": [], "guides": [], "palettes": [], "reference_images": [], "tilesets": [], "symmetry_points": [],
	}


func _add(zip: ZIPPacker, path: String, bytes: PackedByteArray) -> void:
	zip.start_file(path)
	zip.write_file(bytes)
	zip.close_file()


func _absolute(path: String) -> String:
	return path if path.is_absolute_path() else ProjectSettings.globalize_path("res://" + path)
