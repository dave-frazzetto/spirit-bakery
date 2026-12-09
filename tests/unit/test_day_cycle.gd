extends GutTest
## DayCycle over GameState: start of day, the shop's availability (one session a day), the shop log, Go to sleep
## filling the orders not collected, and the popularity orders move (PRD bakery-day-loop FR-1..FR-3, FR-7, PRD
## cafe-and-popularity FR-4, FR-5, FR-12). In-memory recipes,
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


func test_new_game_starts_at_the_settings_popularity() -> void:
	assert_eq(GameState.popularity, _settings.popularity_start)


## An order entry as the shop session records it when the order's spirit comes.
func _collected(index: int, filled: bool) -> ShopCustomer:
	var order: CustomerOrder = GameState.current_orders[index]
	var entry := ShopCustomer.new()
	entry.kind = ShopCustomer.Kind.ORDER
	entry.order_index = index
	entry.recipe_id = order.recipe_id()
	entry.quantity = order.quantity
	entry.success = filled
	if filled:
		entry.obols = order.reward
		entry.taken_id = order.recipe_id()
		entry.taken = order.quantity
		entry.popularity_delta = _win_delta()
	else:
		entry.popularity_delta = -_fail_delta()
	return entry


func test_pastry_time_makes_one_session_available_and_reopen_allows_another() -> void:
	assert_false(DayCycle.shop_available(), "closed before Pastry Time")
	assert_false(DayCycle.begin_shop_session())
	DayCycle.open_shop()
	assert_true(GameState.shop_open)
	assert_true(DayCycle.shop_available())
	assert_true(DayCycle.begin_shop_session())
	assert_true(GameState.shop_session_done_today)
	assert_false(DayCycle.shop_available(), "one session a day")
	assert_false(DayCycle.begin_shop_session())
	DayCycle.reopen_shop()
	assert_true(DayCycle.shop_available(), "debug: the session can be held again")
	DayCycle.sleep()
	assert_false(GameState.shop_open)
	assert_false(GameState.shop_session_done_today, "a new day")


func test_opening_the_shop_resolves_no_customer() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A")])
	GameState.add_crafted_good(&"bun", 5)
	DayCycle.open_shop()
	assert_eq(GameState.get_crafted_count(&"bun"), 5)
	assert_eq(GameState.obols, 0)
	assert_true(GameState.shop_log.is_empty())
	assert_false(DayCycle.is_order_collected(0))


func test_record_shop_entry_moves_pastries_obols_popularity_and_collects_the_order() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	GameState.add_crafted_good(&"bun", 5)
	var start: int = GameState.popularity
	var entry: ShopCustomer = DayCycle.record_shop_entry(_collected(0, true))
	assert_not_null(entry)
	assert_eq(GameState.get_crafted_count(&"bun"), 1)
	assert_eq(GameState.obols, 4 * _bun.order_price)
	assert_eq(GameState.popularity, start + _win_delta(), "a filled order raises popularity")
	assert_true(DayCycle.is_order_collected(0))
	assert_false(DayCycle.is_order_collected(1))
	assert_eq(DayCycle.collected_order_indices(), [0] as Array[int])
	assert_null(DayCycle.uncollected_orders()[0], "collected orders are left out")
	assert_eq(DayCycle.uncollected_orders()[1], GameState.current_orders[1])
	assert_null(DayCycle.record_shop_entry(_collected(0, true)), "an order is never collected twice")
	assert_eq(GameState.obols, 4 * _bun.order_price)
	DayCycle.record_shop_entry(_collected(1, false))
	assert_eq(GameState.popularity, start + _win_delta() - _fail_delta(), "a failed order lowers it")


func test_record_shop_entry_reports_the_clamped_popularity_delta() -> void:
	Popularity.set_value(_settings.popularity_max)
	var entry := ShopCustomer.new()
	entry.kind = ShopCustomer.Kind.GUEST
	entry.popularity_delta = _win_delta()
	DayCycle.record_shop_entry(entry)
	assert_eq(entry.popularity_delta, 0, "already at the top")


func test_reopen_keeps_collected_orders_collected() -> void:
	_set_orders([CustomerOrder.new(_bun, 2, "A"), CustomerOrder.new(_tart, 1, "B")])
	GameState.add_crafted_good(&"bun", 2)
	DayCycle.open_shop()
	DayCycle.begin_shop_session()
	DayCycle.record_shop_entry(_collected(0, true))
	DayCycle.reopen_shop()
	assert_true(DayCycle.is_order_collected(0))
	assert_null(DayCycle.uncollected_orders()[0])


func test_sleep_fills_only_the_orders_not_collected() -> void:
	_set_orders([CustomerOrder.new(_bun, 2, "A"), CustomerOrder.new(_bun, 2, "B")])
	GameState.add_crafted_good(&"bun", 4)
	DayCycle.open_shop()
	DayCycle.begin_shop_session()
	DayCycle.record_shop_entry(_collected(0, true))
	var start: int = GameState.popularity
	var obols: int = GameState.obols
	var summary: DaySummary = DayCycle.sleep()
	assert_true(summary.shop_opened)
	assert_eq(summary.orders_filled(), 2, "the first in the shop, the second at bedtime")
	assert_eq(summary.customers.size(), 2, "the first order is not filled twice")
	assert_eq(GameState.obols, obols + 2 * _bun.order_price)
	assert_eq(GameState.popularity, start + _win_delta())
	assert_eq(summary.obols_earned, 4 * _bun.order_price, "the day's total, shop and bedtime")
	assert_true(summary.leftovers.is_empty())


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
	assert_false(summary.shop_opened, "the session was never held")
	assert_eq(summary.orders_filled(), 1)
	assert_eq(summary.guests_served(), 0, "no session, no guests")
	assert_eq(summary.obols_earned, 4 * _bun.order_price)
	assert_eq(GameState.obols, summary.obols_earned)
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
	assert_true(GameState.shop_log.is_empty(), "a fresh shop log")
	assert_false(GameState.current_orders.is_empty(), "new orders")


func test_sleep_without_opening_fills_orders_from_stock_with_popularity() -> void:
	_set_orders([CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 3, "B")])
	GameState.add_crafted_good(&"bun", 5)
	var start: int = GameState.popularity
	var summary: DaySummary = DayCycle.sleep()
	assert_false(summary.shop_opened)
	assert_eq(summary.orders_filled(), 1, "the buns were in stock")
	assert_eq(summary.orders_failed(), 1, "no tarts")
	assert_eq(summary.guests_served(), 0)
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
