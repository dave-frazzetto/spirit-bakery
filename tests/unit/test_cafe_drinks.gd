extends GutTest
## CafeSession drink bubbles (PRD cafe-and-popularity stage 5: FR-16, FR-17, FR-19, FR-20, FR-29, FR-30). In-memory
## recipes, drinks and settings; every expected number is derived from the fixtures.

const E := CafeSession.EventKind
const DRINK := CafeSession.ItemKind.DRINK
const PASTRY := CafeSession.ItemKind.PASTRY

var _bun: RecipeData
var _book: RecipeBook
var _settings: BakerySettings
var _espresso: DrinkData
var _espresso_twin: DrinkData
var _double: DrinkData
var _cappuccino: DrinkData
var _dear: DrinkData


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
	_settings.drink_patience_seconds = 20.0
	_settings.eating_seconds = 2.0
	# A long window: guests keep coming for every test below (one ends it early on purpose).
	_settings.cafe_session_seconds = 1000.0
	_settings.arrival_interval_seconds_low = 10.0
	_settings.arrival_interval_seconds_high = 2.0
	_settings.happy_bonus_money_fraction = 0.25
	_settings.happy_bonus_popularity = 2
	_mix(0, 1, 0)
	_bun = RecipeData.new()
	_bun.id = &"bun"
	_bun.walk_in_price = 3
	_bun.order_price = 5
	_bun.demand_weight = 1.0
	_book = RecipeBook.new()
	_book.recipes = [_bun] as Array[RecipeData]
	_espresso = _drink(&"espresso", 1, false, 3)
	_espresso_twin = _drink(&"house_espresso", 1, false, 2)
	_double = _drink(&"double", 2, false, 4)
	_cappuccino = _drink(&"cappuccino", 1, true, 4)
	_dear = _drink(&"dear", 2, true, 12)


func _drink(id: StringName, shots: int, milk: bool, price: int) -> DrinkData:
	var d := DrinkData.new()
	d.id = id
	d.display_name = String(id).capitalize()
	d.shots = shots
	d.needs_milk = milk
	d.price = price
	return d


func _mix(pastry_only: int, drink_only: int, both: int) -> void:
	_settings.guest_mix_pastry_only = pastry_only
	_settings.guest_mix_drink_only = drink_only
	_settings.guest_mix_both = both


func _session(stock: Dictionary, drinks: Array, popularity: int = 0, seats: int = 1,
		seed_value: int = 1) -> CafeSession:
	var typed_stock: Dictionary[StringName, int] = {}
	typed_stock.assign(stock)
	var typed_drinks: Array[DrinkData] = []
	typed_drinks.assign(drinks)
	return CafeSession.new(_settings, _book, popularity, typed_stock, seats, seed_value, typed_drinks)


func _of(events: Array[CafeSession.Event], kind: CafeSession.EventKind) -> Array[CafeSession.Event]:
	var out: Array[CafeSession.Event] = []
	for e: CafeSession.Event in events:
		if e.kind == kind:
			out.append(e)
	return out


func _first(events: Array[CafeSession.Event], kind: CafeSession.EventKind) -> CafeSession.Event:
	var found: Array[CafeSession.Event] = _of(events, kind)
	return found[0] if not found.is_empty() else null


## Every bubble of every guest seated within [param arrivals] arrival intervals.
func _rolled_bubbles(session: CafeSession, arrivals: int) -> Array[CafeSession.Bubble]:
	var out: Array[CafeSession.Bubble] = []
	var seen: Dictionary[int, bool] = {}
	var events: Array[CafeSession.Event] = session.advance(0.0)
	for i: int in arrivals:
		events.append_array(session.advance(session.arrival_interval()))
	for e: CafeSession.Event in _of(events, E.GUEST_SAT):
		if not seen.has(e.guest_id):
			seen[e.guest_id] = true
			out.append_array(session.guest(e.guest_id).bubbles)
	return out


