class_name CafeSession
extends RefCounted
## One live cafe session (PRD cafe-and-popularity FR-12..FR-22, ADRs
## live-cafe-session-replaces-the-pre-resolved-shop-opening and cafe-session-is-a-fixed-time-window): node-free rules,
## seeded RNG, no GameState access. The shop front builds it (usually through [CafeBridge]) when the witch opens the
## cafe at the sign, drives it with [method advance] and the witch's commands, animates the [CafeSession.Event]s they
## return and passes each one to [method CafeBridge.apply] so GameState gets the Obols, the popularity and the stock
## changes. Order spirits are not part of it: they collect on entry ([OrderPickup]).
##
## [b]Time window[/b]: the session lasts [method duration] seconds (BakerySettings.cafe_session_seconds). Guests
## arrive one per [method arrival_interval] (fixed from the starting popularity), the first on the first
## [method advance], as long as the window is open. When it runs out ([method time_left] 0, or [method run_out]) the
## session ends at once (TIME_UP): the held pastry returns to the counter (a drink is poured away), every guest still
## queued, seated or eating leaves with no penalty, open bubbles do not count as failed.
## [br][b]Guests[/b]: an arriving guest joins a FIFO standing seat queue (no bubble, no clock) and sits as soon as a
## chair is free (a random free chair, 0 .. seat_count - 1). Its bubbles are rolled when it sits, from the
## [i]current[/i] popularity tier (FR-16): the guest mix weights (pastry only / drink only / both) choose among the
## options possible right now: a pastry option needs a [method pastry_candidates] recipe, a drink option a
## [method drink_candidates] drink (the unlocked drinks given at start, cost tier from the price at or below the
## tier); both needs both. The pastry is picked by demand weight, the drink evenly. A guest with nothing possible
## does not come in (GUEST_TURNED_AWAY, no penalty, not counted).
## [br][b]Drinks[/b] (stage 5, FR-28, FR-29) are not stock: the witch brews them at the espresso machine and the
## scene hands them over with [method hold_item]. A drink bubble has its own clock (drink_patience_seconds). A drink
## is right for a drink bubble when it is the same drink, or has the same shots and milk ([method drink_matches]);
## a right drink pays its price (no table bonus) and raises popularity like a pastry, a wrong one fails only the
## drink bubble. [method open_drink_bubbles] lists the open drink bubbles oldest first (the espresso ticket rail).
## [br][b]Stock[/b]: [method stock] is today's pastries, what the counter tray shows; the witch's held pastry is out
## of it. A seated guest's pastry bubble promises one unit; new bubbles only pick from [method available] units
## (stock + the held pastry - promised).
## [br][b]Ending[/b]: TIME_UP when the window runs out; SOLD_OUT earlier when nobody is queued or on a chair and no
## guest could be served any more (no pastry available, no drink); CLOSED with [method close] (no penalty). The happy
## customers bonus is paid on TIME_UP or SOLD_OUT with nothing failed and at least one bubble served (FR-21).

## What a bubble asks for and what the witch can hold: a pastry from the counter, a drink from the espresso machine.
enum ItemKind { PASTRY, DRINK }
## A bubble: still waiting, served, or failed (expired or a wrong item).
enum BubbleState { OPEN, SERVED, FAILED }
## A guest's life: standing in the seat queue, seated with bubbles, eating after being served, gone, or never came in.
enum GuestState { QUEUED, SEATED, EATING, LEFT, TURNED_AWAY }
## How the session ended.
enum EndReason { NONE, TIME_UP, SOLD_OUT, CLOSED }
## What an [CafeSession.Event] reports.
enum EventKind {
	ORDER_SPIRIT_ARRIVED, ## An order spirit came in (customer_name / color, order_index, recipe_id, quantity).
	ORDER_COLLECTED, ## Its order was filled: obols, popularity_delta, stock_id / stock_taken (its pastries).
	ORDER_FAILED, ## Its order could not be filled: popularity_delta (negative), missing pastries in quantity_missing.
	GUEST_ARRIVED, ## A guest came to the door (guest_id, name / color).
	GUEST_QUEUED, ## The guest waits standing in the seat queue (no free chair).
	GUEST_SAT, ## The guest got chair `seat` and its bubbles (recipe_id: its first bubble); it walks there now.
	GUEST_TURNED_AWAY, ## Nothing the guest could order: it does not come in (or leaves the queue). No penalty.
	BUBBLE_SERVED, ## The right item was delivered: obols (with the table bonus), popularity_delta, stock_id / stock_taken.
	BUBBLE_FAILED, ## A wrong item of the bubble's kind was handed over unpaid: popularity_delta, stock_id / stock_taken.
	BUBBLE_EXPIRED, ## The bubble's patience ran out: popularity_delta (negative).
	DELIVERY_REFUSED, ## The guest has no open bubble of the held item's kind: nothing changes, the item stays held.
	GUEST_EATING, ## Every bubble resolved, at least one served: the guest eats for eating_seconds.
	GUEST_LEFT, ## The guest left its chair (seat is free now) or the queue (seat -1).
	PICKED_UP, ## The witch took an item (item_kind, recipe_id) in her hands.
	PUT_BACK, ## The held item went back to the stock (or was dropped, for a non-pastry).
	SESSION_ENDED, ## The session is over (end_reason); a happy bonus brings obols and popularity_delta.
	GUEST_SETTLED, ## The guest sits down at its chair: its bubbles show and their patience clocks start now.
}

