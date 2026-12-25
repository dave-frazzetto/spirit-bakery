extends GutTest
## Ingredient discovery and recipes unlocking from it (PRD ingredient-discovery): in-memory ingredients and recipes.

var _flour: IngredientData
var _goo: IngredientData
var _bun: RecipeData
var _cake: RecipeData
var _found: Array[StringName] = []


func before_each() -> void:
	_flour = _ingredient(&"t_flour")
	_goo = _ingredient(&"t_goo")
	_bun = _recipe(&"t_bun", [_flour])
	_cake = _recipe(&"t_cake", [_flour, _goo])
	GameState.start_new_game()
	_found.clear()
	EventBus.ingredient_discovered.connect(_on_found)


func after_each() -> void:
	EventBus.ingredient_discovered.disconnect(_on_found)
	GameState.start_new_game()


func _on_found(id: StringName) -> void:
	_found.append(id)


func _ingredient(id: StringName) -> IngredientData:
	var out := IngredientData.new()
	out.id = id
	return out


func _recipe(id: StringName, parts: Array[IngredientData]) -> RecipeData:
	var out := RecipeData.new()
	out.id = id
	var amounts: Array[IngredientAmount] = []
	for part: IngredientData in parts:
		var amount := IngredientAmount.new()
		amount.ingredient = part
		amount.amount = 1
		amounts.append(amount)
	out.ingredients = amounts
	return out


func test_a_new_game_knows_no_ingredient_and_no_recipe() -> void:
	assert_true(GameState.discovered_ingredients.is_empty())
	assert_true(RecipeDiscovery.known([_bun, _cake] as Array[RecipeData]).is_empty())


func test_the_first_unit_discovers_an_ingredient_once() -> void:
	GameState.add_ingredient(&"t_flour", 2)
	GameState.add_ingredients({&"t_flour": 1, &"t_goo": 0} as Dictionary[StringName, int])
	assert_eq(_found, [&"t_flour"] as Array[StringName], "one signal, and none for a zero amount")
	assert_true(RecipeDiscovery.is_discovered(&"t_flour"))
	assert_false(RecipeDiscovery.is_discovered(&"t_goo"))


func test_a_spent_ingredient_stays_discovered() -> void:
	GameState.add_ingredient(&"t_flour", 1)
	GameState.remove_ingredient(&"t_flour", 1)
	assert_true(RecipeDiscovery.is_discovered(&"t_flour"))


func test_a_recipe_is_known_only_once_the_pantry_covers_one_pastry() -> void:
	var recipes: Array[RecipeData] = [_bun, _cake]
	_cake.ingredients[1].amount = 2
	GameState.add_ingredients({&"t_flour": 1, &"t_goo": 1} as Dictionary[StringName, int])
	assert_eq(RecipeDiscovery.known(recipes), [_bun] as Array[RecipeData], "every ingredient found, too little goo")
	assert_eq(RecipeDiscovery.due(recipes), [_bun] as Array[RecipeData], "so the cake does not appear")
	GameState.add_ingredient(&"t_goo", 1)
	assert_eq(RecipeDiscovery.known(recipes), recipes)


func test_a_recipe_that_appeared_stays_when_the_pantry_runs_out() -> void:
	GameState.add_ingredients({&"t_flour": 1, &"t_goo": 1} as Dictionary[StringName, int])
	RecipeDiscovery.announce(&"t_bun")
	GameState.remove_ingredient(&"t_flour", 1)
	assert_true(RecipeDiscovery.is_shown(_bun))
	assert_true(RecipeDiscovery.is_known(_bun))
	assert_false(RecipeDiscovery.is_known(_cake), "never appeared, and no longer covered")


func test_a_known_recipe_appears_once_then_is_new_until_looked_at() -> void:
	var recipes: Array[RecipeData] = [_bun, _cake]
	GameState.add_ingredients({&"t_flour": 1, &"t_goo": 1} as Dictionary[StringName, int])
	assert_eq(RecipeDiscovery.due(recipes), recipes, "both due, in book order")
	assert_false(RecipeDiscovery.is_shown(_bun))
	RecipeDiscovery.announce(&"t_bun")
	assert_eq(RecipeDiscovery.due(recipes), [_cake] as Array[RecipeData], "one at a time")
	assert_true(RecipeDiscovery.is_shown(_bun))
	assert_true(RecipeDiscovery.is_new(&"t_bun"))
	RecipeDiscovery.mark_looked_at(&"t_bun")
	assert_false(RecipeDiscovery.is_new(&"t_bun"))
	assert_true(RecipeDiscovery.is_shown(_bun))
	RecipeDiscovery.mark_looked_at(&"t_cake")
	assert_false(RecipeDiscovery.is_new(&"t_cake"), "looking at a recipe that has not appeared changes nothing")
	assert_false(RecipeDiscovery.is_shown(_cake))


func test_discover_all_quietly_leaves_nothing_to_animate() -> void:
	var recipes: Array[RecipeData] = [_bun, _cake]
	GameState.add_ingredients({&"t_flour": 1, &"t_goo": 1} as Dictionary[StringName, int])
	RecipeDiscovery.discover_all_quietly(recipes)
	assert_true(RecipeDiscovery.due(recipes).is_empty())
	assert_false(RecipeDiscovery.is_new(&"t_bun"))
	for id: StringName in RecipeDiscovery.all_ingredients():
		assert_true(RecipeDiscovery.is_discovered(id), String(id))
