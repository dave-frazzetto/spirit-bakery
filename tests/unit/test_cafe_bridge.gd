extends GutTest
## CafeBridge: today's order spirits and cafe session built from GameState and their events recorded back (Obols,
## popularity, stock, orders collected), then Go to sleep filling only the orders not collected (PRD
## cafe-and-popularity FR-5, FR-12, FR-13; ADR cafe-session-is-a-fixed-time-window).
## In-memory recipes, configs, settings and upgrade catalog through the DayCycle and BakeryModifiers overrides.

var _bun: RecipeData
var _settings: BakerySettings


func before_each() -> void:
	_bun = RecipeData.new()
	_bun.id = &"bun"
	_bun.walk_in_price = 2
	_bun.order_price = 4
	_bun.demand_weight = 1.0
	var book := RecipeBook.new()
	book.recipes = [_bun] as Array[RecipeData]
	_settings = BakerySettings.new()
	_settings.popularity_start = 20
	var cafe := BakeryUpgrade.new()
	cafe.id = &"cafe"
	cafe.unlocks_cafe_tables = true
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [cafe] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = catalog
	DayCycle.book_override = book
	DayCycle.orders_config_override = OrdersConfig.new()
	DayCycle.bakery_settings_override = _settings
	GameState.start_new_game()
	GameState.current_orders.assign([CustomerOrder.new(_bun, 2, "A"), CustomerOrder.new(_bun, 2, "B")])


func after_each() -> void:
	DayCycle.reset_overrides()
	BakeryModifiers.reset_overrides()
	GameState.start_new_game()


func test_start_needs_pastry_time_and_holds_one_session_a_day() -> void:
	UpgradeShop.grant(&"cafe")
	assert_null(CafeBridge.start(6), "closed before Pastry Time")
	DayCycle.open_shop()
	assert_not_null(CafeBridge.start(6))
	assert_true(GameState.shop_session_done_today)
	assert_null(CafeBridge.start(6), "one session a day")


func test_order_spirits_come_once_after_pastry_time_and_sleep_fills_the_rest() -> void:
	GameState.add_crafted_good(&"bun", 5)
	assert_true(CafeBridge.order_pickup().is_empty(), "nobody comes before Pastry Time")
	DayCycle.open_shop()
	var start: int = GameState.popularity
	var events: Array[CafeSession.Event] = CafeBridge.order_pickup()
	assert_eq(events.size(), 4, "both spirits come at once: arrival and outcome each")
	# Only the first spirit's sale is recorded (it reached the counter); the second never did.
	CafeBridge.apply_one(events[1])
	assert_true(DayCycle.is_order_collected(0), "the first spirit collected its order")
	assert_eq(GameState.get_crafted_count(&"bun"), 3)
	assert_eq(GameState.obols, 2 * _bun.order_price)
	assert_eq(GameState.popularity, start + Popularity.win_amount(_settings))
	var again: Array[CafeSession.Event] = CafeBridge.order_pickup()
	assert_eq(again.size(), 2, "only the order not collected comes back")
	assert_eq(again[1].order_index, 1)
	var summary: DaySummary = DayCycle.sleep()
	assert_eq(summary.orders_filled(), 2, "the second order is filled at bedtime")
	assert_eq(summary.obols_earned, 4 * _bun.order_price)
	assert_eq(summary.leftovers, {&"bun": 1} as Dictionary[StringName, int])


func test_a_served_guest_pays_into_game_state() -> void:
	GameState.current_orders.assign([])
	UpgradeShop.grant(&"cafe")
	GameState.add_crafted_good(&"bun", 1)
	DayCycle.open_shop()
	var session: CafeSession = CafeBridge.start(6)
	CafeBridge.apply(session.advance(0.0))
	var guest: CafeSession.Guest = session.seated_guests()[0]
	CafeBridge.apply(session.pick_up(&"bun"))
	assert_eq(GameState.get_crafted_count(&"bun"), 1, "a held pastry is still the shop's")
	CafeBridge.apply(session.deliver(guest.seat))
	assert_eq(GameState.get_crafted_count(&"bun"), 0)
	assert_eq(GameState.obols, session.table_price(&"bun"))
	assert_eq(GameState.shop_log.size(), 1)
	assert_eq(GameState.shop_log[0].kind, ShopCustomer.Kind.GUEST)
	assert_eq(GameState.popularity, session.popularity())
