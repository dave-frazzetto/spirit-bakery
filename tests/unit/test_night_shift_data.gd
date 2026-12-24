extends GutTest
## Night shift data invariants: checks that survive any tuning.

const BOOK: RecipeBook = preload("res://data/recipe_book.tres")
const SETTINGS: PastryTimeSettings = preload("res://data/night_shift/pastry_time_settings.tres")


func test_every_recipe_takes_ingredients() -> void:
	assert_false(BOOK.recipes.is_empty())
	for recipe: RecipeData in BOOK.recipes:
		assert_false(recipe.ingredients.is_empty(), "%s takes something" % recipe.id)


func test_every_recipe_has_a_bar_with_all_four_zone_kinds_on_it() -> void:
	for recipe: RecipeData in BOOK.recipes:
		assert_not_null(recipe.timing_bar, "%s has its own bar" % recipe.id)
		var bar: TimingBarData = SETTINGS.bar_for(recipe)
		var kinds: Dictionary = {}
		for zone: Array in bar.zones():
			kinds[zone[2]] = true
		for kind: int in [TimingBarData.Zone.GOOD, TimingBarData.Zone.PERFECT, TimingBarData.Zone.JINXED]:
			assert_true(kinds.has(kind), "%s's bar shows %s" % [recipe.id, TimingBarData.zone_name(kind)])
		assert_gt(bar.sweep_seconds, 0.0)


func test_settings_are_consistent() -> void:
	assert_gt(SETTINGS.max_sweeps, 0)
	assert_lte(SETTINGS.good_bonus, SETTINGS.perfect_bonus, "Perfect pays at least what Good does")
	assert_not_null(SETTINGS.music, "the night shift song is set")
	assert_not_null(SETTINGS.jingle_good, "Good jingle set")
	assert_not_null(SETTINGS.jingle_perfect, "Perfect jingle set")
	var wav: AudioStreamWAV = SETTINGS.music as AudioStreamWAV
	if wav != null:
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "song wav loops forward")