## One thing that happened, for the scene to animate and [method CafeBridge.apply] to record.
class Event:
	extends RefCounted
	var kind: EventKind = EventKind.SESSION_ENDED
	## The guest concerned, -1 for none (order spirits are not guests).
	var guest_id: int = -1
	## The chair concerned, -1 for none.
	var seat: int = -1
	## Kind of the item or bubble concerned.
	var item_kind: ItemKind = ItemKind.PASTRY
	## The recipe (pastry) or drink concerned: the order's, the bubble's, the held item's.
	var recipe_id: StringName = &""
	## Order spirits: the ordered quantity.
	var quantity: int = 0
	## ORDER_FAILED: pastries missing.
	var quantity_missing: int = 0
	## Order spirits: index into today's orders; -1 otherwise.
	var order_index: int = -1
	## Obols this event pays.
	var obols: int = 0
	## Popularity this event changes (already clamped on the session's own popularity).
	var popularity_delta: int = 0
	## Order spirit or guest name and colour.
	var customer_name: String = ""
	var customer_color: Color = Color.WHITE
	## The pastry that leaves GameState's stock with this event (&"" for none) and how many.
	var stock_id: StringName = &""
	var stock_taken: int = 0
	## SESSION_ENDED: why.
	var end_reason: EndReason = EndReason.NONE
	## SESSION_ENDED: true when the happy customers bonus was paid.
	var happy: bool = false

	func _init(p_kind: EventKind = EventKind.SESSION_ENDED) -> void:
		kind = p_kind

	## The GameState shop log entry this event makes (null when it moves no Obols, popularity or stock).
	func to_shop_entry() -> ShopCustomer:
		var entry := ShopCustomer.new()
		entry.customer_name = customer_name
		entry.customer_color = customer_color
		entry.recipe_id = recipe_id
		entry.drink = item_kind == ItemKind.DRINK
		entry.obols = obols
		entry.popularity_delta = popularity_delta
		entry.taken_id = stock_id
		entry.taken = stock_taken
		match kind:
			EventKind.ORDER_COLLECTED, EventKind.ORDER_FAILED:
				entry.kind = ShopCustomer.Kind.ORDER
				entry.success = kind == EventKind.ORDER_COLLECTED
				entry.quantity = quantity
				entry.missing = quantity_missing
				entry.order_index = order_index
			EventKind.BUBBLE_SERVED, EventKind.BUBBLE_FAILED, EventKind.BUBBLE_EXPIRED:
				entry.kind = ShopCustomer.Kind.GUEST
				entry.success = kind == EventKind.BUBBLE_SERVED
				entry.quantity = 1
			EventKind.SESSION_ENDED:
				if not happy:
					return null
				entry.kind = ShopCustomer.Kind.HAPPY_BONUS
				entry.success = true
			_:
				return null
		return entry


## An item in the witch's hands.
class Item:
	extends RefCounted
	var kind: ItemKind = ItemKind.PASTRY
	## Recipe id for a pastry, drink id for a drink.
	var id: StringName = &""

	func _init(p_kind: ItemKind = ItemKind.PASTRY, p_id: StringName = &"") -> void:
		kind = p_kind
		id = p_id


## What a seated guest asks for, with its own patience clock.
class Bubble:
	extends RefCounted
	var kind: ItemKind = ItemKind.PASTRY
	## The recipe (pastry) or drink asked for.
	var id: StringName = &""
	## The guest asking.
	var guest_id: int = -1
	## Opening order over the whole session (lower is older).
	var serial: int = 0
	## Seconds left before the bubble fails.
	var patience_left: float = 0.0
	## Seconds the bubble started with (for the clock's fill).
	var patience_total: float = 0.0
	var state: BubbleState = BubbleState.OPEN

	## Share of the patience left, 1 full to 0 expired.
	func patience_ratio() -> float:
		return clampf(patience_left / patience_total, 0.0, 1.0) if patience_total > 0.0 else 0.0


