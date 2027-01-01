extends GutTest
## CafeSession: the live shop session's rules (PRD cafe-and-popularity FR-12..FR-21, FR-30; two hands, serving
## everything that fits, the shift clock). In-memory recipes, book and settings; every expected number is derived
## from the fixture settings.

const E := CafeSession.EventKind

var _bun: RecipeData
var _tart: RecipeData
var _cake: RecipeData
var _book: RecipeBook
var _settings: BakerySettings


func before_each() -> void:
	_settings = BakerySettings.new()
	_settings.popularity_min = 0
	_settings.popularity_max = 100
	_settings.serve_win_popularity = 4
	_settings.serve_fail_factor = 0.5
	_settings.table_service_money_bonus = 0.5
	_settings.pastry_patience_seconds = 30.0
	_settings.eating_seconds = 2.0
	_settings.customers_per_session_base = 4
	_settings.customers_per_session_max = 12
	_settings.arrival_interval_seconds_low = 10.0
	_settings.arrival_interval_seconds_high = 2.0
	# No shift clock unless a test is about it.
	_settings.cafe_shift_seconds = 0.0
	_bun = _recipe(&"bun", 3, 1.0)
	_tart = _recipe(&"tart", 6, 1.0)
	_cake = _recipe(&"cake", 12, 1.0)
	_book = RecipeBook.new()
	_book.recipes = [_bun, _tart, _cake] as Array[RecipeData]


func _recipe(id: StringName, walk_in: int, demand: float) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.display_name = String(id).capitalize()
	r.walk_in_price = walk_in
	r.demand_weight = demand
	return r


func _stock(d: Dictionary) -> Dictionary[StringName, int]:
	var s: Dictionary[StringName, int] = {}
	s.assign(d)
	return s


func _session(stock: Dictionary, popularity: int = 0, seats: int = 6, seed_value: int = 1) -> CafeSession:
	return CafeSession.new(_settings, _book, popularity, _stock(stock), seats, seed_value)


## Advances [param seconds] in steps of [param step] and returns every event.
func _run(session: CafeSession, seconds: float, step: float = 0.5) -> Array[CafeSession.Event]:
	var all: Array[CafeSession.Event] = []
	var t: float = 0.0
	all.append_array(session.advance(0.0))
	while t < seconds - 0.0001:
		all.append_array(session.advance(step))
		t += step
	return all


func _of(events: Array[CafeSession.Event], kind: CafeSession.EventKind) -> Array[CafeSession.Event]:
	var out: Array[CafeSession.Event] = []
	for e: CafeSession.Event in events:
		if e.kind == kind:
			out.append(e)
	return out


func _first(events: Array[CafeSession.Event], kind: CafeSession.EventKind) -> CafeSession.Event:
	var found: Array[CafeSession.Event] = _of(events, kind)
	return found[0] if not found.is_empty() else null


func _win_amount() -> int:
	return Popularity.win_amount(_settings)


func _fail_amount() -> int:
	return Popularity.fail_amount(_settings)


## A session with one chair whose guest sits at once (asking for a bun, the only recipe in stock).
func _one_seated_bun_guest(stock: Dictionary = {&"bun": 3}) -> CafeSession:
	var session: CafeSession = _session(stock, 0, 1)
	var sat: CafeSession.Event = _first(session.advance(0.0), E.GUEST_SAT)
	assert_not_null(sat, "the first guest sits at once")
	assert_eq(sat.recipe_id, &"bun")
	return session


func test_guest_count_and_pace_follow_the_starting_popularity() -> void:
	var low: CafeSession = _session({&"bun": 50}, 0)
	assert_eq(low.guests_total(), _settings.customers_per_session_base)
	var high: CafeSession = _session({&"bun": 50}, 100)
	assert_eq(high.guests_total(), _settings.customers_per_session_max)
	var mid: CafeSession = _session({&"bun": 50}, 50)
	assert_eq(mid.guests_total(), Popularity.guests_for(50, _settings))
	assert_eq(_session({&"bun": 50}, 50, 0).guests_total(), 0, "no chairs, no guests")


