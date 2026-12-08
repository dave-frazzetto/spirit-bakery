extends GutTest
## DayCycle over GameState: start of day, the opening applied customer by customer, Go to sleep
## (PRD bakery-day-loop FR-1..FR-3, FR-7). In-memory recipes and configs injected through the DayCycle overrides.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData
var _tart: RecipeData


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
	var shop := ShopConfig.new()
	shop.walk_in_customers = 2
	DayCycle.book_override = book
	DayCycle.orders_config_override = orders
	DayCycle.shop_config_override = shop
	GameState.start_new_game()


func after_each() -> void:
	DayCycle.reset_overrides()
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


func test_apply_next_customer_moves_pastries_and_obols() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	GameState.add_crafted_good(&"bun", 5)
	DayCycle.open_shop()
	assert_true(GameState.shop_open)
	assert_eq(GameState.shop_customers.size(), 4, "2 orders + 2 walk-ins")
	assert_eq(GameState.get_crafted_count(&"bun"), 5, "opening is resolved, nothing applied yet")
	var first: ShopCustomer = DayCycle.apply_next_customer()
	assert_true(first.success)
	assert_eq(GameState.get_crafted_count(&"bun"), 1)
	assert_eq(GameState.obols, 16)
	var second: ShopCustomer = DayCycle.apply_next_customer()
	assert_false(second.success, "no tarts")
	assert_eq(GameState.obols, 16)
	var third: ShopCustomer = DayCycle.apply_next_customer()
	assert_true(third.success, "a walk-in buys the last bun")
	assert_eq(GameState.obols, 18)
	assert_false(DayCycle.apply_next_customer().success, "nothing left")
	assert_null(DayCycle.apply_next_customer(), "no customer left")
	assert_eq(GameState.shop_cursor, 4)


func test_sleep_settles_the_rest_composts_leftovers_and_starts_the_next_day() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A")])
	GameState.add_crafted_good(&"bun", 4)
	GameState.add_crafted_good(&"tart", 3)
	GameState.shift_locked = true
	DayCycle.open_shop()
	GameState.door_used_today = true
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.day, 1)
	assert_true(summary.shop_opened)
	assert_eq(summary.orders_filled(), 1)
	assert_eq(summary.walk_ins_served(), 2, "two walk-ins bought tarts")
	assert_eq(summary.obols_earned, 16 + 2 * 3)
	assert_eq(GameState.obols, summary.obols_earned, "watching and skipping agree")
	assert_eq(summary.leftovers, {&"tart": 1} as Dictionary[StringName, int])
	assert_eq(GameState.get_compost_count(&"tart"), 1, "leftovers in the compost by recipe id")
	assert_true(GameState.crafted_goods.is_empty())
	assert_eq(GameState.last_day_summary, summary)
	assert_eq(GameState.day, 2)
	assert_false(GameState.shift_locked, "table unlocked")
	assert_false(GameState.door_used_today, "door unlocked")
	assert_false(GameState.shop_open)
	assert_eq(GameState.shop_customers.size(), 0)
	assert_false(GameState.current_orders.is_empty(), "new orders")


func test_sleep_after_watching_part_counts_each_sale_once() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A")])
	GameState.add_crafted_good(&"bun", 6)
	DayCycle.open_shop()
	DayCycle.apply_next_customer()
	var obols_after_one: int = GameState.obols
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.customers.size(), 3)
	assert_eq(GameState.obols, summary.obols_earned)
	assert_true(GameState.obols > obols_after_one)


func test_sleep_without_a_preparation_fails_every_order() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	GameState.add_crafted_good(&"bun", 8)
	var summary: DaySummary = DayCycle.sleep()
	assert_false(summary.shop_opened)
	assert_eq(summary.orders_failed(), 2)
	assert_eq(summary.orders_filled(), 0)
	assert_eq(summary.obols_earned, 0)
	assert_eq(GameState.obols, 0)
	assert_eq(summary.leftovers, {&"bun": 8} as Dictionary[StringName, int], "unsold pastries spoil")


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