## A cafe guest.
class Guest:
	extends RefCounted
	var id: int = -1
	var customer_name: String = ""
	var customer_color: Color = Color.WHITE
	var state: GuestState = GuestState.QUEUED
	## The chair, -1 while queued or once gone.
	var seat: int = -1
	var bubbles: Array[Bubble] = []
	## Seconds of eating left (EATING only).
	var eating_left: float = 0.0
	## True while a SEATED guest walks to its chair: its bubbles wait, their clocks do not run, it cannot be served.
	var walking: bool = false
	## Seconds left before a walking guest sits down anyway (the safety net of [method sit_down]).
	var walk_left: float = 0.0

	## Open bubbles of [param kind]. A [member walking] guest's bubbles are open but cannot be served yet: check it.
	func open_bubbles(kind: ItemKind) -> Array[Bubble]:
		var out: Array[Bubble] = []
		for bubble: Bubble in bubbles:
			if bubble.state == BubbleState.OPEN and bubble.kind == kind:
				out.append(bubble)
		return out

	## True while any bubble is open.
	func has_open_bubble() -> bool:
		for bubble: Bubble in bubbles:
			if bubble.state == BubbleState.OPEN:
				return true
		return false

	## True when at least one bubble was served.
	func was_served() -> bool:
		for bubble: Bubble in bubbles:
			if bubble.state == BubbleState.SERVED:
				return true
		return false


## The session's end card numbers (FR-22).
class Summary:
	extends RefCounted
	## Guests' bubbles served, pastries and drinks.
	var bubbles_served: int = 0
	## Of [member bubbles_served], the drink bubbles.
	var drinks_served: int = 0
	## Guests' bubbles failed: expired or a wrong item.
	var bubbles_failed: int = 0
	## Guests who did not come in (nothing they could order). Not a failure.
	var guests_turned_away: int = 0
	## Obols earned from guests, without the bonus.
	var obols: int = 0
	## Obols of the happy customers bonus (0 without).
	var bonus_obols: int = 0
	## Popularity of the bonus (0 without).
	var bonus_popularity: int = 0
	## Popularity change over the session, the bonus included.
	var popularity_change: int = 0
	var happy: bool = false
	var end_reason: EndReason = EndReason.NONE

	## Every Obol of the session, the bonus included.
	func total_obols() -> int:
		return obols + bonus_obols


## Names given to guests (picked at random; "Guest" when empty). Set before the first [method advance].
var guest_names: Array[String] = []
## Colours given to guests (picked at random; white when empty). Set before the first [method advance].
var guest_colors: Array[Color] = []

var _settings: BakerySettings
var _book: RecipeBook
## Drinks guests may order (unlocked at start), menu order.
var _drinks: Array[DrinkData] = []
var _next_bubble_serial: int = 0
var _rng := RandomNumberGenerator.new()
var _guests_walk: bool = false
var _seat_count: int = 0
var _start_popularity: int = 0
var _popularity: int = 0
var _arrival_interval: float = 1.0
var _duration: float = 60.0
var _elapsed: float = 0.0
## Session time of the next arrival.
var _next_arrival_at: float = 0.0
var _guests_arrived: int = 0
var _next_guest_id: int = 0
var _ended: bool = false
var _end_reason: EndReason = EndReason.NONE
## Recipe id -> pastries on the counter (the held item out).
var _stock: Dictionary[StringName, int] = {}
## Recipe id -> units promised to seated guests' open bubbles.
var _promised: Dictionary[StringName, int] = {}
var _queue: Array[Guest] = []
## Chair -> its guest (seated or eating).
var _seats: Dictionary[int, Guest] = {}
var _guests: Dictionary[int, Guest] = {}
var _held: Item = null
var _summary := Summary.new()
var _failures: int = 0
var _successes: int = 0


## [param settings]: the tunables (null: BakerySettings defaults). [param book]: the recipes guests pick from (prices,
## demand weights, cost tiers). [param popularity]: the popularity at the start (fixes the pace; the tier then follows
## the session's own popularity as it changes). [param stock]: recipe id -> pastries on the counter (copied).
## [param seat_count]: chairs in the room (no chairs: no guest comes). [param rng_seed]: seeds every roll.
## [param drinks]: the drinks guests may order, those whose required upgrade is owned
## ([method DayCycle.unlocked_drinks]; empty: pastries only).
func _init(settings: BakerySettings = null, book: RecipeBook = null, popularity: int = 0,
		stock: Dictionary[StringName, int] = {}, seat_count: int = 0, rng_seed: int = 0,
		drinks: Array[DrinkData] = []) -> void:
	_settings = settings if settings != null else BakerySettings.new()
	_book = book if book != null else RecipeBook.new()
	for drink: DrinkData in drinks:
		if drink != null and drink.id != &"":
			_drinks.append(drink)
	_rng.seed = rng_seed
	_seat_count = maxi(seat_count, 0)
	_popularity = Popularity.clamp_value(popularity, _settings)
	_start_popularity = _popularity
	_arrival_interval = Popularity.arrival_interval_for(_start_popularity, _settings)
	_duration = maxf(_settings.cafe_session_seconds, 0.0)
	for id: StringName in stock:
		if stock[id] > 0:
			_stock[id] = stock[id]
	_summary.end_reason = EndReason.NONE


#region Queries
func is_ended() -> bool:
	return _ended


