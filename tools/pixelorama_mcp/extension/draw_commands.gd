extends RefCounted
## Carries out the checked commands in Pixelorama 1.2.5 (extension API 10). Every change goes through Pixelorama's undo.
## Two promises to the owner: only projects made or opened here can be changed, and a file is only ever replaced when
## this connector wrote it itself and nobody touched it since. The cel, undo and layer code comes from pix-MCP.

const MAX_LAYERS := 64
const MAX_FRAMES := 200
const MAX_PXO_BYTES := 20971520
const MAX_VIEW := 2048
const DEFAULT_SCALE := 8
const TAG_COLOUR := Color.GRAY
const SYMBOLS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#$%&*+=?!"
## Values Pixelorama would turn into objects or load from disk when it opens a project (`str_to_var`).
const DANGEROUS := "(?i)(object|resource)\\s*\\("

var _api: Node
## Handle -> the project's instance id, for the projects made or opened here.
var _ours: Dictionary[String, int] = {}
var _next: int = 1
## Absolute path -> SHA-256 of the file as this connector last wrote it.
var _written: Dictionary[String, String] = {}


func _init(api: Node) -> void:
	_api = api


## The answer's fields, or {"error"}. Commands and parameters are already checked by command_table.gd.
func run(command: String, params: Dictionary) -> Dictionary:
	match command:
		"status":
			return {"pixelorama": _api.general.get_pixelorama_version(), "read": "assets/art, concept_art", "write": "assets/art"}
		"list_projects":
			return _list()
		"new_project":
			return _new_project(params)
		"open_project":
			return _open_project(params.path)
	var project: Object = _project(params.project)
	if project == null:
		return {"error": "no project of this connector has that handle"}
	if params.get("layer", 0) >= project.layers.size():
		return {"error": "the project has %d layers" % project.layers.size()}
	for key: String in ["frame", "copy_of", "from_frame", "to_frame"]:
		if params.get(key, 0) >= project.frames.size():
			return {"error": "the project has %d frames" % project.frames.size()}
	if _api.project.current_project != project:
		_api.project.current_project = project
	match command:
		"project_info":
			return _info(project)
		"add_layer":
			return _add_layer(project, params.name)
		"set_layer_visible":
			project.layers[params.layer].visible = params.visible
			project.has_changed = true
			_redraw()
			return _info(project)
		"add_frame":
			return _add_frame(project, params.get("copy_of", -1))
		"add_tag":
			return _add_tag(project, params)
		"draw_grid":
			return _draw_grid(project, params)
		"fill_rect":
			return _fill_rect(project, params)
		"undo":
			project.commit_undo()
			return _info(project)
		"redo":
			project.commit_redo()
			return _info(project)
		"read_pixels":
			return _read_pixels(project, params)
		"view":
			return _view(project, params)
		"save_project":
			return _save_project(project, params.path)
		"export_png":
			return _export_png(project, params)
	return {"error": "unknown command"}


# --- projects -------------------------------------------------------------------------------------------------------

func _project(handle: String) -> Object:
	for project: Object in _api.general.get_global().projects:
		if _ours.get(handle, 0) == project.get_instance_id():
			return project
	return null


func _adopt(project: Object) -> Dictionary:
	var handle: String = "p%d" % _next
	_next += 1
	_ours[handle] = project.get_instance_id()
	return _info(project)


func _handle_of(project: Object) -> String:
	var found: Variant = _ours.find_key(project.get_instance_id())
	return "" if found == null else found


func _list() -> Dictionary:
	var out: Array[Dictionary] = []
	for project: Object in _api.general.get_global().projects:
		var handle: String = _handle_of(project)
		out.append({"name": project.name, "claude": not handle.is_empty(), "project": handle,
				"width": project.size.x, "height": project.size.y})
	return {"projects": out}


func _info(project: Object) -> Dictionary:
	var layers: Array[Dictionary] = []
	for layer: Object in project.layers:
		layers.append({"name": layer.name, "visible": layer.visible, "locked": layer.locked})
	var tags: Array[Dictionary] = []
	for tag: Object in project.animation_tags:
		tags.append({"name": tag.name, "from_frame": tag.from - 1, "to_frame": tag.to - 1})
	return {"project": _handle_of(project), "name": project.name, "width": project.size.x, "height": project.size.y,
			"frames": project.frames.size(), "layers": layers, "tags": tags, "unsaved": project.has_changed}


