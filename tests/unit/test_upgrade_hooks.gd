extends GutTest
## Upgrade effects hooked into the day (PRD bakery-day-loop FR-14, PRD cafe-and-popularity FR-10, FR-14): the cafe's
## guests in the shop session, extra pastries per recipe slot and no spoilage in the night shift. In-memory catalog, recipes,
## configs and settings.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData


func _upgrade(id: StringName) -> BakeryUpgrade:
	var u := BakeryUpgrade.new()
	u.id = id
	return u


func before_each() -> void:
	_bun = K.recipe(&"bun", {&"flour": 1}, 2)
	var book := RecipeBook.new()
	book.recipes = [_bun] as Array[RecipeData]
	var settings := BakerySettings.new()
	var coffee := _upgrade(&"coffee")
	var mixer := _upgrade(&"mixer")
	mixer.extra_pastries_per_slot = 1
	var fridge := _upgrade(&"fridge")
	fridge.ingredients_never_spoil = true
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [coffee, mixer, fridge] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = catalog
	DayCycle.book_override = book
	DayCycle.bakery_settings_override = settings
	GameState.start_new_game()


func after_each() -> void:
	BakeryModifiers.reset_overrides()
	DayCycle.reset_overrides()
	GameState.start_new_game()


func test_day_one_cafe_brings_guests_with_no_upgrades() -> void:
	assert_true(GameState.bakery_upgrades.is_empty())
	GameState.add_crafted_good(&"bun", 1)
	DayCycle.open_shop()
	var session: CafeSession = CafeBridge.start(6)
	assert_gt(session.guests_total(), 0, "guests come on day one")
	assert_eq(session.guests_total(), Popularity.guests_for(GameState.popularity),
			"as many as the starting popularity brings")


func test_extra_pastries_per_slot_are_added_to_each_slot() -> void:
	var lines: Array[YieldLine] = YieldCalculator.calculate(K.plan([[_bun, 3]]), ShiftResult.Grade.MISS, K.balance(), 2)
	assert_eq(lines[0].upgrade_bonus, 2)
	assert_eq(lines[0].total(), 3 + 2)


func test_night_shift_applies_owned_yield_and_fridge() -> void:
	UpgradeShop.grant(&"mixer")
	UpgradeShop.grant(&"fridge")
	GameState.add_ingredients({&"flour": 3, &"sugar": 2} as Dictionary[StringName, int])
	var result := ShiftResult.new(ShiftResult.Grade.MISS, 0.0, K.plan([[_bun, 1]]))
	NightShift.apply(result, K.balance(), RecipeBook.new())
	assert_eq(GameState.get_crafted_count(&"bun"), 1 + 1, "one extra pastry per slot")
	assert_true(result.spoiled.is_empty(), "nothing spoils with the fridge")
	assert_eq(GameState.get_ingredient_count(&"flour"), 2, "leftover flour stays in the pantry")
	assert_eq(GameState.get_ingredient_count(&"sugar"), 2)
	assert_true(GameState.compost.is_empty())


func test_night_shift_without_fridge_still_spoils() -> void:
	GameState.add_ingredients({&"flour": 3} as Dictionary[StringName, int])
	var result := ShiftResult.new(ShiftResult.Grade.MISS, 0.0, K.plan([[_bun, 1]]))
	NightShift.apply(result, K.balance(), RecipeBook.new())
	assert_eq(result.spoiled, {&"flour": 2} as Dictionary[StringName, int])

