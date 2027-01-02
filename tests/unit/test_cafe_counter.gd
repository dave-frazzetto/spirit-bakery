extends GutTest
## CafeSession's counter (ADR guests-without-a-chair-buy-at-the-counter-from-the-familiar): who sits and who stands, what
## the familiar may sell and what next, the hurry once the tables are empty, the end. In-memory recipes and settings;
## every expected number is derived from the fixture settings.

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
	_settings.table_service_money_bonus = 0.5
	_settings.pastry_patience_seconds = 1000.0
	_settings.drink_patience_seconds = 1000.0
	_settings.eating_seconds = 2.0
	_settings.customers_per_session_base = 4
	_settings.customers_per_session_max = 4
	_settings.arrival_interval_seconds_low = 5.0
	_settings.arrival_interval_seconds_high = 5.0
	_settings.counter_serving_seconds = 6.0
	_settings.counter_quick_seconds = 1.0
	_settings.cafe_shift_seconds = 0.0
	_bun = _recipe(&"bun", 3)
	_tart = _recipe(&"tart", 6)
	_cake = _recipe(&"cake", 12)
	_book = RecipeBook.new()
	_book.recipes = [_cake, _tart, _bun] as Array[RecipeData]


func _recipe(id: StringName, walk_in: int) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.walk_in_price = walk_in
	r.demand_weight = 1.0
	return r


## A session with [param seats] chairs whose table guests already sit (their orders rolled) at time 0.
func _open(stock: Dictionary, seats: int = 1, jinxed: Dictionary = {}, drinks: Array[DrinkData] = []) -> CafeSession:
	var plain: Dictionary[StringName, int] = {}
	plain.assign(stock)
	var cursed: Dictionary[StringName, int] = {}
	cursed.assign(jinxed)
	var session := CafeSession.new(_settings, _book, 50, plain, seats, 1, drinks, cursed)
	session.advance(0.0)
	return session


func _run(session: CafeSession, seconds: float, step: float = 0.25) -> Array[CafeSession.Event]:
	var all: Array[CafeSession.Event] = []
	for i: int in ceili(seconds / step):
		all.append_array(session.advance(step))
	return all


func _of(events: Array[CafeSession.Event], kind: CafeSession.EventKind) -> Array[CafeSession.Event]:
	var out: Array[CafeSession.Event] = []
	for e: CafeSession.Event in events:
		if e.kind == kind:
			out.append(e)
	return out


func _espresso() -> DrinkData:
	var drink := DrinkData.new()
	drink.id = &"espresso"
	drink.shots = 1
	drink.price = 5
	return drink


## Serves the only table guest what it asked for and lets it eat and leave; returns the events.
func _empty_the_table(session: CafeSession) -> Array[CafeSession.Event]:
	var order: CafeSession.Bubble = session.guest_at(0).bubbles[0]
	session.pick_up(order.id, session.stock_of(order.id) == 0)
	var events: Array[CafeSession.Event] = session.deliver(0)
	events.append_array(session.advance(_settings.eating_seconds))
	return events


func test_guests_beyond_the_chairs_go_to_the_counter() -> void:
	for seats: int in [1, 3, 4, 9]:
		var session: CafeSession = _open({&"bun": 20}, seats)
		assert_eq(session.table_guests_total(), mini(seats, session.guests_total()))
		assert_eq(session.table_guests_total() + session.counter_guests_total(), session.guests_total())
		assert_eq(session.seated_guests().size(), session.table_guests_total())


func test_the_counter_sells_one_pastry_each_at_the_normal_price_without_popularity() -> void:
	var session: CafeSession = _open({&"bun": 20})
	var popularity: int = session.popularity()
	assert_eq(session.counter_line().size(), 1, "the first counter guest comes at opening")
	var before: Array[CafeSession.Event] = _run(session, _settings.counter_serving_seconds - 0.5)
	assert_true(_of(before, E.COUNTER_SOLD).is_empty(), "serving takes its time")
	var sold: Array[CafeSession.Event] = _of(_run(session, 60.0), E.COUNTER_SOLD)
	assert_eq(sold.size(), session.counter_guests_total(), "one pastry per guest")
	for e: CafeSession.Event in sold:
		assert_eq(e.obols, _bun.walk_in_price, "no table bonus")
		assert_eq(e.popularity_delta, 0)
		var entry: ShopCustomer = e.to_shop_entry()
		assert_eq(entry.kind, ShopCustomer.Kind.COUNTER)
		assert_eq(entry.pastries_taken(), 1)
		assert_eq(entry.obols, e.obols)
		assert_eq(ShopCustomer.from_dict(JSON.parse_string(JSON.stringify(entry.to_dict()))).to_dict(), entry.to_dict(),
				"a counter sale survives the save file")
	assert_eq(session.popularity(), popularity)
	assert_eq(session.stock_of(&"bun"), 20 - sold.size())
	assert_eq(session.summary().counter_sold, sold.size())
	assert_eq(session.summary().counter_obols, sold.size() * _bun.walk_in_price)
	assert_eq(session.summary().obols, 0, "the tables' money is counted apart")
	assert_eq(session.summary().total_obols(), session.summary().counter_obols)
	assert_false(session.is_ended(), "the table guest is still waiting")


