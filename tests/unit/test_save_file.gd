extends GutTest
## SaveFile: the JSON document on disk (write / read / version check / corrupt / delete).

const TEST_PATH := "user://test_save.json"


func before_each() -> void:
	SaveFile.path_override = TEST_PATH
	SaveFile.delete()


func after_each() -> void:
	SaveFile.delete()
	SaveFile.path_override = ""


func _write_raw(text: String) -> void:
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_missing_file() -> void:
	assert_false(SaveFile.exists())
	assert_eq(SaveFile.read()["status"], SaveFile.Status.MISSING)


func test_write_then_read_round_trip() -> void:
	assert_true(SaveFile.write({"day": 3, "name": "bun"}))
	assert_true(SaveFile.exists())
	var result: Dictionary = SaveFile.read()
	assert_eq(result["status"], SaveFile.Status.OK)
	assert_eq(int(result["game"]["day"]), 3)
	assert_eq(result["game"]["name"], "bun")


func test_write_leaves_no_temporary_file() -> void:
	SaveFile.write({})
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"))


func test_other_version_is_a_mismatch() -> void:
	_write_raw(JSON.stringify({"version": SaveFile.SAVE_VERSION + 1, "game": {}}))
	assert_eq(SaveFile.read()["status"], SaveFile.Status.VERSION_MISMATCH)


func test_garbage_is_corrupt() -> void:
	_write_raw("not json {{")
	assert_eq(SaveFile.read()["status"], SaveFile.Status.CORRUPT)


func test_empty_file_is_corrupt() -> void:
	_write_raw("")
	assert_eq(SaveFile.read()["status"], SaveFile.Status.CORRUPT)


func test_json_that_is_not_a_dictionary_is_corrupt() -> void:
	_write_raw("[1, 2, 3]")
	assert_eq(SaveFile.read()["status"], SaveFile.Status.CORRUPT)


func test_missing_version_or_game_is_corrupt() -> void:
	_write_raw(JSON.stringify({"game": {}}))
	assert_eq(SaveFile.read()["status"], SaveFile.Status.CORRUPT)
	_write_raw(JSON.stringify({"version": SaveFile.SAVE_VERSION}))
	assert_eq(SaveFile.read()["status"], SaveFile.Status.CORRUPT)


func test_delete() -> void:
	SaveFile.write({})
	assert_true(SaveFile.delete())
	assert_false(SaveFile.exists())