func end_reason() -> EndReason:
	return _end_reason


## The session's own popularity (start value plus every change so far, clamped). Guests roll on its tier.
func popularity() -> int:
	return _popularity


## Popularity when the session started (fixes the pace).
func start_popularity() -> int:
	return _start_popularity


## Seconds between two guest arrivals, fixed at start.
func arrival_interval() -> float:
	return _arrival_interval


## Seconds the session lasts (its window).
func duration() -> float:
	return _duration


## Seconds of the window left (0 once it ran out).
func time_left() -> float:
	return maxf(_duration - _elapsed, 0.0)


## Share of the window left, 1 at the start to 0 at the end (the hourglass).
func time_left_ratio() -> float:
	return clampf(time_left() / _duration, 0.0, 1.0) if _duration > 0.0 else 0.0


## Guests that came to the door so far (turned away ones included).
func guests_arrived() -> int:
	return _guests_arrived


## Chairs in the room.
func seat_count() -> int:
	return _seat_count


## Recipe id -> pastries on the counter (a copy): today's stock minus the held pastry. The counter tray shows these; promised units are still in it (the witch carries them to their guest).
func stock() -> Dictionary[StringName, int]:
	return _stock.duplicate()


## Pastries of [param recipe_id] on the counter.
func stock_of(recipe_id: StringName) -> int:
	return _stock.get(recipe_id, 0)


## Units of [param recipe_id] promised to seated guests' open bubbles.
func promised(recipe_id: StringName) -> int:
	return _promised.get(recipe_id, 0)


## Units of [param recipe_id] a new guest may still ask for: counter stock plus the held pastry, minus promises.
func available(recipe_id: StringName) -> int:
	var held: int = 1 if _held != null and _held.kind == ItemKind.PASTRY and _held.id == recipe_id else 0
	return maxi(_stock.get(recipe_id, 0) + held - promised(recipe_id), 0)


## The item in the witch's hands, null when empty.
func held_item() -> Item:
	return _held


func is_holding() -> bool:
	return _held != null


## The guest [param guest_id], null when unknown.
func guest(guest_id: int) -> Guest:
	return _guests.get(guest_id, null)


## The guest on chair [param seat] (seated or eating), null when free.
func guest_at(seat: int) -> Guest:
	return _seats.get(seat, null)


## True when chair [param seat] is free.
func is_seat_free(seat: int) -> bool:
	return seat >= 0 and seat < _seat_count and not _seats.has(seat)


## Guests standing in the seat queue, front first (a copy).
func queue() -> Array[Guest]:
	return _queue.duplicate()


## When on, a guest given a chair first walks there: its bubbles' clocks start only at [method sit_down] (the
## scene calls it when the guest reaches the chair), or after BakerySettings.guest_walk_max_seconds at the latest.
## Off (the default, for rules without a scene): a guest sits down the moment it gets its chair.
func set_guests_walk_to_seats(on: bool) -> void:
	_guests_walk = on


## Guests on chairs (seated or eating), by chair.
func seated_guests() -> Array[Guest]:
	var out: Array[Guest] = []
	var seats: Array[int] = []
	seats.assign(_seats.keys())
	seats.sort()
	for seat: int in seats:
		out.append(_seats[seat])
	return out


## Open drink bubbles of seated guests, oldest first (the espresso machine's ticket rail, FR-23).
func open_drink_bubbles() -> Array[Bubble]:
	var out: Array[Bubble] = []
	for g: Guest in _guests.values():
		if g.state == GuestState.SEATED and not g.walking:
			out.append_array(g.open_bubbles(ItemKind.DRINK))
	out.sort_custom(func(a: Bubble, b: Bubble) -> bool: return a.serial < b.serial)
	return out


## The chair a delivery at a table should go to (FR-18): among [param seats] (the table's chairs, nearest first),
## the first whose guest has an open bubble matching the held item, else the first with a seated guest; -1 when the
## hands are empty or no chair of [param seats] holds a guest.
func best_seat_for(seats: Array[int]) -> int:
	if _held == null:
		return -1
	var fallback: int = -1
	for seat: int in seats:
		var g: Guest = guest_at(seat)
		if g == null or g.walking:
			continue
		for bubble: Bubble in g.open_bubbles(_held.kind):
			if item_matches(bubble, _held):
				return seat
		if fallback < 0:
			fallback = seat
	return fallback


## The numbers so far (final once [method is_ended]).
func summary() -> Summary:
	return _summary
#endregion


