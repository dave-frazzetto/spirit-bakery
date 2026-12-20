extends Node
## The player's settings (ADR player-settings-live-in-user-settings-cfg-...): values read from user://settings.cfg
## at launch and written when one changes. Apart from the save game: New Game and Delete save never touch it.

## A setting changed ([param key] is its [SettingsFile] key).
signal changed(key: String)

## False writes nothing: headless runs and `--no-save`. Editor-build runs DO write. Windowed test scripts set it false.
var persist: bool = true
var disable_camera_movements: bool = false
## Silences every sound (the Master bus) while the game window is in the background (focus lost, tab hidden).
var mute_in_background: bool = true
var _in_background: bool = false


func _init() -> void:
	persist = DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--no-save") \
		and not OS.get_cmdline_args().has("--no-save")
	var values: Dictionary = _values()
	SettingsFile.load_into(values)
	disable_camera_movements = values[SettingsFile.KEY_DISABLE_CAMERA_MOVEMENTS]
	mute_in_background = values[SettingsFile.KEY_MUTE_IN_BACKGROUND]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		set_in_background(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		set_in_background(false)


## The window lost or got back the focus: the Master bus is muted while it is in the background and the setting is on.
func set_in_background(value: bool) -> void:
	_in_background = value
	_apply_mute()


func is_muted_by_background() -> bool:
	return mute_in_background and _in_background


func _apply_mute() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), is_muted_by_background())


func set_mute_in_background(value: bool) -> void:
	if value == mute_in_background:
		return
	mute_in_background = value
	_apply_mute()
	changed.emit(SettingsFile.KEY_MUTE_IN_BACKGROUND)
	_write()


func set_disable_camera_movements(value: bool) -> void:
	if value == disable_camera_movements:
		return
	disable_camera_movements = value
	changed.emit(SettingsFile.KEY_DISABLE_CAMERA_MOVEMENTS)
	_write()


func _values() -> Dictionary:
	return {
		SettingsFile.KEY_DISABLE_CAMERA_MOVEMENTS: disable_camera_movements,
		SettingsFile.KEY_MUTE_IN_BACKGROUND: mute_in_background,
	}


func _write() -> void:
	if persist:
		SettingsFile.write(_values())
