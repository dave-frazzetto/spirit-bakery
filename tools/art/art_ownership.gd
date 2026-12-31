extends RefCounted
## Whose every drawing under assets/art is (ADR `art-ownership-is-a-list-of-fingerprints-of-the-files-claude-drew`).
## The list holds a content hash of each file Claude drew; a file that no longer matches, or is not listed, is the
## owner's and no tool writes over it. A PNG and the `.pxo` it comes from are one piece: a change to either makes
## the whole piece the owner's. There is no other state, and in doubt the answer is "owner's".
## Node-free; the command is `claude_art.gd`, the report `art_report.gd`.

## NEW: no file of the piece exists. LFS_POINTER: the checkout has no real content to compare.
enum Owner { NEW, CLAUDE, OWNER, LFS_POINTER }

const ROOT := "res://assets/art"
const LIST_PATH := "res://tools/art/claude_art.txt"
const EXTENSIONS: PackedStringArray = ["png", "pxo"]
## Claude's drafts: outside the game and git, never a destination.
const DRAFTS := "_draft"
const LFS_HEADER := "version https://git-lfs.github.com/spec/"
const LFS_HELP := "this checkout holds Git LFS pointers, not the drawings: run `git lfs pull`"
const LIST_HEADER := "# The drawings Claude made: fingerprint (SHA-256) and file under assets/art. A file that no longer matches is the\n# owner's. Written by tools/art/claude_art.gd and the art builders; never edit by hand.\n"
const PLAIN_PATH := "\\A([A-Za-z0-9_-][A-Za-z0-9_.-]*/)*[A-Za-z0-9_-][A-Za-z0-9_.-]*\\.(png|pxo)\\z"
const MAX_LINKS := 16

var _root: String
var _list_path: String
## File (relative to the root) -> fingerprint.
var _listed: Dictionary[String, String] = {}

func _init(root: String = ROOT, list_path: String = LIST_PATH) -> void:
	_root = root.trim_suffix("/")
	_list_path = list_path
	for line: String in _lines(_list_path):
		var parts: PackedStringArray = line.split("  ", false, 1)
		if parts.size() == 2:
			_listed[parts[1]] = parts[0]


## [param path] (res://, from the project root or absolute) as a path under the root, links followed and spelled as
## the disk spells it. "" for anything that is not a plainly named .png or .pxo under the root.
func relative(path: String) -> String:
	var full: String = _real(path)
	var base: String = _real(_root)
	if full.is_empty() or base.is_empty() or not full.begins_with(base + "/"):
		return ""
	var file: String = full.substr(base.length() + 1)
	return file if RegEx.create_from_string(PLAIN_PATH).search(file) != null else ""


## The absolute path with every link resolved and the case of each existing name as on disk ("" when it cannot be
## told: a link loop, or two names that differ only in case).
static func _real(path: String) -> String:
	var full: String = path
	if not full.is_absolute_path():
		full = "res://" + full
	full = ProjectSettings.globalize_path(full).replace("\\", "/")
	var parts: PackedStringArray = full.split("/", false)
	var done: String = ""
	if full.length() > 1 and full[1] == ":":
		done = parts[0]
		parts.remove_at(0)
	var links: int = 0
	while not parts.is_empty():
		var part: String = parts[0]
		parts.remove_at(0)
		if part == ".":
			continue
		if part == "..":
			done = done.substr(0, maxi(done.rfind("/"), 0))
			continue
		var dir := DirAccess.open(done + "/")
		if dir != null:
			dir.include_hidden = true
			var names: PackedStringArray = dir.get_directories() + dir.get_files()
			if not part in names and (dir.file_exists(part) or dir.dir_exists(part)):
				var same: PackedStringArray = []
				for name: String in names:
					if name.nocasecmp_to(part) == 0:
						same.append(name)
				if same.size() == 1:
					part = same[0]
				elif not dir.is_link(part):
					return ""
			if dir.is_link(part):
				links += 1
				var target: String = dir.read_link(part)
				if links > MAX_LINKS or target.is_empty():
					return ""
				var target_parts: PackedStringArray = target.split("/", false)
				if target.is_absolute_path():
					done = ""
				target_parts.append_array(parts)
				parts = target_parts
				continue
		done = done + "/" + part
	return done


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


## True when a tool may write [param path]: a drawing whose piece is new or Claude's.
func may_write(path: String) -> bool:
	var file: String = relative(path)
	return not file.is_empty() and not file.begins_with(DRAFTS + "/") and owner_of(file) in [Owner.NEW, Owner.CLAUDE]