#region Commands
## Runs the session's clocks by [param delta] seconds: patience of open bubbles, eating, guest arrivals while the
## window is open, seating from the queue, then the end (time up or sold out). Returns what happened, in order.
func advance(delta: float) -> Array[Event]:
	var events: Array[Event] = []
	if is_ended():
		return events
	delta = maxf(delta, 0.0)
	# The guests' clocks stop when the window does: nothing fails or finishes after 0:00 (a long frame included).
	var clock: float = minf(delta, maxf(_duration - _elapsed, 0.0))
	for g: Guest in seated_guests():
		if g.state == GuestState.SEATED and g.walking:
			g.walk_left -= clock
			if g.walk_left <= 0.0:
				_settle(g, events)
		elif g.state == GuestState.SEATED:
			for bubble: Bubble in g.bubbles:
				if bubble.state != BubbleState.OPEN:
					continue
				bubble.patience_left -= clock
				if bubble.patience_left <= 0.0:
					_expire(g, bubble, events)
			_check_guest_done(g, events)
		elif g.state == GuestState.EATING:
			g.eating_left -= clock
			if g.eating_left <= 0.0:
				_leave(g, events)
	_elapsed += delta
	_fill_seats(events)
	if _elapsed < _duration:
		_check_sold_out(events)
	while not is_ended() and _next_arrival_at <= _elapsed and _has_arrival_left():
		_arrive_guest(events)
		_next_arrival_at += _arrival_interval
		_fill_seats(events)
	if not is_ended() and _elapsed >= _duration:
		_time_up(events)
	_check_sold_out(events)
	return events


## Fast forward (and the window's own end): the time runs out now. Same as reaching the end of the window: the held
## item goes back (a drink is poured away), every guest leaves with no penalty, SESSION_ENDED (TIME_UP, the happy
## bonus when nothing failed). Nothing when already over.
func run_out() -> Array[Event]:
	var events: Array[Event] = []
	if is_ended():
		return events
	_elapsed = maxf(_elapsed, _duration)
	_time_up(events)
	return events


## Takes one [param recipe_id] pastry from the counter into the witch's hands (FR-18). Only with empty hands and
## that pastry on the counter (promised units included). Returns PICKED_UP, or nothing when not possible.
func pick_up(recipe_id: StringName) -> Array[Event]:
	var events: Array[Event] = []
	if is_ended() or _held != null or _stock.get(recipe_id, 0) <= 0:
		return events
	_take_stock(recipe_id, 1)
	_held = Item.new(ItemKind.PASTRY, recipe_id)
	var event := Event.new(EventKind.PICKED_UP)
	event.item_kind = ItemKind.PASTRY
	event.recipe_id = recipe_id
	events.append(event)
	return events


## Puts an item made elsewhere in the witch's empty hands (stage 3: a drink from the espresso machine). A PASTRY goes
## through [method pick_up]. Returns PICKED_UP, or nothing when the hands are full or the session is over.
func hold_item(kind: ItemKind, item_id: StringName) -> Array[Event]:
	if kind == ItemKind.PASTRY:
		return pick_up(item_id)
	var events: Array[Event] = []
	if is_ended() or _held != null or item_id == &"":
		return events
	_held = Item.new(kind, item_id)
	var event := Event.new(EventKind.PICKED_UP)
	event.item_kind = kind
	event.recipe_id = item_id
	events.append(event)
	return events


## Puts the held item back: a pastry returns to the counter, any other item is dropped. Returns PUT_BACK, or nothing
## with empty hands.
func put_back() -> Array[Event]:
	var events: Array[Event] = []
	if _held == null:
		return events
	_put_back(events)
	return events


## Delivers the held item to the guest on chair [param seat] (FR-19, FR-29). Right item for an open bubble of its
## kind ([method item_matches]): BUBBLE_SERVED (a pastry: walk-in price x (1 + table_service_money_bonus), rounded
## down; a drink: its price, no table bonus; + win popularity). Wrong item for an
## open bubble of its kind: that bubble fails (BUBBLE_FAILED, the item is handed over unpaid; - fail popularity). No
## open bubble of the item's kind: DELIVERY_REFUSED, nothing changes, the item stays held. Nothing at all with empty
## hands or a free chair. Followed by GUEST_EATING / GUEST_LEFT when the guest is done, then seating and the end.
func deliver(seat: int) -> Array[Event]:
	var events: Array[Event] = []
	if is_ended() or _held == null:
		return events
	var g: Guest = guest_at(seat)
	if g == null or g.walking:
		return events
	var open: Array[Bubble] = g.open_bubbles(_held.kind)
	if open.is_empty():
		var refused := _guest_event(EventKind.DELIVERY_REFUSED, g)
		refused.item_kind = _held.kind
		refused.recipe_id = _held.id
		events.append(refused)
		return events
	var target: Bubble = open[0]
	var right: bool = false
	for bubble: Bubble in open:
		if item_matches(bubble, _held):
			target = bubble
			right = true
			break
	var item: Item = _held
	_held = null
	_unpromise(target)
	var event: Event
	if right:
		target.state = BubbleState.SERVED
		event = _guest_event(EventKind.BUBBLE_SERVED, g)
		event.obols = table_price(item.id) if item.kind == ItemKind.PASTRY else drink_price(target.id)
		event.popularity_delta = _change_popularity(Popularity.win_amount(_settings))
		_summary.bubbles_served += 1
		if item.kind == ItemKind.DRINK:
			_summary.drinks_served += 1
		_successes += 1
	else:
		target.state = BubbleState.FAILED
		event = _guest_event(EventKind.BUBBLE_FAILED, g)
		event.popularity_delta = _change_popularity(-Popularity.fail_amount(_settings))
		_summary.bubbles_failed += 1
		_failures += 1
	event.item_kind = target.kind
	event.recipe_id = target.id
	if item.kind == ItemKind.PASTRY:
		event.stock_id = item.id
		event.stock_taken = 1
	_record(event)
	events.append(event)
	_check_guest_done(g, events)
	_fill_seats(events)
	_check_sold_out(events)
	return events


