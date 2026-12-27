extends GutTest
## The spell book's recipe order (PRD bake-plan-slots FR-2): by selling price, computed, the book itself untouched.


func _recipe(id: StringName, price: int) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = id
	recipe.walk_in_price = price
	return recipe


func test_recipes_by_price_is_ascending_stable_and_leaves_the_book_alone() -> void:
	var book := RecipeBook.new()
	book.recipes = [_recipe(&"dear", 9), _recipe(&"tie_1", 5), _recipe(&"cheap", 1), _recipe(&"tie_2", 5), _recipe(&"tie_3", 5)]
	var before: Array[RecipeData] = book.recipes.duplicate()
	var ids: Array[StringName] = []
	for recipe: RecipeData in book.recipes_by_price():
		ids.append(recipe.id)
	assert_eq(ids, [&"cheap", &"tie_1", &"tie_2", &"tie_3", &"dear"] as Array[StringName], "equal prices keep the book's order")
	assert_eq(book.recipes, before, "the shared resource is never reordered")
