extends GutTest
## CafeSession fuzz: random sessions (in-memory recipes, book, drinks, settings, stock, time window; nothing from
## data/) driven by random interleavings of advance (0, small, huge deltas), pick_up, hold_item, put_back, deliver
## (valid and invalid chairs), best_seat_for, sit_down, run_out and close, over many seeds. Checks the invariants after
## every command: chairs and guests agree, stock never negative and conserved, promises match open bubbles, Obols and
## popularity match the events, no guest arrives once the window is over, the session is over once its window ran
## out, the happy bonus follows the end reason and the failures, and every session ends.

const E := CafeSession.EventKind
const SEEDS: int = 300
const STEPS: int = 400

var _rng := RandomNumberGenerator.new()
var _problems: Array[String] = []
## Event kind -> how often it happened over every session (the fuzz must reach the serving paths).
var _seen: Dictionary[int, int] = {}
## End reason -> how many sessions ended so.
var _reasons: Dictionary[int, int] = {}


func _recipe(id: StringName, walk_in: int, order: int, demand: float) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.display_name = String(id).capitalize()
	r.walk_in_price = walk_in
	r.order_price = order
	r.demand_weight = demand
	return r


func _random_settings() -> BakerySettings:
	var s := BakerySettings.new()
	s.popularity_min = 0
	s.popularity_max = [0, 10, 100][_rng.randi_range(0, 2)]
	s.popularity_tier_mid_from = _rng.randi_range(0, 60)
	s.popularity_tier_high_from = _rng.randi_range(s.popularity_tier_mid_from, 100)
	s.cost_tier_mid_from = _rng.randi_range(0, 8)
	s.cost_tier_high_from = _rng.randi_range(s.cost_tier_mid_from, 15)
	s.order_win_popularity = _rng.randi_range(-2, 8)
	s.order_fail_factor = _rng.randf_range(0.0, 2.0)
	s.table_service_money_bonus = _rng.randf_range(-0.5, 1.0)
	s.pastry_patience_seconds = [0.0, 0.5, 5.0, 30.0][_rng.randi_range(0, 3)]
	s.eating_seconds = [0.0, 0.1, 2.0, 10.0][_rng.randi_range(0, 3)]
	s.drink_patience_seconds = [0.0, 0.5, 5.0, 30.0][_rng.randi_range(0, 3)]
	s.cafe_session_seconds = [0.0, 0.5, 5.0, 20.0, 60.0][_rng.randi_range(0, 4)]
	s.arrival_interval_seconds_low = [0.05, 0.5, 3.0, 10.0][_rng.randi_range(0, 3)]
	s.arrival_interval_seconds_high = [0.0, 0.5, 2.0][_rng.randi_range(0, 2)]
	s.happy_bonus_money_fraction = _rng.randf_range(0.0, 0.5)
	s.happy_bonus_popularity = _rng.randi_range(-2, 5)
	s.guest_mix_pastry_only = _rng.randi_range(-1, 5)
	s.guest_mix_drink_only = _rng.randi_range(-1, 5)
	s.guest_mix_both = _rng.randi_range(-1, 5)
	return s


func _random_book() -> RecipeBook:
	var book := RecipeBook.new()
	var recipes: Array[RecipeData] = []
	var n: int = _rng.randi_range(0, 5)
	for i: int in n:
		recipes.append(_recipe(StringName("r%d" % i), _rng.randi_range(0, 14), _rng.randi_range(0, 20),
				[0.0, 0.5, 1.0, 3.0][_rng.randi_range(0, 3)]))
	if _rng.randf() < 0.1:
		recipes.append(null)
	if _rng.randf() < 0.1:
		recipes.append(_recipe(&"", 3, 3, 1.0))
	book.recipes = recipes
	return book


func _random_drinks() -> Array[DrinkData]:
	var drinks: Array[DrinkData] = []
	for i: int in _rng.randi_range(0, 3):
		var d := DrinkData.new()
		d.id = StringName("d%d" % i)
		d.shots = _rng.randi_range(1, 2)
		d.needs_milk = _rng.randf() < 0.5
		d.price = _rng.randi_range(0, 14)
		drinks.append(d)
	if _rng.randf() < 0.1:
		drinks.append(null)
	return drinks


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
	var bonus_obols: int = 0
	var popularity: int = 0
	var ended: int = 0
	var taken: Dictionary[StringName, int] = {}
	var guests_seen: Dictionary[int, bool] = {}
	## Session seconds passed (positive deltas of advance; run_out jumps to the end).
	var elapsed: float = 0.0
	var ran_out: bool = false
	## True once the clock was run at all (advance or run_out): a 0 s window is over only then.
	var ticked: bool = false
	## True when the session had already ended when the time ran out.
	var ended_before_run_out: bool = false


