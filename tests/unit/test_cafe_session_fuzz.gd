extends GutTest
## CafeSession fuzz: random sessions (in-memory recipes, book, settings, stock; nothing from data/) driven by
## random interleavings of advance (0, small, huge deltas), pick_up, hold_item, put_back, deliver (valid and invalid
## chairs), best_seat_for and close, over many seeds. Checks the invariants after every command: chairs and guests
## agree, stock never negative and conserved, promises match open bubbles, Obols and popularity match the events,
## and every session ends.

const E := CafeSession.EventKind
const SEEDS: int = 300
const STEPS: int = 400

var _rng := RandomNumberGenerator.new()
var _problems: Array[String] = []
## Event kind -> how often it happened over every session (the fuzz must reach the serving paths).
var _seen: Dictionary[int, int] = {}


func _recipe(id: StringName, walk_in: int, demand: float) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.display_name = String(id).capitalize()
	r.walk_in_price = walk_in
	r.demand_weight = demand
	return r


func _random_settings() -> BakerySettings:
	var s := BakerySettings.new()
	s.popularity_min = 0
	s.popularity_max = [0, 10, 100][_rng.randi_range(0, 2)]
	s.serve_win_popularity = _rng.randi_range(-2, 8)
	s.serve_fail_factor = _rng.randf_range(0.0, 2.0)
	s.table_service_money_bonus = _rng.randf_range(-0.5, 1.0)
	s.pastry_patience_seconds = [0.0, 0.5, 5.0, 30.0][_rng.randi_range(0, 3)]
	s.eating_seconds = [0.0, 0.1, 2.0, 10.0][_rng.randi_range(0, 3)]
	s.customers_per_session_base = _rng.randi_range(0, 6)
	s.customers_per_session_max = _rng.randi_range(0, 14)
	s.arrival_interval_seconds_low = [0.0, 0.5, 3.0, 10.0][_rng.randi_range(0, 3)]
	s.arrival_interval_seconds_high = [0.0, 0.5, 2.0][_rng.randi_range(0, 2)]
	s.counter_serving_seconds = [0.0, 1.0, 6.0][_rng.randi_range(0, 2)]
	s.counter_quick_seconds = [0.0, 1.0][_rng.randi_range(0, 1)]
	s.cafe_shift_seconds = [0.0, 5.0, 60.0, 120.0][_rng.randi_range(0, 3)]
	s.jinx_hate_chance = [0.0, 0.5, 1.0][_rng.randi_range(0, 2)]
	s.guest_mix_pastry_only = _rng.randi_range(-1, 5)
	s.guest_mix_drink_only = _rng.randi_range(-1, 5)
	s.guest_mix_both = _rng.randi_range(-1, 5)
	return s


func _random_book() -> RecipeBook:
	var book := RecipeBook.new()
	var recipes: Array[RecipeData] = []
	var n: int = _rng.randi_range(0, 5)
	for i: int in n:
		recipes.append(_recipe(StringName("r%d" % i), _rng.randi_range(0, 14),
				[0.0, 0.5, 1.0, 3.0][_rng.randi_range(0, 3)]))
	if _rng.randf() < 0.1:
		recipes.append(null)
	if _rng.randf() < 0.1:
		recipes.append(_recipe(&"", 3, 1.0))
	book.recipes = recipes
	return book


func _ids(book: RecipeBook) -> Array[StringName]:
	var ids: Array[StringName] = [&"ghost"]
	for r: RecipeData in book.recipes:
		if r != null:
			ids.append(r.id)
	return ids


func _problem(seed_value: int, step: int, text: String) -> void:
	if _problems.size() < 30:
		_problems.append("seed %d step %d: %s" % [seed_value, step, text])


class Tally:
	extends RefCounted
	var obols: int = 0
	var popularity: int = 0
	var ended: int = 0
	var taken: Dictionary[StringName, int] = {}
	var guests_seen: Dictionary[int, bool] = {}
	var seated: Dictionary[int, bool] = {}
	var counter: Dictionary[int, bool] = {}


