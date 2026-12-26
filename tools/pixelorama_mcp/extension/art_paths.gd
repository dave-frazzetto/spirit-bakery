extends RefCounted
## Turns a path from a request into a real file inside the game repo's art folders, or says why not. Only relative
## paths of plain names: no "..", no absolute path, no hidden file, no link anywhere on the way.

const READ_FOLDERS: PackedStringArray = ["assets/art", "concept_art"]
const WRITE_FOLDERS: PackedStringArray = ["assets/art"]
const MAX_LENGTH := 200


## {"path": <absolute path>} or {"error": <why>}.
static func resolve(root: String, relative: String, extensions: Array, writing: bool) -> Dictionary:
	if relative.is_empty() or relative.length() > MAX_LENGTH:
		return {"error": "bad path length"}
	var plain := RegEx.create_from_string("\\A[A-Za-z0-9_][A-Za-z0-9_.-]*(/[A-Za-z0-9_][A-Za-z0-9_.-]*)+\\z")
	if plain.search(relative) == null or ".." in relative:
		return {"error": "only relative paths of plain names, inside the art folders"}
	if relative.get_extension() not in extensions:
		return {"error": "the file must be .%s" % ", .".join(PackedStringArray(extensions))}
	var inside: bool = false
	for folder: String in WRITE_FOLDERS if writing else READ_FOLDERS:
		inside = inside or relative.begins_with(folder + "/")
	if not inside:
		return {"error": "outside the art folders"}
	var walked: String = root
	for part: String in relative.split("/"):
		var dir := DirAccess.open(walked)
		# A folder that does not exist yet has no links below it.
		if dir == null:
			if DirAccess.dir_exists_absolute(walked) or FileAccess.file_exists(walked):
				return {"error": "cannot read a folder on the way"}
			break
		if dir.is_link(part):
			return {"error": "links are not followed"}
		walked = walked.path_join(part)
	var path: String = root.path_join(relative)
	if DirAccess.dir_exists_absolute(path):
		return {"error": "that is a folder"}
	if not writing and not FileAccess.file_exists(path):
		return {"error": "no such file"}
	return {"path": path}
