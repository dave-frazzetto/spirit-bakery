extends RefCounted
## Writes a Pixelorama project, so a drawing made by script can be retouched by hand. It writes over what is there:
## whose the file is, is for the caller to ask (new_pxo.gd refuses, the scenery builders write only outside assets/art).

const FPS := 6.0
const TAG_COLOUR := "808080"


## One layer of a project, bottom first: a picture per frame, all of one size.
class Layer:
	var name: String
	var frames: Array[Image]

	func _init(layer_name: String, pictures: Array[Image]) -> void:
		name = layer_name
		frames = pictures


static func tag(name: String, from: int, to: int) -> Dictionary:
	return {"name": name, "color": TAG_COLOUR, "from": from, "to": to, "user_data": ""}


## Writes [param layers] (RGBA8, equally many frames in each) to [param target], an absolute path. Returns why not, "" when done.
static func write(target: String, layers: Array[Layer], tags: Array[Dictionary] = []) -> String:
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var zip := ZIPPacker.new()
	if zip.open(target) != OK:
		return "cannot write %s" % target
	var size: Vector2i = layers[0].frames[0].get_size()
	var preview: Image = layers[0].frames[0].duplicate()
	for i: int in range(1, layers.size()):
		preview.blend_rect(layers[i].frames[0], Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	_add(zip, "data.json", JSON.stringify(_project(size, layers, tags)).to_utf8_buffer())
	_add(zip, "mimetype", "application/x-pixelorama".to_utf8_buffer())
	_add(zip, "preview.png", preview.save_png_to_buffer())
	for frame: int in layers[0].frames.size():
		for layer: int in layers.size():
			_add(zip, "image_data/frames/%d/layer_%d" % [frame + 1, layer + 1], layers[layer].frames[frame].get_data())
	zip.close()
	return ""


static func _project(size: Vector2i, layers: Array[Layer], tags: Array[Dictionary]) -> Dictionary:
	var cels: Array = []
	var shown: Array = []
	for layer: Layer in layers:
		cels.append({"opacity": 1.0, "z_index": 0, "offset": "(0, 0)", "image_size": var_to_str(size)})
		shown.append({"name": layer.name, "type": 0, "visible": true, "locked": false, "opacity": 1.0, "parent": -1,
				"blend_mode": 0, "clipping_mask": false, "new_cels_linked": false})
	var frames: Array = []
	for _i: int in layers[0].frames.size():
		frames.append({"cels": cels, "duration": 1.0})
	return {
		"pixelorama_version": "v1.2.5-stable", "pxo_version": 8, "color_mode": Image.FORMAT_RGBA8,
		"size_x": size.x, "size_y": size.y, "fps": FPS, "frames": frames, "tags": tags, "layers": shown,
		"brushes": [], "guides": [], "palettes": [], "reference_images": [], "tilesets": [], "symmetry_points": [],
	}


static func _add(zip: ZIPPacker, path: String, bytes: PackedByteArray) -> void:
	zip.start_file(path)
	zip.write_file(bytes)
	zip.close_file()
