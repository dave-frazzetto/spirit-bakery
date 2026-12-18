extends Node
## The player's settings (ADR player-settings-live-in-user-settings-cfg-...): values read from user://settings.cfg
## at launch and written when one changes. Apart from the save game: New Game and Delete save never touch it.

## A setting changed ([param key] is its [SettingsFile] key).
signal changed(key: String)

## False writes nothing: headless runs and `--no-save`. Editor-build runs DO write. Windowed test scripts set it false.
var persist: bool = true
var disable_camera_movements: bool = false


func _init() -> void:
	persist = DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--no-save") \
		and not OS.get_cmdline_args().has("--no-save")
	var values: Dictionary = {SettingsFile.KEY_DISABLE_CAMERA_MOVEMENTS: disable_camera_movements}
	SettingsFile.load_into(values)
	disable_camera_movements = values[SettingsFile.KEY_DISABLE_CAMERA_MOVEMENTS]


func set_disable_camera_movements(value: bool) -> void:
	if value == disable_camera_movements:
		return
	disable_camera_movements = value
	changed.emit(SettingsFile.KEY_DISABLE_CAMERA_MOVEMENTS)
	_write()


func _write() -> void:
	if persist:
		SettingsFile.write({SettingsFile.KEY_DISABLE_CAMERA_MOVEMENTS: disable_camera_movements})
