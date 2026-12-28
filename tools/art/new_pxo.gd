extends SceneTree
## Makes a NEW Pixelorama project from PNG frames, so a drawing made by script can be retouched by hand. It never
## writes over a file: a .pxo that exists may hold the owner's work.
##   $GODOT --headless --path . -s tools/art/new_pxo.gd -- <new .pxo> <frame1.png> [frame2.png ...] [--tag=idle:1-4 ...]
## Good only when it ends with NEW_PXO_DONE. Paths from the project root or absolute.

const Ownership := preload("res://tools/art/art_ownership.gd")
const PxoWriter := preload("res://tools/art/pxo_writer.gd")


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
			tags.append(PxoWriter.tag(found.get_string(1), int(found.get_string(2)), int(found.get_string(3))))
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
	var problem: String = PxoWriter.write(target, [PxoWriter.Layer.new("Layer 1", frames)], tags)
	if problem.is_empty() and list:
		art.record(target)
	return problem


func _absolute(path: String) -> String:
	return path if path.is_absolute_path() else ProjectSettings.globalize_path("res://" + path)