func test_never_more_guests_than_pastries_on_sale() -> void:
	var few: CafeSession = _session({&"bun": 2, &"cake": 1}, 100, 2)
	assert_eq(few.guests_total(), 3, "one per pastry")
	assert_eq(few.table_guests_total(), 2, "the chairs fill first")
	assert_eq(few.counter_guests_total(), 1)
	assert_eq(_session({&"bun": 1}, 100, 2).counter_guests_total(), 0, "nobody at the counter while a chair is free")
	_tart.demand_weight = 0.0
	assert_eq(_session({&"bun": 1, &"tart": 5, &"gone": 5}, 100).guests_total(), 1, "only pastries guests want count")


func test_one_guest_per_chair_sits_at_once_and_a_freed_chair_stays_free() -> void:
	_settings.pastry_patience_seconds = 1000.0
	_settings.customers_per_session_base = 6
	var session: CafeSession = _session({&"bun": 10}, 0, 3)
	assert_eq(session.table_guests_total(), 3)
	var events: Array[CafeSession.Event] = session.advance(0.0)
	assert_eq(_of(events, E.GUEST_SAT).size(), 3, "one guest per chair, all at once")
	assert_eq(session.seated_guests().size(), 3)
	session.pick_up(&"bun")
	var seat: int = session.seated_guests()[0].seat
	assert_not_null(_first(session.deliver(seat), E.GUEST_EATING))
	var after: Array[CafeSession.Event] = session.advance(_settings.eating_seconds)
	assert_not_null(_first(after, E.GUEST_LEFT))
	after.append_array(_run(session, 60.0))
	assert_null(_first(after, E.GUEST_SAT), "nobody takes the freed chair")
	assert_true(session.is_seat_free(seat))


func test_guests_order_any_pastry_in_stock_whatever_its_price_but_never_at_demand_zero() -> void:
	_tart.demand_weight = 0.0
	_settings.pastry_patience_seconds = 1000.0
	# Popularity never limits orders: at the lowest popularity the dearest recipe is still asked for; the tart never
	# is, at demand weight 0.
	var seen: Dictionary[StringName, bool] = {}
	for s: int in 10:
		var session: CafeSession = _session({&"bun": 20, &"tart": 20, &"cake": 20}, _settings.popularity_min, 6, s)
		for e: CafeSession.Event in _of(_run(session, 1.0 * 5), E.GUEST_SAT):
			assert_ne(e.recipe_id, &"tart", "demand weight 0: never asked for")
			seen[e.recipe_id] = true
	assert_true(seen.has(_cake.id), "the lowest popularity still orders the dearest pastry")


func test_promised_pastries_are_not_asked_for_twice() -> void:
	_settings.pastry_patience_seconds = 1000.0
	var session: CafeSession = _session({&"bun": 2}, 0, 6)
	var events: Array[CafeSession.Event] = _run(session, 1.0 * 2)
	assert_eq(_of(events, E.GUEST_ARRIVED).size(), 2, "no third guest: there is no third bun")
	assert_eq(_of(events, E.GUEST_SAT).size(), 2)
	assert_eq(session.promised(&"bun"), 2)
	assert_eq(session.available(&"bun"), 0)


func test_nothing_possible_ends_the_session_on_its_own() -> void:
	var empty: CafeSession = _session({}, 0)
	var events: Array[CafeSession.Event] = empty.advance(0.0)
	assert_true(empty.is_ended())
	assert_eq(empty.end_reason(), CafeSession.EndReason.NATURAL)
	assert_null(_first(events, E.GUEST_ARRIVED), "no guest comes")
	assert_not_null(_first(events, E.SESSION_ENDED))
	# One bun: one guest comes; once it has left the session is over.
	var session: CafeSession = _session({&"bun": 1}, 0, 6)
	_run(session, 1.0)
	assert_false(session.is_ended(), "a guest is still seated")
	session.pick_up(&"bun")
	session.deliver(session.seated_guests()[0].seat)
	var end: Array[CafeSession.Event] = session.advance(_settings.eating_seconds)
	assert_not_null(_first(end, E.GUEST_LEFT))
	assert_not_null(_first(end, E.SESSION_ENDED))
	assert_true(session.is_ended())


