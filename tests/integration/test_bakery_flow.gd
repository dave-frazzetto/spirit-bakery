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


func test_new_bakery_shows_kitchen_with_three_spots_and_hidden_panels() -> void:
	var bakery: Node = await route(&"bakery")
	for spot: String in ["TableButton", "InventoryButton", "DoorButton"]:
		assert_not_null(bakery.get_node("%" + spot), spot)
	assert_false((bakery.get_node("%PlanningPanel") as Control).visible)
	assert_false((bakery.get_node("%InventoryPanel") as Control).visible)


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


func test_input_blocker_is_up_only_while_dialogue_plays() -> void:
	DialogueManager.skip_all = false
	var bakery: Node = await route(&"bakery")
	var blocker: Control = bakery.get_node("%InputBlocker") as Control
	await wait_process_frames(3)
	assert_true(DialogueManager.is_playing(), "nudge is playing")
	assert_true(blocker.visible, "kitchen clicks are blocked during dialogue")
	DialogueManager.skip()
	await wait_process_frames(5)
	assert_false(blocker.visible, "clicks work again afterwards")


func test_close_button_hides_panels() -> void:
	var bakery: Node = await route(&"bakery")
	var panel: PlanningPanel = _open_table(bakery)
	press(panel, "CloseButton")
	assert_false(panel.visible)
	press(bakery, "InventoryButton")
	var inventory: InventoryPanel = bakery.get_node("%InventoryPanel") as InventoryPanel
	assert_true(inventory.visible)
	press(inventory, "CloseButton")
	assert_false(inventory.visible)


func test_inventory_panel_shows_counts_and_dims_zero() -> void:
	GameState.add_ingredients({&"flour": 3, &"bat_wings": 2})
	GameState.add_crafted_good(&"plain_bun", 2)
	var bakery: Node = await route(&"bakery")
	press(bakery, "InventoryButton")
	var panel: InventoryPanel = bakery.get_node("%InventoryPanel") as InventoryPanel
	assert_eq(panel.ingredient_entries.size(), 7, "all seven ingredients listed")
	assert_eq(panel.ingredient_text(&"flour"), "Flour x3")
	assert_eq(panel.ingredient_text(&"bat_wings"), "Bat Wings x2")
	assert_eq(panel.ingredient_text(&"spirit_essence"), "Spirit Essence x0")
	assert_eq(panel.ingredient_entries[&"flour"].modulate.a, 1.0)
	assert_lt(panel.ingredient_entries[&"spirit_essence"].modulate.a, 0.6, "zero is dimmed")
	assert_eq(panel.good_text(&"plain_bun"), "Plain Bun x2")
	assert_lt(panel.good_entries[&"dream_cake"].modulate.a, 0.6)


func test_ingredients_brought_back_from_a_run_show_up() -> void:
	await route(&"dungeon_map")
	GameState.add_ingredients({&"flour": 2, &"sugar": 1})
	SceneRouter.goto(&"bakery")
	var bakery: Node = await wait_for_scene(&"bakery")
	var panel: PlanningPanel = _open_table(bakery)
	assert_false(panel.get_row(&"plain_bun").is_blocked(), "the drops are enough for a plain bun")


func test_door_starts_a_run_via_the_router() -> void:
	var bakery: Node = await route(&"bakery")
	press(bakery, "DoorButton")
	assert_not_null(await wait_for_scene(&"dungeon_map"))
	assert_eq(SceneRouter.current_payload, {}, "empty payload starts a new run")
