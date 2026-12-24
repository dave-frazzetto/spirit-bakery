extends GutTest
## Jinxed pastries in the cafe (PRD pastry-time-timing-bar): their own stock that guests may order from, and a jinxed
## pastry for the right bubble rolls hate (unpaid, a failed bubble) or love (double price, no table bonus).
## In-memory recipes and settings; numbers derive from the fixture settings.

const E := CafeSession.EventKind

var _bun: RecipeData
var _book: RecipeBook
var _settings: BakerySettings


func before_each() -> void:
	_settings = BakerySettings.new()
	_settings.popularity_min = 0
	_settings.popularity_max = 100
	_settings.serve_win_popularity = 4
	_settings.serve_fail_factor = 0.5
	_settings.table_service_money_bonus = 0.5
	_settings.jinx_love_price_multiplier = 2.0
	_settings.cafe_shift_seconds = 0.0
	_bun = RecipeData.new()
	_bun.id = &"bun"
	_bun.walk_in_price = 3
	_bun.demand_weight = 1.0
	_book = RecipeBook.new()
	_book.recipes = [_bun] as Array[RecipeData]


func _session(stock: Dictionary, jinxed: Dictionary, seed_value: int = 1) -> CafeSession:
	var s: Dictionary[StringName, int] = {}
	s.assign(stock)
	var j: Dictionary[StringName, int] = {}
	j.assign(jinxed)
	return CafeSession.new(_settings, _book, 20, s, 1, seed_value, [] as Array[DrinkData], j)


func _first(events: Array[CafeSession.Event], kind: CafeSession.EventKind) -> CafeSession.Event:
	for e: CafeSession.Event in events:
		if e.kind == kind:
			return e
	return null


func test_a_guest_may_order_a_pastry_whose_only_stock_is_jinxed() -> void:
	var session: CafeSession = _session({}, {&"bun": 2})
	var sat: CafeSession.Event = _first(session.advance(0.0), E.GUEST_SAT)
	assert_not_null(sat, "jinxed stock counts toward what guests may order")
	assert_eq(sat.recipe_id, &"bun")
	assert_true(session.pick_up(&"bun").is_empty(), "no normal bun to take")
	assert_eq(session.pick_up(&"bun", true)[0].kind, E.PICKED_UP)
	assert_true(session.held_items()[0].jinxed)
	assert_eq(session.jinxed_of(&"bun"), 1)


func test_put_back_returns_a_jinxed_pastry_to_its_own_stack() -> void:
	var session: CafeSession = _session({&"bun": 1}, {&"bun": 1})
	session.advance(0.0)
	session.pick_up(&"bun", true)
	session.put_back()
	assert_eq(session.jinxed_of(&"bun"), 1)
	assert_eq(session.stock_of(&"bun"), 1)


func test_always_hated_fails_the_bubble_unpaid() -> void:
	_settings.jinx_hate_chance = 1.0
	var session: CafeSession = _session({}, {&"bun": 1})
	session.advance(0.0)
	session.pick_up(&"bun", true)
	var events: Array[CafeSession.Event] = session.deliver(0)
	var failed: CafeSession.Event = _first(events, E.BUBBLE_FAILED)
	assert_not_null(failed, "hated: the bubble fails")
	assert_true(failed.jinxed)
	assert_eq(failed.obols, 0, "unpaid")
	assert_eq(failed.popularity_delta, -Popularity.fail_amount(_settings), "like an expired bubble")
	var entry: ShopCustomer = failed.to_shop_entry()
	assert_true(entry.jinxed, "the jinxed pastry leaves the jinxed stock")
	assert_eq(entry.taken, 1)


func test_a_hated_jinxed_pastry_sends_a_guest_with_a_drink_bubble_away_unpaid() -> void:
	_settings.jinx_hate_chance = 1.0
	_settings.guest_mix_pastry_only = 0
	_settings.guest_mix_drink_only = 0
	_settings.guest_mix_both = 1
	var espresso := DrinkData.new()
	espresso.id = &"espresso"
	espresso.shots = 1
	espresso.price = 3
	var j: Dictionary[StringName, int] = {&"bun": 1}
	var session := CafeSession.new(_settings, _book, 20, {} as Dictionary[StringName, int], 1, 1,
			[espresso] as Array[DrinkData], j)
	session.advance(0.0)
	var guest: CafeSession.Guest = session.guest_at(0)
	assert_not_null(guest)
	assert_eq(guest.open_bubbles(CafeSession.ItemKind.DRINK).size(), 1, "the guest also wants a drink")
	session.pick_up(&"bun", true)
	var events: Array[CafeSession.Event] = session.deliver(0)
	assert_not_null(_first(events, E.BUBBLE_FAILED), "hated")
	assert_not_null(_first(events, E.GUEST_LEFT), "the guest leaves at once")
	assert_null(session.guest_at(0), "the chair is free: the drink can no longer be served")
	var paid: int = 0
	for e: CafeSession.Event in events:
		paid += e.obols
	assert_eq(paid, 0, "nothing paid")


func test_always_loved_pays_double_with_no_table_bonus() -> void:
	_settings.jinx_hate_chance = 0.0
	var session: CafeSession = _session({}, {&"bun": 1})
	session.advance(0.0)
	session.pick_up(&"bun", true)
	var served: CafeSession.Event = _first(session.deliver(0), E.BUBBLE_SERVED)
	assert_not_null(served, "loved: served")
	assert_true(served.jinxed)
	assert_eq(served.obols, floori(_bun.walk_in_price * _settings.jinx_love_price_multiplier))
	assert_eq(served.popularity_delta, Popularity.win_amount(_settings))


func test_the_roll_follows_the_hate_chance_over_many_seeds() -> void:
	_settings.jinx_hate_chance = 0.7
	var hated: int = 0
	var runs: int = 400
	for seed_value: int in runs:
		var session: CafeSession = _session({}, {&"bun": 1}, seed_value)
		session.advance(0.0)
		session.pick_up(&"bun", true)
		if _first(session.deliver(0), E.BUBBLE_FAILED) != null:
			hated += 1
	assert_between(float(hated) / runs, 0.6, 0.8, "about the hate chance")


func test_a_normal_pastry_still_serves_normally_beside_jinxed_stock() -> void:
	_settings.jinx_hate_chance = 1.0
	var session: CafeSession = _session({&"bun": 1}, {&"bun": 1})
	session.advance(0.0)
	session.pick_up(&"bun")
	var served: CafeSession.Event = _first(session.deliver(0), E.BUBBLE_SERVED)
	assert_not_null(served)
	assert_false(served.jinxed)


func test_recording_a_jinxed_entry_takes_from_the_jinxed_stack() -> void:
	GameState.start_new_game()
	GameState.add_crafted_good(&"bun", 2)
	GameState.add_jinxed_good(&"bun", 2)
	var entry := ShopCustomer.new()
	entry.taken_id = &"bun"
	entry.taken = 1
	entry.jinxed = true
	DayCycle.record_shop_entry(entry)
	assert_eq(GameState.get_jinxed_count(&"bun"), 1)
	assert_eq(GameState.get_crafted_count(&"bun"), 2)
