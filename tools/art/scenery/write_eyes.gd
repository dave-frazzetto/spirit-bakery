extends SceneTree
## Finds the parasite's eyes in every drawing of the dungeon's scenery, pixel for pixel, and writes their places into its
## SceneryArt (`eyes`), so the game can make them blink. Run it after drawing or redrawing an infected piece, whoever drew it.
##   $GODOT --headless --path . -s tools/art/scenery/write_eyes.gd
## It changes only `eyes` lines in data/dungeon. Good only when it ends with EYES_WRITTEN.

const ParasiteEye := preload("res://tools/art/scenery/parasite_eye.gd")
const DIR := "res://data/dungeon"


func _init() -> void:
	var counts: PackedInt32Array = [0, 0, 0]
	var changed: int = 0
	for file: String in _files(DIR):
		var art := load(file) as SceneryArt
		if art == null or art.is_placeholder():
			continue
		var image: Image = Image.load_from_file(ProjectSettings.globalize_path(art.eyed_texture().resource_path))
		image.convert(Image.FORMAT_RGBA8)
		var eyes: Array[Vector3i] = ParasiteEye.find(image)
		for eye: Vector3i in eyes:
			counts[eye.z] += 1
		if eyes == art.eyes:
			continue
		_write(file, eyes)
		changed += 1
		print("%s: %s" % [file.get_file(), eyes])
	print("EYES_WRITTEN: %d small, %d medium, %d large; %d resources changed" % [counts[0], counts[1], counts[2], changed])
	quit()


static func _files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == "tres" and FileAccess.get_file_as_string(dir.path_join(file)).contains("script_class=\"SceneryArt\""):
			out.append(dir.path_join(file))
	for folder: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(folder)))
	return out


## As text: saving the resource would rewrite its ids.
static func _write(file: String, eyes: Array[Vector3i]) -> void:
	var text: String = RegEx.create_from_string("(?m)^eyes = .*\\n").sub(FileAccess.get_file_as_string(file), "")
	if not eyes.is_empty():
		var places: PackedStringArray = []
		for eye: Vector3i in eyes:
			places.append("Vector3i(%d, %d, %d)" % [eye.x, eye.y, eye.z])
		text = text.strip_edges(false, true) + "\neyes = Array[Vector3i]([%s])\n" % ", ".join(places)
	var out := FileAccess.open(file, FileAccess.WRITE)
	out.store_string(text)
	out.close()
