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
	await wait_for_scene(&"intro")
	# Dialogue is skipped in tests, so the intro finishes by itself.
	var bakery: Node = await wait_for_scene(&"bakery")
	assert_true(GameState.get_flag(&"intro_seen"))
	press(bakery, "DoorButton")
	var dungeon: DungeonRun = await wait_for_scene(&"dungeon") as DungeonRun
	assert_not_null(dungeon, "the door opens the dungeon")
	dungeon.get_hud().press_abandon()
	dungeon.get_hud().press_abandon()
	assert_not_null(await wait_for_scene(&"bakery"))