func test_patience_expiry_fails_the_bubble() -> void:
	_settings.customers_per_session_base = 1
	var session: CafeSession = _one_seated_bun_guest()
	var start: int = session.popularity()
	assert_eq(session.promised(&"bun"), 1)
	var events: Array[CafeSession.Event] = session.advance(_settings.pastry_patience_seconds)
	var expired: CafeSession.Event = _first(events, E.BUBBLE_EXPIRED)
	assert_not_null(expired)
	assert_eq(expired.popularity_delta, Popularity.clamp_value(start - _fail_amount(), _settings) - start,
			"clamped at the bottom")
	assert_not_null(_first(events, E.GUEST_LEFT), "nothing served: the guest leaves at once")
	assert_eq(session.promised(&"bun"), 0, "the promise is released")
	assert_eq(session.summary().bubbles_failed, 1)


func test_expiry_lowers_popularity_by_the_fail_amount() -> void:
	var session: CafeSession = _session({&"bun": 3}, 20, 1)
	session.advance(0.0)
	var events: Array[CafeSession.Event] = session.advance(_settings.pastry_patience_seconds)
	assert_eq(_first(events, E.BUBBLE_EXPIRED).popularity_delta, -_fail_amount())
	assert_eq(session.popularity(), 20 - _fail_amount())


func test_correct_delivery_pays_the_table_bonus_and_raises_popularity() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	assert_eq(session.pick_up(&"bun")[0].kind, E.PICKED_UP)
	assert_true(session.is_holding())
	assert_eq(session.stock_of(&"bun"), 2, "the held bun is out of the counter")
	var events: Array[CafeSession.Event] = session.deliver(0)
	var served: CafeSession.Event = _first(events, E.BUBBLE_SERVED)
	assert_eq(served.obols, floori(_bun.walk_in_price * (1.0 + _settings.table_service_money_bonus)))
	assert_eq(served.popularity_delta, _win_amount())
	assert_eq(served.stock_id, &"bun")
	assert_eq(served.stock_taken, 1)
	assert_false(session.is_holding())
	assert_eq(session.promised(&"bun"), 0)
	assert_not_null(_first(events, E.GUEST_EATING))
	assert_eq(session.summary().obols, served.obols)
	assert_eq(session.summary().bubbles_served, 1)


func test_a_pastry_nobody_asked_for_is_refused_and_kept() -> void:
	_bun.demand_weight = 0.0
	var session: CafeSession = _session({&"bun": 1, &"tart": 1}, 20, 1)
	var sat: CafeSession.Event = _first(session.advance(0.0), E.GUEST_SAT)
	assert_eq(sat.recipe_id, &"tart")
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.deliver(0)
	assert_eq(events.size(), 1, "only the head shake")
	assert_eq(events[0].kind, E.DELIVERY_REFUSED)
	assert_true(session.holds_pastry(&"bun"), "she keeps the bun")
	assert_eq(session.popularity(), 20, "no popularity lost")
	assert_eq(session.guest_at(0).bubbles[0].state, CafeSession.BubbleState.OPEN)
	assert_eq(session.summary().bubbles_failed, 0)


func test_an_item_of_another_kind_is_refused() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	var start: int = session.popularity()
	session.hold_item(CafeSession.ItemKind.DRINK, &"espresso")
	var events: Array[CafeSession.Event] = session.deliver(0)
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, E.DELIVERY_REFUSED)
	assert_true(session.is_holding(), "the item stays in her hands")
	assert_eq(session.held_items()[0].id, &"espresso")
	assert_eq(session.guest_at(0).bubbles[0].state, CafeSession.BubbleState.OPEN)
	assert_eq(session.popularity(), start)


func test_a_held_drink_is_put_back_by_dropping_it() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	var stock_before: Dictionary[StringName, int] = session.stock()
	assert_eq(_first(session.hold_item(CafeSession.ItemKind.DRINK, &"espresso"), E.PICKED_UP).item_kind,
			CafeSession.ItemKind.DRINK)
	var events: Array[CafeSession.Event] = session.put_back()
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, E.PUT_BACK)
	assert_eq(events[0].item_kind, CafeSession.ItemKind.DRINK)
	assert_eq(events[0].recipe_id, &"espresso")
	assert_false(session.is_holding(), "the drink is gone")
	assert_eq(session.stock(), stock_before, "a drink never goes into the pastry stock")
	assert_eq(session.stock_of(&"espresso"), 0)
	assert_null(events[0].to_shop_entry(), "dropping a drink moves no Obols, popularity or stock")


