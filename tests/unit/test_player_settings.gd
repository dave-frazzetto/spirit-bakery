extends GutTest
## PlayerSettings and SettingsFile: the settings file apart from the save.

const TEST_PATH := "user://test_settings.cfg"
const SettingsScript := preload("res://core/autoload/player_settings.gd")


func before_each() -> void:
	SettingsFile.path_override = TEST_PATH
	DirAccess.remove_absolute(TEST_PATH)


func after_each() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	SettingsFile.path_override = ""


func test_default_is_off() -> void:
	var s: Node = autofree(SettingsScript.new())
	assert_false(s.disable_camera_movements)


func test_set_then_reread_in_a_fresh_instance() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = true
	s.set_disable_camera_movements(true)
	var again: Node = autofree(SettingsScript.new())
	assert_true(again.disable_camera_movements)


func test_nothing_is_written_when_persist_is_off() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = false
	s.set_disable_camera_movements(true)
	assert_false(FileAccess.file_exists(TEST_PATH))


func test_changed_signal() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = false
	watch_signals(s)
	s.set_disable_camera_movements(true)
	assert_signal_emitted(s, "changed")


func test_corrupt_file_gives_defaults() -> void:
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("[graphics\nthis is = = not a config {{{")
	file.close()
	var s: Node = autofree(SettingsScript.new())
	assert_false(s.disable_camera_movements)
	assert_engine_error("ConfigFile parse error")


func test_wrong_value_type_gives_default() -> void:
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("[graphics]\ndisable_camera_movements=\"yes\"\n")
	file.close()
	var s: Node = autofree(SettingsScript.new())
	assert_false(s.disable_camera_movements)


func _master_muted() -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master"))


func after_all() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), false)


## Rule: muting in the background is on by default.
func test_mute_in_background_defaults_to_on() -> void:
	var s: Node = autofree(SettingsScript.new())
	assert_true(s.mute_in_background)


## Rule: the Master bus is silent while the window is in the background, and back when it returns.
func test_the_master_bus_is_muted_only_while_in_the_background() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = false
	s.set_in_background(true)
	assert_true(_master_muted())
	s.set_in_background(false)
	assert_false(_master_muted())


func test_with_the_setting_off_the_background_does_not_mute() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = false
	s.set_mute_in_background(false)
	s.set_in_background(true)
	assert_false(_master_muted())
	s.set_in_background(false)


func test_turning_the_setting_off_in_the_background_unmutes_at_once() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = false
	s.set_in_background(true)
	assert_true(_master_muted())
	s.set_mute_in_background(false)
	assert_false(_master_muted())
	s.set_in_background(false)


func test_the_audio_setting_is_saved_and_read_back() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = true
	s.set_mute_in_background(false)
	var again: Node = autofree(SettingsScript.new())
	assert_false(again.mute_in_background)
	assert_false(again.disable_camera_movements, "the other setting keeps its default")


## Rule: the window's focus notifications drive the mute.
func test_the_focus_notifications_drive_the_mute() -> void:
	var s: Node = autofree(SettingsScript.new())
	s.persist = false
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(_master_muted())
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(_master_muted())
