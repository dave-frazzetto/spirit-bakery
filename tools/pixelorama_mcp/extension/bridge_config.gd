extends RefCounted
## The connector's settings on this computer, written by setup.mjs and read afresh for every request:
## ~/.spirit-bakery/pixelorama_mcp.json {"token", "port", "project_root"}. Without a good file nothing is answered.

const FOLDER := ".spirit-bakery"
const FILE := "pixelorama_mcp.json"
const TOKEN_LENGTH := 64
const MAX_BYTES := 4096
## Unix permission bits of everybody but the owner of the file.
const OTHERS := 0x3F

var token: String = ""
var port: int = 0
var project_root: String = ""
## Why the settings cannot be used; empty when they can.
var error: String = ""


static func default_path() -> String:
	var home: String = OS.get_environment("USERPROFILE" if OS.get_name() == "Windows" else "HOME")
	return home.path_join(FOLDER).path_join(FILE)


func _init(path: String) -> void:
	error = _read(path)
	if not error.is_empty():
		token = ""


func _read(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "no settings file: run tools/pixelorama_mcp/setup.mjs"
	if file.get_length() > MAX_BYTES:
		return "the settings file is too long"
	if OS.get_name() != "Windows" and (int(FileAccess.get_unix_permissions(path)) & OTHERS) != 0:
		return "other users can read the settings file: run setup.mjs again"
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return "the settings file is not valid JSON"
	var data: Dictionary = parsed
	token = str(data.get("token", ""))
	if token.length() != TOKEN_LENGTH or not token.is_valid_hex_number() or token != token.to_lower() or token[0] in "+-":
		return "the settings file has no good token"
	port = int(data.get("port", 0))
	if port < 1024 or port > 65535:
		return "the settings file has no good port"
	project_root = str(data.get("project_root", ""))
	if not project_root.is_absolute_path() or project_root.simplify_path() != project_root:
		return "the settings file has no good project folder"
	if not FileAccess.file_exists(project_root.path_join("project.godot")):
		return "the project folder of the settings file is not the game repo"
	return ""