func test_put_back_and_delivery_with_empty_hands() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	assert_true(session.deliver(0).is_empty(), "empty hands: nothing happens")
	assert_true(session.pick_up(&"tart").is_empty(), "no tart on the counter")
	session.pick_up(&"bun")
	assert_eq(session.put_back()[0].kind, E.PUT_BACK)
	assert_eq(session.stock_of(&"bun"), 3)
	assert_true(session.put_back().is_empty())


func test_eating_then_leaving_frees_the_seat() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	session.pick_up(&"bun")
	session.deliver(0)
	assert_eq(session.guest_at(0).state, CafeSession.GuestState.EATING)
	assert_true(session.advance(_settings.eating_seconds * 0.5).filter(
			func(e: CafeSession.Event) -> bool: return e.kind == E.GUEST_LEFT).is_empty(), "still eating")
	assert_false(session.is_seat_free(0))
	var events: Array[CafeSession.Event] = session.advance(_settings.eating_seconds)
	assert_not_null(_first(events, E.GUEST_LEFT))
	assert_true(session.is_seat_free(0), "the chair is free")


func test_best_seat_prefers_a_matching_bubble_then_the_nearer_guest() -> void:
	_settings.pastry_patience_seconds = 1000.0
	var session: CafeSession = _session({&"bun": 10}, 0, 2)
	_run(session, 1.0)
	assert_eq(session.best_seat_for([0, 1] as Array[int]), -1, "empty hands")
	session.pick_up(&"bun")
	assert_eq(session.best_seat_for([1, 0] as Array[int]), 1, "both match: the nearer")
	session.put_back()
	session.hold_item(CafeSession.ItemKind.DRINK, &"espresso")
	assert_eq(session.best_seat_for([0, 1] as Array[int]), 0, "nothing matches: the nearer seated guest")


func test_close_has_no_penalty_and_returns_the_held_item() -> void:
	var session: CafeSession = _session({&"bun": 3}, 20, 6)
	session.advance(0.0)
	var popularity: int = session.popularity()
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.close()
	assert_eq(_first(events, E.PUT_BACK).recipe_id, &"bun")
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_eq(ended.end_reason, CafeSession.EndReason.CLOSED)
	assert_eq(session.popularity(), popularity, "closing costs nothing")
	assert_eq(session.stock_of(&"bun"), 3, "the held bun is back on the counter")
	assert_true(session.advance(10.0).is_empty(), "over")
	assert_true(session.close().is_empty())


func test_close_sends_seated_guests_away_without_penalty() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	var popularity: int = session.popularity()
	var events: Array[CafeSession.Event] = session.close()
	assert_eq(_first(events, E.GUEST_LEFT).seat, 0)
	assert_eq(session.popularity(), popularity)
	assert_eq(session.summary().bubbles_failed, 0)


func test_without_chairs_no_guest_comes_and_the_session_ends_at_once() -> void:
	var session: CafeSession = _session({&"bun": 5}, 0, 0)
	var events: Array[CafeSession.Event] = session.advance(0.0)
	assert_null(_first(events, E.GUEST_ARRIVED))
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_not_null(ended)
	assert_eq(ended.end_reason, CafeSession.EndReason.NATURAL)
	assert_eq(ended.obols, 0, "no end-of-session bonus")


func test_events_make_shop_log_entries() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	session.pick_up(&"bun")
	var served: CafeSession.Event = _first(session.deliver(0), E.BUBBLE_SERVED)
	var entry: ShopCustomer = served.to_shop_entry()
	assert_eq(entry.kind, ShopCustomer.Kind.GUEST)
	assert_true(entry.success)
	assert_eq(entry.obols, served.obols)
	assert_eq(entry.taken_id, &"bun")
	assert_eq(entry.pastries_taken(), 1)
	assert_null(CafeSession.Event.new(E.PICKED_UP).to_shop_entry(), "moving nothing makes no entry")


## A one-chair session where guests walk to their chair: returns the session with its first guest walking there.
func _one_walking_bun_guest() -> CafeSession:
	var session: CafeSession = _session({&"bun": 3}, 0, 1)
	session.set_guests_walk_to_seats(true)
	var events: Array[CafeSession.Event] = session.advance(0.0)
	assert_not_null(_first(events, E.GUEST_SAT), "the guest gets the chair")
	assert_null(_first(events, E.GUEST_SETTLED), "but walks there first")
	return session


