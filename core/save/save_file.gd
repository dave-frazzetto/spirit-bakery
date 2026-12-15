class_name SaveFile
extends RefCounted
## The save file on disk (ADR single-slot-json-save-in-user-written-on-every-autosave-moment): one JSON document at
## user://save.json, `{"version", "saved_unix", "game"}`. Node-free and static; it knows nothing of GameState.
##
## Bump [constant SAVE_VERSION] whenever the shape of the saved data changes: a save of another version is discarded
## by [SaveGame] (ADR strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save).

const SAVE_VERSION := 2
const PATH := "user://save.json"

enum Status { OK, MISSING, VERSION_MISMATCH, CORRUPT, WRITE_FAILED }

## Tests point the file somewhere else (for example user://test_save.json).
static var path_override: String = ""


static func path() -> String:
	return path_override if not path_override.is_empty() else PATH


static func exists() -> bool:
	return FileAccess.file_exists(path())


## Writes [param data] as the "game" of a new save. Returns false on any failure (the caller shows the red icon).
## Desktop writes a temporary file and renames it over the save so a crash never leaves half a file; the web build
## writes the real file directly, because its IndexedDB sync happens when a file is closed (a rename is not synced).
static func write(data: Dictionary) -> bool:
	var text: String = JSON.stringify({
		"version": SAVE_VERSION,
		"saved_unix": Time.get_unix_time_from_system(),
		"game": data,
	})
	var target: String = path()
	var use_temp: bool = not OS.has_feature("web")
	var file_path: String = target + ".tmp" if use_temp else target
	var file: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	var failed: bool = file.get_error() != OK
	file.close()
	if failed:
		if use_temp:
			DirAccess.remove_absolute(file_path)
		return false
	if use_temp:
		if DirAccess.rename_absolute(file_path, target) != OK:
			DirAccess.remove_absolute(file_path)
			return false
	return FileAccess.file_exists(target)


## Reads the save: `{"status": Status, "game": Dictionary}` ("game" is empty unless the status is OK).
static func read() -> Dictionary:
	if not exists():
		return {"status": Status.MISSING, "game": {}}
	var text: String = FileAccess.get_file_as_string(path())
	if text.is_empty():
		return {"status": Status.CORRUPT, "game": {}}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"status": Status.CORRUPT, "game": {}}
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"status": Status.CORRUPT, "game": {}}
	var root: Dictionary = parsed
	var version: Variant = root.get("version")
	if typeof(version) != TYPE_INT and typeof(version) != TYPE_FLOAT:
		return {"status": Status.CORRUPT, "game": {}}
	if typeof(root.get("game")) != TYPE_DICTIONARY:
		return {"status": Status.CORRUPT, "game": {}}
	if int(version) != SAVE_VERSION:
		return {"status": Status.VERSION_MISMATCH, "game": {}}
	return {"status": Status.OK, "game": root["game"]}


## Deletes the save (and a leftover temporary file). Returns true when no save is left.
static func delete() -> bool:
	var target: String = path()
	for file_path: String in [target, target + ".tmp"]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	return not FileAccess.file_exists(target)
