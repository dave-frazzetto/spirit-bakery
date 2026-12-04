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


func test_combat_test_button_routes_to_combat_test() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "CombatTestButton")
	assert_not_null(await wait_for_scene(&"combat_test"))