func _absorb(t: Tally, events: Array[CafeSession.Event], session: CafeSession, seed_value: int, step: int) -> void:
	for e: CafeSession.Event in events:
		if e == null:
			_problem(seed_value, step, "null event")
			continue
		_seen[e.kind] = _seen.get(e.kind, 0) + 1
		if e.kind == E.SESSION_ENDED:
			t.ended += 1
			if e.obols != 0 or e.popularity_delta != 0:
				_problem(seed_value, step, "the session's end paid something (there is no bonus)")
		else:
			t.obols += e.obols
		t.popularity += e.popularity_delta
		if e.kind == E.GUEST_SAT:
			t.seated[e.guest_id] = true
		if e.kind == E.COUNTER_QUEUED:
			t.counter[e.guest_id] = true
		if e.kind == E.COUNTER_SOLD:
			if e.jinxed or e.stock_taken != 1 or e.popularity_delta != 0 or e.obols != session.counter_price(e.recipe_id):
				_problem(seed_value, step, "a counter sale is one plain pastry at the normal price, no popularity")
			if not t.counter.has(e.guest_id):
				_problem(seed_value, step, "guest %d bought at the counter without standing there" % e.guest_id)
		if e.kind in [E.BUBBLE_SERVED, E.BUBBLE_FAILED, E.COUNTER_SOLD]:
			t.taken[e.stock_id] = t.taken.get(e.stock_id, 0) + e.stock_taken
		if e.kind == E.GUEST_ARRIVED:
			t.guests_seen[e.guest_id] = true
		elif e.guest_id >= 0 and not t.guests_seen.has(e.guest_id):
			_problem(seed_value, step, "event %s for unknown guest %d" % [E.keys()[e.kind], e.guest_id])
		if e.obols < 0:
			_problem(seed_value, step, "negative obols in %s" % E.keys()[e.kind])
		# The scene builds a shop log entry for every event that moves something.
		e.to_shop_entry()


func _check(session: CafeSession, t: Tally, start_stock: Dictionary[StringName, int], seed_value: int,
		step: int) -> void:
	# Chairs and guests agree, nobody on two chairs.
	var on_chairs: Dictionary[int, int] = {}
	var open_promises: Dictionary[StringName, int] = {}
	for g: CafeSession.Guest in session.seated_guests():
		if g == null:
			_problem(seed_value, step, "null seated guest")
			continue
		if on_chairs.has(g.id):
			_problem(seed_value, step, "guest %d on two chairs" % g.id)
		on_chairs[g.id] = g.seat
		if session.guest_at(g.seat) != g:
			_problem(seed_value, step, "guest %d seat %d mismatch" % [g.id, g.seat])
		if g.seat < 0 or g.seat >= session.seat_count():
			_problem(seed_value, step, "guest %d on chair %d out of range" % [g.id, g.seat])
		if g.state != CafeSession.GuestState.SEATED and g.state != CafeSession.GuestState.EATING:
			_problem(seed_value, step, "guest %d on a chair in state %d" % [g.id, g.state])
		if g.state == CafeSession.GuestState.SEATED:
			for b: CafeSession.Bubble in g.open_bubbles(CafeSession.ItemKind.PASTRY):
				open_promises[b.id] = open_promises.get(b.id, 0) + 1
	if t.seated.size() > maxi(session.seat_count(), 0):
		_problem(seed_value, step, "%d guests sat on %d chairs: a chair was taken twice" % [t.seated.size(), session.seat_count()])
	for g: CafeSession.Guest in session.counter_line():
		if t.seated.has(g.id):
			_problem(seed_value, step, "guest %d both at the counter and seated" % g.id)
		if g.state != CafeSession.GuestState.QUEUED:
			_problem(seed_value, step, "guest %d in line with state %d" % [g.id, g.state])
	# Promises match the open pastry bubbles.
	for id: StringName in open_promises:
		if session.promised(id) != open_promises[id]:
			_problem(seed_value, step, "promised %s %d != open bubbles %d" % [id, session.promised(id), open_promises[id]])
	# Every promised pastry can still be served from a tray or a hand: the counter never sold it.
	for id: StringName in open_promises:
		var there: int = session.stock_of(id) + session.jinxed_of(id)
		for item: CafeSession.Item in session.held_items():
			if item.kind == CafeSession.ItemKind.PASTRY and item.id == id:
				there += 1
		if there < open_promises[id]:
			_problem(seed_value, step, "%d %s promised but only %d left" % [open_promises[id], id, there])
	# Stock never negative and conserved: start (normal + jinxed) = both trays + held pastries + handed to guests.
	var stock: Dictionary[StringName, int] = session.stock()
	var jinxed: Dictionary[StringName, int] = session.jinxed_stock()
	for source: Dictionary[StringName, int] in [stock, jinxed]:
		for id: StringName in source:
			if source[id] <= 0:
				_problem(seed_value, step, "stock %s is %d" % [id, source[id]])
	if session.held_items().size() > CafeSession.HANDS:
		_problem(seed_value, step, "more items than hands")
	var ids: Dictionary[StringName, bool] = {}
	for source: Dictionary[StringName, int] in [start_stock, stock, jinxed]:
		for id: StringName in source:
			ids[id] = true
	for id: StringName in ids:
		var held: int = 0
		for item: CafeSession.Item in session.held_items():
			if item.kind == CafeSession.ItemKind.PASTRY and item.id == id:
				held += 1
		var now: int = stock.get(id, 0) + jinxed.get(id, 0) + held + t.taken.get(id, 0)
		if now != start_stock.get(id, 0):
			_problem(seed_value, step, "stock of %s not conserved: %d != %d" % [id, now, start_stock.get(id, 0)])
	# Obols and popularity match the events.
	var summary: CafeSession.Summary = session.summary()
	if summary.total_obols() != t.obols:
		_problem(seed_value, step, "summary obols %d != events %d" % [summary.total_obols(), t.obols])
	if session.popularity() - session.start_popularity() != t.popularity:
		_problem(seed_value, step, "popularity moved %d, events say %d"
				% [session.popularity() - session.start_popularity(), t.popularity])
	if summary.popularity_change != t.popularity:
		_problem(seed_value, step, "summary popularity %d != events %d" % [summary.popularity_change, t.popularity])
	if t.ended > 1:
		_problem(seed_value, step, "SESSION_ENDED %d times" % t.ended)
	if session.is_ended() != (t.ended == 1):
		_problem(seed_value, step, "is_ended %s but %d SESSION_ENDED events" % [session.is_ended(), t.ended])
	if session.is_ended() and session.is_holding():
		_problem(seed_value, step, "ended with an item in hand")
	if session.is_ended() and (not session.seated_guests().is_empty() or not session.counter_line().is_empty()):
		_problem(seed_value, step, "ended with guests still in")


