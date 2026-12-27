extends GutTest
## Whose a drawing is (tools/art/art_ownership.gd), on files made here.

const Ownership := preload("res://tools/art/art_ownership.gd")
const DIR := "user://art_ownership_test"


func before_each() -> void:
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(DIR + "/art/props")
	DirAccess.make_dir_recursive_absolute(DIR + "/art/enemies/imp/frames")


func after_all() -> void:
	_wipe(DIR)


func _art() -> Ownership:
	var art := Ownership.new(DIR + "/art", DIR + "/list.txt", DIR + "/open.txt")
	art.is_committed = func(_path: String) -> bool: return false
	return art


func _write(file: String, text: String) -> void:
	FileAccess.open(DIR + "/art/" + file, FileAccess.WRITE).store_string(text)


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func test_a_registered_file_is_claudes_until_it_changes() -> void:
	_write("props/a.png", "claude")
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.OWNER, "an unlisted file is the owner's")
	assert_eq(_art().register(["props/a.png"]).size(), 0)
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.CLAUDE)
	_write("props/a.png", "owner")
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.OWNER)
	assert_false(_art().may_write("props/a.png"))


func test_a_change_to_the_png_or_the_pxo_makes_the_whole_piece_the_owners() -> void:
	for changed: String in ["enemies/imp/imp.pxo", "enemies/imp/frames/idle.png"]:
		_write("enemies/imp/imp.pxo", "claude")
		_write("enemies/imp/frames/idle.png", "claude")
		_art().register(["enemies/imp/imp.pxo"], true)
		assert_eq(_art().owner_of("enemies/imp/frames/idle.png"), Ownership.Owner.CLAUDE)
		_write(changed, "owner")
		for file: String in ["enemies/imp/imp.pxo", "enemies/imp/frames/idle.png"]:
			assert_eq(_art().owner_of(file), Ownership.Owner.OWNER, "%s after %s" % [file, changed])


func test_an_owners_file_is_not_registered_again_unless_asked() -> void:
	_write("props/a.png", "claude")
	_art().register(["props/a.png"])
	_write("props/a.png", "owner")
	assert_eq(_art().register(["props/a.png"]).size(), 1)
	assert_eq(_art().begin(["props/a.png"]).size(), 1)
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.OWNER)
	assert_eq(_art().register(["props/a.png"], true).size(), 0)
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.CLAUDE)


func test_claude_redraws_its_own_file_between_begin_and_register() -> void:
	_write("props/a.png", "claude")
	_art().register(["props/a.png"])
	assert_eq(_art().begin(["props/a.png"]).size(), 0)
	_write("props/a.png", "claude again")
	assert_eq(_art().register(["props/a.png"]).size(), 0)
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.CLAUDE)


func test_builders_never_write_over_the_owner() -> void:
	var drawn := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	assert_eq(_art().save_png(drawn, DIR + "/art/props/b.png"), OK)
	assert_eq(_art().owner_of("props/b.png"), Ownership.Owner.CLAUDE)
	drawn.fill(Color.GREEN)
	drawn.save_png(DIR + "/art/props/b.png")
	var owners: String = FileAccess.get_sha256(DIR + "/art/props/b.png")
	drawn.fill(Color.RED)
	assert_eq(_art().save_png(drawn, DIR + "/art/props/b.png"), ERR_FILE_NO_PERMISSION)
	assert_eq(FileAccess.get_sha256(DIR + "/art/props/b.png"), owners)
	assert_push_error_count(1)


func test_an_lfs_pointer_is_not_called_the_owners() -> void:
	_write("props/a.png", Ownership.LFS_HEADER + "v1\n")
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.LFS_POINTER)
	assert_eq(_art().register(["props/a.png"], true).size(), 1)
