extends GutTest
## DayCycle over GameState: start of day, the opening applied customer by customer, Go to sleep, and the popularity
## orders move (PRD bakery-day-loop FR-1..FR-3, FR-7, PRD cafe-and-popularity FR-4, FR-5). In-memory recipes,
## configs, settings and upgrade catalog injected through the DayCycle and BakeryModifiers overrides.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData
var _tart: RecipeData
var _settings: BakerySettings


func before_each() -> void:
	_bun = K.recipe(&"bun", {&"flour": 1}, 2, 4)
	_bun.order_price = 4
	_bun.walk_in_price = 2
	_tart = K.recipe(&"tart", {&"flour": 1}, 3, 3)
	_tart.order_price = 6
	_tart.walk_in_price = 3
	var book := RecipeBook.new()
	book.recipes = [_bun, _tart] as Array[RecipeData]
	var orders := OrdersConfig.new()
	orders.min_orders = 2
	orders.max_orders = 3
	orders.min_slots_needed = 4
	orders.max_slots_needed = 10
	orders.customer_names = ["A", "B", "C"] as Array[String]
	_settings = BakerySettings.new()
	_settings.popularity_start = 50
	_settings.customers_per_session_base = 2
	_settings.customers_per_session_max = 2
	# Buns are a low cost tier, tarts a mid one.
	_settings.cost_tier_mid_from = _tart.walk_in_price
	_settings.cost_tier_high_from = _tart.walk_in_price + 10
	var cafe := BakeryUpgrade.new()
	cafe.id = &"cafe"
	cafe.unlocks_cafe_tables = true
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [cafe] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = catalog
	DayCycle.book_override = book
	DayCycle.orders_config_override = orders
	DayCycle.bakery_settings_override = _settings
	GameState.start_new_game()


func after_each() -> void:
	DayCycle.reset_overrides()
	BakeryModifiers.reset_overrides()
	GameState.start_new_game()


func _set_orders(orders: Array) -> void:
	GameState.current_orders.assign(orders)


func test_new_game_starts_day_one_with_orders_and_everything_open() -> void:
	assert_eq(GameState.day, 1)
	assert_false(GameState.current_orders.is_empty(), "day 1 has orders")
	assert_false(GameState.door_used_today)
	assert_false(GameState.shift_locked)
	assert_false(GameState.shop_open)
	assert_null(GameState.last_day_summary)


func test_orders_are_seeded_by_world_and_day() -> void:
	GameState.world_seed = 123
	DayCycle.start_day()
	var first: Array[CustomerOrder] = GameState.current_orders
	DayCycle.start_day()
	assert_eq(GameState.current_orders.size(), first.size())
	for i: int in first.size():
		assert_eq(GameState.current_orders[i].recipe, first[i].recipe)
		assert_eq(GameState.current_orders[i].quantity, first[i].quantity)


func test_run_start_locks_the_door_for_the_day() -> void:
	watch_signals(EventBus)
	EventBus.run_started.emit()
	assert_true(GameState.door_used_today)
	assert_signal_emitted_with_parameters(EventBus, "door_lock_changed", [true])
	EventBus.run_ended.emit(true)
	assert_true(GameState.door_used_today, "still locked after the run")


func _win_delta() -> int:
	return Popularity.win_amount(_settings)


func _fail_delta() -> int:
	return Popularity.fail_amount(_settings)


func _walk_ins() -> int:
	var n: int = 0
	for event: ShopCustomer in GameState.shop_customers:
		if event.kind == ShopCustomer.Kind.WALK_IN:
			n += 1
	return n


func test_new_game_starts_at_the_settings_popularity() -> void:
	assert_eq(GameState.popularity, _settings.popularity_start)


