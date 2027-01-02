extends GutTest
## Gathering by depth and what won fights drop (IngredientDrops), on in-memory settings and monsters.


func _ingredient(id: StringName, rarity: IngredientData.Rarity, weight: float = 1.0) -> IngredientData:
	var data := IngredientData.new()
	data.id = id
	data.rarity = rarity
	data.gather_weight = weight
	return data


func _row(from_level: int, common: float, uncommon: float = 0.0, rare: float = 0.0, legendary: float = 0.0) -> IngredientDepthRow:
	var row := IngredientDepthRow.new()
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
		var shallow: Dictionary[StringName, int] = _bundle(IngredientDrops.roll_spot(settings, 1, seed_value, 2))
		assert_eq(shallow.keys(), [&"wheat"], "level 1 rolls commons only, one kind per spot")
		var deeper: Dictionary[StringName, int] = _bundle(IngredientDrops.roll_spot(settings, 4, seed_value, 2))
		assert_eq(deeper.keys(), [&"milk"], "level 3+ rolls uncommons")
		assert_eq(_bundle(IngredientDrops.roll_spot(settings, 4, seed_value, 2)), deeper, "same seed, same yield")


func test_a_spot_holds_one_kind_and_one_unit_per_use() -> void:
	var settings: IngredientDropSettings = _settings()
	for uses: int in [1, 2, 3]:
		for seed_value: int in 20:
			var parts: Array[IngredientAmount] = IngredientDrops.roll_spot(settings, 4, seed_value, uses)
			assert_eq(parts.size(), 1, "one kind per spot")
			assert_eq(parts[0].amount, uses)


func test_a_rarity_with_nothing_to_give_falls_back_to_any_ingredient() -> void:
	var settings: IngredientDropSettings = _settings()
	var seen: Dictionary[StringName, bool] = {}
	for seed_value: int in 60:
		for id: StringName in _bundle(IngredientDrops.roll_spot(settings, 6, seed_value, 2)):
			seen[id] = true
	assert_eq(seen.size(), 3, "no legendary in the pool: any ingredient, never nothing")


func test_gather_weight_zero_is_never_picked_and_an_empty_pool_gives_nothing() -> void:
	var settings: IngredientDropSettings = _settings()
	settings.ingredients.append(_ingredient(&"never", IngredientData.Rarity.COMMON, 0.0))
	for seed_value: int in 40:
		assert_false(_bundle(IngredientDrops.roll_spot(settings, 1, seed_value, 2)).has(&"never"))
	settings.ingredients.clear()
	assert_true(IngredientDrops.roll_spot(settings, 1, 3, 2).is_empty())


func test_spot_seeds_differ_by_path() -> void:
	assert_ne(IngredientDrops.spot_seed(7, "A/Bush1"), IngredientDrops.spot_seed(7, "A/Bush2"))
	assert_eq(IngredientDrops.spot_seed(7, "A/Bush1"), IngredientDrops.spot_seed(7, "A/Bush1"))


func _monster(ingredient: IngredientData, amount: int = 1) -> EnemyData:
	var monster := EnemyData.new()
	monster.drop_ingredient = ingredient
	monster.drop_amount = amount
	return monster


func test_a_won_fight_gives_every_monster_s_own_drop() -> void:
	var wheat: IngredientData = _ingredient(&"wheat", IngredientData.Rarity.COMMON)
	var eyes: IngredientData = _ingredient(&"eyes", IngredientData.Rarity.RARE)
	var fight := EncounterData.new()
	fight.enemies = [_monster(wheat, 2), _monster(eyes), _monster(wheat, 3), _monster(null, 9), null] as Array[EnemyData]
	assert_eq(IngredientDrops.fight_drops(fight), {&"wheat": 5, &"eyes": 1} as Dictionary[StringName, int],
			"equal ingredients add up, a monster without one drops nothing")


func test_a_fight_without_drops_gives_nothing() -> void:
	assert_true(IngredientDrops.fight_drops(null).is_empty())
	assert_true(IngredientDrops.fight_drops(EncounterData.new()).is_empty())


func test_the_game_s_gathering_pool_has_something_to_give() -> void:
	var drops: IngredientDropSettings = (load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings).drops()
	assert_false(drops.ingredients.is_empty())
	for ingredient: IngredientData in drops.ingredients:
		assert_not_null(ingredient, "no empty entry in the gathering pool")