func test_a_pastry_asked_for_at_a_table_is_never_sold_at_the_counter() -> void:
	var session: CafeSession = _open({&"bun": 2})
	assert_eq(session.promised(&"bun"), 1)
	assert_eq(session.counter_sellable(&"bun"), 1)
	session.pick_up(&"bun")
	assert_eq(session.counter_sellable(&"bun"), 1, "the one she carries is the promised one")
	session.put_back()
	var events: Array[CafeSession.Event] = _run(session, 60.0)
	assert_eq(_of(events, E.COUNTER_SOLD).size(), 1)
	assert_eq(session.counter_guests_total(), 1, "two buns, two guests")
	assert_true(_of(events, E.COUNTER_UNSOLD).is_empty(), "nobody comes for nothing")
	assert_eq(session.stock_of(&"bun"), 1, "the table's bun is still there")
	assert_eq(session.summary().bubbles_failed, 0, "no failure")
	assert_eq(session.popularity(), session.start_popularity(), "no penalty")


func test_a_plain_pastry_stays_for_the_table_even_with_a_jinxed_one_beside_it() -> void:
	var session: CafeSession = _open({&"bun": 1}, 1, {&"bun": 1})
	session.pick_up(&"bun", true)
	assert_eq(session.counter_sellable(&"bun"), 0, "a jinxed bun in her hand does not cover the order")


func test_jinxed_pastries_bring_guests_to_the_chairs_only() -> void:
	assert_eq(_open({}, 1, {&"bun": 9}).guests_total(), 1)
	assert_eq(_open({}, 3, {&"bun": 9}).guests_total(), 3)
	assert_eq(_open({}, 3, {&"bun": 2}).guests_total(), 2)
	var mixed: CafeSession = _open({&"bun": 2}, 1, {&"bun": 9})
	assert_eq(mixed.guests_total(), 2, "the table reserved one of the two plain ones")
	assert_eq(mixed.counter_guests_total(), 1)
	_settings.guest_mix_pastry_only = 0
	_settings.guest_mix_both = 0
	var drinks: Array[DrinkData] = [_espresso()]
	assert_eq(_open({&"bun": 2}, 1, {&"bun": 9}, drinks).counter_guests_total(), 2, "the table left both plain ones")


func test_with_plain_and_jinxed_mixed_every_counter_guest_finds_a_pastry() -> void:
	_settings.customers_per_session_base = 12
	_settings.customers_per_session_max = 12
	for stock: Array in [[3, 6], [6, 6], [4, 4], [1, 9]]:
		for seed_value: int in 40:
			var plain: Dictionary[StringName, int] = {&"bun": stock[0]}
			var cursed: Dictionary[StringName, int] = {&"tart": stock[1], &"bun": 1}
			var session := CafeSession.new(_settings, _book, 50, plain, 6, seed_value, [] as Array[DrinkData], cursed)
			session.advance(0.0)
			var total: int = session.guests_total()
			for g: CafeSession.Guest in session.seated_guests():
				var order: StringName = g.bubbles[0].id
				session.pick_up(order, session.stock_of(order) == 0)
				session.deliver(g.seat)
			_run(session, 120.0)
			var label: String = "%s, seed %d" % [stock, seed_value]
			assert_true(session.is_ended(), label)
			assert_eq(session.summary().counter_unsold, 0, label)
			assert_eq(session.summary().counter_sold, session.counter_guests_total(), label)
			assert_eq(session.guests_arrived(), total, "the number shown at opening came: " + label)


func test_jinxed_pastries_are_never_sold_at_the_counter() -> void:
	# The table asked for the only kind there is, so its plain bun is reserved.
	var session: CafeSession = _open({&"bun": 1}, 1, {&"bun": 9})
	assert_eq(session.counter_guests_total(), 0, "nothing for the counter, nobody comes to it")
	var events: Array[CafeSession.Event] = _run(session, 60.0)
	assert_true(_of(events, E.COUNTER_QUEUED).is_empty())
	assert_true(_of(events, E.COUNTER_SOLD).is_empty())
	assert_eq(session.jinxed_of(&"bun"), 9)