func test_without_walking_a_guest_settles_the_moment_it_gets_its_chair() -> void:
	var session: CafeSession = _session({&"bun": 3}, 0, 1)
	var events: Array[CafeSession.Event] = session.advance(0.0)
	var sat: CafeSession.Event = _first(events, E.GUEST_SAT)
	var settled: CafeSession.Event = _first(events, E.GUEST_SETTLED)
	assert_not_null(settled)
	assert_gt(events.find(settled), events.find(sat), "settled right after sitting")


func test_patience_starts_when_the_guest_sits_down() -> void:
	_settings.customers_per_session_base = 1
	_settings.guest_walk_max_seconds = _settings.pastry_patience_seconds * 4.0
	var session: CafeSession = _one_walking_bun_guest()
	var g: CafeSession.Guest = session.seated_guests()[0]
	assert_null(_first(session.advance(_settings.pastry_patience_seconds * 2.0), E.BUBBLE_EXPIRED),
			"no clock while walking")
	assert_eq(g.bubbles[0].patience_ratio(), 1.0)
	var settled: Array[CafeSession.Event] = session.sit_down(g.id)
	assert_not_null(_first(settled, E.GUEST_SETTLED))
	assert_true(session.sit_down(g.id).is_empty(), "sits down once")
	session.advance(_settings.pastry_patience_seconds * 0.5)
	assert_almost_eq(g.bubbles[0].patience_ratio(), 0.5, 0.01, "the clock runs once seated")


func test_a_walking_guest_sits_down_anyway_after_the_longest_walk() -> void:
	_settings.customers_per_session_base = 1
	var session: CafeSession = _one_walking_bun_guest()
	var events: Array[CafeSession.Event] = _run(session, _settings.guest_walk_max_seconds + 0.5)
	assert_not_null(_first(events, E.GUEST_SETTLED), "the safety net seats it")


func test_a_walking_guest_cannot_be_served_nor_ticketed() -> void:
	_settings.customers_per_session_base = 1
	var session: CafeSession = _one_walking_bun_guest()
	var g: CafeSession.Guest = session.seated_guests()[0]
	assert_false(session.pick_up(&"bun").is_empty())
	assert_eq(session.best_seat_for([g.seat]), -1, "nobody to serve at that chair yet")
	assert_true(session.deliver(g.seat).is_empty(), "the walking guest takes nothing")
	assert_true(session.is_holding())
	assert_true(session.open_drink_bubbles().is_empty())
	session.sit_down(g.id)
	assert_eq(session.best_seat_for([g.seat]), g.seat)
	assert_not_null(_first(session.deliver(g.seat), E.BUBBLE_SERVED))


func test_two_hands_fill_right_then_left_and_no_third_item() -> void:
	_tart.demand_weight = 0.0
	var session: CafeSession = _one_seated_bun_guest({&"bun": 3, &"tart": 1})
	assert_eq(_first(session.pick_up(&"bun"), E.PICKED_UP).hand, CafeSession.Hand.RIGHT)
	assert_eq(_first(session.hold_item(CafeSession.ItemKind.DRINK, &"latte"), E.PICKED_UP).hand,
			CafeSession.Hand.LEFT, "a pastry and a drink in any mix")
	assert_true(session.is_full())
	assert_true(session.pick_up(&"tart").is_empty(), "both hands full")
	assert_true(session.hold_item(CafeSession.ItemKind.DRINK, &"latte").is_empty())
	assert_eq(session.available(&"bun"), 3 - session.promised(&"bun"), "held pastries still count as available")
	session.put_back(&"bun")
	assert_eq(_first(session.pick_up(&"tart"), E.PICKED_UP).hand, CafeSession.Hand.RIGHT, "the freed right hand first")


