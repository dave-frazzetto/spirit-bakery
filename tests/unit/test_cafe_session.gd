extends GutTest
## CafeSession: the live shop session's rules (PRD cafe-and-popularity FR-12..FR-21, FR-30). In-memory recipes, book
## and settings; every expected number is derived from the fixture settings.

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
	_settings.customers_per_session_base = 4
	_settings.customers_per_session_max = 12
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


func _session(stock: Dictionary, orders: Array = [], popularity: int = 0, cafe: bool = true, seats: int = 6,
		seed_value: int = 1) -> CafeSession:
	var typed: Array[CustomerOrder] = []
	typed.assign(orders)
	return CafeSession.new(_settings, _book, popularity, _stock(stock), typed, cafe, seats, seed_value)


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
	var session: CafeSession = _session(stock, [], 0, true, 1)
	var sat: CafeSession.Event = _first(session.advance(0.0), E.GUEST_SAT)
	assert_not_null(sat, "the first guest sits at once")
	assert_eq(sat.recipe_id, &"bun")
	return session


func test_guest_count_and_pace_follow_the_starting_popularity() -> void:
	var low: CafeSession = _session({&"bun": 1}, [], 0)
	assert_eq(low.guests_total(), _settings.customers_per_session_base)
	assert_almost_eq(low.arrival_interval(), _settings.arrival_interval_seconds_low, 0.001)
	var high: CafeSession = _session({&"bun": 1}, [], 100)
	assert_eq(high.guests_total(), _settings.customers_per_session_max)
	assert_almost_eq(high.arrival_interval(), _settings.arrival_interval_seconds_high, 0.001)
	var mid: CafeSession = _session({&"bun": 1}, [], 50)
	assert_eq(mid.guests_total(), Popularity.guests_for(50, _settings))
	assert_eq(_session({&"bun": 1}, [], 50, false).guests_total(), 0, "no cafe, no guests")
	assert_eq(_session({&"bun": 1}, [], 50, true, 0).guests_total(), 0, "no chairs, no guests")


func test_order_spirits_come_first_with_their_pastries_reserved() -> void:
	var orders: Array = [CustomerOrder.new(_bun, 2, "A"), CustomerOrder.new(_tart, 5, "B")]
	var session: CafeSession = _session({&"bun": 3, &"tart": 1}, orders, 10)
	assert_eq(session.stock(), _stock({&"bun": 1, &"tart": 1}), "the filled order's buns are reserved")
	var start: int = session.popularity()
	var first: Array[CafeSession.Event] = session.advance(0.0)
	assert_eq(first[0].kind, E.ORDER_SPIRIT_ARRIVED)
	var collected: CafeSession.Event = _first(first, E.ORDER_COLLECTED)
	assert_eq(collected.order_index, 0)
	assert_eq(collected.obols, orders[0].reward)
	assert_eq(collected.stock_id, &"bun")
	assert_eq(collected.stock_taken, 2)
	assert_eq(collected.popularity_delta, _win_amount())
	assert_null(_first(first, E.GUEST_ARRIVED), "guests wait for the order spirits")
	var second: Array[CafeSession.Event] = session.advance(session.arrival_interval())
	var failed: CafeSession.Event = _first(second, E.ORDER_FAILED)
	assert_eq(failed.order_index, 1)
	assert_eq(failed.quantity_missing, 4)
	assert_eq(failed.popularity_delta, -_fail_amount())
	assert_eq(session.popularity(), start + _win_amount() - _fail_amount())
	assert_eq(session.phase(), CafeSession.Phase.GUESTS)
	var third: Array[CafeSession.Event] = session.advance(session.arrival_interval())
	assert_not_null(_first(third, E.GUEST_ARRIVED), "then the guests")


func test_collected_orders_are_skipped() -> void:
	var orders: Array = [null, CustomerOrder.new(_bun, 1, "B")]
	var session: CafeSession = _session({&"bun": 1}, orders, 0, false)
	assert_eq(session.order_spirits_total(), 1)
	var events: Array[CafeSession.Event] = session.advance(0.0)
	assert_eq(_first(events, E.ORDER_COLLECTED).order_index, 1)