func _random_delta() -> float:
	match _rng.randi_range(0, 5):
		0:
			return 0.0
		1:
			return _rng.randf_range(0.0, 0.05)
		2:
			return _rng.randf_range(0.0, 1.0)
		3:
			return _rng.randf_range(1.0, 20.0)
		4:
			return 1.0e6
	return -_rng.randf_range(0.0, 5.0)


func _play_one(seed_value: int) -> void:
	_rng.seed = seed_value
	var settings: BakerySettings = _random_settings()
	var book: RecipeBook = _random_book()
	var ids: Array[StringName] = _ids(book)
	var stock: Dictionary[StringName, int] = {}
	for id: StringName in ids:
		if _rng.randf() < 0.8:
			stock[id] = _rng.randi_range(-1, 6)
	var seats: int = _rng.randi_range(-1, 8)
	var jinxed: Dictionary[StringName, int] = {}
	for id: StringName in ids:
		if _rng.randf() < 0.3:
			jinxed[id] = _rng.randi_range(-1, 3)
	var session := CafeSession.new(settings, book, _rng.randi_range(-20, 120), stock,
			seats, seed_value, [] as Array[DrinkData], jinxed)
	if _rng.randf() < 0.5:
		session.set_guests_walk_to_seats(true)
	if _rng.randf() < 0.7:
		session.guest_names = ["A", "B", "C"] as Array[String]
	if _rng.randf() < 0.7:
		session.guest_colors = [Color.RED, Color.BLUE] as Array[Color]
	if session.guests_total() > book.count_sellable(stock) + mini(book.count_sellable(jinxed), maxi(seats, 0)):
		_problem(seed_value, 0, "more guests than pastries to sell them")
	if session.counter_guests_total() > 0 and session.table_guests_total() < seats:
		_problem(seed_value, 0, "a guest at the counter while a chair is free")
	# Normal and jinxed together: the conservation check adds both trays.
	var start_stock: Dictionary[StringName, int] = session.stock()
	var start_jinxed: Dictionary[StringName, int] = session.jinxed_stock()
	for id: StringName in start_jinxed:
		start_stock[id] = start_stock.get(id, 0) + start_jinxed[id]
	var t := Tally.new()
	for step: int in STEPS:
		var events: Array[CafeSession.Event] = []
		var held_before: Array[CafeSession.Item] = session.held_items()
		match _rng.randi_range(0, 9):
			0, 1, 2:
				events = session.advance(_random_delta())
			3:
				events = session.pick_up(ids[_rng.randi_range(0, ids.size() - 1)], _rng.randf() < 0.3)
			4:
				events = session.hold_item(CafeSession.ItemKind.DRINK if _rng.randf() < 0.7
						else CafeSession.ItemKind.PASTRY, [&"latte", &"", ids[0]][_rng.randi_range(0, 2)])
			5:
				match _rng.randi_range(0, 2):
					0:
						events = session.put_back()
					1:
						events = session.put_back(ids[_rng.randi_range(0, ids.size() - 1)], _rng.randf() < 0.3)
					_:
						events = session.pour_away()
			6, 7:
				# Usually serve what a seated guest wants; sometimes any chair.
				var seat: int = _rng.randi_range(-2, maxi(session.seat_count(), 0) + 2)
				var seated: Array[CafeSession.Guest] = session.seated_guests()
				if _rng.randf() < 0.6 and not seated.is_empty():
					var g: CafeSession.Guest = seated[_rng.randi_range(0, seated.size() - 1)]
					seat = g.seat
					var open: Array[CafeSession.Bubble] = g.open_bubbles(CafeSession.ItemKind.PASTRY)
					if session.has_free_hand() and not open.is_empty():
						events.append_array(session.pick_up(open[0].id, session.stock_of(open[0].id) == 0))
				events.append_array(session.deliver(seat))
			8:
				var chosen: Array[int] = []
				for i: int in _rng.randi_range(0, 4):
					chosen.append(_rng.randi_range(-1, session.seat_count() + 1))
				var best: int = session.best_seat_for(chosen)
				if best != -1 and not chosen.has(best):
					_problem(seed_value, step, "best_seat_for returned %d not among %s" % [best, chosen])
				if best != -1 and session.guest_at(best) == null:
					_problem(seed_value, step, "best_seat_for returned the free chair %d" % best)
			9:
				if _rng.randf() < 0.03:
					events = session.close()
				else:
					# A guest reaches its chair (or a stale / unknown id: nothing happens).
					var seated: Array[CafeSession.Guest] = session.seated_guests()
					var id: int = seated[_rng.randi_range(0, seated.size() - 1)].id if not seated.is_empty() \
							else _rng.randi_range(-1, 20)
					events = session.sit_down(id)
		if events.any(func(e: CafeSession.Event) -> bool: return e.kind == E.COUNTER_UNSOLD) \
				and not held_before.any(func(i: CafeSession.Item) -> bool:
					return i.kind == CafeSession.ItemKind.PASTRY and not i.jinxed):
			_problem(seed_value, step, "a counter guest found nothing though she carried no plain pastry")
		_absorb(t, events, session, seed_value, step)
		_check(session, t, start_stock, seed_value, step)
		if session.is_ended() and _rng.randf() < 0.05:
			break
	# Always ends: a long enough run (patience and eating bounded) or close.
	var guard: int = 0
	while not session.is_ended() and guard < 200:
		_absorb(t, session.advance(1000.0), session, seed_value, STEPS)
		guard += 1
	if not session.is_ended():
		_problem(seed_value, STEPS, "did not end on its own after long advances (phase %d)" % session.phase())
		_absorb(t, session.close(), session, seed_value, STEPS)
	_check(session, t, start_stock, seed_value, STEPS + 1)
	if not session.is_ended():
		_problem(seed_value, STEPS, "did not end even after close")
	# Commands after the end do nothing.
	var after: Array[CafeSession.Event] = []
	after.append_array(session.advance(5.0))
	after.append_array(session.pick_up(ids[0]))
	after.append_array(session.deliver(0))
	after.append_array(session.close())
	after.append_array(session.hold_item(CafeSession.ItemKind.DRINK, &"latte"))
	if not after.is_empty():
		_problem(seed_value, STEPS, "%d events after the end" % after.size())


func test_random_sessions_keep_their_invariants() -> void:
	_problems.clear()
	_seen.clear()
	for seed_value: int in SEEDS:
		_play_one(seed_value + 1)
	for kind: CafeSession.EventKind in [E.GUEST_SAT, E.BUBBLE_SERVED, E.BUBBLE_FAILED, E.BUBBLE_EXPIRED,
			E.DELIVERY_REFUSED, E.GUEST_EATING, E.GUEST_LEFT, E.PUT_BACK,
			E.COUNTER_QUEUED, E.COUNTER_SOLD]:
		assert_gt(_seen.get(kind, 0), 0, "the fuzz reached %s" % E.keys()[kind])
	gut.p("events seen: %s" % str(_seen))
	assert_eq(_problems, [] as Array[String], "invariants held over %d random sessions" % SEEDS)
