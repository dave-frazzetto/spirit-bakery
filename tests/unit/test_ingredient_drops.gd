extends GutTest
## Gathering by depth and Substance per won enemy (IngredientDrops), on in-memory settings.


func _ingredient(id: StringName, rarity: IngredientData.Rarity, weight: float = 1.0) -> IngredientData:
	var data := IngredientData.new()
	data.id = id
	data.rarity = rarity
	data.gather_weight = weight
	return data


func _row(from_level: int, common: float, uncommon: float = 0.0, rare: float = 0.0, legendary: float = 0.0) -> IngredientDepthRow:
	var row := IngredientDepthRow.new()
	row.amount_3 = 1.0
	row.amount_6 = 1.0
	row.amount_9 = 0.0
	row.from_level = from_level
	row.common = common
	row.uncommon = uncommon
	row.rare = rare
	row.legendary = legendary
	return row


func _settings() -> IngredientDropSettings:
	var settings := IngredientDropSettings.new()
	settings.ingredients = [
		_ingredient(&"wheat", IngredientData.Rarity.COMMON),
		_ingredient(&"milk", IngredientData.Rarity.UNCOMMON),
		_ingredient(&"eyes", IngredientData.Rarity.RARE),
	] as Array[IngredientData]
	settings.depth_rows = [_row(1, 1.0), _row(3, 0.0, 1.0), _row(5, 0.0, 0.0, 0.0, 1.0)] as Array[IngredientDepthRow]
	return settings


func _bundle(parts: Array[IngredientAmount]) -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = {}
	for part: IngredientAmount in parts:
		assert_false(bundle.has(part.ingredient.id), "one entry per ingredient")
		bundle[part.ingredient.id] = part.amount
	return bundle


func test_the_row_is_the_highest_band_at_or_below_the_level() -> void:
	var settings: IngredientDropSettings = _settings()
	assert_eq(settings.row_for(0).from_level, 1, "below every band: the lowest")
	assert_eq(settings.row_for(2).from_level, 1)
	assert_eq(settings.row_for(3).from_level, 3)
	assert_eq(settings.row_for(9).from_level, 5)


func test_a_roll_follows_the_depth_and_the_same_seed_gives_the_same() -> void:
	var settings: IngredientDropSettings = _settings()
	for seed_value: int in 20:
		var shallow: Dictionary[StringName, int] = _bundle(IngredientDrops.roll_spot(settings, 1, seed_value))
		assert_eq(shallow.keys(), [&"wheat"], "level 1 rolls commons only, one kind per spot")
		var deeper: Dictionary[StringName, int] = _bundle(IngredientDrops.roll_spot(settings, 4, seed_value))
		assert_eq(deeper.keys(), [&"milk"], "level 3+ rolls uncommons")
		assert_eq(_bundle(IngredientDrops.roll_spot(settings, 4, seed_value)), deeper, "same seed, same yield")


func test_a_spot_holds_one_kind_in_a_weighted_multiple_of_three() -> void:
	var settings: IngredientDropSettings = _settings()
	var seen: Dictionary[int, bool] = {}
	for seed_value: int in 60:
		var parts: Array[IngredientAmount] = IngredientDrops.roll_spot(settings, 1, seed_value)
		assert_eq(parts.size(), 1, "one kind per spot")
		assert_eq(parts[0].amount % GatherSpotState.PRESSES, 0, "a multiple of three")
		seen[parts[0].amount] = true
	assert_eq(seen.keys().size(), 2, "both weighted amounts come up")
	assert_false(seen.has(9), "an amount weighted 0 never does")
	var flat := IngredientDepthRow.new()
	flat.amount_3 = 0.0
	var rng := RandomNumberGenerator.new()
	assert_eq(IngredientDrops.roll_amount(flat, rng), GatherSpotState.PRESSES, "no weights: one set")
	assert_eq(IngredientDrops.roll_amount(null, rng), GatherSpotState.PRESSES)


func test_a_rarity_with_nothing_to_give_falls_back_to_any_ingredient() -> void:
	var settings: IngredientDropSettings = _settings()
	var seen: Dictionary[StringName, bool] = {}
	for seed_value: int in 60:
		for id: StringName in _bundle(IngredientDrops.roll_spot(settings, 6, seed_value)):
			seen[id] = true
	assert_eq(seen.size(), 3, "no legendary in the pool: any ingredient, never nothing")


func test_gather_weight_zero_is_never_picked_and_an_empty_pool_gives_nothing() -> void:
	var settings: IngredientDropSettings = _settings()
	settings.ingredients.append(_ingredient(&"never", IngredientData.Rarity.COMMON, 0.0))
	for seed_value: int in 40:
		assert_false(_bundle(IngredientDrops.roll_spot(settings, 1, seed_value)).has(&"never"))
	settings.ingredients.clear()
	assert_true(IngredientDrops.roll_spot(settings, 1, 3).is_empty())


func test_spot_seeds_differ_by_path() -> void:
	assert_ne(IngredientDrops.spot_seed(7, "A/Bush1"), IngredientDrops.spot_seed(7, "A/Bush2"))
	assert_eq(IngredientDrops.spot_seed(7, "A/Bush1"), IngredientDrops.spot_seed(7, "A/Bush1"))


func test_substance_is_per_enemy_by_role() -> void:
	var settings := IngredientDropSettings.new()
	settings.substance_optional = 1
	settings.substance_guard = 2
	settings.substance_miniboss = 3
	settings.substance_boss = 7
	assert_eq(IngredientDrops.substance_for(settings, RoomRules.Role.OPTIONAL, 3), 3)
	assert_eq(IngredientDrops.substance_for(settings, RoomRules.Role.GUARD, 2), 4)
	assert_eq(IngredientDrops.substance_for(settings, RoomRules.Role.MINIBOSS, 1), 3)
	assert_eq(IngredientDrops.substance_for(settings, RoomRules.Role.BOSS, 1), 7)
	assert_eq(IngredientDrops.substance_for(null, RoomRules.Role.BOSS, 1), 0)


func test_the_game_s_drop_settings_never_let_a_spot_give_substance() -> void:
	var dungeon := load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings
	var drops: IngredientDropSettings = dungeon.drops()
	assert_false(drops.ingredients.is_empty(), "spots have something to give")
	for ingredient: IngredientData in drops.ingredients:
		assert_not_null(ingredient)
		assert_ne(ingredient.id, dungeon.substance.id, "Substance comes from fights only")


func test_shipped_spots_always_hold_multiples_of_three() -> void:
	var settings := IngredientDropSettings.load_default()
	for level: int in range(0, 8):
		for seed_value: int in 20:
			for part: IngredientAmount in IngredientDrops.roll_spot(settings, level, seed_value):
				assert_gt(part.amount, 0)
				assert_eq(part.amount % GatherSpotState.PRESSES, 0, "level %d gives sets of three" % level)


func test_shipped_gathering_pool_never_rolls_substance() -> void:
	# Data invariant: Substance (the non-spoiling drop) comes from won fights only, never from a gathering spot.
	var settings := IngredientDropSettings.load_default()
	assert_false(settings.ingredients.is_empty(), "the shipped settings list gatherable ingredients")
	for data: IngredientData in settings.ingredients:
		assert_not_null(data, "no empty entry in the gathering pool")
		if data != null:
			assert_true(data.spoils, "%s does not spoil, so it must not be gatherable" % data.id)