func test_seat_queue_is_first_in_first_out_with_no_clock() -> void:
	_settings.pastry_patience_seconds = 1000.0
	var session: CafeSession = _session({&"bun": 10}, [], 0, true, 1)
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
		var session: CafeSession = _session({&"bun": 20, &"tart": 20, &"cake": 20}, [], 0, true, 6, s)
		for e: CafeSession.Event in _of(_run(session, session.arrival_interval() * 5), E.GUEST_SAT):
			assert_eq(e.recipe_id, &"bun")
	var high: CafeSession = _session({&"tart": 20, &"cake": 20}, [], 100, true, 6, 3)
	for e: CafeSession.Event in _of(_run(high, high.arrival_interval() * 5), E.GUEST_SAT):
		assert_eq(e.recipe_id, &"cake", "high tier: the cake is possible, the tart still never")


func test_guests_roll_on_the_current_tier() -> void:
	# The order spirit's win lifts popularity to the mid tier just before the first guest sits.
	var start: int = _settings.popularity_tier_mid_from - _win_amount()
	var session: CafeSession = _session({&"bun": 1, &"tart": 1}, [CustomerOrder.new(_bun, 1, "A")], start)
	var events: Array[CafeSession.Event] = _run(session, session.arrival_interval())
	var sat: CafeSession.Event = _first(events, E.GUEST_SAT)
	assert_not_null(sat, "the tart is possible at the mid tier")
	assert_eq(sat.recipe_id, &"tart")


func test_promised_pastries_are_not_asked_for_twice_and_the_rest_are_turned_away() -> void:
	_settings.pastry_patience_seconds = 1000.0
	var session: CafeSession = _session({&"bun": 2}, [], 0, true, 6)
	var events: Array[CafeSession.Event] = _run(session, session.arrival_interval() * 2)
	assert_eq(_of(events, E.GUEST_SAT).size(), 2)
	assert_eq(session.promised(&"bun"), 2)
	assert_eq(session.available(&"bun"), 0)
	var away: CafeSession.Event = _first(events, E.GUEST_TURNED_AWAY)
	assert_not_null(away, "the third guest has nothing to ask for")
	assert_eq(session.summary().guests_turned_away, 1)
	assert_eq(session.summary().bubbles_failed, 0, "turning away is not a failure")
	assert_eq(session.popularity(), 0)


func test_nothing_possible_ends_the_session_on_its_own() -> void:
	var empty: CafeSession = _session({}, [], 0)
	var events: Array[CafeSession.Event] = empty.advance(0.0)
	assert_true(empty.is_ended())
	assert_eq(empty.end_reason(), CafeSession.EndReason.NATURAL)
	assert_null(_first(events, E.GUEST_ARRIVED), "no guest comes")
	assert_false(_first(events, E.SESSION_ENDED).happy, "nothing served, no bonus")
	# One bun: the first guest sits, the next is turned away; once the first leaves nobody else could be served.
	var session: CafeSession = _session({&"bun": 1}, [], 0, true, 6)
	_run(session, session.arrival_interval())
	assert_false(session.is_ended(), "a guest is still seated")
	session.pick_up(&"bun")
	session.deliver(session.seated_guests()[0].seat)
	var end: Array[CafeSession.Event] = session.advance(_settings.eating_seconds)
	assert_not_null(_first(end, E.GUEST_LEFT))
	assert_not_null(_first(end, E.SESSION_ENDED))
	assert_true(session.is_ended())
	assert_lt(session.guests_arrived(), session.guests_total(), "ended before every guest came")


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
	var session: CafeSession = _session({&"bun": 3}, [], 20, true, 1)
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
	var session: CafeSession = _session({&"bun": 1, &"tart": 1}, [], 20, true, 1)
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
	var session: CafeSession = _session({&"bun": 10}, [], 0, true, 2)
	_run(session, session.arrival_interval())
	assert_eq(session.best_seat_for([0, 1] as Array[int]), -1, "empty hands")
	session.pick_up(&"bun")
	assert_eq(session.best_seat_for([1, 0] as Array[int]), 1, "both match: the nearer")
	session.put_back()
	session.hold_item(CafeSession.ItemKind.DRINK, &"espresso")
	assert_eq(session.best_seat_for([0, 1] as Array[int]), 0, "nothing matches: the nearer seated guest")


