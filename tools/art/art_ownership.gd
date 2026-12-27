extends RefCounted
## Whose every drawing under assets/art is (ADR `art-ownership-is-a-list-of-fingerprints-of-the-files-claude-drew`).
## The list holds a content hash of each file Claude drew; a file that no longer matches, or is not listed, is the
## owner's and no tool writes over it. A PNG and the `.pxo` it comes from are one piece: a change to either makes
## the whole piece the owner's. Node-free; the command is `claude_art.gd`, the report `art_report.gd`.

## NEW: no file of the piece exists. LFS_POINTER: the checkout has no real content to compare.
enum Owner { NEW, CLAUDE, OWNER, LFS_POINTER }

const ROOT := "res://assets/art"
const LIST_PATH := "res://tools/art/claude_art.txt"
## The pieces Claude is redrawing right now (`begin` ... `register`): local, never committed.
const OPEN_PATH := "res://.godot/claude_art_open.txt"
const EXTENSIONS: PackedStringArray = ["png", "pxo"]
const LFS_HEADER := "version https://git-lfs.github.com/spec/"
const LFS_HELP := "this checkout holds Git LFS pointers, not the drawings: run `git lfs pull`"
const LIST_HEADER := "# The drawings Claude made: fingerprint (SHA-256) and file under assets/art. A file that no longer matches is the\n# owner's. Written by tools/art/claude_art.gd and the art builders; never edit by hand.\n"

var _root: String
var _list_path: String
var _open_path: String
## File (relative to the root) -> fingerprint.
var _listed: Dictionary[String, String] = {}
## Piece -> true.
var _open: Dictionary[String, bool] = {}
## Says whether a file is already in git's last commit (a test passes its own).
var is_committed: Callable = _in_last_commit


func _init(root: String = ROOT, list_path: String = LIST_PATH, open_path: String = OPEN_PATH) -> void:
	_root = root.trim_suffix("/")
	_list_path = list_path
	_open_path = open_path
	for line: String in _lines(_list_path):
		var parts: PackedStringArray = line.split("  ", false, 1)
		if parts.size() == 2:
			_listed[parts[1]] = parts[0]
	for line: String in _lines(_open_path):
		_open[line] = true


## [param path] (res://, from the project root, absolute or already relative) as a path under the root.
func relative(path: String) -> String:
	var found: String = path
	if found.is_absolute_path() and not found.begins_with("res://") and not found.begins_with("user://"):
		found = ProjectSettings.localize_path(found)
	for prefix: String in [_root + "/", _root.trim_prefix("res://") + "/"]:
		found = found.trim_prefix(prefix)
	return found


## The piece a file belongs to: its path without extension, except that generated frames belong to the drawing they
## are exported from (see character_frames/README.md).
static func piece_of(file: String) -> String:
	var folder: String = file.get_base_dir()
	if folder.get_file() == "frames":
		var owner_dir: String = folder.get_base_dir()
		var id: String = owner_dir.get_file()
		if owner_dir.begins_with("enemies/"):
			return "%s/%s" % [owner_dir, id]
		if owner_dir.begins_with("characters/"):
			var direction: String = file.get_file().get_basename().get_slice("_", 0)
			direction = file.get_file().get_basename().trim_prefix(direction + "_")
			return "%s/%s_%s" % [owner_dir, id, "main" if direction == "front" else direction]
	return file.get_basename()


