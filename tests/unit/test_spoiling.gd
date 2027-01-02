extends GutTest
## Ingredients that do not spoil ([member IngredientData.spoils] off) survive the night shift.

const K := preload("res://tests/support/night_shift_kit.gd")


func before_each() -> void:
	GameState.start_new_game()


func after_each() -> void:
	# The made-up ingredients of these tests must not stay in the pantry of the next one.
	GameState.start_new_game()


func test_spoil_all_skips_kept_ids() -> void:
	GameState.add_ingredients({&"ghostwheat": 3, &"goo": 4} as Dictionary[StringName, int])
	var spoiled: Dictionary[StringName, int] = GameState.spoil_all_ingredients([&"goo"] as Array[StringName])
	assert_eq(spoiled, {&"ghostwheat": 3})
	assert_eq(GameState.get_ingredient_count(&"goo"), 4)
	assert_eq(GameState.get_ingredient_count(&"ghostwheat"), 0)
	assert_eq(GameState.get_compost_count(&"goo"), 0)


func test_night_shift_keeps_ingredients_that_do_not_spoil() -> void:
	var book := RecipeBook.new()
	var keep := IngredientData.new()
	keep.id = &"goo"
	keep.spoils = false
	var flour := IngredientData.new()
	flour.id = &"ghostwheat"
	book.ingredients = [flour, keep] as Array[IngredientData]
	var bun: RecipeData = K.recipe(&"bun", {&"ghostwheat": 1})
	GameState.add_ingredients({&"ghostwheat": 3, &"goo": 2} as Dictionary[StringName, int])
	GameState.pending_shift = K.plan([[bun, 1]])
	var result := ShiftResult.new(K.plan([[bun, 1]]), K.jinxed([false]))
	NightShift.apply(result, book)
	assert_eq(GameState.get_ingredient_count(&"goo"), 2, "goo stays in the pantry")
	assert_eq(result.spoiled, {&"ghostwheat": 2})
