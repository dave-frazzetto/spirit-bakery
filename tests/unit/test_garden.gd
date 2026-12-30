extends GutTest
## The kitchen garden (PRD bakery-day-loop FR-15): Garden.harvest rule and its morning hook in DayCycle.sleep.

var _flour: IngredientData
var _config: GardenConfig


func _ingredient(id: StringName) -> IngredientData:
	var i := IngredientData.new()
	i.id = id
	return i


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func before_each() -> void:
	_flour = _ingredient(&"ghostwheat")
	_config = GardenConfig.new()
	_config.compost_per_ingredient = 3
	_config.max_ingredients_per_day = 2
	_config.ingredients = [_flour] as Array[IngredientData]


func after_each() -> void:
	BakeryModifiers.reset_overrides()
	Garden.reset_overrides()
	DayCycle.reset_overrides()
	GameState.start_new_game()


func _total(d: Dictionary) -> int:
	var n: int = 0
	for k: Variant in d:
		n += d[k]
	return n


func test_harvest_turns_compost_into_ingredients_oldest_keys_first() -> void:
	var compost: Dictionary[StringName, int] = {&"bun": 2, &"cobweb_sugar": 2, &"tart": 1}
	var h: Dictionary = Garden.harvest(compost, _config, _rng())
	assert_eq(_total(h["gained"]), 1, "5 compost / 3 per ingredient")
	assert_eq(h["gained"], {&"ghostwheat": 1} as Dictionary[StringName, int])
	assert_eq(h["used"], {&"bun": 2, &"cobweb_sugar": 1} as Dictionary[StringName, int])
	assert_eq(compost[&"bun"], 2, "input untouched")


func test_harvest_is_capped_per_day() -> void:
	var compost: Dictionary[StringName, int] = {&"bun": 30}
	var h: Dictionary = Garden.harvest(compost, _config, _rng())
	assert_eq(_total(h["gained"]), _config.max_ingredients_per_day)
	assert_eq(_total(h["used"]), _config.max_ingredients_per_day * _config.compost_per_ingredient)


func test_harvest_needs_enough_compost_and_garden_ingredients() -> void:
	var little: Dictionary[StringName, int] = {&"bun": _config.compost_per_ingredient - 1}
	assert_true(Garden.harvest(little, _config, _rng())["gained"].is_empty())
	assert_true(Garden.harvest(little, _config, _rng())["used"].is_empty())
	_config.ingredients = [] as Array[IngredientData]
	var plenty: Dictionary[StringName, int] = {&"bun": 9}
	assert_true(Garden.harvest(plenty, _config, _rng())["used"].is_empty(), "nothing to grow, nothing used")


func test_harvest_draws_only_garden_ingredients() -> void:
	_config.ingredients = [_flour, _ingredient(&"larva_milk")] as Array[IngredientData]
	_config.max_ingredients_per_day = 20
	var h: Dictionary = Garden.harvest({&"bun": 60} as Dictionary[StringName, int], _config, _rng(7))
	assert_eq(_total(h["gained"]), 20)
	for id: StringName in h["gained"]:
		assert_true(id == &"ghostwheat" or id == &"larva_milk")


func test_sleep_grows_the_garden_only_when_owned() -> void:
	var garden := BakeryUpgrade.new()
	garden.id = &"garden"
	garden.unlocks_garden = true
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [garden] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = catalog
	Garden.config_override = _config
	DayCycle.book_override = RecipeBook.new()
	GameState.start_new_game()
	GameState.add_compost(&"old_bun", 4)
	var summary: DaySummary = DayCycle.sleep()
	assert_true(summary.garden_gained.is_empty(), "no garden yet")
	assert_eq(GameState.get_compost_count(&"old_bun"), 4)
	UpgradeShop.grant(&"garden")
	summary = DayCycle.sleep()
	assert_eq(summary.garden_gained, {&"ghostwheat": 1} as Dictionary[StringName, int])
	assert_eq(summary.garden_used, {&"old_bun": 3} as Dictionary[StringName, int])
	assert_eq(GameState.get_compost_count(&"old_bun"), 1)
	assert_eq(GameState.get_ingredient_count(&"ghostwheat"), 1)


func test_garden_config_data_invariants() -> void:
	var config: GardenConfig = Garden.config()
	assert_true(config.compost_per_ingredient >= 1)
	assert_false(config.ingredients.is_empty())
	for ingredient: IngredientData in config.ingredients:
		assert_not_null(ingredient)
		assert_ne(ingredient.id, &"")
