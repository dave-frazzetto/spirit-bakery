extends GutTest
## project.godot must keep Dialogic's character and timeline registry. The first
## `--import` of a fresh checkout empties it (Dialogic prunes entries before its
## loaders are ready); a second import restores it. Never commit the emptied one.


func test_character_directory_lists_every_character() -> void:
	var dir: Dictionary = ProjectSettings.get_setting("dialogic/directories/dch_directory", {})
	for id: String in ["obi", "witch", "grandmother", "blind_spirit", "obi_early", "witch_early", "prologue_monster"]:
		assert_true(dir.has(id), "dch_directory has '%s' (run --import a second time if this fails on a fresh checkout)" % id)


func test_timeline_directory_lists_every_timeline() -> void:
	var dir: Dictionary = ProjectSettings.get_setting("dialogic/directories/dtl_directory", {})
	for id: String in ["intro", "obi_bakery_nudge", "obi_defeat", "obi_bring_home", "campfire", "obi_pastry_time", "obi_no_ingredients", "obi_first_sequence", "obi_first_moonlight_spent", "obi_moonlight_meter", "witch_obi_swallowed", "blind_spirit_shop", "blind_spirit_silent", "prologue_arrival", "prologue_defeat"]:
		assert_true(dir.has(id), "dtl_directory has '%s' (run --import a second time if this fails on a fresh checkout)" % id)
