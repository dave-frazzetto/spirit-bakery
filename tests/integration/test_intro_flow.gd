extends RoutedTest
## New Game -> prologue (skipped) -> intro -> bakery, skip and double-finish guards.


func after_each() -> void:
	# Real dialogue may still be playing (bakery nudge): end it before the next test.
	for i: int in 30:
		if not DialogueManager.is_playing():
			break
		DialogueManager.skip()
		await wait_process_frames(2)
	await super.after_each()


func test_intro_plays_timeline_then_loads_bakery() -> void:
	var started: Array[StringName] = []
	DialogueManager.timeline_started.connect(func(t: StringName) -> void: started.append(t))
	await route(&"intro")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_eq(started[0], &"intro", "intro timeline played first")
	assert_true(GameState.get_flag(&"intro_seen"))


func test_skip_button_ends_intro_and_goes_to_bakery() -> void:
	DialogueManager.skip_all = false
	var intro: Node = await route(&"intro")
	await wait_seconds(1.0)
	assert_true(DialogueManager.is_playing(), "intro dialogue is playing")
	press(intro, "SkipButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_true(GameState.get_flag(&"intro_seen"))
	assert_false(DialogueManager.is_playing() and DialogueManager.get("_current") == &"intro")


func test_finish_is_guarded_against_double_calls() -> void:
	DialogueManager.skip_all = false
	var intro: Node = await route(&"intro")
	await wait_seconds(1.0)
	watch_signals(SceneRouter)
	intro.call(&"finish")
	intro.call(&"finish")
	intro.call(&"skip")
	await wait_for_scene(&"bakery")
	await wait_process_frames(5)
	assert_signal_emit_count(SceneRouter, "scene_changed", 1)
	assert_eq(host.get_child_count(), 1)


func test_new_game_from_menu_reaches_bakery_with_empty_inventory() -> void:
	GameState.add_ingredients({&"ghostwheat": 9})
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	assert_true(await pass_prologue(), "New Game -> prologue -> intro")
	var bakery: Node = await wait_for_scene(&"bakery")
	assert_not_null(bakery)
	assert_true(GameState.ingredients.is_empty(), "new game resets the inventory")
	assert_true(GameState.get_flag(&"intro_seen"))