func test_one_delivery_serves_both_hands_when_both_fit() -> void:
	_settings.guest_mix_pastry_only = 0
	_settings.guest_mix_drink_only = 0
	_settings.guest_mix_both = 1
	var drink := DrinkData.new()
	drink.id = &"espresso"
	drink.shots = 1
	drink.price = 5
	var session := CafeSession.new(_settings, _book, 0, _stock({&"bun": 3}), 1, 1, [drink] as Array[DrinkData])
	session.advance(0.0)
	assert_eq(session.guest_at(0).bubbles.size(), 2, "a pastry and a drink")
	session.hold_item(CafeSession.ItemKind.DRINK, &"espresso")
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.deliver(0)
	var served: Array[CafeSession.Event] = _of(events, E.BUBBLE_SERVED)
	assert_eq(served.size(), 2, "everything that fits, in one interaction")
	assert_eq(served[0].hand, CafeSession.Hand.RIGHT, "right hand first")
	assert_eq(served[1].hand, CafeSession.Hand.LEFT)
	assert_false(session.is_holding())
	assert_eq(session.summary().bubbles_served, 2)
	assert_eq(session.popularity(), 2 * _win_amount())


func test_only_the_fitting_item_is_handed_over() -> void:
	_tart.demand_weight = 0.0
	var session: CafeSession = _one_seated_bun_guest({&"bun": 3, &"tart": 2})
	session.pick_up(&"tart")
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.deliver(0)
	assert_eq(_of(events, E.BUBBLE_SERVED).size(), 1)
	assert_eq(_first(events, E.BUBBLE_SERVED).hand, CafeSession.Hand.LEFT, "the bun was in the left hand")
	assert_eq(session.held_items().size(), 1)
	assert_true(session.holds_pastry(&"tart"), "the tart stays held")


func test_put_back_by_recipe_and_pour_away_the_last_drink_taken() -> void:
	var session: CafeSession = _one_seated_bun_guest({&"bun": 3})
	session.hold_item(CafeSession.ItemKind.DRINK, &"espresso")
	session.hold_item(CafeSession.ItemKind.DRINK, &"latte")
	assert_true(session.put_back(&"bun").is_empty(), "she holds no bun")
	var poured: CafeSession.Event = _first(session.pour_away(), E.PUT_BACK)
	assert_eq(poured.recipe_id, &"latte", "the last taken drink goes first")
	assert_eq(poured.hand, CafeSession.Hand.LEFT)
	session.pick_up(&"bun")
	assert_eq(_first(session.pour_away(), E.PUT_BACK).recipe_id, &"espresso", "one drink per pour")
	assert_true(session.pour_away().is_empty(), "no drink left")
	var back: CafeSession.Event = _first(session.put_back(&"bun"), E.PUT_BACK)
	assert_eq(back.item_kind, CafeSession.ItemKind.PASTRY)
	assert_eq(session.stock_of(&"bun"), 3, "the bun is back on its tray")


func test_the_shift_clock_runs_only_inside_advance_and_closes_the_shop_at_zero() -> void:
	_settings.cafe_shift_seconds = 20.0
	_settings.pastry_patience_seconds = 1000.0
	_settings.customers_per_session_base = 1
	var session: CafeSession = _one_seated_bun_guest({&"bun": 3})
	assert_true(session.has_clock())
	assert_eq(session.time_left(), 20.0)
	session.advance(5.0)
	assert_almost_eq(session.time_left(), 15.0, 0.001)
	assert_almost_eq(session.time_left_ratio(), 0.75, 0.001)
	var popularity: int = session.popularity()
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.advance(100.0)
	assert_true(session.is_ended())
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_eq(ended.end_reason, CafeSession.EndReason.TIME_UP)
	assert_eq(session.time_left(), 0.0)
	assert_not_null(_first(events, E.PUT_BACK), "held items go back")
	assert_eq(session.stock_of(&"bun"), 3)
	assert_not_null(_first(events, E.GUEST_LEFT), "guests not served leave")
	assert_null(_first(events, E.BUBBLE_EXPIRED), "the other clocks stop at time up")
	assert_eq(session.popularity(), popularity, "leaving at time up costs nothing")
	assert_eq(session.summary().bubbles_failed, 0)
	assert_eq(session.summary().end_reason, CafeSession.EndReason.TIME_UP)


func test_a_bubble_expiring_before_time_up_still_fails() -> void:
	_settings.cafe_shift_seconds = 40.0
	var session: CafeSession = _one_seated_bun_guest({&"bun": 3})
	var events: Array[CafeSession.Event] = session.advance(_settings.cafe_shift_seconds)
	assert_not_null(_first(events, E.BUBBLE_EXPIRED), "patience (30 s) ran out before the clock")
	assert_eq(session.summary().bubbles_failed, 1)
