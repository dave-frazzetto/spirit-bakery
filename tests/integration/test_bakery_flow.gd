extends RoutedTest
## The real bakery scene: spots, planning panel, inventory panel, first-visit nudge.


func after_each() -> void:
	for i: int in 30:
		if not DialogueManager.is_playing():
			break
		DialogueManager.skip()
		await wait_process_frames(2)
	await super.after_each()


func _open_table(bakery: Node) -> PlanningPanel:
	press(bakery, "TableButton")
	var panel: PlanningPanel = bakery.get_node("%PlanningPanel") as PlanningPanel
	assert_true(panel.visible, "planning panel opened")
	return panel


func test_first_visit_plays_nudge_once() -> void:
	watch_signals(DialogueManager)
	await route(&"bakery")
	await wait_process_frames(3)
	assert_signal_emit_count(DialogueManager, "timeline_started", 1)
	assert_signal_emitted_with_parameters(DialogueManager, "timeline_started", [&"obi_bakery_nudge"])
	assert_true(GameState.get_flag(&"bakery_nudge_seen"))
	# Back to the bakery later: no replay.
	await route(&"main_menu")
	await route(&"bakery")
	await wait_process_frames(3)
	assert_signal_emit_count(DialogueManager, "timeline_started", 1, "nudge not replayed")


func test_ingredients_brought_back_from_a_run_show_up() -> void:
	await route(&"main_menu")
	GameState.add_ingredients({&"flour": 2, &"sugar": 1})
	SceneRouter.goto(&"bakery")
	var bakery: Node = await wait_for_scene(&"bakery")
	var panel: PlanningPanel = _open_table(bakery)
	assert_false(panel.get_row(&"plain_bun").is_blocked(), "the drops are enough for a plain bun")


func test_door_starts_a_run_via_the_router() -> void:
	var bakery: Node = await route(&"bakery")
	press(bakery, "DoorButton")
	assert_not_null(await wait_for_scene(&"dungeon"))
	assert_eq(SceneRouter.current_payload, {}, "empty payload starts a new run")


func test_door_locks_for_the_day_and_waking_shows_the_summary_then_the_orders() -> void:
	var bakery: Node = await route(&"bakery")
	var door: KitchenSpot = bakery.get_node("%DoorButton") as KitchenSpot
	assert_false(door.is_locked(), "the door is open on a new day")
	EventBus.run_started.emit()
	assert_true(door.is_locked(), "one expedition a day: the door locks once a run started")
	bakery.enter_dungeon()
	assert_eq(SceneRouter.current_scene_id, &"bakery", "a locked door goes nowhere")
	DayCycle.sleep()
	SceneRouter.goto(&"bakery")
	bakery = await wait_for_scene(&"bakery")
	door = bakery.get_node("%DoorButton") as KitchenSpot
	assert_false(door.is_locked(), "sleeping unlocks the door")
	var popup: DaySummaryPopup = bakery.summary_popup()
	assert_true(popup.visible, "waking shows yesterday's summary")
	assert_eq(popup.order_line_texts().size(), popup.summary.orders_failed() + popup.summary.orders_filled())
	popup.close()
	assert_null(GameState.last_day_summary, "the summary shows once")
	assert_true(bakery.orders_panel().visible, "closing it opens today's orders")
	assert_eq(bakery.orders_panel().cards.size(), GameState.current_orders.size())
	assert_true(GameState.orders_board_seen_today)
