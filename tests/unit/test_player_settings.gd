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