func test_apply_next_customer_moves_pastries_obols_and_popularity() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	GameState.add_crafted_good(&"bun", 5)
	var start: int = GameState.popularity
	DayCycle.open_shop()
	assert_true(GameState.shop_open)
	assert_eq(GameState.shop_customers.size(), 2, "no cafe: only the orders, no walk-ins")
	assert_eq(GameState.get_crafted_count(&"bun"), 5, "opening is resolved, nothing applied yet")
	var first: ShopCustomer = DayCycle.apply_next_customer()
	assert_true(first.success)
	assert_eq(GameState.get_crafted_count(&"bun"), 1)
	assert_eq(GameState.obols, 4 * _bun.order_price)
	assert_eq(first.popularity_delta, _win_delta())
	assert_eq(GameState.popularity, start + _win_delta(), "a filled order raises popularity")
	var second: ShopCustomer = DayCycle.apply_next_customer()
	assert_false(second.success, "no tarts")
	assert_eq(second.popularity_delta, -_fail_delta())
	assert_eq(GameState.popularity, start + _win_delta() - _fail_delta(), "a failed order lowers it")
	assert_null(DayCycle.apply_next_customer(), "no customer left")
	assert_eq(GameState.shop_cursor, 2)


func test_walk_ins_come_only_with_the_cafe_and_follow_popularity() -> void:
	assert_eq(DayCycle.walk_ins_today(), 0, "no walk-ins before the cafe")
	UpgradeShop.grant(&"cafe")
	assert_eq(DayCycle.walk_ins_today(), Popularity.guests_for(GameState.popularity, _settings))
	_set_orders([])
	DayCycle.open_shop()
	assert_eq(_walk_ins(), Popularity.guests_for(GameState.popularity, _settings))


func test_walk_ins_only_buy_recipes_up_to_the_popularity_tier() -> void:
	UpgradeShop.grant(&"cafe")
	_set_orders([])
	Popularity.set_value(_settings.popularity_tier_mid_from - 1)
	GameState.add_crafted_good(&"tart", 5)
	DayCycle.open_shop()
	for event: ShopCustomer in GameState.shop_customers:
		assert_false(event.success, "a low popularity shop sells no mid tier tarts to walk-ins")
	GameState.shop_open = false
	Popularity.set_value(_settings.popularity_tier_mid_from)
	DayCycle.open_shop()
	assert_eq(GameState.shop_customers[0].recipe_id, &"tart", "mid popularity: tarts sell")


func test_reopen_keeps_served_customers_and_resolves_the_rest_at_the_new_popularity() -> void:
	UpgradeShop.grant(&"cafe")
	_set_orders([CustomerOrder.new(_bun, 2, "A"), CustomerOrder.new(_tart, 1, "B")])
	GameState.add_crafted_good(&"bun", 2)
	GameState.add_crafted_good(&"tart", 5)
	Popularity.set_value(_settings.popularity_tier_mid_from - 1)
	DayCycle.open_shop()
	var first: ShopCustomer = DayCycle.apply_next_customer()
	assert_true(first.success, "the buns order is served")
	var obols: int = GameState.obols
	Popularity.set_value(_settings.popularity_tier_mid_from)
	DayCycle.reopen_shop()
	assert_true(GameState.shop_open)
	assert_eq(GameState.shop_cursor, 1, "the served customer stays served")
	assert_eq(GameState.shop_customers[0], first)
	assert_eq(DayCycle.customers_left(), 1 + Popularity.guests_for(GameState.popularity, _settings),
			"the tarts order, then the walk-ins of the new popularity")
	assert_eq(GameState.shop_customers[1].order_index, 1)
	assert_eq(GameState.shop_customers[2].recipe_id, &"tart", "mid popularity: walk-ins buy tarts now")
	DayCycle.apply_next_customer()
	assert_eq(GameState.obols, obols + _tart.order_price, "the tarts order pays, the buns order is not paid twice")


func test_reopen_opens_a_closed_shop() -> void:
	_set_orders([CustomerOrder.new(_bun, 2, "A")])
	DayCycle.reopen_shop()
	assert_true(GameState.shop_open)
	assert_eq(GameState.shop_cursor, 0)
	assert_eq(GameState.shop_customers.size(), 1)


func test_walk_ins_never_change_popularity() -> void:
	UpgradeShop.grant(&"cafe")
	_set_orders([])
	GameState.add_crafted_good(&"bun", 1)
	var start: int = GameState.popularity
	DayCycle.open_shop()
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.walk_ins_served(), 1, "one bun for the walk-ins")
	assert_eq(summary.popularity_change(), 0)
	assert_eq(GameState.popularity, start)


