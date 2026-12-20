class_name SettingsFile
extends RefCounted
## The player settings file (ADR player-settings-live-in-user-settings-cfg-...): a ConfigFile at user://settings.cfg,
## apart from the save game. Node-free and static; [PlayerSettings] owns the values.

const PATH := "user://settings.cfg"
const SECTION_GRAPHICS := "graphics"
const SECTION_AUDIO := "audio"
const KEY_DISABLE_CAMERA_MOVEMENTS := "disable_camera_movements"
const KEY_MUTE_IN_BACKGROUND := "mute_in_background"

## Each setting's section in the file (every value is a bool).
const SECTIONS := {
	KEY_DISABLE_CAMERA_MOVEMENTS: SECTION_GRAPHICS,
	KEY_MUTE_IN_BACKGROUND: SECTION_AUDIO,
}

## Tests point the file somewhere else (for example user://test_settings.cfg).
static var path_override: String = ""
static var _web_path: String = ""


static func path() -> String:
	if not path_override.is_empty():
		return path_override
	return _web_preview_path()


## A branch preview of the web build (/preview/<name>/) keeps its own settings, like its own save.
static func _web_preview_path() -> String:
	if not OS.has_feature("web"):
		return PATH
	if _web_path.is_empty():
		_web_path = PATH
		var location: Variant = JavaScriptBridge.eval("window.location.pathname", true)
		var match := RegEx.create_from_string("/preview/([A-Za-z0-9._-]+)").search(str(location))
		if match != null:
			_web_path = "user://settings_%s.cfg" % match.get_string(1)
	return _web_path


## Reads the file into [param values] (key -> value); a missing or corrupt file leaves it untouched.
static func load_into(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path()) != OK:
		return
	for key: String in SECTIONS:
		var raw: Variant = cfg.get_value(SECTIONS[key], key, values.get(key))
		if raw is bool:
			values[key] = raw


## Writes [param values]; false on failure.
static func write(values: Dictionary) -> bool:
	var cfg := ConfigFile.new()
	for key: String in SECTIONS:
		cfg.set_value(SECTIONS[key], key, bool(values.get(key, false)))
	return cfg.save(path()) == OK
