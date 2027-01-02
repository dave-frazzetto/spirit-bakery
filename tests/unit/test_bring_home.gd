extends GutTest
## What a lost run brings home ([BringHome]) and what an abandoned one leaves behind ([RunUndo]): rules only.


func _counts(source: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	out.assign(source)
	return out


func _choice(gathered: Dictionary, limit: int = 3, kept: Dictionary = {}) -> BringHome:
	return BringHome.new(_counts(gathered), _counts(kept), limit)


func test_few_kinds_are_all_picked_already() -> void:
	var choice: BringHome = _choice({&"a": 5, &"b": 1, &"c": 2})
	assert_eq(choice.picked_count(), 3)
	assert_true(choice.lost().is_empty())
	assert_false(choice.can_pick_more())
	assert_true(choice.toggle(&"a"), "and can be put down again")
	assert_eq(choice.picks_left(), 1)


func test_only_the_limit_of_kinds_is_carried_each_in_full() -> void:
	var choice: BringHome = _choice({&"a": 5, &"b": 1, &"c": 2, &"d": 9}, 2)
	assert_eq(choice.picked_count(), 0)
	assert_eq(choice.picks_left(), 2)
	assert_true(choice.toggle(&"a"))
	assert_true(choice.toggle(&"d"))
	assert_false(choice.toggle(&"b"), "one kind too many")
	assert_false(choice.can_pick_more())
	assert_eq(choice.lost(), _counts({&"b": 1, &"c": 2}))
	assert_true(choice.toggle(&"a"))
	assert_true(choice.toggle(&"b"), "another one instead")


func test_what_is_not_at_risk_cannot_be_pressed() -> void:
	var choice: BringHome = _choice({&"a": 5}, 3, {&"s": 4})
	assert_false(choice.toggle(&"s"))
	assert_false(choice.toggle(&"unknown"))
	assert_false(choice.lost().has(&"s"))


func test_the_pantry_loses_only_what_the_run_gathered() -> void:
	var choice: BringHome = _choice({&"a": 5, &"b": 3}, 1)
	choice.toggle(&"a")
	assert_eq(choice.to_remove(_counts({&"a": 6, &"b": 10, &"z": 1})), _counts({&"b": 3}))
	assert_eq(choice.to_remove(_counts({&"b": 2})), _counts({&"b": 2}), "never more than there is")


func test_run_data_keeps_substance_apart_and_survives_a_save() -> void:
	var ids: Array = GameStateCodec.known_ingredient_ids().keys()
	var run := RunState.new()
	run.record_drops(_counts({ids[0]: 3}))
	run.record_substance(2)
	var data: Dictionary = JSON.parse_string(JSON.stringify(BringHome.data_of(run, ids[1])))
	assert_true(BringHome.has_choice(data))
	assert_eq(BringHome.validate_resume(data), "")
	var choice: BringHome = BringHome.from_data(data, 3)
	assert_eq(choice.gathered, _counts({ids[0]: 3}))
	assert_eq(choice.kept, _counts({ids[1]: 2}))
	run.gained.clear()
	assert_false(BringHome.has_choice(BringHome.data_of(run, ids[1])), "only Substance: nothing to choose")
	assert_ne(BringHome.validate_resume({}), "")
	assert_ne(BringHome.validate_resume({"gathered": {"no_such_thing": 1}, "kept": {}}), "")


func test_undo_gives_every_saved_field_back_but_what_was_heard() -> void:
	GameState.start_new_game()
	var before: Dictionary = RunUndo.snapshot(GameState)
	GameState.add_ingredient(StringName(GameStateCodec.known_ingredient_ids().keys()[0]), 3)
	GameState.add_obols(9)
	GameState.door_used_today = true
	GameState.set_flag(&"heard")
	assert_eq(RunUndo.restore(before, GameState), "")
	assert_true(GameState.get_flag(&"heard"))
	var after: Dictionary = RunUndo.snapshot(GameState)
	after.erase("story_flags")
	before.erase("story_flags")
	assert_eq(after, before)
	assert_ne(RunUndo.restore({}, GameState), "", "a broken snapshot changes nothing")
	GameState.start_new_game()
