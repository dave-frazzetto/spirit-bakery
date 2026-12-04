extends GutTest
## BeatSelector rules on in-memory beats (ADR `story-beats-selected-from-data-by-a-story-director`): trigger filter,
## conditions, slots with priority then specificity, additive ordering, once records (save, run, per context key).

const T_LOST := &"fight_lost"
const T_ROOM := &"room_entered"

var facts: StoryFacts


func before_each() -> void:
	facts = StoryFacts.new()


func _beat(id: StringName, trigger: StringName = T_LOST, conditions: Array[BeatCondition] = [], slot: StringName = &"", priority: int = 0) -> StoryBeat:
	var beat := StoryBeat.new()
	beat.id = id
	beat.trigger = trigger
	beat.conditions = conditions
	beat.slot = slot
	beat.priority = priority
	return beat


func _ctx(key: StringName, value: Variant, negate: bool = false) -> ContextCondition:
	var condition := ContextCondition.new()
	condition.key = key
	condition.value = value
	condition.negate = negate
	return condition


func _flag(flag: StringName, expected: bool = true) -> FlagCondition:
	var condition := FlagCondition.new()
	condition.flag = flag
	condition.expected = expected
	return condition


func _ids(beats: Array[StoryBeat]) -> Array[StringName]:
	var out: Array[StringName] = []
	for beat: StoryBeat in beats:
		out.append(beat.id)
	return out


func _select(trigger: StringName, context: Dictionary, beats: Array[StoryBeat]) -> Array[StringName]:
	return _ids(BeatSelector.select(trigger, context, beats, facts))


func test_only_beats_of_the_fired_trigger_play() -> void:
	var beats: Array[StoryBeat] = [_beat(&"a", T_LOST), _beat(&"b", T_ROOM)]
	assert_eq(_select(T_LOST, {}, beats), [&"a"] as Array[StringName])
	assert_eq(_select(&"shop_opened", {}, beats), [] as Array[StringName], "no beat: nothing")


func test_every_condition_must_hold() -> void:
	var beats: Array[StoryBeat] = [_beat(&"a", T_LOST, [_ctx(&"run_mode", &"prologue"), _flag(&"met_obi")] as Array[BeatCondition])]
	assert_eq(_select(T_LOST, {&"run_mode": &"prologue"}, beats), [] as Array[StringName], "flag not set")
	facts.set_flag(&"met_obi")
	assert_eq(_select(T_LOST, {&"run_mode": &"prologue"}, beats), [&"a"] as Array[StringName])
	assert_eq(_select(T_LOST, {&"run_mode": &"run"}, beats), [] as Array[StringName], "other context value")
	assert_eq(_select(T_LOST, {}, beats), [] as Array[StringName], "missing key")


func test_context_condition_negates_and_matches_strings_and_bools() -> void:
	var not_prologue: Array[StoryBeat] = [_beat(&"a", T_LOST, [_ctx(&"run_mode", &"prologue", true)] as Array[BeatCondition])]
	assert_eq(_select(T_LOST, {&"run_mode": &"run"}, not_prologue), [&"a"] as Array[StringName])
	assert_eq(_select(T_LOST, {}, not_prologue), [&"a"] as Array[StringName], "a missing key is not the value")
	assert_eq(_select(T_LOST, {&"run_mode": "prologue"}, not_prologue), [] as Array[StringName], "String equals StringName")
	var touch: Array[StoryBeat] = [_beat(&"t", T_LOST, [_ctx(&"touch", true)] as Array[BeatCondition])]
	assert_eq(_select(T_LOST, {&"touch": true}, touch), [&"t"] as Array[StringName])
	assert_eq(_select(T_LOST, {&"touch": false}, touch), [] as Array[StringName])
	var unset: Array[StoryBeat] = [_beat(&"u", T_LOST, [_flag(&"x", false)] as Array[BeatCondition])]
	assert_eq(_select(T_LOST, {}, unset), [&"u"] as Array[StringName], "a never-set flag is false")


func test_a_more_specific_beat_overrides_the_slot_default() -> void:
	var default_line := _beat(&"obi_line", T_LOST, [], &"defeat_line")
	var prologue_line := _beat(&"witch_line", T_LOST, [_ctx(&"run_mode", &"prologue")] as Array[BeatCondition], &"defeat_line")
	var beats: Array[StoryBeat] = [prologue_line, default_line]
	assert_eq(_select(T_LOST, {&"run_mode": &"prologue"}, beats), [&"witch_line"] as Array[StringName], "specific wins")
	assert_eq(_select(T_LOST, {&"run_mode": &"run"}, beats), [&"obi_line"] as Array[StringName], "default otherwise")


