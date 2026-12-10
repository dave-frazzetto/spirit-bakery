extends GutTest
## CafeSession: the live cafe session's rules (PRD cafe-and-popularity FR-12..FR-21, FR-30; ADR
## cafe-session-is-a-fixed-time-window). In-memory recipes, book and settings; every expected number is derived from
## the fixture settings.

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
	_settings.popularity_tier_mid_from = 40
	_settings.popularity_tier_high_from = 80
	_settings.cost_tier_mid_from = 5
	_settings.cost_tier_high_from = 10
	_settings.order_win_popularity = 4
	_settings.order_fail_factor = 0.5
	_settings.table_service_money_bonus = 0.5
	_settings.pastry_patience_seconds = 30.0
	_settings.eating_seconds = 2.0
	# A long window by default: only the tests about the window shorten it.
	_settings.cafe_session_seconds = 1000.0
	_settings.arrival_interval_seconds_low = 10.0
	_settings.arrival_interval_seconds_high = 2.0
	_settings.happy_bonus_money_fraction = 0.25
	_settings.happy_bonus_popularity = 2
	_bun = _recipe(&"bun", 3, 5, 1.0)
	_tart = _recipe(&"tart", 6, 9, 1.0)
	_cake = _recipe(&"cake", 12, 16, 1.0)
	_book = RecipeBook.new()
	_book.recipes = [_bun, _tart, _cake] as Array[RecipeData]


func _recipe(id: StringName, walk_in: int, order: int, demand: float) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.display_name = String(id).capitalize()
	r.walk_in_price = walk_in
	r.order_price = order
	r.demand_weight = demand
	return r


func _stock(d: Dictionary) -> Dictionary[StringName, int]:
	var s: Dictionary[StringName, int] = {}
	s.assign(d)
	return s


func _session(stock: Dictionary, popularity: int = 0, seats: int = 6, seed_value: int = 1) -> CafeSession:
	return CafeSession.new(_settings, _book, popularity, _stock(stock), seats, seed_value)


## Only the first guest of a session comes (the next arrival is far beyond the tests' horizon).
func _one_guest_only() -> void:
	_settings.arrival_interval_seconds_low = 900.0
	_settings.arrival_interval_seconds_high = 900.0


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


## A session with one chair whose guest sits at once (asking for a bun, the only low tier recipe in stock).
func _one_seated_bun_guest(stock: Dictionary = {&"bun": 3}) -> CafeSession:
	var session: CafeSession = _session(stock, 0, 1)
	var sat: CafeSession.Event = _first(session.advance(0.0), E.GUEST_SAT)
	assert_not_null(sat, "the first guest sits at once")
	assert_eq(sat.recipe_id, &"bun")
	return session


func test_pace_follows_the_starting_popularity() -> void:
	assert_almost_eq(_session({&"bun": 1}, 0).arrival_interval(), _settings.arrival_interval_seconds_low, 0.001)
	assert_almost_eq(_session({&"bun": 1}, 100).arrival_interval(), _settings.arrival_interval_seconds_high, 0.001)
	var mid: CafeSession = _session({&"bun": 1}, 50)
	assert_almost_eq(mid.arrival_interval(), Popularity.arrival_interval_for(50, _settings), 0.001)


func test_guests_arrive_at_the_pace_only_inside_the_window() -> void:
	_settings.pastry_patience_seconds = 1000.0
	_settings.cafe_session_seconds = 25.0
	var session: CafeSession = _session({&"bun": 50}, 0, 20)
	assert_almost_eq(session.duration(), 25.0, 0.001)
	assert_almost_eq(session.time_left_ratio(), 1.0, 0.001)
	var interval: float = session.arrival_interval()
	var events: Array[CafeSession.Event] = _run(session, _settings.cafe_session_seconds - 0.5)
	var expected: int = ceili(_settings.cafe_session_seconds / interval)
	assert_eq(_of(events, E.GUEST_ARRIVED).size(), expected, "one at the start, then one per interval")
	assert_almost_eq(session.time_left(), 0.5, 0.001)
	assert_false(session.is_ended())
	var last: Array[CafeSession.Event] = _run(session, 5.0)
	assert_null(_first(last, E.GUEST_ARRIVED), "nobody arrives once the window is over")
	assert_true(session.is_ended())
	assert_eq(session.end_reason(), CafeSession.EndReason.TIME_UP)
	assert_eq(session.time_left(), 0.0)


