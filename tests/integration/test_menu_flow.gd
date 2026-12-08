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