func _absorb(t: Tally, events: Array[CafeSession.Event], session: CafeSession, seed_value: int, step: int) -> void:
	for e: CafeSession.Event in events:
		if e == null:
			_problem(seed_value, step, "null event")
			continue
		_seen[e.kind] = _seen.get(e.kind, 0) + 1
		if e.kind == E.SESSION_ENDED:
			t.ended += 1
			t.bonus_obols += e.obols
		else:
			t.obols += e.obols
		t.popularity += e.popularity_delta
		if e.kind == E.BUBBLE_SERVED or e.kind == E.BUBBLE_FAILED:
			t.taken[e.stock_id] = t.taken.get(e.stock_id, 0) + e.stock_taken
		if e.kind == E.GUEST_ARRIVED:
			t.guests_seen[e.guest_id] = true
			if t.ran_out:
				_problem(seed_value, step, "guest %d arrived after the window ran out" % e.guest_id)
		elif e.guest_id >= 0 and not t.guests_seen.has(e.guest_id):
			_problem(seed_value, step, "event %s for unknown guest %d" % [E.keys()[e.kind], e.guest_id])
		if e.obols < 0:
			_problem(seed_value, step, "negative obols in %s" % E.keys()[e.kind])
		# The scene builds a shop log entry for every non-order event.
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
	for g: CafeSession.Guest in session.queue():
		if on_chairs.has(g.id):
			_problem(seed_value, step, "guest %d both queued and seated" % g.id)
		if g.state != CafeSession.GuestState.QUEUED:
			_problem(seed_value, step, "guest %d in queue with state %d" % [g.id, g.state])
	# Promises match the open pastry bubbles.
	for id: StringName in open_promises:
		if session.promised(id) != open_promises[id]:
			_problem(seed_value, step, "promised %s %d != open bubbles %d" % [id, session.promised(id), open_promises[id]])
	# Stock never negative and conserved: start = counter + held pastry + handed to guests.
	var stock: Dictionary[StringName, int] = session.stock()
	for id: StringName in stock:
		if stock[id] <= 0:
			_problem(seed_value, step, "stock %s is %d" % [id, stock[id]])
	var ids: Dictionary[StringName, bool] = {}
	for id: StringName in start_stock:
		ids[id] = true
	for id: StringName in stock:
		ids[id] = true
	for id: StringName in ids:
		var held: int = 1 if session.is_holding() and session.held_item().kind == CafeSession.ItemKind.PASTRY \
				and session.held_item().id == id else 0
		var now: int = stock.get(id, 0) + held + t.taken.get(id, 0)
		if now != start_stock.get(id, 0):
			_problem(seed_value, step, "stock of %s not conserved: %d != %d" % [id, now, start_stock.get(id, 0)])
	# Obols and popularity match the events.
	var summary: CafeSession.Summary = session.summary()
	if summary.obols != t.obols:
		_problem(seed_value, step, "summary obols %d != events %d" % [summary.obols, t.obols])
	if summary.bonus_obols != t.bonus_obols:
		_problem(seed_value, step, "bonus obols %d != events %d" % [summary.bonus_obols, t.bonus_obols])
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
	if session.is_ended() and (not session.seated_guests().is_empty() or not session.queue().is_empty()):
		_problem(seed_value, step, "ended with guests still in")
	# The time window: guests arrive one per interval while it is open, and once it ran out the session is over.
	if t.ticked and t.elapsed >= session.duration() and not session.is_ended():
		_problem(seed_value, step, "%.2f s passed, the window is %.2f s, still running" % [t.elapsed, session.duration()])
	if session.seat_count() > 0:
		# Arrivals at 0, interval, 2 x interval ... before the end (one more allowed for float rounding).
		var due: int = floori(session.duration() / session.arrival_interval()) + 1 if session.duration() > 0.0 else 0
		if session.guests_arrived() > due:
			_problem(seed_value, step, "%d guests arrived, at most %d fit the window" % [session.guests_arrived(), due])
	elif session.guests_arrived() > 0:
		_problem(seed_value, step, "guests arrived with no chair")
	if session.time_left() < 0.0 or session.time_left_ratio() < 0.0 or session.time_left_ratio() > 1.0:
		_problem(seed_value, step, "time left %.2f ratio %.2f" % [session.time_left(), session.time_left_ratio()])
	if session.is_ended():
		var reason: CafeSession.EndReason = session.end_reason()
		if reason == CafeSession.EndReason.NONE:
			_problem(seed_value, step, "ended with no reason")
		var happy: bool = reason != CafeSession.EndReason.CLOSED and summary.bubbles_failed == 0 \
				and summary.bubbles_served > 0
		if summary.happy != happy:
			_problem(seed_value, step, "happy %s with reason %d, %d served, %d failed"
					% [summary.happy, reason, summary.bubbles_served, summary.bubbles_failed])
		if t.ran_out and reason != CafeSession.EndReason.TIME_UP and not t.ended_before_run_out:
			_problem(seed_value, step, "ran out but ended %d" % reason)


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
	var drinks: Array[DrinkData] = _random_drinks()
	var drink_ids: Array[StringName] = [&"latte", &"", ids[0]]
	for d: DrinkData in drinks:
		if d != null:
			drink_ids.append(d.id)
	var seats: int = _rng.randi_range(-1, 8)
	var session := CafeSession.new(settings, book, _rng.randi_range(-20, 120), stock, seats, seed_value, drinks)
	if _rng.randf() < 0.5:
		session.set_guests_walk_to_seats(true)
	if _rng.randf() < 0.7:
		session.guest_names = ["A", "B", "C"] as Array[String]
	if _rng.randf() < 0.7:
		session.guest_colors = [Color.RED, Color.BLUE] as Array[Color]
	var start_stock: Dictionary[StringName, int] = session.stock()
	var t := Tally.new()
	for step: int in STEPS:
		var events: Array[CafeSession.Event] = []
		# Set when this step runs the window out (applied after its events: arrivals inside the step are fine).
		var runs_out: bool = false
		var was_ended: bool = session.is_ended()
		match _rng.randi_range(0, 9):
			0, 1, 2:
				var delta: float = _random_delta()
				events = session.advance(delta)
				t.ticked = true
				t.elapsed += maxf(delta, 0.0)
				runs_out = t.elapsed >= session.duration()
			3:
				events = session.pick_up(ids[_rng.randi_range(0, ids.size() - 1)])
			4:
				events = session.hold_item(CafeSession.ItemKind.DRINK if _rng.randf() < 0.7
						else CafeSession.ItemKind.PASTRY, drink_ids[_rng.randi_range(0, drink_ids.size() - 1)])
			5:
				events = session.put_back()
			6, 7:
				# Usually serve what a seated guest wants; sometimes any chair.
				var seat: int = _rng.randi_range(-2, maxi(session.seat_count(), 0) + 2)
				var seated: Array[CafeSession.Guest] = session.seated_guests()
				if _rng.randf() < 0.6 and not seated.is_empty():
					var g: CafeSession.Guest = seated[_rng.randi_range(0, seated.size() - 1)]
					seat = g.seat
					var open: Array[CafeSession.Bubble] = g.open_bubbles(CafeSession.ItemKind.PASTRY)
					if not session.is_holding() and not open.is_empty():
						events.append_array(session.pick_up(open[0].id))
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
				elif _rng.randf() < 0.03:
					# Fast forward: the window runs out now.
					events = session.run_out()
					t.ticked = true
					runs_out = true
					t.elapsed = maxf(t.elapsed, session.duration())
				else:
					# A guest reaches its chair (or a stale / unknown id: nothing happens).
					var seated: Array[CafeSession.Guest] = session.seated_guests()
					var id: int = seated[_rng.randi_range(0, seated.size() - 1)].id if not seated.is_empty() \
							else _rng.randi_range(-1, 20)
					events = session.sit_down(id)
		_absorb(t, events, session, seed_value, step)
		if runs_out and not t.ran_out:
			t.ran_out = true
			t.ended_before_run_out = was_ended
		_check(session, t, start_stock, seed_value, step)
		if session.is_ended() and _rng.randf() < 0.05:
			break
	# Always ends: one advance past the window.
	if not session.is_ended():
		_absorb(t, session.advance(session.time_left() + 0.01), session, seed_value, STEPS)
	if not session.is_ended():
		_problem(seed_value, STEPS, "did not end once its window ran out")
		_absorb(t, session.close(), session, seed_value, STEPS)
	_check(session, t, start_stock, seed_value, STEPS + 1)
	if not session.is_ended():
		_problem(seed_value, STEPS, "did not end even after close")
	_reasons[session.end_reason()] = _reasons.get(session.end_reason(), 0) + 1
	# Commands after the end do nothing.
	var after: Array[CafeSession.Event] = []
	after.append_array(session.advance(5.0))
	after.append_array(session.pick_up(ids[0]))
	after.append_array(session.deliver(0))
	after.append_array(session.close())
	after.append_array(session.run_out())
	after.append_array(session.hold_item(CafeSession.ItemKind.DRINK, &"latte"))
	if not after.is_empty():
		_problem(seed_value, STEPS, "%d events after the end" % after.size())


func test_random_sessions_keep_their_invariants() -> void:
	_problems.clear()
	_seen.clear()
	_reasons.clear()
	for seed_value: int in SEEDS:
		_play_one(seed_value + 1)
	for kind: CafeSession.EventKind in [E.GUEST_SAT, E.BUBBLE_SERVED, E.BUBBLE_FAILED, E.BUBBLE_EXPIRED,
			E.DELIVERY_REFUSED, E.GUEST_EATING, E.GUEST_LEFT, E.GUEST_QUEUED, E.GUEST_TURNED_AWAY, E.PUT_BACK,
			E.GUEST_SETTLED]:
		assert_gt(_seen.get(kind, 0), 0, "the fuzz reached %s" % E.keys()[kind])
	for reason: CafeSession.EndReason in [CafeSession.EndReason.TIME_UP, CafeSession.EndReason.SOLD_OUT,
			CafeSession.EndReason.CLOSED]:
		assert_gt(_reasons.get(reason, 0), 0, "some session ended %s" % CafeSession.EndReason.keys()[reason])
	gut.p("events seen: %s, end reasons: %s" % [str(_seen), str(_reasons)])
	assert_eq(_problems, [] as Array[String], "invariants held over %d random sessions" % SEEDS)
