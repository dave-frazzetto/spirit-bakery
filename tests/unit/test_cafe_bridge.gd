extends GutTest
## CafeBridge: today's session built from GameState and its events recorded back (Obols, popularity, stock), then Go
## to sleep composting what is left (PRD cafe-and-popularity FR-5, FR-12, FR-13).
## In-memory recipes, configs, settings and upgrade catalog through the DayCycle and BakeryModifiers overrides.

var _bun: RecipeData
var _settings: BakerySettings


func before_each() -> void:
	_bun = RecipeData.new()
	_bun.id = &"bun"
	_bun.walk_in_price = 2
	_bun.demand_weight = 1.0
	var book := RecipeBook.new()
	book.recipes = [_bun] as Array[RecipeData]
	_settings = BakerySettings.new()
	_settings.popularity_start = 20
	DayCycle.book_override = book
	DayCycle.bakery_settings_override = _settings
	GameState.start_new_game()


func after_each() -> void:
	DayCycle.reset_overrides()
	GameState.start_new_game()


func test_start_needs_pastry_time_and_holds_one_session_a_day() -> void:
	assert_null(CafeBridge.start(6), "closed before Pastry Time")
	DayCycle.open_shop()
	assert_not_null(CafeBridge.start(6))
	assert_true(GameState.shop_session_done_today)
	assert_null(CafeBridge.start(6), "one session a day")


func test_sleep_composts_unsold_pastries_and_sums_the_log() -> void:
	GameState.add_crafted_good(&"bun", 3)
	DayCycle.open_shop()
	var session: CafeSession = CafeBridge.start(6)
	CafeBridge.apply(session.advance(0.0))
	var guest: CafeSession.Guest = session.seated_guests()[0]
	CafeBridge.apply(session.pick_up(&"bun"))
	CafeBridge.apply(session.deliver(guest.seat))
	CafeBridge.apply(session.close())
	assert_eq(GameState.popularity, session.popularity())
	var summary: DaySummary = DayCycle.sleep()
	assert_true(summary.shop_opened)
	assert_eq(summary.guests_served(), 1)
	assert_eq(summary.obols_earned, session.table_price(&"bun"))
	assert_eq(summary.leftovers, {&"bun": 2} as Dictionary[StringName, int])


func test_a_served_guest_pays_into_game_state() -> void:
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