func _new_project(params: Dictionary) -> Dictionary:
	var frames: Array = Array([], TYPE_OBJECT, &"RefCounted", load("res://src/Classes/Frame.gd"))
	var project: Object = _api.project.new_project(frames, params.name, Vector2(params.width, params.height))
	_api.project.current_project = project
	return _adopt(project)


## Opened as a copy: the tab has no file to save to, so neither Claude nor a stray Ctrl+S replaces the original.
func _open_project(path: String) -> Dictionary:
	var refused: String = _refuse_pxo(path)
	if not refused.is_empty():
		return {"error": refused}
	var projects: Array = _api.general.get_global().projects
	var before: int = projects.size()
	_api.import.open_save_autoload().open_pxo_file(path, false, false)
	if projects.size() != before + 1:
		return {"error": "Pixelorama could not open the file"}
	var project: Object = projects[-1]
	project.save_path = ""
	return _adopt(project)


## A project file can carry 3D scenes and serialised objects that Pixelorama loads, which is another way to run code.
## Only plain drawings are opened.
func _refuse_pxo(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_PXO_BYTES:
		return "the file cannot be read or is too large"
	file.close()
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return "not a Pixelorama 1.x project"
	for entry: String in zip.get_files():
		if entry != "data.json" and entry != "mimetype" and entry != "preview.png" and not entry.begins_with("image_data/"):
			zip.close()
			return "the project holds more than drawings (%s)" % entry.left(40)
	var parsed: Variant = JSON.parse_string(zip.read_file("data.json").get_string_from_utf8())
	zip.close()
	if not parsed is Dictionary or not parsed.get("layers") is Array or not parsed.get("frames") is Array:
		return "not a Pixelorama 1.x project"
	if int(parsed.get("size_x", 0)) not in range(1, 1025) or int(parsed.get("size_y", 0)) not in range(1, 1025) \
			or parsed.layers.size() > MAX_LAYERS or parsed.frames.size() > MAX_FRAMES:
		return "the project is too large"
	if int(parsed.get("color_mode", -1)) != Image.FORMAT_RGBA8:
		return "only RGBA projects"
	for layer: Variant in parsed.layers:
		# 0 is a pixel layer, 1 a group.
		if not layer is Dictionary or int(layer.get("type", 0)) not in [0, 1] or not layer.get("effects", []).is_empty():
			return "only pixel and group layers without effects"
	return "the project holds serialised objects" if _has_objects(parsed, RegEx.create_from_string(DANGEROUS)) else ""


func _has_objects(value: Variant, dangerous: RegEx) -> bool:
	if value is String:
		return dangerous.search(value) != null
	if value is Array:
		return value.any(_has_objects.bind(dangerous))
	if value is Dictionary:
		return value.keys().any(_has_objects.bind(dangerous)) or value.values().any(_has_objects.bind(dangerous))
	return false


# --- layers, frames, tags -------------------------------------------------------------------------------------------

func _add_layer(project: Object, name: String) -> Dictionary:
	var at: int = project.layers.size()
	if at >= MAX_LAYERS:
		return {"error": "at most %d layers" % MAX_LAYERS}
	var layer: Object = (load("res://src/Classes/Layers/PixelLayer.gd") as GDScript).new(project, name)
	var cels: Array = []
	for _frame: Object in project.frames:
		cels.append(layer.new_empty_cel())
	var undo: UndoRedo = project.undo_redo
	var current := Vector2i(project.current_frame, project.current_layer)
	undo.create_action("Add Layer")
	undo.add_do_method(project.add_layers.bind([layer], PackedInt32Array([at]), [cels]))
	undo.add_do_method(project.change_cel.bind(current.x, at))
	undo.add_undo_method(project.remove_layers.bind(PackedInt32Array([at])))
	undo.add_undo_method(project.change_cel.bind(current.x, current.y))
	_commit(undo)
	return _info(project)


func _add_frame(project: Object, copy_of: int) -> Dictionary:
	var at: int = project.frames.size()
	if at >= MAX_FRAMES:
		return {"error": "at most %d frames" % MAX_FRAMES}
	var frame: Object = project.new_empty_frame()
	if copy_of >= 0:
		var source: Object = project.frames[copy_of]
		frame = (source.get_script() as GDScript).new()
		frame.duration = source.duration
		for cel: Object in source.cels:
			var copy: Object = cel.duplicate_cel()
			copy.set_content(cel.copy_content())
			frame.cels.append(copy)
	var undo: UndoRedo = project.undo_redo
	undo.create_action("Add Frame")
	undo.add_do_method(project.add_frames.bind([frame], PackedInt32Array([at])))
	undo.add_do_method(project.change_cel.bind(at))
	undo.add_undo_method(project.remove_frames.bind(PackedInt32Array([at])))
	undo.add_undo_method(project.change_cel.bind(project.current_frame))
	_commit(undo)
	return _info(project)


func _add_tag(project: Object, params: Dictionary) -> Dictionary:
	if params.from_frame > params.to_frame:
		return {"error": "from_frame is after to_frame"}
	var tags: Array = project.animation_tags.duplicate()
	for i: int in tags.size():
		if tags[i].name == params.name:
			return {"error": "there is already a tag of that name"}
		tags[i] = tags[i].duplicate()
	var tag_class := load("res://src/Classes/AnimationTag.gd") as GDScript
	tags.append(tag_class.new(params.name, TAG_COLOUR, params.from_frame + 1, params.to_frame + 1))
	var undo: UndoRedo = project.undo_redo
	undo.create_action("Add Tag")
	undo.add_do_property(project, "animation_tags", tags)
	undo.add_undo_property(project, "animation_tags", project.animation_tags)
	_commit(undo)
	return _info(project)


func _commit(undo: UndoRedo) -> void:
	var global: Node = _api.general.get_global()
	undo.add_do_method(global.undo_or_redo.bind(false))
	undo.add_undo_method(global.undo_or_redo.bind(true))
	undo.commit_action()


# --- pixels ---------------------------------------------------------------------------------------------------------

func _draw_grid(project: Object, params: Dictionary) -> Dictionary:
	var rows: Array = params.rows
	if params.y + rows.size() > project.size.y:
		return {"error": "the rows go below the canvas"}
	for row: String in rows:
		if params.x + row.length() > project.size.x:
			return {"error": "a row goes past the right edge of the canvas"}
		for character: String in row:
			if character != " " and not params.colours.has(character):
				return {"error": "the character '%s' has no colour" % character}
	var refused: String = _refuse_cel(project, params)
	if not refused.is_empty():
		return {"error": refused}
	var image: Image = _canvas_image(project, params)
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] != " ":
				image.set_pixel(params.x + x, params.y + y, params.colours[rows[y][x]])
	_commit_image(project, params, image)
	return {"drawn": true}


