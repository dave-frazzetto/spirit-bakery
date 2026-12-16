extends GutTest
## DayCycle over GameState: start of day, the shop's availability (one session a day), the shop log, Go to sleep
## composting what is left, and the popularity serves move (PRD bakery-day-loop FR-1..FR-3, FR-7, PRD
## cafe-and-popularity FR-4, FR-5, FR-12). In-memory recipes,
## configs, settings and upgrade catalog injected through the DayCycle and BakeryModifiers overrides.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData
var _tart: RecipeData
var _settings: BakerySettings


func before_each() -> void:
	_bun = K.recipe(&"bun", {&"flour": 1}, 2, 4)
	_bun.walk_in_price = 2
	_tart = K.recipe(&"tart", {&"flour": 1}, 3, 3)
	_tart.walk_in_price = 3
	var book := RecipeBook.new()
	book.recipes = [_bun, _tart] as Array[RecipeData]
	_settings = BakerySettings.new()
	_settings.popularity_start = 50
	_settings.customers_per_session_base = 2
	_settings.customers_per_session_max = 2
	# Buns are a low cost tier, tarts a mid one.
	_settings.cost_tier_mid_from = _tart.walk_in_price
	_settings.cost_tier_high_from = _tart.walk_in_price + 10
	DayCycle.book_override = book
	DayCycle.bakery_settings_override = _settings
	GameState.start_new_game()


func after_each() -> void:
	DayCycle.reset_overrides()
	GameState.start_new_game()


func test_new_game_starts_day_one_with_everything_open() -> void:
	assert_eq(GameState.day, 1)
	assert_false(GameState.door_used_today)
	assert_false(GameState.shift_locked)
	assert_false(GameState.shop_open)
	assert_null(GameState.last_day_summary)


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
	GameState.add_crafted_good(&"bun", 5)
	DayCycle.open_shop()
	assert_eq(GameState.get_crafted_count(&"bun"), 5)
	assert_eq(GameState.obols, 0)
	assert_true(GameState.shop_log.is_empty())


func test_record_shop_entry_moves_pastries_obols_and_popularity() -> void:
	GameState.add_crafted_good(&"bun", 5)
	var start: int = GameState.popularity
	var served := ShopCustomer.new()
	served.kind = ShopCustomer.Kind.GUEST
	served.success = true
	served.recipe_id = &"bun"
	served.taken_id = &"bun"
	served.taken = 1
	served.obols = 3
	served.popularity_delta = _win_delta()
	assert_not_null(DayCycle.record_shop_entry(served))
	assert_eq(GameState.get_crafted_count(&"bun"), 4)
	assert_eq(GameState.obols, 3)
	assert_eq(GameState.popularity, start + _win_delta(), "a correct serve raises popularity")
	var failed := ShopCustomer.new()
	failed.popularity_delta = -_fail_delta()
	DayCycle.record_shop_entry(failed)
	assert_eq(GameState.popularity, start + _win_delta() - _fail_delta(), "a failed serve lowers it")
	assert_eq(GameState.shop_log.size(), 2)


func test_record_shop_entry_reports_the_clamped_popularity_delta() -> void:
	Popularity.set_value(_settings.popularity_max)
	var entry := ShopCustomer.new()
	entry.kind = ShopCustomer.Kind.GUEST
	entry.popularity_delta = _win_delta()
	DayCycle.record_shop_entry(entry)
	assert_eq(entry.popularity_delta, 0, "already at the top")


func test_sleep_composts_leftovers_sums_the_log_and_starts_the_next_day() -> void:
	GameState.add_crafted_good(&"bun", 4)
	GameState.add_crafted_good(&"tart", 3)
	GameState.shift_locked = true
	DayCycle.open_shop()
	DayCycle.begin_shop_session()
	var served := ShopCustomer.new()
	served.kind = ShopCustomer.Kind.GUEST
	served.success = true
	served.taken_id = &"bun"
	served.taken = 1
	served.obols = 5
	served.popularity_delta = _win_delta()
	DayCycle.record_shop_entry(served)
	GameState.door_used_today = true
	var start: int = GameState.popularity
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.day, 1)
	assert_true(summary.shop_opened)
	assert_eq(summary.guests_served(), 1)
	assert_eq(summary.obols_earned, 5)
	assert_eq(GameState.obols, 5)
	assert_eq(summary.popularity_change(), _win_delta())
	assert_eq(summary.popularity_after, start)
	assert_eq(summary.leftovers, {&"bun": 3, &"tart": 3} as Dictionary[StringName, int])
	assert_eq(GameState.get_compost_count(&"tart"), 3, "leftovers in the compost by recipe id")
	assert_true(GameState.crafted_goods.is_empty())
	assert_eq(GameState.last_day_summary, summary)
	assert_eq(GameState.day, 2)
	assert_false(GameState.shift_locked, "table unlocked")
	assert_false(GameState.door_used_today, "door unlocked")
	assert_false(GameState.shop_open)
	assert_true(GameState.shop_log.is_empty(), "a fresh shop log")


func test_sleep_without_a_session_costs_no_popularity() -> void:
	var start: int = GameState.popularity
	var summary: DaySummary = DayCycle.sleep()
	assert_false(summary.shop_opened)
	assert_eq(summary.obols_earned, 0)
	assert_eq(GameState.popularity, start)


func test_obols_signal_and_new_game_reset() -> void:
	watch_signals(EventBus)
	GameState.add_obols(5)
	assert_signal_emitted_with_parameters(EventBus, "obols_changed", [5])
	GameState.start_new_game()
	assert_eq(GameState.obols, 0)