## Copies finished drawings into place and lists them as Claude's: each of [param sources] to the same one of
## [param targets]. All or nothing: returns why not, empty when everything was installed. [param owner_asked] (the
## owner asked for these very files) writes over drawings of theirs.
func install(sources: PackedStringArray, targets: PackedStringArray, owner_asked: bool = false) -> PackedStringArray:
	var problems: PackedStringArray = []
	var drawings: Dictionary[String, PackedByteArray] = {}
	if sources.size() != targets.size() or targets.is_empty():
		problems.append("give pairs of a finished drawing and its place")
		return problems
	for i: int in targets.size():
		var file: String = relative(targets[i])
		var source: String = _real(sources[i])
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(source) if FileAccess.file_exists(source) else PackedByteArray()
		if file.is_empty() or file.begins_with(DRAFTS + "/"):
			problems.append("%s: not a .png or .pxo under assets/art" % targets[i])
		elif drawings.has(file):
			problems.append("%s: named twice" % targets[i])
		elif bytes.is_empty() or source.get_extension() != file.get_extension() \
				or bytes.slice(0, LFS_HEADER.length()).get_string_from_ascii() == LFS_HEADER:
			problems.append("%s: no finished .%s drawing there" % [sources[i], file.get_extension()])
		elif not (owner_asked or may_write(targets[i])):
			problems.append("%s: the owner's drawing (or its piece is)" % targets[i])
		else:
			drawings[file] = bytes
	if not problems.is_empty():
		return problems
	for file: String in drawings:
		var at: String = _root.path_join(file)
		DirAccess.make_dir_recursive_absolute(at.get_base_dir())
		var writer := FileAccess.open(at, FileAccess.WRITE)
		if writer == null or not writer.store_buffer(drawings[file]):
			problems.append("%s: cannot write" % file)
			continue
		writer.close()
		_listed[file] = FileAccess.get_sha256(at)
	_save_list()
	return problems


## Renames a drawing without changing it: it stays whose it is. Returns why not, empty when done.
func move(from: String, to: String) -> PackedStringArray:
	var file: String = relative(from)
	var target: String = relative(to)
	if file.is_empty() or not FileAccess.file_exists(_root.path_join(file)):
		return ["%s: no .png or .pxo under assets/art" % from]
	if target.is_empty() or target.get_extension() != file.get_extension() or FileAccess.file_exists(_root.path_join(target)):
		return ["%s: not a free .%s place under assets/art" % [to, file.get_extension()]]
	DirAccess.make_dir_recursive_absolute(_root.path_join(target).get_base_dir())
	if DirAccess.rename_absolute(_root.path_join(file), _root.path_join(target)) != OK:
		return ["%s: cannot move" % from]
	if _listed.has(file):
		_listed[target] = _listed[file]
		_listed.erase(file)
		_save_list()
	return []


## Saves a drawing made by script, unless the file is the owner's.
func save_png(image: Image, path: String) -> Error:
	var file: String = relative(path)
	if file.is_empty():
		push_error("%s: not a drawing under assets/art, nothing written" % path)
		return ERR_FILE_BAD_PATH
	if _holds(file, image):
		return OK
	if not may_write(path):
		push_error("%s is the owner's drawing: left alone (claude_art.gd install --owner-asked)" % path)
		return ERR_FILE_NO_PERMISSION
	var error: Error = image.save_png(_root.path_join(file))
	if error == OK:
		_record(file)
	return error


## Saves a frame exported from a `.pxo`. The frames of the owner's drawing are written too (that is how their change
## reaches the game) and stay the owner's; a PNG retouched by hand beside an unchanged drawing of Claude's is not.
func export_png(image: Image, path: String) -> Error:
	var file: String = relative(path)
	if file.is_empty():
		push_error("%s: not a drawing under assets/art, nothing written" % path)
		return ERR_FILE_BAD_PATH
	if _holds(file, image):
		return OK
	var piece: String = piece_of(file)
	var claude_drawing: bool = matches(piece + ".pxo")
	var exists: bool = FileAccess.file_exists(_root.path_join(file))
	if exists and claude_drawing and not matches(file):
		push_error("%s was changed by hand: left alone (put the change in %s.pxo)" % [path, piece])
		return ERR_FILE_NO_PERMISSION
	if exists and not claude_drawing:
		print("replaced from %s.pxo: %s" % [piece, path])
	var error: Error = image.save_png(_root.path_join(file))
	if error == OK and claude_drawing:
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


## Lists a file one of our writers has just made (it asked [method may_write] first).
func record(path: String) -> void:
	var file: String = relative(path)
	if not file.is_empty():
		_record(file)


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


static func _lines(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if FileAccess.file_exists(path):
		for line: String in FileAccess.get_file_as_string(path).split("\n", false):
			if not line.begins_with("#"):
				out.append(line.strip_edges())
	return out