func _fill_rect(project: Object, params: Dictionary) -> Dictionary:
	var rect := Rect2i(params.x, params.y, params.width, params.height)
	if not Rect2i(Vector2i.ZERO, project.size).encloses(rect):
		return {"error": "the rectangle goes outside the canvas"}
	var refused: String = _refuse_cel(project, params)
	if not refused.is_empty():
		return {"error": refused}
	var image: Image = _canvas_image(project, params)
	image.fill_rect(rect, params.colour)
	_commit_image(project, params, image)
	return {"drawn": true}


func _refuse_cel(project: Object, params: Dictionary) -> String:
	if project.frames[params.frame].cels[params.layer].get_class_name() != "PixelCel":
		return "that is not a pixel layer"
	return "the layer is locked" if project.layers[params.layer].is_locked_in_hierarchy() else ""


## A cel keeps only its used part and an offset; this is it on a canvas-sized image.
func _canvas_image(project: Object, params: Dictionary) -> Image:
	var cel: Object = project.frames[params.frame].cels[params.layer]
	var out := Image.create_empty(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	var source: Image = cel.get_image()
	out.blit_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), cel.offset)
	return out


func _commit_image(project: Object, params: Dictionary, image: Image) -> void:
	var cel: Object = project.frames[params.frame].cels[params.layer]
	var undo: UndoRedo = project.undo_redo
	var before: Dictionary = _undo_data(cel)
	cel.ensure_canvas_rect_in_bounds(Vector2i.ZERO, project.size)
	cel.get_image().blit_rect(image, Rect2i(Vector2i.ZERO, project.size), -cel.offset)
	cel.shrink_to_content()
	# "Draw" is the action name for which Pixelorama refreshes the cel's texture.
	undo.create_action("Draw")
	project.deserialize_cel_undo_data(_undo_data(cel), before)
	for undoing: bool in [false, true]:
		var steps: Array[Callable] = [project.change_cel.bind(params.frame, params.layer), cel.update_texture,
				_api.general.get_global().undo_or_redo.bind(undoing, params.frame, params.layer, project)]
		for step: Callable in steps:
			if undoing:
				undo.add_undo_method(step)
			else:
				undo.add_do_method(step)
	undo.commit_action()
	_redraw()