## Ends the session now (Close shop, or the witch leaves; FR-12): no penalty, no bonus. The held pastry returns to the
## counter (PUT_BACK), guests still queued or seated leave (GUEST_LEFT), guests not arrived never come. Returns those
## events and SESSION_ENDED; nothing when already over.
func close() -> Array[Event]:
	var events: Array[Event] = []
	if is_ended():
		return events
	_empty_room(events)
	_end(EndReason.CLOSED, events)
	return events
#endregion


#region Rules
## What a pastry delivered at a table pays: its walk-in price times (1 + table_service_money_bonus), rounded down.
func table_price(recipe_id: StringName) -> int:
	var recipe: RecipeData = _recipe(recipe_id)
	if recipe == null:
		return 0
	return floori(float(recipe.walk_in_price) * (1.0 + _settings.table_service_money_bonus) + 0.000001)


## What a drink bubble asking for [param drink_id] pays when served: the drink's price, no table bonus (FR-29); 0 for
## a drink the session does not know.
func drink_price(drink_id: StringName) -> int:
	var drink: DrinkData = _drink(drink_id)
	return maxi(drink.price, 0) if drink != null else 0


## True when [param item] is right for [param bubble]: same kind and the same pastry; for drinks the same drink, or
## one with the same shots and milk (a drink that differs in shot count or milk is wrong, FR-29).
func item_matches(bubble: Bubble, item: Item) -> bool:
	if bubble == null or item == null or bubble.kind != item.kind:
		return false
	if bubble.kind == ItemKind.DRINK:
		return drink_matches(bubble.id, item.id)
	return bubble.id == item.id


## True when the drink [param given_id] satisfies a bubble asking for [param wanted_id]: the same id, or two known
## drinks with the same shots and milk.
func drink_matches(wanted_id: StringName, given_id: StringName) -> bool:
	if wanted_id == given_id:
		return wanted_id != &""
	var wanted: DrinkData = _drink(wanted_id)
	var given: DrinkData = _drink(given_id)
	return wanted != null and given != null and wanted.shots == given.shots and wanted.needs_milk == given.needs_milk


## Drinks a guest sitting now may ask for: the session's unlocked drinks with a cost tier (from the price) at or
## below the current popularity tier. Menu order. Drinks are brewed on demand, so stock never limits them.
func drink_candidates() -> Array[DrinkData]:
	var out: Array[DrinkData] = []
	var tier: Popularity.Tier = Popularity.tier_for(_popularity, _settings)
	for drink: DrinkData in _drinks:
		if Popularity.cost_tier(drink.price, _settings) <= tier:
			out.append(drink)
	return out


## Recipes a guest sitting now may ask for: demand weight above 0, a unit [method available] and a cost tier at or
## below the current popularity tier. Book order.
func pastry_candidates() -> Array[RecipeData]:
	var out: Array[RecipeData] = []
	var tier: Popularity.Tier = Popularity.tier_for(_popularity, _settings)
	for recipe: RecipeData in _book.recipes:
		if recipe == null or recipe.id == &"" or recipe.demand_weight <= 0.0:
			continue
		if available(recipe.id) <= 0 or Popularity.recipe_tier(recipe, _settings) > tier:
			continue
		out.append(recipe)
	return out


## True when a guest sitting now could ask for anything.
func can_serve_a_guest() -> bool:
	return not pastry_candidates().is_empty() or not drink_candidates().is_empty()
#endregion


func _has_arrival_left() -> bool:
	return _seat_count > 0 and _next_arrival_at < _duration


func _arrive_guest(events: Array[Event]) -> void:
	_guests_arrived += 1
	var g := Guest.new()
	g.id = _next_guest_id
	_next_guest_id += 1
	g.customer_name = "Guest" if guest_names.is_empty() else guest_names[_rng.randi_range(0, guest_names.size() - 1)]
	g.customer_color = Color.WHITE if guest_colors.is_empty() \
			else guest_colors[_rng.randi_range(0, guest_colors.size() - 1)]
	_guests[g.id] = g
	events.append(_guest_event(EventKind.GUEST_ARRIVED, g))
	if not can_serve_a_guest():
		_turn_away(g, events)
		return
	_queue.append(g)
	_fill_seats(events)
	if g.state == GuestState.QUEUED:
		events.append(_guest_event(EventKind.GUEST_QUEUED, g))