func test_the_kind_with_the_most_left_goes_first_and_the_cheaper_one_between_equals() -> void:
	# The table asks for a drink only, so nothing is promised.
	_settings.guest_mix_pastry_only = 0
	_settings.guest_mix_both = 0
	var drinks: Array[DrinkData] = [_espresso()]
	assert_eq(_open({&"bun": 2, &"tart": 5, &"cake": 1}, 1, {}, drinks).counter_choice(), &"tart")
	assert_eq(_open({&"bun": 2, &"tart": 2, &"cake": 2}, 1, {}, drinks).counter_choice(), &"bun")
	_tart.demand_weight = 0.0
	assert_eq(_open({&"tart": 5}, 1, {}, drinks).counter_choice(), &"", "demand weight 0: never sold")


func test_once_the_tables_are_empty_the_counter_hurries_and_the_shift_ends() -> void:
	_settings.customers_per_session_base = 13
	_settings.customers_per_session_max = 13
	var session: CafeSession = _open({&"bun": 30})
	_empty_the_table(session)
	assert_true(session.is_last_call())
	assert_false(session.is_ended(), "the counter's guests still come")
	assert_true(session.pick_up(&"bun").is_empty(), "nobody left to carry anything to")
	var quick: float = _settings.counter_quick_seconds * (session.counter_guests_total() + 1)
	_run(session, quick + 0.5)
	assert_true(session.is_ended())
	assert_eq(session.end_reason(), CafeSession.EndReason.NATURAL)
	assert_eq(session.summary().counter_sold, session.counter_guests_total(), "everyone was served")


func test_what_she_holds_goes_back_for_the_counter_when_the_tables_empty() -> void:
	var session: CafeSession = _open({&"bun": 2})
	session.pick_up(&"bun")
	session.pick_up(&"bun")
	session.deliver(0)
	assert_true(session.holds_pastry(&"bun"))
	var events: Array[CafeSession.Event] = _run(session, 30.0)
	assert_eq(_of(events, E.PUT_BACK).size(), 1)
	assert_eq(_of(events, E.COUNTER_SOLD).size(), 1, "the familiar sells it")
	assert_true(session.is_ended())


func test_nothing_left_and_empty_tables_end_the_shift_at_once() -> void:
	var session: CafeSession = _open({&"bun": 1}, 1, {&"bun": 1})
	var events: Array[CafeSession.Event] = _empty_the_table(session)
	assert_true(session.is_ended())
	assert_true(_of(events, E.COUNTER_UNSOLD).is_empty(), "nobody came for nothing")


func test_a_guest_leaves_without_buying_while_she_carries_the_last_pastries() -> void:
	var session: CafeSession = _open({&"bun": 2})
	session.pick_up(&"bun")
	session.pick_up(&"bun")
	var events: Array[CafeSession.Event] = _run(session, 60.0)
	assert_eq(_of(events, E.COUNTER_UNSOLD).size(), 1)
	assert_eq(session.popularity(), session.start_popularity(), "no penalty")


func test_closing_early_sends_the_line_away_and_keeps_the_sales() -> void:
	var session: CafeSession = _open({&"bun": 20})
	_run(session, _settings.counter_serving_seconds + _settings.arrival_interval_seconds_low)
	var sold: int = session.summary().counter_sold
	assert_gt(sold, 0)
	var in_line: int = session.counter_line().size()
	var events: Array[CafeSession.Event] = session.close()
	assert_eq(_of(events, E.GUEST_LEFT).size(), in_line + 1, "the line and the table")
	assert_true(session.counter_line().is_empty())
	assert_eq(session.summary().counter_sold, sold)
	assert_eq(session.stock_of(&"bun"), 20 - sold)


func test_one_long_step_serves_as_many_as_many_short_ones() -> void:
	var fine: CafeSession = _open({&"bun": 20})
	var coarse: CafeSession = _open({&"bun": 20})
	_run(fine, 13.0)
	coarse.advance(13.0)
	assert_eq(coarse.summary().counter_sold, fine.summary().counter_sold)
	assert_eq(coarse.counter_line().size(), fine.counter_line().size())


## The designer's own numbers: at any popularity the counter has served everyone well inside the shift, whoever stays
## seated.
func test_with_the_real_settings_every_counter_guest_is_served_within_the_shift() -> void:
	var settings: BakerySettings = (load(DayCycle.BAKERY_SETTINGS_PATH) as BakerySettings).duplicate()
	if settings.cafe_shift_seconds <= 0.0:
		pass_test("no shift clock")
		return
	# The table guests never lose patience: the tables stay full to the end.
	settings.pastry_patience_seconds = settings.cafe_shift_seconds * 2.0
	for popularity: int in range(settings.popularity_min, settings.popularity_max + 1, 5):
		var stock: Dictionary[StringName, int] = {&"bun": 100}
		var session := CafeSession.new(settings, _book, popularity, stock, 6, 3)
		var guard: int = 0
		while not session.is_ended() and guard < 5000:
			guard += 1
			session.advance(0.25)
		assert_eq(session.summary().counter_sold, session.counter_guests_total(), "popularity %d" % popularity)