## The piece's files that exist.
func files_of(piece: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var folder: String = piece.get_base_dir()
	for dir: String in [folder, folder.path_join("frames")]:
		var at: String = _root.path_join(dir)
		if not DirAccess.dir_exists_absolute(at):
			continue
		for name: String in DirAccess.get_files_at(at):
			var file: String = dir.path_join(name)
			if name.get_extension() in EXTENSIONS and piece_of(file) == piece:
				out.append(file)
	return out


## True when the file is listed and still holds what Claude drew.
func matches(file: String) -> bool:
	var at: String = _root.path_join(file)
	return _listed.has(file) and FileAccess.file_exists(at) and FileAccess.get_sha256(at) == _listed[file]


func is_lfs_pointer(file: String) -> bool:
	var reader := FileAccess.open(_root.path_join(file), FileAccess.READ)
	return reader != null and reader.get_buffer(LFS_HEADER.length()).get_string_from_ascii() == LFS_HEADER


## Whose the piece of [param file] is.
func owner_of(file: String) -> Owner:
	var files: PackedStringArray = files_of(piece_of(file))
	if files.is_empty():
		return Owner.NEW
	for member: String in files:
		if is_lfs_pointer(member):
			return Owner.LFS_POINTER
	for member: String in files:
		if not matches(member):
			return Owner.OWNER
	return Owner.CLAUDE


## Listed files that are gone.
func gone() -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in _listed:
		if not FileAccess.file_exists(_root.path_join(file)):
			out.append(file)
	return out


## True when a tool may write the piece of [param file]: it is new, Claude's, or being redrawn.
func may_write(file: String) -> bool:
	return _open.has(piece_of(file)) or owner_of(file) in [Owner.NEW, Owner.CLAUDE]


## Call BEFORE redrawing a drawing of Claude's (or drawing a new one). Returns the files refused.
func begin(files: PackedStringArray, owner_asked: bool = false) -> PackedStringArray:
	var refused: PackedStringArray = []
	for file: String in files:
		if owner_asked or may_write(file):
			_open[piece_of(file)] = true
		else:
			refused.append(file)
	_save_open()
	return refused


## Call AFTER drawing: fingerprints every file of each piece. Accepted: a piece opened with `begin`, a brand new one
## (nothing listed, nothing committed) or one that still matches. Returns the files refused.
func register(files: PackedStringArray, owner_asked: bool = false) -> PackedStringArray:
	var refused: PackedStringArray = []
	for file: String in files:
		var piece: String = piece_of(file)
		var members: PackedStringArray = files_of(piece)
		var pointer: bool = false
		for member: String in members:
			pointer = pointer or is_lfs_pointer(member)
		if members.is_empty() or pointer or not (owner_asked or _open.has(piece) or owner_of(file) == Owner.CLAUDE
				or _is_brand_new(members)):
			refused.append(file)
			continue
		for listed: String in _listed.keys():
			if piece_of(listed) == piece:
				_listed.erase(listed)
		for member: String in members:
			_listed[member] = FileAccess.get_sha256(_root.path_join(member))
		_open.erase(piece)
	_save_list()
	_save_open()
	return refused


## Saves a drawing made by script, unless the file is the owner's.
func save_png(image: Image, path: String) -> Error:
	var file: String = relative(path)
	if _holds(file, image):
		return OK
	if not may_write(file):
		push_error("%s is the owner's drawing: left alone (tools/art/claude_art.gd -- begin --owner-asked)" % path)
		return ERR_FILE_NO_PERMISSION
	var error: Error = image.save_png(_root.path_join(file))
	if error == OK:
		_record(file)
	return error


## Saves a frame exported from a `.pxo`. The frames of the owner's drawing are written too (that is how their change
## reaches the game); a PNG retouched by hand beside an unchanged drawing of Claude's is not.
func export_png(image: Image, path: String) -> Error:
	var file: String = relative(path)
	if _holds(file, image):
		return OK
	var piece: String = piece_of(file)
	var claude_drawing: bool = matches(piece + ".pxo")
	var ours: bool = _open.has(piece) or (claude_drawing and may_write(file))
	if FileAccess.file_exists(_root.path_join(file)) and not ours:
		if claude_drawing:
			push_error("%s was changed by hand: left alone (put the change in %s.pxo)" % [path, piece])
			return ERR_FILE_NO_PERMISSION
		print("replaced from %s.pxo: %s" % [piece, path])
	var error: Error = image.save_png(_root.path_join(file))
	if error == OK and ours:
		_record(file)
	return error


## True when the file already shows exactly [param image]: nothing to write.
func _holds(file: String, image: Image) -> bool:
	var at: String = _root.path_join(file)
	if not FileAccess.file_exists(at) or is_lfs_pointer(file):
		return false
	var old: Image = Image.load_from_file(ProjectSettings.globalize_path(at))
	if old == null or old.get_size() != image.get_size():
		return false
	var new: Image = image.duplicate()
	old.convert(Image.FORMAT_RGBA8)
	new.convert(Image.FORMAT_RGBA8)
	return old.get_data() == new.get_data()


func _is_brand_new(members: PackedStringArray) -> bool:
	for member: String in members:
		if _listed.has(member) or is_committed.call(_root.path_join(member)):
			return false
	return true


func _in_last_commit(path: String) -> bool:
	var at: String = ProjectSettings.globalize_path(path)
	return OS.execute("git", ["-C", at.get_base_dir(), "cat-file", "-e", "HEAD:./" + at.get_file()], [], true) == 0


func _record(file: String) -> void:
	_listed[file] = FileAccess.get_sha256(_root.path_join(file))
	_save_list()


func _save_list() -> void:
	var files: Array[String] = _listed.keys()
	files.sort()
	var text: String = LIST_HEADER
	for file: String in files:
		text += "%s  %s\n" % [_listed[file], file]
	FileAccess.open(_list_path, FileAccess.WRITE).store_string(text)


func _save_open() -> void:
	DirAccess.make_dir_recursive_absolute(_open_path.get_base_dir())
	var writer := FileAccess.open(_open_path, FileAccess.WRITE)
	for piece: String in _open:
		writer.store_line(piece)


static func _lines(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if FileAccess.file_exists(path):
		for line: String in FileAccess.get_file_as_string(path).split("\n", false):
			if not line.begins_with("#"):
				out.append(line.strip_edges())
	return out