## Seats the queue's front while a chair is free; a guest with nothing to order is turned away instead.
func _fill_seats(events: Array[Event]) -> void:
	while not _queue.is_empty() and _seats.size() < _seat_count:
		var g: Guest = _queue.pop_front()
		var bubbles: Array[Bubble] = _roll_bubbles()
		if bubbles.is_empty():
			_turn_away(g, events)
			continue
		var free: Array[int] = []
		for seat: int in _seat_count:
			if not _seats.has(seat):
				free.append(seat)
		g.seat = free[_rng.randi_range(0, free.size() - 1)]
		g.state = GuestState.SEATED
		g.bubbles = bubbles
		for bubble: Bubble in bubbles:
			bubble.guest_id = g.id
			bubble.serial = _next_bubble_serial
			_next_bubble_serial += 1
			if bubble.kind == ItemKind.PASTRY:
				_promised[bubble.id] = promised(bubble.id) + 1
		_seats[g.seat] = g
		var sat := _guest_event(EventKind.GUEST_SAT, g)
		sat.recipe_id = bubbles[0].id
		sat.item_kind = bubbles[0].kind
		events.append(sat)
		if _guests_walk:
			g.walking = true
			g.walk_left = _settings.guest_walk_max_seconds
		else:
			_settle(g, events)


## The guest [param guest_id] reached its chair and sits down (the scene calls it on arrival): its bubbles' patience
## clocks start. Returns GUEST_SETTLED, or nothing when that guest is not walking to a chair.
func sit_down(guest_id: int) -> Array[Event]:
	var events: Array[Event] = []
	var g: Guest = guest(guest_id)
	if is_ended() or g == null or g.state != GuestState.SEATED or not g.walking:
		return events
	_settle(g, events)
	return events


func _settle(g: Guest, events: Array[Event]) -> void:
	g.walking = false
	g.walk_left = 0.0
	events.append(_guest_event(EventKind.GUEST_SETTLED, g))


## The bubbles of a guest sitting now (FR-16): the guest mix (pastry only / drink only / both) weighted among the
## options possible right now, then a pastry picked by demand weight and a drink picked evenly (pastry first). Empty
## when nothing is possible.
func _roll_bubbles() -> Array[Bubble]:
	var bubbles: Array[Bubble] = []
	var pastries: Array[RecipeData] = pastry_candidates()
	var drinks: Array[DrinkData] = drink_candidates()
	var options: Array[int] = []
	var weights: Array[float] = []
	if not pastries.is_empty():
		options.append(0)
		weights.append(float(maxi(_settings.guest_mix_pastry_only, 0)))
	if not drinks.is_empty():
		options.append(1)
		weights.append(float(maxi(_settings.guest_mix_drink_only, 0)))
	if not pastries.is_empty() and not drinks.is_empty():
		options.append(2)
		weights.append(float(maxi(_settings.guest_mix_both, 0)))
	if options.is_empty():
		return bubbles
	var option: int = options[_weighted_index(weights)]
	if option == 0 or option == 2:
		var bubble := Bubble.new()
		bubble.kind = ItemKind.PASTRY
		bubble.id = _pick_pastry(pastries).id
		bubble.patience_total = _settings.pastry_patience_seconds
		bubble.patience_left = bubble.patience_total
		bubbles.append(bubble)
	if option == 1 or option == 2:
		var drink_bubble := Bubble.new()
		drink_bubble.kind = ItemKind.DRINK
		drink_bubble.id = drinks[_rng.randi_range(0, drinks.size() - 1)].id
		drink_bubble.patience_total = _settings.drink_patience_seconds
		drink_bubble.patience_left = drink_bubble.patience_total
		bubbles.append(drink_bubble)
	return bubbles


func _pick_pastry(candidates: Array[RecipeData]) -> RecipeData:
	var weights: Array[float] = []
	for recipe: RecipeData in candidates:
		weights.append(recipe.demand_weight)
	return candidates[_weighted_index(weights)]


## A weighted random index of [param weights]; the first one when they sum to 0.
func _weighted_index(weights: Array[float]) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += maxf(w, 0.0)
	if total <= 0.0:
		return 0
	var roll: float = _rng.randf() * total
	for i: int in weights.size():
		roll -= maxf(weights[i], 0.0)
		if roll < 0.0:
			return i
	return weights.size() - 1


func _expire(g: Guest, bubble: Bubble, events: Array[Event]) -> void:
	bubble.state = BubbleState.FAILED
	bubble.patience_left = 0.0
	_unpromise(bubble)
	var event := _guest_event(EventKind.BUBBLE_EXPIRED, g)
	event.item_kind = bubble.kind
	event.recipe_id = bubble.id
	event.popularity_delta = _change_popularity(-Popularity.fail_amount(_settings))
	_summary.bubbles_failed += 1
	_failures += 1
	_record(event)
	events.append(event)