## One chair, its guest seated at once; returns the session.
func _seated(stock: Dictionary, drinks: Array, popularity: int = 0) -> CafeSession:
	var session: CafeSession = _session(stock, drinks, popularity)
	assert_not_null(_first(session.advance(0.0), E.GUEST_SAT), "the first guest sits at once")
	return session


func test_drink_rolls_follow_the_unlocked_drinks_and_the_tier() -> void:
	_settings.drink_patience_seconds = 1000.0
	# Low tier: the dear drink (high cost tier) is never asked for.
	for s: int in 6:
		var low: CafeSession = _session({}, [_espresso, _dear], 0, 6, s)
		for bubble: CafeSession.Bubble in _rolled_bubbles(low, 6):
			assert_eq(bubble.kind, DRINK, "no pastry in stock: drink only")
			assert_eq(bubble.id, &"espresso")
	var high_ids: Dictionary[StringName, bool] = {}
	for s: int in 6:
		var high: CafeSession = _session({}, [_espresso, _dear], _settings.popularity_tier_high_from, 6, s)
		for bubble: CafeSession.Bubble in _rolled_bubbles(high, 6):
			high_ids[bubble.id] = true
	assert_true(high_ids.has(&"dear"), "high tier: the dear drink is possible")
	# No drink unlocked: drink only weights fall back to the pastry, the only possible option.
	var none: CafeSession = _session({&"bun": 20}, [], 0, 6)
	var bubbles: Array[CafeSession.Bubble] = _rolled_bubbles(none, 4)
	assert_false(bubbles.is_empty())
	for bubble: CafeSession.Bubble in bubbles:
		assert_eq(bubble.kind, PASTRY)
	# Neither a pastry nor an eligible drink: nobody could be served, the session ends sold out.
	var nothing: CafeSession = _session({}, [_dear], 0)
	var events: Array[CafeSession.Event] = nothing.advance(0.0)
	assert_null(_first(events, E.GUEST_SAT))
	assert_true(nothing.is_ended())
	assert_eq(nothing.end_reason(), CafeSession.EndReason.SOLD_OUT)


func test_the_unlocked_menu_gates_drinks_by_owned_upgrade() -> void:
	_espresso.requires_upgrade = &"machine"
	_cappuccino.requires_upgrade = &"steamer"
	var menu := DrinkMenu.new()
	menu.drinks = [_espresso, _cappuccino] as Array[DrinkData]
	var owned: Array[StringName] = [&"machine"]
	var session: CafeSession = _session({}, menu.unlocked(owned), _settings.popularity_max, 6)
	for bubble: CafeSession.Bubble in _rolled_bubbles(session, 4):
		assert_eq(bubble.id, &"espresso", "the cappuccino needs the steamer")


func test_both_rolls_a_pastry_and_a_drink_with_their_own_clocks() -> void:
	_mix(0, 0, 1)
	var session: CafeSession = _seated({&"bun": 5}, [_espresso])
	var g: CafeSession.Guest = session.guest_at(0)
	assert_eq(g.bubbles.size(), 2)
	assert_eq(g.bubbles[0].kind, PASTRY, "pastry first")
	assert_eq(g.bubbles[1].kind, DRINK)
	assert_eq(g.bubbles[0].patience_total, _settings.pastry_patience_seconds)
	assert_eq(g.bubbles[1].patience_total, _settings.drink_patience_seconds)
	assert_eq(session.promised(&"bun"), 1, "only the pastry is promised")
	# The drink clock is shorter in the fixture: it expires alone.
	var events: Array[CafeSession.Event] = session.advance(_settings.drink_patience_seconds + 0.01)
	var expired: CafeSession.Event = _first(events, E.BUBBLE_EXPIRED)
	assert_not_null(expired)
	assert_eq(expired.item_kind, DRINK)
	assert_eq(g.bubbles[0].state, CafeSession.BubbleState.OPEN, "the pastry bubble still waits")
	assert_eq(g.state, CafeSession.GuestState.SEATED)


