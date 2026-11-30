extends RoutedTest
## The real bakery scene: spots, recipe panel, inventory panel, first-visit nudge.


func after_each() -> void:
	for i: int in 30:
		if not DialogueManager.is_playing():
			break
		DialogueManager.skip()
		await wait_process_frames(2)
	await super.after_each()


func _open_recipes(bakery: Node) -> RecipePanel:
	press(bakery, "TableButton")
	var panel: RecipePanel = bakery.get_node("%RecipePanel") as RecipePanel
	assert_true(panel.visible, "recipe panel opened")
	return panel


func test_new_bakery_shows_kitchen_with_three_spots_and_hidden_panels() -> void:
	var bakery: Node = await route(&"bakery")
	for spot: String in ["TableButton", "InventoryButton", "DoorButton"]:
		assert_not_null(bakery.get_node("%" + spot), spot)
	assert_false((bakery.get_node("%RecipePanel") as Control).visible)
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


func test_recipe_panel_lists_all_recipes_with_missing_highlighted() -> void:
	GameState.add_ingredients({&"flour": 2, &"sugar": 1})
	var bakery: Node = await route(&"bakery")
	var panel: RecipePanel = _open_recipes(bakery)
	assert_eq(panel.rows.size(), 4)
	var bun: RecipeRow = panel.get_row(&"plain_bun")
	assert_eq(bun.ingredient_labels[&"flour"].text, "Flour 2/2")
	assert_false(bun.is_missing(&"flour"))
	var tart: RecipeRow = panel.get_row(&"frog_eye_tart")
	assert_true(tart.is_missing(&"frog_eyes"))
	assert_true(tart.is_missing(&"butter"))
	assert_false(tart.is_missing(&"flour"))
	var missing_color: Color = tart.ingredient_labels[&"frog_eyes"].get_theme_color(&"font_color")
	var have_color: Color = tart.ingredient_labels[&"flour"].get_theme_color(&"font_color")
	assert_eq(missing_color, tart.missing_color, "missing ingredient is highlighted")
	assert_eq(have_color, tart.have_color)
	assert_eq(tart.ingredient_labels[&"frog_eyes"].text, "Frog Eyes 0/2")


func test_craft_button_only_enabled_when_affordable() -> void:
	GameState.add_ingredients({&"flour": 2, &"sugar": 1})
	var bakery: Node = await route(&"bakery")
	var panel: RecipePanel = _open_recipes(bakery)
	assert_false((panel.get_row(&"plain_bun").get_node("%CraftButton") as Button).disabled)
	for id: StringName in [&"frog_eye_tart", &"bat_wing_biscuits", &"dream_cake"]:
		assert_true((panel.get_row(id).get_node("%CraftButton") as Button).disabled, "%s unaffordable" % id)


func test_crafting_through_the_panel_button() -> void:
	GameState.add_ingredients({&"flour": 5, &"sugar": 1})
	var bakery: Node = await route(&"bakery")
	var panel: RecipePanel = _open_recipes(bakery)
	watch_signals(EventBus)
	var bun_row: RecipeRow = panel.get_row(&"plain_bun")
	press(bun_row, "CraftButton")
	assert_eq(GameState.get_ingredient_count(&"flour"), 3)
	assert_eq(GameState.get_ingredient_count(&"sugar"), 0)
	assert_eq(GameState.get_crafted_count(&"plain_bun"), 1)
	assert_signal_emitted_with_parameters(EventBus, "good_crafted", [&"plain_bun"])
	# UI refreshed: no sugar left so the button is disabled and the label is red.
	assert_true((bun_row.get_node("%CraftButton") as Button).disabled)
	assert_eq(bun_row.ingredient_labels[&"flour"].text, "Flour 3/2")
	assert_true(bun_row.is_missing(&"sugar"))


func test_panel_updates_when_ingredients_arrive_while_open() -> void:
	var bakery: Node = await route(&"bakery")
	var panel: RecipePanel = _open_recipes(bakery)
	var bun_button: Button = panel.get_row(&"plain_bun").get_node("%CraftButton") as Button
	assert_true(bun_button.disabled)
	GameState.add_ingredients({&"flour": 2, &"sugar": 1})
	assert_false(bun_button.disabled)


func test_close_button_hides_panels() -> void:
	var bakery: Node = await route(&"bakery")
	var panel: RecipePanel = _open_recipes(bakery)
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
	var panel: RecipePanel = _open_recipes(bakery)
	assert_false((panel.get_row(&"plain_bun").get_node("%CraftButton") as Button).disabled)


func test_door_starts_a_run_via_the_router() -> void:
	var bakery: Node = await route(&"bakery")
	press(bakery, "DoorButton")
	assert_not_null(await wait_for_scene(&"dungeon_map"))
	assert_eq(SceneRouter.current_payload, {}, "empty payload starts a new run")