func test_no_chairs_no_guests() -> void:
	var session: CafeSession = _session({&"bun": 5}, 0, 0)
	assert_null(_first(_run(session, 30.0), E.GUEST_ARRIVED))


func test_time_up_sends_everyone_away_without_penalty() -> void:
	_settings.pastry_patience_seconds = 1000.0
	_settings.cafe_session_seconds = _settings.arrival_interval_seconds_low * 2.5
	var session: CafeSession = _session({&"bun": 10}, 20, 1)
	_run(session, _settings.arrival_interval_seconds_low * 2.0)
	assert_eq(session.seated_guests().size(), 1)
	assert_eq(session.queue().size(), 2, "the others wait for the only chair")
	var popularity: int = session.popularity()
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = _run(session, _settings.cafe_session_seconds)
	assert_eq(_first(events, E.PUT_BACK).recipe_id, &"bun", "the held bun goes back")
	assert_eq(session.stock_of(&"bun"), 10)
	assert_eq(_of(events, E.GUEST_LEFT).size(), 3, "seated and queued guests leave")
	assert_null(_first(events, E.BUBBLE_EXPIRED), "open bubbles do not fail")
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_eq(ended.end_reason, CafeSession.EndReason.TIME_UP)
	assert_false(ended.happy, "nothing served, no bonus")
	assert_eq(session.popularity(), popularity)
	assert_eq(session.summary().bubbles_failed, 0)
	assert_true(session.seated_guests().is_empty())


func test_run_out_ends_the_window_at_once() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	session.hold_item(CafeSession.ItemKind.DRINK, &"espresso")
	var events: Array[CafeSession.Event] = session.run_out()
	assert_eq(_first(events, E.PUT_BACK).item_kind, CafeSession.ItemKind.DRINK, "the drink is poured away")
	assert_not_null(_first(events, E.GUEST_LEFT))
	assert_eq(_first(events, E.SESSION_ENDED).end_reason, CafeSession.EndReason.TIME_UP)
	assert_eq(session.time_left(), 0.0)
	assert_true(session.run_out().is_empty(), "once")


func test_seat_queue_is_first_in_first_out_with_no_clock() -> void:
	_settings.pastry_patience_seconds = 1000.0
	var session: CafeSession = _session({&"bun": 10}, 0, 1)
	var events: Array[CafeSession.Event] = _run(session, session.arrival_interval() * 2)
	assert_eq(_of(events, E.GUEST_SAT).size(), 1, "one chair")
	assert_eq(_of(events, E.GUEST_QUEUED).size(), 2)
	var queue: Array[CafeSession.Guest] = session.queue()
	assert_eq(queue.size(), 2)
	assert_eq(queue[0].id, 1)
	assert_eq(queue[1].id, 2)
	for g: CafeSession.Guest in queue:
		assert_true(g.bubbles.is_empty(), "no bubble while standing")
	session.pick_up(&"bun")
	var served: Array[CafeSession.Event] = session.deliver(0)
	assert_not_null(_first(served, E.GUEST_EATING))
	var after: Array[CafeSession.Event] = session.advance(_settings.eating_seconds)
	var left: CafeSession.Event = _first(after, E.GUEST_LEFT)
	assert_eq(left.guest_id, 0)
	assert_eq(left.seat, 0)
	var sat: CafeSession.Event = _first(after, E.GUEST_SAT)
	assert_eq(sat.guest_id, 1, "the front of the queue sits")
	assert_eq(sat.seat, 0)
	assert_eq(session.queue()[0].id, 2)


func test_guests_roll_within_the_tier_and_never_demand_zero() -> void:
	_tart.demand_weight = 0.0
	_settings.pastry_patience_seconds = 1000.0
	# Low tier popularity: the cake (high tier) is never asked for; the tart is never asked for at demand weight 0.
	for s: int in 10:
		var session: CafeSession = _session({&"bun": 20, &"tart": 20, &"cake": 20}, 0, 6, s)
		for e: CafeSession.Event in _of(_run(session, session.arrival_interval() * 5), E.GUEST_SAT):
			assert_eq(e.recipe_id, &"bun")
	var high: CafeSession = _session({&"tart": 20, &"cake": 20}, 100, 6, 3)
	for e: CafeSession.Event in _of(_run(high, high.arrival_interval() * 5), E.GUEST_SAT):
		assert_eq(e.recipe_id, &"cake", "high tier: the cake is possible, the tart still never")


