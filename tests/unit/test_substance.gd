extends GutTest
## Non-spoiling ingredients (substance) survive the night shift; the data keeps the promise.

const K := preload("res://tests/support/night_shift_kit.gd")
const BOOK: RecipeBook = preload("res://data/recipe_book.tres")
const SETTINGS: DungeonSettings = preload("res://data/dungeon/dungeon_settings.tres")


func before_each() -> void:
	GameState.start_new_game()


func test_spoil_all_skips_kept_ids() -> void:
	GameState.add_ingredients({&"flour": 3, &"substance": 4} as Dictionary[StringName, int])
	var spoiled: Dictionary[StringName, int] = GameState.spoil_all_ingredients([&"substance"] as Array[StringName])
	assert_eq(spoiled, {&"flour": 3})
	assert_eq(GameState.get_ingredient_count(&"substance"), 4)
	assert_eq(GameState.get_ingredient_count(&"flour"), 0)
	assert_eq(GameState.get_compost_count(&"substance"), 0)


func test_night_shift_keeps_ingredients_that_do_not_spoil() -> void:
	var book := RecipeBook.new()
	var keep := IngredientData.new()
	keep.id = &"goo"
	keep.spoils = false
	var flour := IngredientData.new()
	flour.id = &"flour"
	book.ingredients = [flour, keep] as Array[IngredientData]
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	GameState.add_ingredients({&"flour": 3, &"goo": 2} as Dictionary[StringName, int])
	GameState.pending_shift = K.plan([bun] as Array[RecipeData])
	var result := ShiftResult.new(ShiftResult.Grade.GOOD, 0.8, K.plan([bun] as Array[RecipeData]))
	NightShift.apply(result, K.balance(), book)
	assert_eq(GameState.get_ingredient_count(&"goo"), 2, "goo stays in the pantry")
	assert_eq(result.spoiled, {&"flour": 2})


func test_substance_exists_does_not_spoil_and_a_recipe_uses_it() -> void:
	var substance: IngredientData = SETTINGS.substance
	assert_not_null(substance)
	assert_false(substance.spoils, "substance never spoils")
	assert_true(BOOK.ingredients.has(substance), "the recipe book lists substance")
	var used: bool = false
	for recipe: RecipeData in BOOK.recipes:
		for part: IngredientAmount in recipe.ingredients:
			if part.ingredient.id == substance.id:
				used = true
	assert_true(used, "some recipe needs substance")


func test_run_state_records_substance() -> void:
	var run := RunState.new()
	run.record_substance(2)
	run.record_substance(3)
	assert_eq(run.substance_gained, 5)
