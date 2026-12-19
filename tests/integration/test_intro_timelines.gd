extends GutTest
## Every timeline plays for real (no skip_all) and advances to its end with the
## default action, with no engine errors.

const TIMELINES: Array[StringName] = [&"intro", &"obi_bakery_nudge", &"obi_defeat", &"campfire", &"obi_strange_creature", &"obi_first_sequence", &"obi_moonlight_meter", &"prologue_arrival", &"prologue_ambush", &"prologue_defeat"]


func after_each() -> void:
	DialogueManager.skip_all = false
	if DialogueManager.is_playing():
		DialogueManager.skip()
		await wait_process_frames(3)


func _play_to_end(timeline: StringName) -> Dictionary:
	DialogueManager.skip_all = false
	var state: Dictionary = {"done": false, "lines": 0}
	var shown: Callable = func(_info: Dictionary) -> void: state["lines"] += 1
	Dialogic.Text.text_started.connect(shown)
	var runner: Callable = func() -> void:
		await DialogueManager.play(timeline)
		state["done"] = true
	runner.call()
	for i: int in 1200:
		if state["done"]:
			break
		await wait_seconds(0.05)
		var ev := InputEventAction.new()
		ev.action = &"dialogic_default_action"
		ev.pressed = true
		Input.parse_input_event(ev)
	Dialogic.Text.text_started.disconnect(shown)
	return state


func test_all_timelines_play_to_the_end() -> void:
	for timeline: StringName in TIMELINES:
		var state: Dictionary = await _play_to_end(timeline)
		assert_true(state["done"], "%s finished" % timeline)
		assert_gt(state["lines"], 0, "%s displayed text" % timeline)
		assert_false(DialogueManager.is_playing())