func test_priority_wins_a_slot_before_specificity_and_ids_break_ties() -> void:
	var specific := _beat(&"specific", T_LOST, [_ctx(&"run_mode", &"run")] as Array[BeatCondition], &"line")
	var urgent := _beat(&"urgent", T_LOST, [], &"line", 5)
	assert_eq(_select(T_LOST, {&"run_mode": &"run"}, [specific, urgent] as Array[StoryBeat]), [&"urgent"] as Array[StringName])
	var b := _beat(&"b", T_LOST, [], &"line")
	var a := _beat(&"a", T_LOST, [], &"line")
	assert_eq(_select(T_LOST, {}, [b, a] as Array[StoryBeat]), [&"a"] as Array[StringName], "same priority and specificity: id")


func test_additive_beats_all_play_by_priority_then_id_with_slot_winners() -> void:
	var beats: Array[StoryBeat] = [
		_beat(&"c", T_LOST),
		_beat(&"a", T_LOST),
		_beat(&"high", T_LOST, [], &"", 3),
		_beat(&"slot_low", T_LOST, [], &"s", -1),
		_beat(&"b", T_LOST),
	]
	assert_eq(_select(T_LOST, {}, beats), [&"high", &"a", &"b", &"c", &"slot_low"] as Array[StringName])


func test_once_save_uses_the_story_flag_and_records_it() -> void:
	var beat := _beat(&"tip", T_LOST)
	beat.once = StoryBeat.OnceScope.SAVE
	var beats: Array[StoryBeat] = [beat]
	assert_eq(beat.get_once_flag(), &"tip_seen", "default flag")
	beat.once_flag = &"first_sequence_seen"
	assert_eq(_select(T_LOST, {}, beats), [&"tip"] as Array[StringName])
	BeatSelector.record_once(beat, {}, facts)
	assert_true(facts.get_flag(&"first_sequence_seen"), "the kept flag name is the record")
	assert_eq(_select(T_LOST, {}, beats), [] as Array[StringName], "spent")
	facts.clear_run_records()
	assert_eq(_select(T_LOST, {}, beats), [] as Array[StringName], "a new run does not reset a save-scope record")


func test_a_spent_slot_beat_falls_back_to_the_next_candidate() -> void:
	var intro := _beat(&"intro", T_LOST, [_ctx(&"encounter", &"edge")] as Array[BeatCondition], &"s")
	intro.once = StoryBeat.OnceScope.SAVE
	var default_line := _beat(&"default", T_LOST, [], &"s")
	var beats: Array[StoryBeat] = [intro, default_line]
	assert_eq(_select(T_LOST, {&"encounter": &"edge"}, beats), [&"intro"] as Array[StringName])
	BeatSelector.record_once(intro, {}, facts)
	assert_eq(_select(T_LOST, {&"encounter": &"edge"}, beats), [&"default"] as Array[StringName])


func test_once_run_clears_with_the_run_and_once_per_keys_by_context() -> void:
	var greeting := _beat(&"greet", &"shop_opened")
	greeting.once = StoryBeat.OnceScope.RUN
	greeting.once_per = &"node_id"
	var beats: Array[StoryBeat] = [greeting]
	var shop_a: Dictionary = {&"node_id": &"shop_a"}
	var shop_b: Dictionary = {&"node_id": &"shop_b"}
	assert_eq(_select(&"shop_opened", shop_a, beats), [&"greet"] as Array[StringName])
	BeatSelector.record_once(greeting, shop_a, facts)
	assert_eq(_select(&"shop_opened", shop_a, beats), [] as Array[StringName], "once per node")
	assert_eq(_select(&"shop_opened", shop_b, beats), [&"greet"] as Array[StringName], "another node greets")
	assert_false(facts.get_flag(BeatSelector.once_key(greeting, shop_a)), "run scope never writes a story flag")
	facts.clear_run_records()
	assert_eq(_select(&"shop_opened", shop_a, beats), [&"greet"] as Array[StringName], "a new run greets again")


func test_selection_changes_nothing() -> void:
	var beat := _beat(&"tip", T_LOST)
	beat.once = StoryBeat.OnceScope.SAVE
	BeatSelector.select(T_LOST, {}, [beat] as Array[StoryBeat], facts)
	assert_false(facts.get_flag(&"tip_seen"), "selecting records nothing")
