extends GutTest
## Every designer data file loads with the expected type and sane values.


func _load_dir(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for file: String in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres"):
			out.append(load(dir.path_join(file)))
	return out


func test_ingredients_load_with_unique_ids() -> void:
	var ids: Dictionary[StringName, bool] = {}
	var items: Array[Resource] = _load_dir("res://data/ingredients")
	assert_eq(items.size(), 7, "seven ingredients (SDD 9.3)")
	for res: Resource in items:
		var ing: IngredientData = res as IngredientData
		assert_not_null(ing, "%s is IngredientData" % res.resource_path)
		assert_ne(ing.id, &"", "id set")
		assert_false(ids.has(ing.id), "unique id %s" % ing.id)
		ids[ing.id] = true


func test_recipes_load_and_reference_ingredients() -> void:
	var items: Array[Resource] = _load_dir("res://data/recipes")
	assert_eq(items.size(), 4, "four recipes (SDD 9.4)")
	for res: Resource in items:
		var recipe: RecipeData = res as RecipeData
		assert_not_null(recipe)
		assert_gt(recipe.ingredients.size(), 0, "%s has ingredients" % recipe.id)
		for part: IngredientAmount in recipe.ingredients:
			assert_not_null(part.ingredient, "%s ingredient set" % recipe.id)
			assert_gt(part.amount, 0)
