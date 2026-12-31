extends SceneTree
## What every scenery builder (forest.gd...) extends: one piece() call draws a piece and writes it as PNG and `.pxo`, clean
## and attacked by the parasite: <name>, <name>_infected_1 (light) and <name>_infected_2 (heavy).
##   $GODOT --headless --path . -s tools/art/scenery/<builder>.gd -- <empty folder outside assets/art> [part of a name]
## Good only when it ends with SCENERY_BUILT. Then check_scenery.gd, contact_sheet.gd, look, and install_locked.sh. How
## to use it: tools/art/README.md, "Draw scenery by script".

const Canvas := preload("res://tools/art/scenery/scenery_canvas.gd")
const Parasite := preload("res://tools/art/scenery/parasite.gd")
const PxoWriter := preload("res://tools/art/pxo_writer.gd")
const Ownership := preload("res://tools/art/art_ownership.gd")

var _folder: String = ""
var _only: String = ""
var _written: int = 0
var _problems: PackedStringArray = []


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or args.size() > 2 or not args[0].is_absolute_path() or args[0].begins_with("res://"):
		_problems.append("give the absolute path of a folder for the finished drawings")
	elif args[0].simplify_path().begins_with(ProjectSettings.globalize_path(Ownership.ROOT)):
		_problems.append("draw outside assets/art, then install")
	else:
		_folder = args[0].simplify_path()
		_only = args[1] if args.size() == 2 else ""
		_draw_all()
		if _written == 0:
			_problems.append("no piece is called like '%s'" % _only)
	for problem: String in _problems:
		printerr("SCENERY_REFUSED: " + problem)
	if _problems.is_empty():
		print("SCENERY_BUILT %d drawings in %s" % [_written, _folder])
	quit(0 if _problems.is_empty() else 1)


## The builder's own list of piece() and strip() calls.
func _draw_all() -> void:
	pass


## Draws a piece at its true size. [param path] is its place under assets/art/dungeon without extension
## ("walls/forest_low_wall_1"), [param draw] a func(canvas) that paints it. [param infected] false (floor tiles, shadows,
## clusters) writes the clean drawing only. [param first_name] is the path a renamed piece was first drawn under: the seed
## is the path, so with it a rebuild still gives the same picture.
func piece(path: String, size: Vector2i, draw: Callable, infected: bool = true,
		options: Parasite.Options = Parasite.Options.new(), first_name: String = "") -> void:
	if not _wanted(path):
		return
	var canvas := Canvas.new(size, hash(first_name if not first_name.is_empty() else path))
	draw.call(canvas)
	_write(path, [PxoWriter.Layer.new("Drawing", [canvas.image])])
	if not infected:
		return
	for level: int in [Parasite.LIGHT, Parasite.HEAVY]:
		var red: Image = Parasite.new().paint(canvas, level, options)
		_write("%s_infected_%d" % [path, level], [PxoWriter.Layer.new("Drawing", [canvas.image]),
				PxoWriter.Layer.new("Parasite", [red])])


## An animated piece, never infected: [param frames] pictures of [param size] side by side; [param draw] is a
## func(canvas, frame) with the frame from 0. The canvas of every frame has the same seed.
func strip(path: String, size: Vector2i, frames: int, draw: Callable) -> void:
	if not _wanted(path):
		return
	var pictures: Array[Image] = []
	for frame: int in frames:
		var canvas := Canvas.new(size, hash(path))
		draw.call(canvas, frame)
		pictures.append(canvas.image)
	_write(path, [PxoWriter.Layer.new("Drawing", pictures)])


func _wanted(path: String) -> bool:
	return _only.is_empty() or _only in path


func _write(path: String, layers: Array[PxoWriter.Layer]) -> void:
	var target: String = _folder.path_join(path)
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var size: Vector2i = layers[0].frames[0].get_size()
	var frames: int = layers[0].frames.size()
	var flat := Image.create_empty(size.x * frames, size.y, false, Image.FORMAT_RGBA8)
	for layer: PxoWriter.Layer in layers:
		for frame: int in frames:
			flat.blend_rect(layer.frames[frame], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * frame, 0))
	if flat.save_png(target + ".png") != OK:
		_problems.append("cannot write %s.png" % target)
	var problem: String = PxoWriter.write(target + ".pxo", layers)
	if not problem.is_empty():
		_problems.append(problem)
	_written += 1
