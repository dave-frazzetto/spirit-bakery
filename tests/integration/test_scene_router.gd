extends RoutedTest
## SceneRouter contract: payload before _ready, return-to-caller, double goto.


func test_payload_is_delivered_before_ready() -> void:
	var request := CombatRequest.new()
	request.health = 17
	request.max_health = 40
	var combat: CombatScene = await route(&"combat", {SceneRouter.KEY_COMBAT_REQUEST: request}) as CombatScene
	assert_eq(SceneRouter.current_payload.get(SceneRouter.KEY_COMBAT_REQUEST), request)
	assert_eq(combat.get_engine().witch.health, 17, "_ready already saw the payload")


func test_return_to_caller_merges_result_into_return_payload() -> void:
	await route(&"main_menu", {
		SceneRouter.KEY_RETURN_SCENE: &"bakery",
		SceneRouter.KEY_RETURN_PAYLOAD: {&"marker": 7},
	})
	SceneRouter.return_to_caller({&"extra": true})
	await wait_for_scene(&"bakery")
	assert_eq(SceneRouter.current_payload.get(&"marker"), 7)
	assert_eq(SceneRouter.current_payload.get(&"extra"), true)


func test_return_to_caller_without_caller_uses_fallback() -> void:
	await route(&"main_menu")
	SceneRouter.return_to_caller({}, &"bakery")
	assert_not_null(await wait_for_scene(&"bakery"))


func test_double_goto_in_one_frame_routes_once() -> void:
	await route(&"main_menu")
	watch_signals(SceneRouter)
	SceneRouter.goto(&"bakery")
	SceneRouter.goto(&"intro")
	await wait_for_scene(&"bakery")
	await wait_process_frames(3)
	assert_eq(SceneRouter.current_scene_id, &"bakery")
	assert_signal_emit_count(SceneRouter, "scene_changed", 1)
	assert_eq(host.get_child_count(), 1, "only one routed scene alive")


func test_placeholder_full_loop() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	await pass_prologue()
	# Dialogue is skipped in tests, so the intro finishes by itself.
	var bakery: Node = await wait_for_scene(&"bakery")
	assert_true(GameState.get_flag(&"intro_seen"))
	bakery.enter_dungeon()
	var dungeon: DungeonRun = await wait_for_scene(&"dungeon") as DungeonRun
	assert_not_null(dungeon, "the door opens the dungeon")
	assert_true(dungeon.abandon())
	assert_not_null(await wait_for_scene(&"bakery"))


func test_a_preloaded_scene_is_kept_and_still_built_fresh_each_time() -> void:
	assert_true(SceneRouter.preload_scene(&"combat"))
	var path: String = SceneRouter.SCENES[&"combat"]
	assert_true(ResourceLoader.has_cached(path), "held by the router, not by a scene")
	var first: Node = SceneRouter.instantiate(&"combat")
	var second: Node = SceneRouter.instantiate(&"combat")
	assert_ne(first, second)
	first.free()
	second.free()


func test_a_bare_copy_shows_the_screen_without_its_side_effects() -> void:
	var flags: Dictionary[StringName, bool] = GameState.story_flags.duplicate()
	for id: StringName in BootWarmUp.DRAWN:
		assert_has(BootWarmUp.LOADED, id, "a drawn screen is loaded first")
		var copy: Node = SceneRouter.instantiate_bare(id)
		assert_not_null(copy, "%s is a registered screen" % id)
		assert_null(copy.get_script())
		add_child_autofree(copy)
		await wait_physics_frames(2)
		assert_false(SaveScenes.has_active(), "%s registers nothing" % id)
		assert_false(DialogueManager.is_playing(), "%s starts no dialogue" % id)
	assert_eq(GameState.story_flags, flags, "no flag was set")
