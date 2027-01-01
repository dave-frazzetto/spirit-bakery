extends GutTest
## When the Go to sleep moon lights its quiet ring ([SleepHint]): the day is spent and the player has idled long
## enough. Fixtures only: the threshold comes from an injected BakerySettings, the stock is set here.

var _settings: BakerySettings


func before_each() -> void:
	GameState.start_new_game()
	_settings = BakerySettings.new()
	_settings.sleep_hint_idle_seconds = 10.0
	DayCycle.bakery_settings_override = _settings
	DayCycle.drink_menu_override = DrinkMenu.new()
	DayCycle.book_override = _book_of_one_recipe()
	_stock_one_pastry()


func after_each() -> void:
	DayCycle.reset_overrides()
	GameState.start_new_game()


func _book_of_one_recipe() -> RecipeBook:
	var flour := IngredientData.new()
	flour.id = &"test_flour"
	var part := IngredientAmount.new()
	part.ingredient = flour
	part.amount = 2
	var recipe := RecipeData.new()
	recipe.id = &"bun"
	recipe.ingredients = [part] as Array[IngredientAmount]
	var book := RecipeBook.new()
	book.recipes = [recipe] as Array[RecipeData]
	book.ingredients = [flour] as Array[IngredientData]
	return book


## Enough in the pantry for one pastry: tonight's bake is still possible.
func _stock_one_pastry() -> void:
	GameState.add_ingredient(&"test_flour", 2)


func _spend_everything_but_the_shop() -> void:
	GameState.door_used_today = true
	GameState.shift_locked = true


func test_a_fresh_day_is_not_spent() -> void:
	assert_false(SleepHint.day_is_spent())
	assert_false(SleepHint.ring_due(999.0))


func test_the_expedition_and_the_bake_are_both_needed() -> void:
	GameState.door_used_today = true
	assert_false(SleepHint.day_is_spent(), "the cauldron is still hot")
	GameState.door_used_today = false
	GameState.shift_locked = true
	assert_false(SleepHint.day_is_spent(), "the door is still open")


func test_an_open_shop_with_stock_keeps_the_day_going() -> void:
	_spend_everything_but_the_shop()
	DayCycle.open_shop()
	GameState.crafted_goods = {&"bun": 2} as Dictionary[StringName, int]
	assert_false(SleepHint.day_is_spent(), "the shop can still hold its session")
	DayCycle.begin_shop_session()
	assert_true(SleepHint.day_is_spent(), "today's session was held")


func test_a_shop_with_nothing_to_sell_does_not_count() -> void:
	_spend_everything_but_the_shop()
	DayCycle.open_shop()
	GameState.crafted_goods = {} as Dictionary[StringName, int]
	GameState.jinxed_goods = {} as Dictionary[StringName, int]
	assert_true(SleepHint.day_is_spent())
	var espresso := DrinkData.new()
	espresso.id = &"espresso"
	DayCycle.drink_menu_override.drinks = [espresso] as Array[DrinkData]
	assert_true(SleepHint.day_is_spent(), "drinks alone bring nobody")
	GameState.jinxed_goods = {&"bun": 1} as Dictionary[StringName, int]
	assert_false(SleepHint.day_is_spent(), "a jinxed pastry can be served at a table")


func test_the_ring_waits_for_the_idle_threshold() -> void:
	_spend_everything_but_the_shop()
	assert_false(SleepHint.ring_due(_settings.sleep_hint_idle_seconds - 0.1))
	assert_true(SleepHint.ring_due(_settings.sleep_hint_idle_seconds))


func test_a_cauldron_with_nothing_to_bake_counts_as_cold() -> void:
	GameState.door_used_today = true
	assert_false(SleepHint.day_is_spent(), "a pastry can still be baked")
	GameState.remove_ingredient(&"test_flour", 1)
	assert_true(SleepHint.day_is_spent(), "the pantry no longer covers the recipe")
