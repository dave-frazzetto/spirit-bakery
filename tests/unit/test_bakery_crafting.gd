extends GutTest
## Node-free crafting rules and the recipe book (SDD 9.3, 9.4, 9.5).

const BOOK: RecipeBook = preload("res://data/recipe_book.tres")


func before_each() -> void:
	GameState.start_new_game()


func _recipe(id: StringName) -> RecipeData:
	for recipe: RecipeData in BOOK.recipes:
		if recipe.id == id:
			return recipe
	return null


func test_recipe_book_lists_four_recipes_with_exact_quantities() -> void:
	assert_eq(BOOK.recipes.size(), 4)
	var expected: Dictionary = {
		&"plain_bun": {&"flour": 2, &"sugar": 1},
		&"frog_eye_tart": {&"flour": 2, &"butter": 1, &"frog_eyes": 2},
		&"bat_wing_biscuits": {&"sugar": 1, &"butter": 1, &"bat_wings": 2},
		&"dream_cake": {&"flour": 2, &"sugar": 2, &"glowing_mushroom": 1, &"spirit_essence": 1},
	}
	for id: StringName in expected:
		var recipe: RecipeData = _recipe(id)
		assert_not_null(recipe, "recipe %s in book" % id)
		if recipe != null:
			assert_eq(Crafting.required(recipe), expected[id], "%s quantities" % id)


func test_recipe_book_lists_all_seven_ingredients_uniquely() -> void:
	assert_eq(BOOK.ingredients.size(), 7)
	var seen: Dictionary[StringName, bool] = {}
	for ingredient: IngredientData in BOOK.ingredients:
		assert_false(seen.has(ingredient.id), "unique %s" % ingredient.id)
		seen[ingredient.id] = true


func test_can_craft_and_missing() -> void:
	var bun: RecipeData = _recipe(&"plain_bun")
	assert_false(Crafting.can_craft(bun, {}))
	assert_eq(Crafting.missing(bun, {}), {&"flour": 2, &"sugar": 1})
	assert_eq(Crafting.missing(bun, {&"flour": 1, &"sugar": 5}), {&"flour": 1})
	assert_true(Crafting.can_craft(bun, {&"flour": 2, &"sugar": 1}))
	assert_true(Crafting.missing(bun, {&"flour": 9, &"sugar": 9}).is_empty())


func test_exotic_recipe_needs_rare_ingredient() -> void:
	var cake: RecipeData = _recipe(&"dream_cake")
	var stock: Dictionary = {&"flour": 9, &"sugar": 9, &"glowing_mushroom": 9}
	assert_false(Crafting.can_craft(cake, stock))
	assert_eq(Crafting.missing(cake, stock), {&"spirit_essence": 1})


func test_craft_removes_ingredients_and_adds_one_good() -> void:
	GameState.add_ingredients({&"flour": 5, &"sugar": 1})
	watch_signals(EventBus)
	assert_true(Crafting.craft(_recipe(&"plain_bun")))
	assert_eq(GameState.get_ingredient_count(&"flour"), 3)
	assert_eq(GameState.get_ingredient_count(&"sugar"), 0)
	assert_eq(GameState.get_crafted_count(&"plain_bun"), 1)
	assert_signal_emitted_with_parameters(EventBus, "good_crafted", [&"plain_bun"])


func test_craft_when_unaffordable_changes_nothing() -> void:
	GameState.add_ingredients({&"flour": 2})
	watch_signals(EventBus)
	assert_false(Crafting.craft(_recipe(&"plain_bun")))
	assert_eq(GameState.get_ingredient_count(&"flour"), 2, "nothing removed")
	assert_eq(GameState.get_crafted_count(&"plain_bun"), 0)
	assert_signal_not_emitted(EventBus, "good_crafted")


func test_crafting_twice_counts_twice() -> void:
	GameState.add_ingredients({&"flour": 4, &"sugar": 2})
	assert_true(Crafting.craft(_recipe(&"plain_bun")))
	assert_true(Crafting.craft(_recipe(&"plain_bun")))
	assert_false(Crafting.craft(_recipe(&"plain_bun")))
	assert_eq(GameState.get_crafted_count(&"plain_bun"), 2)
	assert_true(GameState.ingredients.is_empty())
