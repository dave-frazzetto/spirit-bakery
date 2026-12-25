extends GutTest
## Night shift data invariants: checks that survive any tuning.

const BOOK: RecipeBook = preload("res://data/recipe_book.tres")
const SETTINGS: PastryTimeSettings = preload("res://data/night_shift/pastry_time_settings.tres")


func test_every_recipe_takes_ingredients() -> void:
	assert_false(BOOK.recipes.is_empty())
	for recipe: RecipeData in BOOK.recipes:
		assert_false(recipe.ingredients.is_empty(), "%s takes something" % recipe.id)


func test_every_recipe_has_a_bake_within_the_limits() -> void:
	for recipe: RecipeData in BOOK.recipes:
		assert_not_null(recipe.bake, "%s has its own bake" % recipe.id)
		assert_eq(SETTINGS.bake_for(recipe).broken_limits(), PackedStringArray(), "%s's bake" % recipe.id)


func test_settings_are_consistent() -> void:
	assert_not_null(SETTINGS.default_bake)
	assert_eq(SETTINGS.default_bake.broken_limits(), PackedStringArray(), "the default bake")
	assert_gt(SETTINGS.jinx_grace_sec, 0.0)
	assert_gt(SETTINGS.stir_max_turns_per_sec, CauldronBakeData.MAX_HOLD_TURNS_PER_SEC,
			"the stir cap lets every recipe be held")
	assert_not_null(SETTINGS.music, "the night shift song is set")
	assert_not_null(SETTINGS.jingle_clean, "clean shift jingle set")
	var wav: AudioStreamWAV = SETTINGS.music as AudioStreamWAV
	if wav != null:
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "song wav loops forward")
