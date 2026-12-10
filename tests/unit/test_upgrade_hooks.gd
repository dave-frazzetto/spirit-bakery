extends GutTest
## Upgrade effects hooked into the day (PRD bakery-day-loop FR-14, PRD cafe-and-popularity FR-10, FR-14): the cafe's
## guests in the shop session, extra yield per batch and no spoilage in the night shift. In-memory catalog, recipes,
## configs and settings.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData


func _upgrade(id: StringName) -> BakeryUpgrade:
	var u := BakeryUpgrade.new()
	u.id = id
	return u


func before_each() -> void:
	_bun = K.recipe(&"bun", {&"flour": 1}, 2, 4)
	_bun.order_price = 4
	_bun.walk_in_price = 2
	var book := RecipeBook.new()
	book.recipes = [_bun] as Array[RecipeData]
	var settings := BakerySettings.new()
	settings.cost_tier_mid_from = _bun.walk_in_price + 1
	var cafe := _upgrade(&"cafe")
	cafe.unlocks_cafe_tables = true
	var coffee := _upgrade(&"coffee")
	var mixer := _upgrade(&"mixer")
	mixer.extra_yield_per_batch = 1
	var fridge := _upgrade(&"fridge")
	fridge.ingredients_never_spoil = true
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [cafe, coffee, mixer, fridge] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = catalog
	DayCycle.book_override = book
	DayCycle.orders_config_override = OrdersConfig.new()
	DayCycle.bakery_settings_override = settings
	GameState.start_new_game()
	GameState.current_orders.assign([])


func after_each() -> void:
	BakeryModifiers.reset_overrides()
	DayCycle.reset_overrides()
	GameState.start_new_game()


func test_only_the_cafe_opens_a_session() -> void:
	GameState.add_crafted_good(&"bun", 1)
	DayCycle.open_shop()
	assert_false(CafeBridge.can_start(), "no cafe, nothing to open")
	assert_null(CafeBridge.start(6))
	assert_false(GameState.shop_session_done_today, "the day's session is not spent")
	UpgradeShop.grant(&"cafe")
	var open: CafeSession = CafeBridge.start(6)
	assert_not_null(open)
	assert_almost_eq(open.arrival_interval(), Popularity.arrival_interval(), 0.001, "today's popularity's pace")
	assert_eq(open.advance(0.0).filter(func(e: CafeSession.Event) -> bool:
			return e.kind == CafeSession.EventKind.GUEST_ARRIVED).size(), 1, "a guest comes at once")


func test_extra_yield_per_batch_is_added_to_each_batch() -> void:
	var lines: Array[YieldLine] = YieldCalculator.calculate(K.plan([_bun, _bun] as Array[RecipeData]),
			ShiftResult.Grade.MISS, K.balance(), 2)
	assert_eq(lines[0].upgrade_bonus, 4)
	assert_eq(lines[0].total(), 2 * _bun.base_yield + 4)


func test_night_shift_applies_owned_yield_and_fridge() -> void:
	UpgradeShop.grant(&"mixer")
	UpgradeShop.grant(&"fridge")
	GameState.add_ingredients({&"flour": 3, &"sugar": 2} as Dictionary[StringName, int])
	var result := ShiftResult.new(ShiftResult.Grade.MISS, 0.0, K.plan([_bun] as Array[RecipeData]))
	NightShift.apply(result, K.balance(), RecipeBook.new())
	assert_eq(GameState.get_crafted_count(&"bun"), _bun.base_yield + 1, "one extra pastry per batch")
	assert_true(result.spoiled.is_empty(), "nothing spoils with the fridge")
	assert_eq(GameState.get_ingredient_count(&"flour"), 2, "leftover flour stays in the pantry")
	assert_eq(GameState.get_ingredient_count(&"sugar"), 2)
	assert_true(GameState.compost.is_empty())


func test_night_shift_without_fridge_still_spoils() -> void:
	GameState.add_ingredients({&"flour": 3} as Dictionary[StringName, int])
	var result := ShiftResult.new(ShiftResult.Grade.MISS, 0.0, K.plan([_bun] as Array[RecipeData]))
	NightShift.apply(result, K.balance(), RecipeBook.new())
	assert_eq(result.spoiled, {&"flour": 2} as Dictionary[StringName, int])

