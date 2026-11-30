extends GutTest
## Node-free crafting rules (SDD 9.3, 9.4, 9.5) on in-memory recipes, and the shipped recipe book's integrity.
## The rules tests never read the designer's recipes, so changing quantities in `data/` does not break them.

const BOOK: RecipeBook = preload("res://data/recipe_book.tres")


func before_each() -> void:
	GameState.start_new_game()


## A recipe made in memory: [param needs] maps ingredient id to amount.
func _recipe(id: StringName, needs: Dictionary) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = id
	for ingredient_id: StringName in needs:
		var ingredient := IngredientData.new()
		ingredient.id = ingredient_id
		var amount := IngredientAmount.new()
		amount.ingredient = ingredient
		amount.amount = needs[ingredient_id]
		recipe.ingredients.append(amount)
	return recipe


func _bun() -> RecipeData:
	return _recipe(&"test_bun", {&"flour": 2, &"sugar": 1})


func test_recipe_book_is_well_formed() -> void:
	assert_false(BOOK.recipes.is_empty(), "there is something to bake")
	var known: Dictionary[StringName, bool] = {}
	for ingredient: IngredientData in BOOK.ingredients:
		assert_ne(ingredient.id, &"", "ingredient has an id")
		assert_false(known.has(ingredient.id), "unique ingredient %s" % ingredient.id)
		known[ingredient.id] = true
	var recipe_ids: Dictionary[StringName, bool] = {}
	for recipe: RecipeData in BOOK.recipes:
		assert_false(recipe_ids.has(recipe.id), "unique recipe %s" % recipe.id)
		recipe_ids[recipe.id] = true
		assert_false(recipe.ingredients.is_empty(), "%s needs something" % recipe.id)
		for need: IngredientAmount in recipe.ingredients:
			assert_not_null(need.ingredient, "%s: no empty ingredient slot" % recipe.id)
			if need.ingredient != null:
				assert_true(known.has(need.ingredient.id), "%s uses %s, which the book lists" % [recipe.id, need.ingredient.id])
			assert_gt(need.amount, 0)


func test_required_sums_the_ingredient_list() -> void:
	assert_eq(Crafting.required(_recipe(&"r", {&"flour": 2, &"butter": 1})), {&"flour": 2, &"butter": 1})


func test_can_craft_and_missing() -> void:
	var bun: RecipeData = _bun()
	assert_false(Crafting.can_craft(bun, {}))
	assert_eq(Crafting.missing(bun, {}), {&"flour": 2, &"sugar": 1})
	assert_eq(Crafting.missing(bun, {&"flour": 1, &"sugar": 5}), {&"flour": 1})
	assert_true(Crafting.can_craft(bun, {&"flour": 2, &"sugar": 1}))
	assert_true(Crafting.missing(bun, {&"flour": 9, &"sugar": 9}).is_empty())


func test_one_missing_rare_ingredient_blocks_the_recipe() -> void:
	var cake: RecipeData = _recipe(&"test_cake", {&"flour": 2, &"glowing_mushroom": 1, &"spirit_essence": 1})
	var stock: Dictionary = {&"flour": 9, &"glowing_mushroom": 9}
	assert_false(Crafting.can_craft(cake, stock))
	assert_eq(Crafting.missing(cake, stock), {&"spirit_essence": 1})


func test_craft_removes_ingredients_and_adds_one_good() -> void:
	GameState.add_ingredients({&"flour": 5, &"sugar": 1})
	watch_signals(EventBus)
	assert_true(Crafting.craft(_bun()))
	assert_eq(GameState.get_ingredient_count(&"flour"), 3)
	assert_eq(GameState.get_ingredient_count(&"sugar"), 0)
	assert_eq(GameState.get_crafted_count(&"test_bun"), 1)
	assert_signal_emitted_with_parameters(EventBus, "good_crafted", [&"test_bun"])


func test_craft_when_unaffordable_changes_nothing() -> void:
	GameState.add_ingredients({&"flour": 2})
	watch_signals(EventBus)
	assert_false(Crafting.craft(_bun()))
	assert_eq(GameState.get_ingredient_count(&"flour"), 2, "nothing removed")
	assert_eq(GameState.get_crafted_count(&"test_bun"), 0)
	assert_signal_not_emitted(EventBus, "good_crafted")


func test_crafting_twice_counts_twice() -> void:
	var bun: RecipeData = _bun()
	GameState.add_ingredients({&"flour": 4, &"sugar": 2})
	assert_true(Crafting.craft(bun))
	assert_true(Crafting.craft(bun))
	assert_false(Crafting.craft(bun))
	assert_eq(GameState.get_crafted_count(&"test_bun"), 2)
	assert_true(GameState.ingredients.is_empty())