func test_close_has_no_penalty_and_returns_the_held_item() -> void:
	var orders: Array = [CustomerOrder.new(_bun, 1, "A"), CustomerOrder.new(_cake, 9, "B")]
	var session: CafeSession = _session({&"bun": 3}, orders, 20, true, 6)
	session.advance(0.0)
	var popularity: int = session.popularity()
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.close()
	assert_eq(_first(events, E.PUT_BACK).recipe_id, &"bun")
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_eq(ended.end_reason, CafeSession.EndReason.CLOSED)
	assert_false(ended.happy, "no bonus when closing")
	assert_eq(session.popularity(), popularity, "the unarrived failing order costs nothing")
	assert_eq(session.summary().orders_failed, 0)
	assert_eq(session.stock_of(&"bun"), 2, "the held bun is back on the counter")
	assert_true(session.advance(10.0).is_empty(), "over")
	assert_true(session.close().is_empty())


func test_close_sends_seated_guests_away_without_penalty() -> void:
	var session: CafeSession = _one_seated_bun_guest()
	var popularity: int = session.popularity()
	var events: Array[CafeSession.Event] = session.close()
	assert_eq(_first(events, E.GUEST_LEFT).seat, 0)
	assert_eq(session.popularity(), popularity)
	assert_eq(session.summary().bubbles_failed, 0)


func test_happy_bonus_on_a_natural_end_with_nothing_failed() -> void:
	var orders: Array = [CustomerOrder.new(_bun, 2, "A")]
	var session: CafeSession = _session({&"bun": 3}, orders, 0, true, 6)
	session.advance(0.0)
	_run(session, session.arrival_interval())
	session.pick_up(&"bun")
	session.deliver(session.seated_guests()[0].seat)
	var events: Array[CafeSession.Event] = _run(session, _settings.eating_seconds)
	assert_true(session.is_ended())
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_true(ended.happy)
	var earned: int = orders[0].reward + floori(_bun.walk_in_price * (1.0 + _settings.table_service_money_bonus))
	var summary: CafeSession.Summary = session.summary()
	assert_eq(summary.obols, earned)
	assert_eq(ended.obols, floori(earned * _settings.happy_bonus_money_fraction))
	assert_eq(summary.bonus_obols, ended.obols)
	assert_eq(summary.total_obols(), earned + ended.obols)
	assert_eq(ended.popularity_delta, _settings.happy_bonus_popularity)
	assert_eq(summary.popularity_change, 2 * _win_amount() + _settings.happy_bonus_popularity)
	assert_eq(session.popularity(), summary.popularity_change)


func test_no_happy_bonus_after_a_failure() -> void:
	var orders: Array = [CustomerOrder.new(_bun, 1, "A"), CustomerOrder.new(_cake, 9, "B")]
	var session: CafeSession = _session({&"bun": 1}, orders, 20, false)
	var events: Array[CafeSession.Event] = _run(session, session.arrival_interval() * 2)
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_not_null(ended, "no cafe: the session ends after the order spirits")
	assert_eq(ended.end_reason, CafeSession.EndReason.NATURAL)
	assert_false(ended.happy)
	assert_eq(session.summary().bonus_obols, 0)


func test_without_the_cafe_only_order_spirits_come() -> void:
	var session: CafeSession = _session({&"bun": 5}, [CustomerOrder.new(_bun, 1, "A")], 0, false)
	var events: Array[CafeSession.Event] = _run(session, session.arrival_interval() * 3)
	assert_eq(_of(events, E.ORDER_COLLECTED).size(), 1)
	assert_null(_first(events, E.GUEST_ARRIVED))
	assert_true(_first(events, E.SESSION_ENDED).happy, "the only visitor was served")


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
	var session: CafeSession = _session({&"bun": 3}, [], 0, true, 1)
	session.set_guests_walk_to_seats(true)
	var events: Array[CafeSession.Event] = session.advance(0.0)
	assert_not_null(_first(events, E.GUEST_SAT), "the guest gets the chair")
	assert_null(_first(events, E.GUEST_SETTLED), "but walks there first")
	return session


func test_without_walking_a_guest_settles_the_moment_it_gets_its_chair() -> void:
	var session: CafeSession = _session({&"bun": 3}, [], 0, true, 1)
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