func _undo_data(cel: Object) -> Dictionary:
	var data: Dictionary = {cel: {"offset": cel.offset}}
	cel.get_image().add_data_to_dictionary(data)
	return data


func _redraw() -> void:
	var canvas: Node = _api.general.get_canvas()
	canvas.set("update_all_layers", true)
	canvas.queue_redraw()


func _read_pixels(project: Object, params: Dictionary) -> Dictionary:
	var rect := Rect2i(params.x, params.y, params.width, params.height)
	if not Rect2i(Vector2i.ZERO, project.size).encloses(rect):
		return {"error": "the block goes outside the canvas"}
	if project.frames[params.frame].cels[params.layer].get_class_name() != "PixelCel":
		return {"error": "that is not a pixel layer"}
	var image: Image = _canvas_image(project, params)
	var symbols: Dictionary[String, String] = {}
	var rows: PackedStringArray = []
	for y: int in range(rect.position.y, rect.end.y):
		var row: String = ""
		for x: int in range(rect.position.x, rect.end.x):
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a8 == 0:
				row += "."
				continue
			var hex: String = "#" + pixel.to_html(pixel.a8 < 255)
			if not symbols.has(hex):
				if symbols.size() == SYMBOLS.length():
					return {"error": "too many colours in the block: read a smaller one"}
				symbols[hex] = SYMBOLS[symbols.size()]
			row += symbols[hex]
		rows.append(row)
	var colours: Dictionary[String, String] = {}
	for hex: String in symbols:
		colours[symbols[hex]] = hex
	return {"rows": rows, "colours": colours}


# --- pictures and files ---------------------------------------------------------------------------------------------

func _flat(project: Object, frame: int) -> Image:
	var image: Image = project.new_empty_image()
	_api.general.get_drawing_algos().blend_layers(image, project.frames[frame], Vector2i.ZERO, project)
	return image


func _view(project: Object, params: Dictionary) -> Dictionary:
	var image: Image = _flat(project, params.frame)
	var largest: int = maxi(1, floori(MAX_VIEW / float(maxi(project.size.x, project.size.y))))
	var scale: int = mini(params.get("scale", DEFAULT_SCALE), largest)
	image.resize(image.get_width() * scale, image.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return {"png_base64": Marshalls.raw_to_base64(image.save_png_to_buffer()), "scale": scale}


## Why [param path] must not be written; empty when it is new or this connector's own untouched work.
func _refuse_write(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	if _written.get(path, "") == FileAccess.get_sha256(path):
		return ""
	return "there is already a file there that this connector did not write, or that was changed since: use a new name"


func _save_project(project: Object, path: String) -> Dictionary:
	var refused: String = _refuse_write(path)
	# Pixelorama replaces a file through a temporary "<path>1".
	if refused.is_empty() and FileAccess.file_exists(path + "1"):
		refused = "there is a file %s1 in the way" % path.get_file()
	if not refused.is_empty():
		return {"error": refused}
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if not _api.import.open_save_autoload().save_pxo_file(path, false, project):
		return {"error": "Pixelorama could not save the file"}
	return _wrote(path)


func _export_png(project: Object, params: Dictionary) -> Dictionary:
	var refused: String = _refuse_write(params.path)
	if not refused.is_empty():
		return {"error": refused}
	DirAccess.make_dir_recursive_absolute(params.path.get_base_dir())
	if _flat(project, params.frame).save_png(params.path) != OK:
		return {"error": "the file could not be written"}
	return _wrote(params.path)


func _wrote(path: String) -> Dictionary:
	_written[path] = FileAccess.get_sha256(path)
	return {"saved": path.get_file(), "bytes": FileAccess.get_file_as_bytes(path).size()}