func test_guests_roll_on_the_current_tier() -> void:
	# Serving the first guest lifts popularity to the mid tier just before the second guest sits.
	var start: int = _settings.popularity_tier_mid_from - _win_amount()
	var session: CafeSession = _session({&"bun": 1, &"tart": 1}, start, 6)
	var first: CafeSession.Event = _first(session.advance(0.0), E.GUEST_SAT)
	assert_eq(first.recipe_id, &"bun", "the tart is above the low tier")
	session.pick_up(&"bun")
	session.deliver(first.seat)
	var sat: CafeSession.Event = _first(_run(session, session.arrival_interval()), E.GUEST_SAT)
	assert_not_null(sat, "the tart is possible at the mid tier")
	assert_eq(sat.recipe_id, &"tart")


func test_promised_pastries_are_not_asked_for_twice_and_the_rest_are_turned_away() -> void:
	_settings.pastry_patience_seconds = 1000.0
	var session: CafeSession = _session({&"bun": 2}, 0, 6)
	var events: Array[CafeSession.Event] = _run(session, session.arrival_interval() * 2)
	assert_eq(_of(events, E.GUEST_SAT).size(), 2)
	assert_eq(session.promised(&"bun"), 2)
	assert_eq(session.available(&"bun"), 0)
	var away: CafeSession.Event = _first(events, E.GUEST_TURNED_AWAY)
	assert_not_null(away, "the third guest has nothing to ask for")
	assert_eq(session.summary().guests_turned_away, 1)
	assert_eq(session.summary().bubbles_failed, 0, "turning away is not a failure")
	assert_eq(session.popularity(), 0)


func test_nothing_possible_ends_the_session_sold_out() -> void:
	var empty: CafeSession = _session({}, 0)
	var events: Array[CafeSession.Event] = empty.advance(0.0)
	assert_true(empty.is_ended())
	assert_eq(empty.end_reason(), CafeSession.EndReason.SOLD_OUT)
	assert_null(_first(events, E.GUEST_ARRIVED), "no guest comes")
	assert_false(_first(events, E.SESSION_ENDED).happy, "nothing served, no bonus")
	# One bun: the first guest sits, the next is turned away; once the first leaves nobody else could be served.
	var session: CafeSession = _session({&"bun": 1}, 0, 6)
	_run(session, session.arrival_interval())
	assert_false(session.is_ended(), "a guest is still seated")
	session.pick_up(&"bun")
	session.deliver(session.seated_guests()[0].seat)
	var end: Array[CafeSession.Event] = session.advance(_settings.eating_seconds)
	assert_not_null(_first(end, E.GUEST_LEFT))
	assert_not_null(_first(end, E.SESSION_ENDED))
	assert_true(session.is_ended())
	assert_eq(session.end_reason(), CafeSession.EndReason.SOLD_OUT)
	assert_gt(session.time_left(), 0.0, "ended before the window ran out")


func test_patience_expiry_fails_the_bubble() -> void:
	_one_guest_only()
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
	assert_true(session.pick_up(&"bun").is_empty(), "one item at a time")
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


func test_wrong_pastry_fails_only_its_bubble_unpaid() -> void:
	_bun.demand_weight = 0.0
	_tart.walk_in_price = 4  # low tier, so a guest at popularity 0 asks for it
	var session: CafeSession = _session({&"bun": 1, &"tart": 1}, 20, 1)
	var sat: CafeSession.Event = _first(session.advance(0.0), E.GUEST_SAT)
	assert_eq(sat.recipe_id, &"tart")
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.deliver(0)
	var failed: CafeSession.Event = _first(events, E.BUBBLE_FAILED)
	assert_eq(failed.recipe_id, &"tart", "the tart bubble fails")
	assert_eq(failed.stock_id, &"bun", "the bun is handed over")
	assert_eq(failed.stock_taken, 1)
	assert_eq(failed.obols, 0, "unpaid")
	assert_eq(failed.popularity_delta, -_fail_amount())
	assert_false(session.is_holding())
	assert_eq(session.promised(&"tart"), 0)
	assert_eq(session.stock_of(&"tart"), 1)
	assert_not_null(_first(events, E.GUEST_LEFT), "nothing served: the guest leaves")


func test_an_item_of_another_kind_is_refused() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	var start: int = session.popularity()
	session.hold_item(CafeSession.ItemKind.DRINK, &"espresso")
	var events: Array[CafeSession.Event] = session.deliver(0)
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, E.DELIVERY_REFUSED)
	assert_true(session.is_holding(), "the item stays in her hands")
	assert_eq(session.held_item().id, &"espresso")
	assert_eq(session.guest_at(0).bubbles[0].state, CafeSession.BubbleState.OPEN)
	assert_eq(session.popularity(), start)