func test_a_correct_drink_pays_its_price_without_the_table_bonus() -> void:
	var session: CafeSession = _seated({}, [_espresso])
	var start: int = session.popularity()
	session.hold_item(DRINK, &"espresso")
	var events: Array[CafeSession.Event] = session.deliver(0)
	var served: CafeSession.Event = _first(events, E.BUBBLE_SERVED)
	assert_not_null(served)
	assert_eq(served.item_kind, DRINK)
	assert_eq(served.obols, _espresso.price, "no table bonus on drinks")
	assert_eq(served.popularity_delta, Popularity.win_amount(_settings))
	assert_eq(served.stock_taken, 0, "a drink takes nothing from the pastry stock")
	assert_eq(session.popularity(), start + Popularity.win_amount(_settings))
	assert_not_null(_first(events, E.GUEST_EATING), "every bubble resolved: the guest eats")
	assert_eq(session.summary().drinks_served, 1)
	assert_eq(session.summary().bubbles_served, 1)
	var entry: ShopCustomer = served.to_shop_entry()
	assert_eq(entry.kind, ShopCustomer.Kind.GUEST)
	assert_true(entry.drink)
	assert_true(entry.success)
	assert_eq(entry.recipe_id, &"espresso")
	assert_eq(entry.pastries_taken(), 0)


func test_a_drink_with_the_same_shots_and_milk_is_right() -> void:
	var session: CafeSession = _seated({}, [_espresso, _espresso_twin])
	var wanted: StringName = session.guest_at(0).bubbles[0].id
	var other: StringName = &"house_espresso" if wanted == &"espresso" else &"espresso"
	assert_true(session.drink_matches(wanted, other))
	session.hold_item(DRINK, other)
	var served: CafeSession.Event = _first(session.deliver(0), E.BUBBLE_SERVED)
	assert_not_null(served, "same shots and milk: right drink")
	assert_eq(served.obols, session.drink_price(wanted), "the bubble's drink price")


func test_wrong_shots_or_milk_fail_only_the_drink_bubble() -> void:
	_mix(0, 0, 1)
	# Every drink is on offer, so the wrong one is a known drink: only its shots or milk set it apart.
	var menu: Array[DrinkData] = [_espresso, _double, _cappuccino]
	for wrong_index: int in menu.size() - 1:
		var session: CafeSession = _seated({&"bun": 5}, menu, _settings.popularity_tier_mid_from - 1)
		var g: CafeSession.Guest = session.guest_at(0)
		var drink_bubble: CafeSession.Bubble = g.bubbles[1]
		assert_eq(drink_bubble.kind, DRINK)
		var others: Array[DrinkData] = menu.filter(func(d: DrinkData) -> bool: return d.id != drink_bubble.id)
		assert_eq(others.size(), menu.size() - 1, "the bubble asks for a drink of the menu")
		var wrong: DrinkData = others[wrong_index]
		assert_false(session.drink_matches(drink_bubble.id, wrong.id), "%s is not a %s" % [wrong.id, drink_bubble.id])
		var start: int = session.popularity()
		session.hold_item(DRINK, wrong.id)
		var events: Array[CafeSession.Event] = session.deliver(0)
		var failed: CafeSession.Event = _first(events, E.BUBBLE_FAILED)
		assert_not_null(failed, "%s is not a %s" % [wrong.id, drink_bubble.id])
		assert_eq(failed.item_kind, DRINK)
		assert_eq(failed.obols, 0)
		assert_eq(failed.popularity_delta, -Popularity.fail_amount(_settings))
		assert_eq(session.popularity(), start - Popularity.fail_amount(_settings))
		assert_eq(drink_bubble.state, CafeSession.BubbleState.FAILED)
		assert_eq(g.bubbles[0].state, CafeSession.BubbleState.OPEN, "the pastry bubble is untouched")
		assert_eq(g.state, CafeSession.GuestState.SEATED, "the guest still waits for its pastry")
		assert_false(session.is_holding(), "the wrong drink is handed over")


