extends GutTest
## The story beats in data/story: only invariants that survive any writing or tuning.

var beats: Array[StoryBeat] = []


func before_all() -> void:
	beats = StoryBeatLibrary.load_beats()


func test_beats_load_with_unique_ids() -> void:
	assert_false(beats.is_empty(), "data/story has beats")
	var ids: Dictionary[StringName, bool] = {}
	for beat: StoryBeat in beats:
		assert_ne(beat.id, &"", "%s has an id" % beat.resource_path)
		assert_false(ids.has(beat.id), "id %s is unique" % beat.id)
		ids[beat.id] = true


func test_every_trigger_and_context_key_is_declared() -> void:
	for beat: StoryBeat in beats:
		assert_true(StoryTriggers.ALL.has(beat.trigger), "%s: trigger '%s' is in StoryTriggers.ALL" % [beat.id, beat.trigger])
		if beat.once_per != &"":
			assert_true(StoryTriggers.CONTEXT_KEYS.has(beat.once_per), "%s: once_per is a context key" % beat.id)
		for condition: BeatCondition in beat.conditions:
			assert_not_null(condition, "%s has no empty condition" % beat.id)
			if condition is ContextCondition:
				assert_true(StoryTriggers.CONTEXT_KEYS.has((condition as ContextCondition).key), "%s: condition key is a context key" % beat.id)


func test_every_action_is_set_and_every_timeline_exists() -> void:
	for beat: StoryBeat in beats:
		assert_false(beat.actions.is_empty(), "%s does something" % beat.id)
		for action: BeatAction in beat.actions:
			assert_not_null(action, "%s has no empty action" % beat.id)
			if action is PlayTimelineAction:
				var timeline: StringName = (action as PlayTimelineAction).timeline
				assert_true(DialogueManager.has_timeline(timeline), "%s: timeline '%s' exists" % [beat.id, timeline])


func test_slot_rivals_differ_in_priority_or_specificity() -> void:
	# Selection must not fall back to the id: two beats in one slot of one trigger need distinct
	# (priority, specificity), so which one wins is a design decision, not an accident of naming.
	for i: int in beats.size():
		for j: int in range(i + 1, beats.size()):
			var a: StoryBeat = beats[i]
			var b: StoryBeat = beats[j]
			if a.slot == &"" or a.slot != b.slot or a.trigger != b.trigger:
				continue
			assert_true(a.priority != b.priority or a.specificity() != b.specificity(),
				"%s and %s (slot %s) differ in priority or specificity" % [a.id, b.id, a.slot])


func test_save_scope_beats_have_a_flag() -> void:
	for beat: StoryBeat in beats:
		if beat.once == StoryBeat.OnceScope.SAVE:
			assert_ne(beat.get_once_flag(), &"", "%s has a once flag" % beat.id)
