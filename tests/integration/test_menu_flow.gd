extends RoutedTest
## Main menu buttons.


func test_new_game_resets_state_and_starts_the_prologue() -> void:
	GameState.add_ingredients({&"flour": 4})
	GameState.set_flag(&"bakery_nudge_seen")
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	assert_true(GameState.ingredients.is_empty())
	assert_false(GameState.get_flag(&"bakery_nudge_seen"))
	assert_not_null(await wait_for_scene(&"prologue"))


## Rule: the main menu opens the settings panel over itself, and Back closes it.
func test_settings_button_opens_the_settings_panel_and_back_closes_it() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "SettingsButton")
	assert_true(menu.is_settings_open())
	var panel: Node = menu.find_child("SettingsPanel", true, false)
	if panel == null:
		panel = menu.get_child(menu.get_child_count() - 1)
	assert_true(panel is SettingsPanel)
	press(panel, "BackButton")
	await get_tree().process_frame
	assert_false(menu.is_settings_open())


## Rule: the debug button sits in the bottom-right corner outside the button column, so the column's layout does not depend on it.
func test_the_debug_button_is_outside_the_button_column() -> void:
	var menu: Node = await route(&"main_menu")
	var debug: Control = menu.find_child("DebugButton", true, false)
	var column: Control = menu.find_child("Buttons", true, false)
	assert_false(column.is_ancestor_of(debug))
	assert_eq(debug.anchor_left, 1.0)
	assert_eq(debug.anchor_top, 1.0)


func test_debug_button_opens_the_debug_menu_and_its_combat_test() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "DebugButton")
	var debug: Node = await wait_for_scene(&"debug_menu")
	assert_not_null(debug)
	press(debug, "CombatTestButton")
	assert_not_null(await wait_for_scene(&"combat_test"))


func test_debug_fresh_game_lands_in_the_bakery_with_the_intro_seen() -> void:
	GameState.add_ingredients({&"flour": 4})
	var debug: Node = await route(&"debug_menu")
	press(debug, "FreshGameButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_true(GameState.ingredients.is_empty())
	assert_true(GameState.get_flag(&"intro_seen"))
	assert_eq(GameState.day, 1)


func test_debug_end_game_lands_in_the_bakery_with_everything_unlocked() -> void:
	var debug: Node = await route(&"debug_menu")
	var flags: Array[StringName] = debug.end_game_story_flags()
	press(debug, "EndGameButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_eq(GameState.day, 1)
	assert_true(GameState.get_flag(&"intro_seen"))
	for flag: StringName in flags:
		assert_true(GameState.get_flag(flag), "flag %s set" % flag)
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade != null:
			assert_eq(GameState.bakery_upgrades.has(upgrade.id), upgrade.is_active(), "%s owned only when active" % upgrade.id)
	var chart: StarChartData = StarChart.chart_of(&"obi")
	assert_eq(StarChart.bought(&"obi"), chart.star_cap())
	assert_eq(StarChart.unspent(&"obi"), 0, "the end game spends every bought star")
	assert_true(StarChart.is_lit(&"obi", chart.root_star))
	assert_eq(GameState.popularity, DayCycle.bakery_settings().popularity_max)
	assert_false(GameState.ingredients.is_empty())


func test_game_menu_pauses_resumes_and_leaves_to_the_main_menu() -> void:
	await route(&"bakery")
	assert_true(GameMenu.is_available())
	GameMenu.open()
	assert_true(GameMenu.is_open())
	assert_true(get_tree().paused)
	GameMenu.close()
	assert_false(get_tree().paused)
	GameMenu.open()
	press(GameMenu, "MainMenuButton")
	assert_not_null(await wait_for_scene(&"main_menu"))
	assert_false(get_tree().paused)
	assert_false(GameMenu.is_available(), "no game menu on the main menu")


func test_pastry_time_fast_forward_bakes_every_bar_left_as_normal() -> void:
	var pastry: PastryTimeScene = await route(&"pastry_time", {PastryTimeScene.KEY_INSTANT: true})
	pastry.fast_forward()
	assert_not_null(await wait_for_scene(&"shift_results"))
	var result: ShiftResult = GameState.last_shift_result
	assert_eq(result.zones.size(), result.plan.slots.size(), "one zone per slot")
	for zone: int in result.zones:
		assert_eq(zone, TimingBarData.Zone.NORMAL)


func test_pastry_time_runs_one_bar_per_slot_and_a_press_stops_the_pointer() -> void:
	var a := RecipeData.new()
	a.id = &"plain_bun"
	a.display_name = "A"
	var b := RecipeData.new()
	b.id = &"dream_cake"
	b.display_name = "B"
	GameState.pending_shift = ShiftPlan.new([PlanSlot.new(a, 2), PlanSlot.new(b, 1)] as Array[PlanSlot])
	var pastry: PastryTimeScene = await route(&"pastry_time", {})
	pastry.skip_to_bars()
	assert_eq(pastry.get_phase(), PastryTimeScene.Phase.BARS)
	assert_eq(pastry.current_index(), 0)
	while pastry.get_bar_state() != PastryTimeScene.BarState.SWEEP:
		await wait_process_frames(1)
	assert_true(pastry.press())
	assert_eq(pastry.get_zones().size(), 1, "one press resolves the first bar")
	assert_true(pastry.press(), "a second press during the result is swallowed")
	assert_eq(pastry.get_zones().size(), 1, "no retry")
	pastry.fast_forward()
	assert_not_null(await wait_for_scene(&"shift_results"))
	assert_eq(GameState.last_shift_result.zones.size(), 2)


func test_debug_from_the_game_menu_comes_back_to_the_same_paused_scene() -> void:
	var bakery: Node = await route(&"bakery")
	GameMenu.open()
	press(GameMenu, "DebugButton")
	assert_true(GameMenu.is_debug_open())
	assert_true(get_tree().paused, "the scene stays paused under the debug menu")
	assert_eq(SceneRouter.current_scene_node, bakery, "no scene switch")
	var debug: Node = GameMenu.find_child("DebugMenu", true, false)
	press(debug, "BackButton")
	assert_false(GameMenu.is_debug_open())
	assert_true(GameMenu.is_open(), "Back returns to the game menu")
	assert_eq(SceneRouter.current_scene_node, bakery, "the same scene, exactly as it was")
	GameMenu.close()
	assert_false(get_tree().paused)


func test_debug_overlay_action_that_routes_closes_it_and_unpauses() -> void:
	await route(&"bakery")
	GameMenu.open()
	press(GameMenu, "DebugButton")
	var debug: Node = GameMenu.find_child("DebugMenu", true, false)
	press(debug, "GoToBakeryButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_false(GameMenu.is_debug_open())
	assert_false(get_tree().paused)