## A seated guest with every bubble resolved eats (when served) or leaves at once.
func _check_guest_done(g: Guest, events: Array[Event]) -> void:
	if g.state != GuestState.SEATED or g.has_open_bubble():
		return
	if g.was_served() and _settings.eating_seconds > 0.0:
		g.state = GuestState.EATING
		g.eating_left = _settings.eating_seconds
		events.append(_guest_event(EventKind.GUEST_EATING, g))
	else:
		_leave(g, events)


func _leave(g: Guest, events: Array[Event]) -> void:
	var event := _guest_event(EventKind.GUEST_LEFT, g)
	if g.seat >= 0:
		_seats.erase(g.seat)
	_queue.erase(g)
	for bubble: Bubble in g.bubbles:
		if bubble.state == BubbleState.OPEN:
			_unpromise(bubble)
	g.state = GuestState.LEFT
	g.seat = -1
	events.append(event)


func _turn_away(g: Guest, events: Array[Event]) -> void:
	g.state = GuestState.TURNED_AWAY
	_queue.erase(g)
	_summary.guests_turned_away += 1
	events.append(_guest_event(EventKind.GUEST_TURNED_AWAY, g))


## Ends early (SOLD_OUT) when nobody is queued or on a chair and no further guest could be served (no pastry
## available, no drink). The window's end is [method _time_up].
func _check_sold_out(events: Array[Event]) -> void:
	if is_ended() or not _seats.is_empty() or not _queue.is_empty() or can_serve_a_guest():
		return
	if _held != null:
		_put_back(events)
	_end(EndReason.SOLD_OUT, events)


## The window ran out: everyone leaves with no penalty, then SESSION_ENDED (TIME_UP).
func _time_up(events: Array[Event]) -> void:
	_empty_room(events)
	_end(EndReason.TIME_UP, events)


## The held item goes back (a drink is dropped), every guest on a chair or in the queue leaves (GUEST_LEFT, open
## bubbles stay unresolved: no penalty).
func _empty_room(events: Array[Event]) -> void:
	if _held != null:
		_put_back(events)
	for g: Guest in seated_guests():
		_leave(g, events)
	while not _queue.is_empty():
		_leave(_queue.pop_front(), events)


func _end(reason: EndReason, events: Array[Event]) -> void:
	_ended = true
	_end_reason = reason
	_summary.end_reason = reason
	var event := Event.new(EventKind.SESSION_ENDED)
	event.end_reason = reason
	if reason != EndReason.CLOSED and _failures == 0 and _successes > 0:
		_summary.happy = true
		event.happy = true
		_summary.bonus_obols = floori(float(_summary.obols) * _settings.happy_bonus_money_fraction + 0.000001)
		event.obols = _summary.bonus_obols
		event.popularity_delta = _change_popularity(maxi(_settings.happy_bonus_popularity, 0))
		_summary.bonus_popularity = event.popularity_delta
	events.append(event)


func _put_back(events: Array[Event]) -> void:
	var item: Item = _held
	_held = null
	if item.kind == ItemKind.PASTRY:
		_stock[item.id] = _stock.get(item.id, 0) + 1
	var event := Event.new(EventKind.PUT_BACK)
	event.item_kind = item.kind
	event.recipe_id = item.id
	events.append(event)


func _take_stock(recipe_id: StringName, amount: int) -> void:
	var left: int = _stock.get(recipe_id, 0) - amount
	if left <= 0:
		_stock.erase(recipe_id)
	else:
		_stock[recipe_id] = left


func _unpromise(bubble: Bubble) -> void:
	if bubble.kind != ItemKind.PASTRY:
		return
	var left: int = promised(bubble.id) - 1
	if left <= 0:
		_promised.erase(bubble.id)
	else:
		_promised[bubble.id] = left


## Moves the session's popularity by [param delta], clamped; returns the delta applied.
func _change_popularity(delta: int) -> int:
	var before: int = _popularity
	_popularity = Popularity.clamp_value(_popularity + delta, _settings)
	var applied: int = _popularity - before
	_summary.popularity_change += applied
	return applied


## Adds an event's Obols to the summary (the bonus is counted apart).
func _record(event: Event) -> void:
	_summary.obols += event.obols


func _guest_event(kind: EventKind, g: Guest) -> Event:
	var event := Event.new(kind)
	event.guest_id = g.id
	event.seat = g.seat
	event.customer_name = g.customer_name
	event.customer_color = g.customer_color
	return event


func _drink(drink_id: StringName) -> DrinkData:
	for drink: DrinkData in _drinks:
		if drink.id == drink_id:
			return drink
	return null


func _recipe(recipe_id: StringName) -> RecipeData:
	for recipe: RecipeData in _book.recipes:
		if recipe != null and recipe.id == recipe_id:
			return recipe
	return null