func test_a_pastry_is_refused_by_a_drink_only_guest() -> void:
	var session: CafeSession = _seated({&"bun": 5}, [_espresso])
	assert_eq(session.guest_at(0).bubbles.size(), 1)
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = session.deliver(0)
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, E.DELIVERY_REFUSED)
	assert_true(session.is_holding())


func test_the_guest_leaves_once_every_bubble_is_resolved() -> void:
	_mix(0, 0, 1)
	var session: CafeSession = _seated({&"bun": 5}, [_espresso])
	var g: CafeSession.Guest = session.guest_at(0)
	var drink_id: StringName = g.bubbles[1].id
	session.hold_item(DRINK, drink_id)
	var events: Array[CafeSession.Event] = session.deliver(0)
	assert_not_null(_first(events, E.BUBBLE_SERVED))
	assert_null(_first(events, E.GUEST_EATING), "the pastry bubble is still open")
	assert_eq(g.state, CafeSession.GuestState.SEATED)
	session.pick_up(&"bun")
	events = session.deliver(0)
	var served: CafeSession.Event = _first(events, E.BUBBLE_SERVED)
	assert_eq(served.obols, session.table_price(&"bun"), "the pastry keeps its table bonus")
	assert_not_null(_first(events, E.GUEST_EATING))
	events = session.advance(_settings.eating_seconds + 0.01)
	assert_not_null(_first(events, E.GUEST_LEFT))
	assert_true(session.is_seat_free(0))


func test_open_drink_bubbles_are_listed_oldest_first() -> void:
	_settings.drink_patience_seconds = 1000.0
	var session: CafeSession = _session({}, [_espresso], 0, 3)
	session.advance(0.0)
	session.advance(session.arrival_interval())
	session.advance(session.arrival_interval())
	var open: Array[CafeSession.Bubble] = session.open_drink_bubbles()
	assert_eq(open.size(), 3)
	for i: int in open.size() - 1:
		assert_lt(open[i].serial, open[i + 1].serial)
	session.hold_item(DRINK, &"espresso")
	var first_seat: int = session.guest(open[0].guest_id).seat
	session.deliver(first_seat)
	assert_eq(session.open_drink_bubbles().size(), 2)
	assert_eq(session.open_drink_bubbles()[0], open[1], "the next oldest is first now")


func test_best_seat_prefers_the_matching_drink_bubble() -> void:
	_settings.drink_patience_seconds = 1000.0
	var session: CafeSession = _session({}, [_espresso, _double], _settings.popularity_tier_mid_from, 6, 2)
	for i: int in 8:
		session.advance(session.arrival_interval())
	var seats: Array[int] = []
	for g: CafeSession.Guest in session.seated_guests():
		seats.append(g.seat)
	var wanted: StringName = session.guest_at(seats[seats.size() - 1]).bubbles[0].id
	session.hold_item(DRINK, wanted)
	var best: int = session.best_seat_for(seats)
	assert_eq(session.guest_at(best).bubbles[0].id, wanted, "the first chair whose drink bubble matches")


func test_happy_bonus_counts_drinks() -> void:
	# The window closes before a second guest is due: one guest only.
	_settings.cafe_session_seconds = _settings.arrival_interval_seconds_low
	var session: CafeSession = _seated({}, [_espresso])
	session.hold_item(DRINK, &"espresso")
	session.deliver(0)
	var events: Array[CafeSession.Event] = session.advance(session.time_left() + _settings.eating_seconds + 0.01)
	assert_eq(session.guests_arrived(), 1)
	var ended: CafeSession.Event = _first(events, E.SESSION_ENDED)
	assert_not_null(ended, "the window ran out: the session ends")
	assert_eq(ended.end_reason, CafeSession.EndReason.TIME_UP)
	assert_true(ended.happy)
	assert_eq(session.summary().bonus_obols,
			floori(_espresso.price * _settings.happy_bonus_money_fraction + 0.000001))
