extends GutTest
## Upgrade effects hooked into the day (PRD bakery-day-loop FR-14): extra walk-ins and drinks in the shop opening,
## extra yield per batch and no spoilage in the night shift. In-memory catalog, recipes and configs.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData
var _shop: ShopConfig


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
	_shop = ShopConfig.new()
	_shop.walk_in_customers = 2
	var cafe := _upgrade(&"cafe")
	cafe.extra_walk_ins = 3
	var coffee := _upgrade(&"coffee")
	coffee.drink_income = 2
	var mixer := _upgrade(&"mixer")
	mixer.extra_yield_per_batch = 1
	var fridge := _upgrade(&"fridge")
	fridge.ingredients_never_spoil = true
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [cafe, coffee, mixer, fridge] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = catalog
	DayCycle.book_override = book
	DayCycle.orders_config_override = OrdersConfig.new()
	DayCycle.shop_config_override = _shop
	GameState.start_new_game()
	GameState.current_orders.assign([])


func after_each() -> void:
	BakeryModifiers.reset_overrides()
	DayCycle.reset_overrides()
	GameState.start_new_game()


func _walk_ins() -> int:
	var n: int = 0
	for event: ShopCustomer in GameState.shop_customers:
		if event.kind == ShopCustomer.Kind.WALK_IN:
			n += 1
	return n


func test_extra_walk_ins_join_the_opening() -> void:
	DayCycle.open_shop()
	var base: int = _walk_ins()
	assert_eq(base, _shop.walk_in_customers)
	GameState.shop_open = false
	UpgradeShop.grant(&"cafe")
	DayCycle.open_shop()
	assert_eq(_walk_ins(), base + 3)


func test_every_walk_in_buys_a_drink_even_without_pastries() -> void:
	UpgradeShop.grant(&"coffee")
	GameState.add_crafted_good(&"bun", 1)
	DayCycle.open_shop()
	for event: ShopCustomer in GameState.shop_customers:
		assert_eq(event.drink_obols, 2)
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.walk_ins_served(), 1, "one bun for two walk-ins")
	assert_eq(summary.drink_obols(), 2 * _shop.walk_in_customers)
	assert_eq(summary.obols_earned, _bun.walk_in_price + 2 * _shop.walk_in_customers)
	assert_eq(GameState.obols, summary.obols_earned, "watching and skipping agree")


func test_orders_buy_no_drinks() -> void:
	UpgradeShop.grant(&"coffee")
	GameState.current_orders.assign([CustomerOrder.new(_bun, 2, "A")])
	GameState.add_crafted_good(&"bun", 2)
	DayCycle.open_shop()
	assert_eq(GameState.shop_customers[0].kind, ShopCustomer.Kind.ORDER)
	assert_eq(GameState.shop_customers[0].drink_obols, 0)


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

