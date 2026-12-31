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
	return Ownership.new(DIR + "/art", DIR + "/list.txt")


func _write(file: String, text: String) -> void:
	FileAccess.open(DIR + "/art/" + file, FileAccess.WRITE).store_string(text)


func _read(file: String) -> String:
	return FileAccess.get_file_as_string(DIR + "/art/" + file)


## Installs a finished drawing holding [param text] at [param file], the way Claude does.
func _install(file: String, text: String, owner_asked: bool = false) -> int:
	var draft: String = DIR + "/draft." + file.get_extension()
	FileAccess.open(draft, FileAccess.WRITE).store_string(text)
	return _art().install([draft], [DIR + "/art/" + file], owner_asked).size()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func test_an_installed_file_is_claudes_until_it_changes() -> void:
	assert_eq(_install("props/a.png", "claude"), 0)
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.CLAUDE)
	assert_eq(_install("props/a.png", "claude again"), 0)
	_write("props/a.png", "owner")
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.OWNER)
	assert_eq(_install("props/a.png", "claude"), 1)
	assert_eq(_read("props/a.png"), "owner")
	assert_eq(_install("props/a.png", "claude", true), 0)
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.CLAUDE)


func test_a_change_to_the_png_or_the_pxo_makes_the_whole_piece_the_owners() -> void:
	for changed: String in ["enemies/imp/imp.pxo", "enemies/imp/frames/idle.png"]:
		_install("enemies/imp/imp.pxo", "claude", true)
		_install("enemies/imp/frames/idle.png", "claude", true)
		assert_eq(_art().owner_of("enemies/imp/frames/idle.png"), Ownership.Owner.CLAUDE)
		_write(changed, "owner")
		for file: String in ["enemies/imp/imp.pxo", "enemies/imp/frames/idle.png"]:
			assert_eq(_art().owner_of(file), Ownership.Owner.OWNER, "%s after %s" % [file, changed])


func test_install_is_all_or_nothing_and_leaves_no_permission_behind() -> void:
	_install("props/a.png", "claude")
	_write("props/b.png", "owner")
	FileAccess.open(DIR + "/draft.png", FileAccess.WRITE).store_string("new")
	var draft: String = DIR + "/draft.png"
	assert_eq(_art().install([draft, draft], [DIR + "/art/props/a.png", DIR + "/art/props/b.png"]).size(), 1)
	assert_eq(_read("props/a.png"), "claude")
	assert_eq(_read("props/b.png"), "owner")
	_write("props/a.png", "owner later")
	assert_eq(_install("props/a.png", "claude"), 1)
	assert_eq(_read("props/a.png"), "owner later")


func test_a_path_that_is_spelled_otherwise_is_the_same_file_or_refused() -> void:
	_write("props/a.png", "owner")
	var real: String = ProjectSettings.globalize_path(DIR)
	DirAccess.open(DIR).create_link(real + "/art", "alias")
	for path: String in [DIR + "/art/./props/a.png", DIR + "/art/props/../props/a.png", real + "/alias/props/a.png"]:
		assert_eq(_art().relative(path), "props/a.png", path)
		assert_false(_art().may_write(path), path)
	for path: String in [DIR + "/ART/props/a.png", DIR + "/Art/Props/A.png", "art/props/a.png", "props/a.png",
			DIR + "/art/props/a.txt", DIR + "/art/props/a.PNG", DIR + "/draft.png"]:
		assert_false(_art().may_write(path), path)
	DirAccess.remove_absolute(DIR + "/alias")


func test_a_renamed_drawing_stays_whose_it_is() -> void:
	assert_eq(_install("props/old.png", "claude"), 0)
	assert_eq(_art().move(DIR + "/art/props/old.png", DIR + "/art/props/new.png"), PackedStringArray())
	assert_eq(_art().owner_of("props/new.png"), Ownership.Owner.CLAUDE)
	assert_eq(_art().gone(), PackedStringArray(), "the old name is off the list")
	_write("props/theirs.png", "owner")
	assert_eq(_art().move(DIR + "/art/props/theirs.png", DIR + "/art/props/moved.png"), PackedStringArray())
	assert_eq(_art().owner_of("props/moved.png"), Ownership.Owner.OWNER)
	assert_eq(_read("props/moved.png"), "owner")
	assert_eq(_art().move(DIR + "/art/props/new.png", DIR + "/art/props/moved.png").size(), 1, "never over another drawing")


func test_an_unlisted_file_that_exists_is_the_owners() -> void:
	_write("props/a.png", "owner, never committed")
	assert_eq(_art().owner_of("props/a.png"), Ownership.Owner.OWNER)
	assert_eq(_install("props/a.png", "claude"), 1)
	var itself: PackedStringArray = [DIR + "/art/props/a.png"]
	assert_eq(_art().install(itself, itself).size(), 1, "it cannot be claimed in place either")
	assert_eq(_read("props/a.png"), "owner, never committed")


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
	assert_eq(_install("props/a.png", "claude"), 1)