func test_a_held_drink_is_put_back_by_dropping_it() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	var stock_before: Dictionary[StringName, int] = session.stock()
	assert_eq(_first(session.hold_item(CafeSession.ItemKind.DRINK, &"espresso"), E.PICKED_UP).item_kind,
			CafeSession.ItemKind.DRINK)
	assert_true(session.hold_item(CafeSession.ItemKind.DRINK, &"espresso").is_empty(), "hands already full")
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
	assert_true(session.is_seat_free(0) or session.guest_at(0).id != 0, "the chair is free for the next guest")


func test_best_seat_prefers_a_matching_bubble_then_the_nearer_guest() -> void:
	_settings.pastry_patience_seconds = 1000.0
	var session: CafeSession = _session({&"bun": 10}, 0, 2)
	_run(session, session.arrival_interval())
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
	assert_false(ended.happy, "no bonus when closing")
	assert_eq(session.popularity(), popularity)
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


func test_happy_bonus_when_the_time_runs_out_with_nothing_failed() -> void:
	_one_guest_only()
	_settings.cafe_session_seconds = _settings.eating_seconds * 4.0
	var session: CafeSession = _session({&"bun": 3}, 0, 6)
	session.advance(0.0)
	session.pick_up(&"bun")
	session.deliver(session.seated_guests()[0].seat)
	var events: Array[CafeSession.Event] = _run(session, _settings.cafe_session_seconds)
	assert_true(session.is_ended())
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_eq(ended.end_reason, CafeSession.EndReason.TIME_UP)
	assert_true(ended.happy)
	var earned: int = floori(_bun.walk_in_price * (1.0 + _settings.table_service_money_bonus))
	var summary: CafeSession.Summary = session.summary()
	assert_eq(summary.obols, earned)
	assert_eq(ended.obols, floori(earned * _settings.happy_bonus_money_fraction))
	assert_eq(summary.bonus_obols, ended.obols)
	assert_eq(summary.total_obols(), earned + ended.obols)
	assert_eq(ended.popularity_delta, _settings.happy_bonus_popularity)
	assert_eq(summary.popularity_change, _win_amount() + _settings.happy_bonus_popularity)
	assert_eq(session.popularity(), summary.popularity_change)


func test_no_happy_bonus_after_a_failure_or_a_close() -> void:
	_one_guest_only()
	_settings.cafe_session_seconds = _settings.pastry_patience_seconds * 2.0
	var expired: CafeSession = _session({&"bun": 3}, 20, 6)
	var events: Array[CafeSession.Event] = _run(expired, _settings.cafe_session_seconds)
	assert_not_null(_first(events, E.BUBBLE_EXPIRED))
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_eq(ended.end_reason, CafeSession.EndReason.TIME_UP)
	assert_false(ended.happy)
	assert_eq(expired.summary().bonus_obols, 0)
	var closed: CafeSession = _one_seated_bun_guest()
	closed.pick_up(&"bun")
	closed.deliver(0)
	assert_false(_first(closed.close(), E.SESSION_ENDED).happy, "closing early pays no bonus")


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
	_one_guest_only()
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
	_one_guest_only()
	var session: CafeSession = _one_walking_bun_guest()
	var events: Array[CafeSession.Event] = _run(session, _settings.guest_walk_max_seconds + 0.5)
	assert_not_null(_first(events, E.GUEST_SETTLED), "the safety net seats it")


func test_a_walking_guest_cannot_be_served_nor_ticketed() -> void:
	_one_guest_only()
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


func test_a_long_last_frame_fails_nothing_after_the_window() -> void:
	_one_guest_only()
	_settings.cafe_session_seconds = _settings.pastry_patience_seconds - 1.0
	var session: CafeSession = _one_seated_bun_guest()
	session.advance(_settings.cafe_session_seconds - 0.5)
	# The bubble has 1.5 s left, the window 0.5 s: one long frame must end the window before the clock.
	var events: Array[CafeSession.Event] = session.advance(2.0)
	assert_null(_first(events, E.BUBBLE_EXPIRED), "the hard stop comes first")
	assert_eq(_first(events, E.SESSION_ENDED).end_reason, CafeSession.EndReason.TIME_UP)
	assert_eq(session.summary().bubbles_failed, 0)
