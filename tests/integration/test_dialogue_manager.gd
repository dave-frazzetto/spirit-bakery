extends GutTest
## DialogueManager wraps Dialogic; timelines are called by name.

const TIMELINES: Array[StringName] = [&"intro", &"obi_bakery_nudge", &"obi_defeat", &"campfire"]


func test_required_timelines_exist() -> void:
	for t: StringName in TIMELINES:
		assert_true(DialogueManager.has_timeline(t), "timeline %s exists" % t)


func test_real_timeline_plays_and_can_be_skipped() -> void:
	DialogueManager.skip_all = false
	watch_signals(DialogueManager)
	var finished: Array[bool] = [false]
	var line_shown: Array[bool] = [false]
	var on_text: Callable = func(_info: Dictionary) -> void: line_shown[0] = true
	Dialogic.Text.text_started.connect(on_text)
	var runner: Callable = func() -> void:
		await DialogueManager.play(&"obi_defeat")
		finished[0] = true
	runner.call()
	# Wait for the line itself, not a fixed frame count: the Join event before it loads Obi's portrait on a thread and
	# resumes on a later frame, so skipping before the line shows frees the layout under that pending join (Dialogic
	# then errors on a freed portrait node). Under load that took more than the old 10 frames.
	await wait_until(func() -> bool: return line_shown[0], 10.0)
	Dialogic.Text.text_started.disconnect(on_text)
	assert_true(line_shown[0], "the timeline reached its first line")
	assert_true(DialogueManager.is_playing(), "dialogue is playing")
	assert_not_null(Dialogic.current_timeline, "Dialogic started the timeline")
	DialogueManager.skip()
	await wait_until(func() -> bool: return finished[0], 5.0)
	assert_true(finished[0], "play() returned after skip")
	assert_false(DialogueManager.is_playing())
	assert_signal_emitted(DialogueManager, "timeline_finished")


func test_timeline_advances_with_input_to_the_end() -> void:
	DialogueManager.skip_all = false
	var finished: Array[bool] = [false]
	var runner: Callable = func() -> void:
		await DialogueManager.play(&"campfire")
		finished[0] = true
	runner.call()
	for i: int in 40:
		if finished[0]:
			break
		await wait_seconds(0.1)
		var ev := InputEventAction.new()
		ev.action = &"dialogic_default_action"
		ev.pressed = true
		Input.parse_input_event(ev)
	assert_true(finished[0], "timeline finished by advancing with the default action")
	if not finished[0]:
		DialogueManager.skip()
