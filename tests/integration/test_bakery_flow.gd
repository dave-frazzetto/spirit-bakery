extends RoutedTest
## The real bakery scene (a walkable room): spots, planning panel, inventory panel, first-visit nudge.


func after_each() -> void:
	for i: int in 30:
		if not DialogueManager.is_playing():
			break
		DialogueManager.skip()
		await wait_process_frames(2)
	await super.after_each()


func _open_table(bakery: Node) -> PlanningPanel:
	bakery.open_table()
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
	# What one Plain Bun takes, read from its recipe (tests never pin data/ amounts).
	var bun: RecipeData = load("res://data/recipes/plain_bun.tres")
	var drops: Dictionary[StringName, int] = {}
	for amount: IngredientAmount in bun.ingredients:
		drops[amount.ingredient.id] = amount.amount
	GameState.add_ingredients(drops)
	SceneRouter.goto(&"bakery")
	var bakery: Node = await wait_for_scene(&"bakery")
	var panel: PlanningPanel = _open_table(bakery)
	assert_false(panel.get_row(&"plain_bun").is_blocked(), "the drops are enough for a plain bun")


func test_door_starts_a_run_via_the_router() -> void:
	var bakery: Node = await route(&"bakery")
	bakery.enter_dungeon()
	assert_not_null(await wait_for_scene(&"dungeon"))
	assert_eq(SceneRouter.current_payload, {}, "empty payload starts a new run")


func test_door_locks_for_the_day_and_waking_shows_the_summary() -> void:
	var bakery: Node = await route(&"bakery")
	var door: WorldDoor = bakery.abyss_door()
	assert_false(door.is_locked(), "the door is open on a new day")
	EventBus.run_started.emit()
	assert_true(door.is_locked(), "one expedition a day: the door locks once a run started")
	bakery.enter_dungeon()
	assert_eq(SceneRouter.current_scene_id, &"bakery", "a locked door goes nowhere")
	DayCycle.sleep()
	SceneRouter.goto(&"bakery")
	bakery = await wait_for_scene(&"bakery")
	door = bakery.abyss_door()
	assert_false(door.is_locked(), "sleeping unlocks the door")
	var popup: DaySummaryPopup = bakery.summary_popup()
	assert_true(popup.visible, "waking shows yesterday's summary")
	popup.close()
	assert_null(GameState.last_day_summary, "the summary shows once")


func test_book_tabs_are_absent_until_revealed_and_nav_skips_them() -> void:
	await route(&"main_menu")
	SceneRouter.goto(&"bakery")
	var bakery: Node = await wait_for_scene(&"bakery")
	var panel: PlanningPanel = _open_table(bakery)
	assert_eq(panel.visible_sections(), [PlanningPanel.SECTION_RECIPES] as Array[int], "a new game shows Recipes only")
	panel.open_section(PlanningPanel.SECTION_HEXES)
	assert_eq(panel.current_section(), PlanningPanel.SECTION_RECIPES, "a hidden section does not open")
	var recipe_pages: int = panel.page_count()
	GameState.set_flag(BookTabs.revealed_flag(BookTabs.HEXES))
	panel.close()
	panel.open()
	assert_eq(panel.visible_sections(), [PlanningPanel.SECTION_RECIPES, PlanningPanel.SECTION_HEXES] as Array[int])
	assert_eq(panel.page_count(), recipe_pages + 1, "pages of a skipped hidden section do not count")
	assert_true(panel.is_tab_pulsing(PlanningPanel.SECTION_HEXES), "revealed, not clicked: pulses")
	panel.open_section(PlanningPanel.SECTION_HEXES)
	assert_eq(panel.current_section(), PlanningPanel.SECTION_HEXES)
	assert_false(panel.is_tab_pulsing(PlanningPanel.SECTION_HEXES), "the first click ends the pulse")
	assert_true(GameState.get_flag(BookTabs.visited_flag(BookTabs.HEXES)))


func test_due_tab_is_revealed_when_the_book_opens() -> void:
	await route(&"main_menu")
	GameState.set_flag(BookTabs.TOUR_FLAG)
	GameState.day = 40
	SceneRouter.goto(&"bakery")
	var bakery: Node = await wait_for_scene(&"bakery")
	var panel: PlanningPanel = _open_table(bakery)
	await wait_process_frames(40)
	assert_true(BookTabs.is_visible(BookTabs.FAMILIARS), "the next tab in order is revealed")
	assert_false(BookTabs.is_visible(BookTabs.UPGRADES), "one onboarding a day")
	assert_eq(GameState.book_last_reveal_day, GameState.day)
	assert_true(panel.is_section_visible(PlanningPanel.SECTION_FAMILIARS))