func test_sleep_settles_the_rest_composts_leftovers_and_starts_the_next_day() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A")])
	GameState.add_crafted_good(&"bun", 4)
	GameState.add_crafted_good(&"tart", 3)
	GameState.shift_locked = true
	DayCycle.open_shop()
	GameState.door_used_today = true
	var start: int = GameState.popularity
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.day, 1)
	assert_true(summary.shop_opened)
	assert_eq(summary.orders_filled(), 1)
	assert_eq(summary.walk_ins_served(), 0, "no cafe, no walk-ins")
	assert_eq(summary.obols_earned, 4 * _bun.order_price)
	assert_eq(GameState.obols, summary.obols_earned, "watching and skipping agree")
	assert_eq(summary.popularity_change(), _win_delta())
	assert_eq(summary.popularity_after, start + _win_delta())
	assert_eq(summary.leftovers, {&"tart": 3} as Dictionary[StringName, int])
	assert_eq(GameState.get_compost_count(&"tart"), 3, "leftovers in the compost by recipe id")
	assert_true(GameState.crafted_goods.is_empty())
	assert_eq(GameState.last_day_summary, summary)
	assert_eq(GameState.day, 2)
	assert_false(GameState.shift_locked, "table unlocked")
	assert_false(GameState.door_used_today, "door unlocked")
	assert_false(GameState.shop_open)
	assert_eq(GameState.shop_customers.size(), 0)
	assert_false(GameState.current_orders.is_empty(), "new orders")


func test_sleep_after_watching_part_counts_each_sale_once() -> void:
	UpgradeShop.grant(&"cafe")
	_set_orders([CustomerOrder.new(_bun, 4, "A")])
	GameState.add_crafted_good(&"bun", 6)
	DayCycle.open_shop()
	DayCycle.apply_next_customer()
	var obols_after_one: int = GameState.obols
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.customers.size(), 1 + Popularity.guests_for(_settings.popularity_start, _settings))
	assert_eq(GameState.obols, summary.obols_earned)
	assert_true(GameState.obols > obols_after_one)
	assert_eq(summary.popularity_change(), _win_delta(), "the order counted once")


func test_sleep_without_opening_fills_orders_from_stock_with_popularity() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	GameState.add_crafted_good(&"bun", 5)
	var start: int = GameState.popularity
	var summary: DaySummary = DayCycle.sleep()
	assert_false(summary.shop_opened)
	assert_eq(summary.orders_filled(), 1, "the buns were in stock")
	assert_eq(summary.orders_failed(), 1, "no tarts")
	assert_eq(summary.walk_ins_served(), 0)
	assert_eq(summary.obols_earned, 4 * _bun.order_price)
	assert_eq(GameState.obols, summary.obols_earned)
	assert_eq(summary.popularity_change(), _win_delta() - _fail_delta())
	assert_eq(GameState.popularity, start + _win_delta() - _fail_delta())
	assert_eq(summary.leftovers, {&"bun": 1} as Dictionary[StringName, int], "unsold pastries spoil")


func test_sleep_with_nothing_baked_fails_every_order() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	var start: int = GameState.popularity
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.orders_failed(), 2)
	assert_eq(summary.obols_earned, 0)
	assert_eq(GameState.popularity, start - 2 * _fail_delta())


func test_orders_filled_by_and_regenerate() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	assert_eq(DayCycle.orders_filled_by({&"bun": 4, &"tart": 3} as Dictionary[StringName, int]), 2)
	assert_eq(DayCycle.orders_filled_by({&"tart": 3} as Dictionary[StringName, int]), 1)
	DayCycle.regenerate_orders()
	assert_false(GameState.current_orders.is_empty())


func test_obols_signal_and_new_game_reset() -> void:
	watch_signals(EventBus)
	GameState.add_obols(5)
	assert_signal_emitted_with_parameters(EventBus, "obols_changed", [5])
	GameState.start_new_game()
	assert_eq(GameState.obols, 0)
