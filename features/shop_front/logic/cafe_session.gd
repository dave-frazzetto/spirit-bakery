class_name CafeSession
extends RefCounted
## One live shop session (PRD cafe-and-popularity FR-12..FR-22, ADR
## live-cafe-session-replaces-the-pre-resolved-shop-opening, ADR
## the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock): node-free rules, seeded RNG, no GameState access. The
## shop front builds it (usually through [CafeBridge]), drives it with [method advance] and the witch's commands,
## animates the [CafeSession.Event]s they return and passes each one to [method CafeBridge.apply] so GameState gets the
## Obols, the popularity and the stock changes.
##
## [b]Guests[/b]: [method guests_total] of them, fixed once the tables have ordered (the first [method advance]): what the
## starting popularity brings, but never more than the pastries on sale ([method Popularity.guests_with_stock]; a jinxed one
## counts only for a chair), and at the counter never more than the plain pastries the tables left over. As many as there are
## chairs sit ([method table_guests_total]): they all come at once when the shop opens, each to a random free chair
## (0 .. seat_count - 1), and a chair that becomes free is not taken again. Everyone else buys at the counter (below,
## [method counter_guests_total]). A seated guest's bubbles are rolled when it gets its chair (FR-16):
## the guest mix weights (pastry only / drink only / both) choose among the options possible right now: a pastry
## option needs a [method pastry_candidates] recipe (any pastry left on the counter), a drink option a
## [method drink_candidates] drink (the unlocked drinks given at start); both needs both. Popularity never limits
## what a guest orders. The pastry is picked by demand weight, the drink evenly. There is a pastry for every guest who
## sits, so each has something to ask for.
## [br][b]The counter[/b] (ADR guests-without-a-chair-buy-at-the-counter-from-the-familiar): the witch's familiar sells there by
## himself. Its guests come one by one ([method Popularity.arrival_interval_for] apart, the first at opening) and stand
## in a FIFO line ([method counter_line], COUNTER_QUEUED); the front one is served after
## [member BakerySettings.counter_serving_seconds]. It buys one pastry at its walk-in price (COUNTER_SOLD): never a
## jinxed one, never one a seated guest asked for ([method counter_sellable]), the kind with the most left first
## ([method counter_choice]). When the witch carries the last ones it leaves without buying (COUNTER_UNSOLD, no penalty). The counter never
## moves popularity and sells no drinks. Once the last seated guest has left ([method is_last_call]) what the witch
## holds goes back and the guests still to come are served [member BakerySettings.counter_quick_seconds] apart.
## [br][b]Two hands[/b]: the witch carries up to [constant HANDS] items, pastry or drink in any mix, one per hand;
## a new item goes into the right hand first, then the left ([method pick_up], [method hold_item]). [method put_back]
## returns one held pastry to its tray (or drops the last taken item), [method pour_away] drops one held drink (last
## taken first).
## [br][b]Serving[/b] ([method deliver]): at a guest, one interaction hands over everything held that matches one of
## its open bubbles, right hand first. Nothing held matches: DELIVERY_REFUSED (the guest shakes its head), nothing
## changes, no popularity loss. A wrong item can never be served.
## [br][b]Drinks[/b] (stage 5, FR-28, FR-29) are not stock: the witch brews them at the espresso machine and the
## scene hands them over with [method hold_item]. A drink bubble has its own clock (drink_patience_seconds). A drink
## is right for a drink bubble when it is the same drink, or has the same shots and milk ([method drink_matches]);
## a right drink pays its price (no table bonus) and raises popularity like a pastry. [method open_drink_bubbles]
## lists the open drink bubbles oldest first (the espresso ticket rail).
## [br][b]Stock[/b]: [method stock] is today's pastries, what the counter trays
## show; the held pastries are out of it. A seated guest's pastry bubble promises one unit; new bubbles only
## pick from [method available] units (stock + held pastries - promised).
## [br][b]Jinxed pastries[/b] (PRD pastry-time-timing-bar): a separate stock ([method jinxed_stock], its own tray) that
## counts toward what guests may order; the witch picks which stack to take ([method pick_up] with jinxed). A jinxed
## pastry handed for a bubble asking that pastry rolls once (seeded): [member BakerySettings.jinx_hate_chance] the
## guest hates it (BUBBLE_FAILED, unpaid, popularity as a failure, and it leaves at once with any other bubble
## unserved), otherwise loves it (BUBBLE_SERVED at walk-in price x
## [member BakerySettings.jinx_love_price_multiplier], no table bonus). Either way the event says [code]jinxed[/code].
## [br][b]Patience and popularity[/b]: a bubble that runs out of patience fails and costs popularity; apart from a
## hated jinxed pastry that is the only way to lose popularity in the cafe.
## [br][b]Shift clock[/b]: the session starts with [member BakerySettings.cafe_shift_seconds] on its clock, run down
## by [method advance] (so whatever freezes the session freezes the clock). At zero the shop closes (TIME_UP): held
## pastries go back, drinks are dropped, every guest still in leaves with no penalty.
## [br][b]Ending[/b]: on its own when every guest arrived and left, or no
## further guest could be served (nobody seated and nothing to order or to sell), or the room has no chairs; when the clock runs
## out; or with [method close] (no penalty). There is no end-of-session bonus.

## Where the session is: cafe guests arriving, over.
enum Phase { GUESTS, ENDED }
## What a bubble asks for and what the witch can hold: a pastry from the counter, a drink from the espresso machine.
enum ItemKind { PASTRY, DRINK }
## A bubble: still waiting, served, or failed (expired, or a hated jinxed pastry).
enum BubbleState { OPEN, SERVED, FAILED }
## A guest's life: standing in the counter's line, seated with bubbles, eating after being served, gone.
enum GuestState { QUEUED, SEATED, EATING, LEFT }
## How the session ended.
enum EndReason { NONE, NATURAL, CLOSED, TIME_UP }
## How many items the witch can carry (one per hand).
const HANDS: int = 2
## The hands, in the order they fill.
enum Hand { RIGHT, LEFT }
## What an [CafeSession.Event] reports.
enum EventKind {
	GUEST_ARRIVED, ## A guest came to the door (guest_id, name / color).
	GUEST_SAT, ## The guest got chair `seat` and its bubbles (recipe_id: its first bubble); it walks there now.
	BUBBLE_SERVED, ## The right item was delivered: obols (with the table bonus), popularity_delta, stock_id / stock_taken.
	BUBBLE_FAILED, ## A jinxed pastry the guest hated, handed over unpaid: popularity_delta, stock_id / stock_taken.
	BUBBLE_EXPIRED, ## The bubble's patience ran out: popularity_delta (negative).
	DELIVERY_REFUSED, ## Nothing held fits an open bubble of the guest: it shakes its head, nothing changes.
	GUEST_EATING, ## Every bubble resolved, at least one served: the guest eats for eating_seconds.
	GUEST_LEFT, ## The guest left its chair (seat is free now) or the counter's line at closing (seat -1).
	PICKED_UP, ## The witch took an item (item_kind, recipe_id) in her hand `hand`.
	PUT_BACK, ## The item of hand `hand` went back to the stock (a pastry) or was dropped (a drink).
	SESSION_ENDED, ## The session is over (end_reason).
	GUEST_SETTLED, ## The guest sits down at its chair: its bubbles show and their patience clocks start now.
	COUNTER_QUEUED, ## The guest joins the end of the counter's line.
	COUNTER_SOLD, ## The familiar sold the line's front guest one pastry (recipe_id, obols, stock_id / stock_taken); it leaves.
	COUNTER_UNSOLD, ## Nothing to sell at the counter (the witch carries the last ones): the line's front guest leaves without buying. No penalty.
}

## One thing that happened, for the scene to animate and [method CafeBridge.apply] to record.
class Event:
	extends RefCounted
	var kind: EventKind = EventKind.SESSION_ENDED
	## The guest concerned, -1 for none.
	var guest_id: int = -1
	## The chair concerned, -1 for none.
	var seat: int = -1
	## Kind of the item or bubble concerned.
	var item_kind: ItemKind = ItemKind.PASTRY
	## The recipe (pastry) or drink concerned: the bubble's, the held item's.
	var recipe_id: StringName = &""
	## Obols this event pays.
	var obols: int = 0
	## Popularity this event changes (already clamped on the session's own popularity).
	var popularity_delta: int = 0
	## Guest name and colour.
	var customer_name: String = ""
	var customer_color: Color = Color.WHITE
	## The pastry that leaves GameState's stock with this event (&"" for none) and how many.
	var stock_id: StringName = &""
	var stock_taken: int = 0
	## SESSION_ENDED: why.
	var end_reason: EndReason = EndReason.NONE
	## PICKED_UP / PUT_BACK / a delivery: the hand concerned ([enum Hand]), -1 for none.
	var hand: int = -1
	## The pastry concerned is a jinxed one (its stock is the jinxed stack); on BUBBLE_SERVED the guest loved it, on
	## BUBBLE_FAILED for the right recipe it hated it.
	var jinxed: bool = false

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
		entry.jinxed = jinxed and stock_taken > 0
		match kind:
			EventKind.BUBBLE_SERVED, EventKind.BUBBLE_FAILED, EventKind.BUBBLE_EXPIRED:
				entry.kind = ShopCustomer.Kind.GUEST
				entry.success = kind == EventKind.BUBBLE_SERVED
				entry.quantity = 1
			EventKind.COUNTER_SOLD:
				entry.kind = ShopCustomer.Kind.COUNTER
				entry.success = true
				entry.quantity = 1
			_:
				return null
		return entry


## An item in the witch's hands.
class Item:
	extends RefCounted
	var kind: ItemKind = ItemKind.PASTRY
	## Recipe id for a pastry, drink id for a drink.
	var id: StringName = &""
	## A jinxed pastry (from the jinxed stack).
	var jinxed: bool = false

	func _init(p_kind: ItemKind = ItemKind.PASTRY, p_id: StringName = &"", p_jinxed: bool = false) -> void:
		kind = p_kind
		id = p_id
		jinxed = p_jinxed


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
	## Guests' bubbles failed: expired, or a hated jinxed pastry.
	var bubbles_failed: int = 0
	## Obols earned at the tables (pastries and drinks).
	var obols: int = 0
	## Pastries the familiar sold at the counter.
	var counter_sold: int = 0
	## Counter guests who left without buying (nothing left to sell). Not a failure.
	var counter_unsold: int = 0
	## Obols earned at the counter.
	var counter_obols: int = 0
	## Popularity change over the session.
	var popularity_change: int = 0
	var end_reason: EndReason = EndReason.NONE

	## Every Obol of the session, tables and counter.
	func total_obols() -> int:
		return obols + counter_obols


## Names given to guests (picked at random; "Guest" when empty). Starts as [member BakerySettings.guest_names]; set
## before the first [method advance].
var guest_names: Array[String] = []
## Colours given to guests (picked at random; white when empty). Starts as [member BakerySettings.guest_colors].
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
var _guests_total: int = 0
## Of [member _guests_total], those who sit (one per chair at most).
var _table_total: int = 0
var _table_arrived: int = 0
var _counter_arrived: int = 0
var _next_guest_id: int = 0
var _phase: Phase = Phase.GUESTS
var _end_reason: EndReason = EndReason.NONE
## Recipe id -> pastries on the counter (the held item out).
var _stock: Dictionary[StringName, int] = {}
## Jinxed pastries on the counter, apart from [member _stock].
var _jinxed: Dictionary[StringName, int] = {}
## Recipe id -> units promised to seated guests' open bubbles.
var _promised: Dictionary[StringName, int] = {}
## Guests standing at the counter, front first.
var _line: Array[Guest] = []
## Seconds until the next counter guest comes and until the front of the line is served.
var _counter_arrival_left: float = 0.0
var _counter_serving_left: float = 0.0
## Chair -> its guest (seated or eating).
var _seats: Dictionary[int, Guest] = {}
var _guests: Dictionary[int, Guest] = {}
## Hand -> its item (null when empty), [enum Hand] order.
var _hands: Array[Item] = [null, null]
## Hand -> when its item was taken (higher is later), for "last taken first".
var _taken_at: Array[int] = [0, 0]
var _next_take: int = 0
## Seconds left on the shift clock (no clock when the settings' cafe_shift_seconds is 0).
var _time_left: float = 0.0
var _summary := Summary.new()


## [param settings]: the tunables (null: BakerySettings defaults). [param book]: the recipes guests pick from (prices,
## demand weights). [param popularity]: the popularity at the start (fixes the pace and, with the
## pastries, the guest count). [param stock]: recipe id -> pastries (copied).
## [param seat_count]: chairs in the room. [param rng_seed]: seeds every roll. [param drinks]: the drinks guests may
## order, those whose required upgrade is owned ([method DayCycle.unlocked_drinks]; empty: pastries only).
## [param jinxed_stock]: recipe id -> jinxed pastries (copied).
func _init(settings: BakerySettings = null, book: RecipeBook = null, popularity: int = 0,
		stock: Dictionary[StringName, int] = {},
		seat_count: int = 0, rng_seed: int = 0, drinks: Array[DrinkData] = [],
		jinxed_stock: Dictionary[StringName, int] = {}) -> void:
	_settings = settings if settings != null else BakerySettings.new()
	_book = book if book != null else RecipeBook.new()
	for drink: DrinkData in drinks:
		if drink != null and drink.id != &"":
			_drinks.append(drink)
	guest_names = _settings.guest_names.duplicate()
	guest_colors = _settings.guest_colors.duplicate()
	_rng.seed = rng_seed
	_seat_count = maxi(seat_count, 0)
	_popularity = Popularity.clamp_value(popularity, _settings)
	_start_popularity = _popularity
	for id: StringName in stock:
		if stock[id] > 0:
			_stock[id] = stock[id]
	for id: StringName in jinxed_stock:
		if jinxed_stock[id] > 0:
			_jinxed[id] = jinxed_stock[id]
	_guests_total = Popularity.guests_with_stock(_start_popularity, _book.count_sellable(_stock),
			_book.count_sellable(_jinxed), _seat_count, _settings)
	# The chairs fill first, only the others go to the counter.
	_table_total = mini(_guests_total, _seat_count)
	_summary.end_reason = EndReason.NONE
	_time_left = maxf(_settings.cafe_shift_seconds, 0.0)


#region Queries
func phase() -> Phase:
	return _phase


func is_ended() -> bool:
	return _phase == Phase.ENDED


func end_reason() -> EndReason:
	return _end_reason


## The session's own popularity (start value plus every change so far, clamped).
func popularity() -> int:
	return _popularity


## Popularity when the session started (fixes the pace and, with the stock, the guest count).
func start_popularity() -> int:
	return _start_popularity


## Guests this session brings (0 without chairs or without pastries). Final after the first [method advance], when the
## tables have ordered.
func guests_total() -> int:
	return _guests_total


## Of [method guests_total], the guests who sit at a table: one per chair at most.
func table_guests_total() -> int:
	return _table_total


## Of [method guests_total], the guests who buy at the counter: those without a chair at opening.
func counter_guests_total() -> int:
	return _guests_total - _table_total


## Guests that came to the door so far.
func guests_arrived() -> int:
	return _table_arrived + _counter_arrived


## Chairs in the room.
func seat_count() -> int:
	return _seat_count


## Recipe id -> pastries on the counter (a copy): today's stock minus the held
## pastry. The counter tray shows these; promised units are still in it (the witch carries them to their guest).
func stock() -> Dictionary[StringName, int]:
	return _stock.duplicate()


## Pastries of [param recipe_id] on the counter.
func stock_of(recipe_id: StringName) -> int:
	return _stock.get(recipe_id, 0)


## Units of [param recipe_id] promised to seated guests' open bubbles.
func promised(recipe_id: StringName) -> int:
	return _promised.get(recipe_id, 0)


## Units of [param recipe_id] a new guest may still ask for: counter stock plus the held pastries, minus promises.
func available(recipe_id: StringName) -> int:
	var held: int = 0
	for item: Item in _hands:
		if item != null and item.kind == ItemKind.PASTRY and item.id == recipe_id:
			held += 1
	return maxi(_stock.get(recipe_id, 0) + _jinxed.get(recipe_id, 0) + held - promised(recipe_id), 0)


## The jinxed pastries on the counter (recipe id -> count), apart from [method stock].
func jinxed_stock() -> Dictionary[StringName, int]:
	return _jinxed.duplicate()


## Jinxed [param recipe_id] pastries on the counter.
func jinxed_of(recipe_id: StringName) -> int:
	return _jinxed.get(recipe_id, 0)


## The witch's hands in [enum Hand] order (a copy): an [CafeSession.Item] or null for an empty hand.
func hands() -> Array[Item]:
	return _hands.duplicate()


## The items the witch carries, right hand first (empty hands left out).
func held_items() -> Array[Item]:
	var out: Array[Item] = []
	for item: Item in _hands:
		if item != null:
			out.append(item)
	return out


## True while she carries anything.
func is_holding() -> bool:
	return not held_items().is_empty()


## True while a hand is free.
func has_free_hand() -> bool:
	return _hands.has(null)


## True while the witch may take an item: a hand free and somebody at a table still to serve.
func can_take() -> bool:
	return not is_ended() and has_free_hand() and not is_last_call()


## True when both hands are full.
func is_full() -> bool:
	return not has_free_hand()


## True when she carries a pastry of [param recipe_id] from the jinxed stack when [param jinxed], else the normal one.
func holds_pastry(recipe_id: StringName, jinxed: bool = false) -> bool:
	return _held_pastry_hand(recipe_id, jinxed) >= 0


## True when she carries a drink.
func holds_drink() -> bool:
	return _last_hand(func(item: Item) -> bool: return item.kind == ItemKind.DRINK) >= 0


## Seconds left on the shift clock (0 once over; the full shift when the session has no clock).
func time_left() -> float:
	return _time_left


## Seconds the shift lasts (0: no clock).
func shift_seconds() -> float:
	return maxf(_settings.cafe_shift_seconds, 0.0)


## True when the session runs on a shift clock.
func has_clock() -> bool:
	return shift_seconds() > 0.0


## Share of the shift left, 1 at the start to 0 at time up (1 without a clock).
func time_left_ratio() -> float:
	return clampf(_time_left / shift_seconds(), 0.0, 1.0) if has_clock() else 1.0


## The guest [param guest_id], null when unknown.
func guest(guest_id: int) -> Guest:
	return _guests.get(guest_id, null)


## The guest on chair [param seat] (seated or eating), null when free.
func guest_at(seat: int) -> Guest:
	return _seats.get(seat, null)


## True when chair [param seat] is free.
func is_seat_free(seat: int) -> bool:
	return seat >= 0 and seat < _seat_count and not _seats.has(seat)


## Guests standing in the counter's line, front first (a copy).
func counter_line() -> Array[Guest]:
	return _line.duplicate()


## Pastries of [param recipe_id] the counter may sell now: the plain ones on their tray that no seated guest is still
## waiting for (a plain one the witch carries covers a promise too). Jinxed ones are never sold there.
func counter_sellable(recipe_id: StringName) -> int:
	return clampi(_plain_unpromised(recipe_id), 0, _stock.get(recipe_id, 0))


## Plain pastries of [param recipe_id], on the tray and in the witch's hands, minus those promised to the tables (below 0
## when jinxed ones must cover some orders).
func _plain_unpromised(recipe_id: StringName) -> int:
	var held: int = 0
	for item: Item in _hands:
		if item != null and item.kind == ItemKind.PASTRY and item.id == recipe_id and not item.jinxed:
			held += 1
	return _stock.get(recipe_id, 0) + held - promised(recipe_id)


## The pastry the counter sells next, &"" for none: the kind with the most left to sell, so rare ones stay; between
## equals the cheaper one, then book order. Like at the tables, a recipe with demand weight 0 is never sold.
func counter_choice() -> StringName:
	var best: RecipeData = null
	var most: int = 0
	for recipe: RecipeData in _book.recipes:
		if recipe == null or recipe.id == &"" or recipe.demand_weight <= 0.0:
			continue
		var left: int = counter_sellable(recipe.id)
		if left > most or (left == most and best != null and recipe.walk_in_price < best.walk_in_price):
			best = recipe
			most = left
	return best.id if best != null else &""


## True once the last seated guest has left (or none could sit): the counter hurries through its remaining guests.
func is_last_call() -> bool:
	return _table_arrived >= _table_total and _seats.is_empty()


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
## the first whose guest has an open bubble matching a held item, else the first with a seated guest (it shakes its
## head); -1 when the hands are empty or no chair of [param seats] holds a guest.
func best_seat_for(seats: Array[int]) -> int:
	if not is_holding():
		return -1
	var fallback: int = -1
	for seat: int in seats:
		var g: Guest = guest_at(seat)
		if g == null or g.walking:
			continue
		if not _matches_for(g).is_empty():
			return seat
		if fallback < 0:
			fallback = seat
	return fallback


## The numbers so far (final once [method is_ended]).
func summary() -> Summary:
	return _summary
#endregion


#region Commands
## Runs the session's clocks by [param delta] seconds: the shift clock, the seated guests' arrival (all at once),
## patience of open bubbles, eating, the counter and the natural end. When the shift clock runs out during [param delta] the other
## clocks run only up to that moment, then the shop closes (TIME_UP). Returns what happened, in order.
func advance(delta: float) -> Array[Event]:
	var events: Array[Event] = []
	if is_ended():
		return events
	delta = maxf(delta, 0.0)
	var tables_order: bool = _table_arrived < _table_total
	var time_up: bool = false
	if has_clock():
		if delta >= _time_left:
			delta = _time_left
			time_up = true
		_time_left = maxf(_time_left - delta, 0.0)
	for g: Guest in seated_guests():
		if g.state == GuestState.SEATED and g.walking:
			g.walk_left -= delta
			if g.walk_left <= 0.0:
				_settle(g, events)
		elif g.state == GuestState.SEATED:
			for bubble: Bubble in g.bubbles:
				if bubble.state != BubbleState.OPEN:
					continue
				bubble.patience_left -= delta
				if bubble.patience_left <= 0.0:
					_expire(g, bubble, events)
			_check_guest_done(g, events)
		elif g.state == GuestState.EATING:
			g.eating_left -= delta
			if g.eating_left <= 0.0:
				_leave(g, events)
	_check_natural_end(events)
	# One guest per chair, all at once when the shop opens: their orders are made before the counter sells anything.
	while not is_ended() and _table_arrived < _table_total:
		_seat_next(events)
		_check_natural_end(events)
	if tables_order:
		_fit_counter_guests()
	if not is_ended():
		_run_counter(delta, events)
		_check_natural_end(events)
	if time_up and not is_ended():
		_close_with(EndReason.TIME_UP, events)
	return events


## Takes one [param recipe_id] pastry from the counter into a free hand, right first (FR-18). Only with a hand free and
## that pastry on its tray (promised units included); [param jinxed] takes it from the jinxed tray. Returns
## PICKED_UP, or nothing when not possible.
func pick_up(recipe_id: StringName, jinxed: bool = false) -> Array[Event]:
	var events: Array[Event] = []
	var from: Dictionary[StringName, int] = _jinxed if jinxed else _stock
	if not can_take() or from.get(recipe_id, 0) <= 0:
		return events
	_take(from, recipe_id, 1)
	events.append(_fill_hand(Item.new(ItemKind.PASTRY, recipe_id, jinxed)))
	return events


## Puts an item made elsewhere in a free hand (stage 3: a drink from the espresso machine). A PASTRY goes through
## [method pick_up]. Returns PICKED_UP, or nothing when both hands are full, at last call or once the session is over.
func hold_item(kind: ItemKind, item_id: StringName) -> Array[Event]:
	if kind == ItemKind.PASTRY:
		return pick_up(item_id)
	var events: Array[Event] = []
	if not can_take() or item_id == &"":
		return events
	events.append(_fill_hand(Item.new(kind, item_id)))
	return events


## Puts one held item back. With a [param recipe_id]: one held pastry of that recipe returns to its tray (the jinxed
## one when [param jinxed]), the last taken of them. Without: the last taken item (a pastry returns to its tray, a
## drink is dropped). Returns PUT_BACK, or nothing when there is no such item.
func put_back(recipe_id: StringName = &"", jinxed: bool = false) -> Array[Event]:
	var events: Array[Event] = []
	var hand: int = _held_pastry_hand(recipe_id, jinxed) if recipe_id != &"" \
			else _last_hand(func(_item: Item) -> bool: return true)
	if hand < 0:
		return events
	_release(hand, events)
	return events


## Pours away one held drink, the last taken first. Returns PUT_BACK, or nothing when she holds no drink.
func pour_away() -> Array[Event]:
	var events: Array[Event] = []
	var hand: int = _last_hand(func(item: Item) -> bool: return item.kind == ItemKind.DRINK)
	if hand < 0:
		return events
	_release(hand, events)
	return events


## Hands the guest on chair [param seat] everything held that one of its open bubbles asked for, right hand first
## (FR-19, FR-29), one BUBBLE_SERVED per item: a pastry pays walk-in price x (1 + table_service_money_bonus), rounded
## down; a drink its price, no table bonus; each + win popularity. A jinxed pastry rolls its outcome: loved, it pays
## [method jinx_love_price]; hated, its bubble fails (BUBBLE_FAILED, unpaid, - fail popularity) and the guest leaves at
## once (GUEST_LEFT), its other bubbles unserved; what is still held stays held. Nothing held fits: DELIVERY_REFUSED,
## nothing changes. Nothing at all with empty hands or a free chair. Followed by GUEST_EATING / GUEST_LEFT when the
## guest is done, then the end.
func deliver(seat: int) -> Array[Event]:
	var events: Array[Event] = []
	if is_ended() or not is_holding():
		return events
	var g: Guest = guest_at(seat)
	if g == null or g.walking:
		return events
	var matches: Dictionary[int, Bubble] = _matches_for(g)
	if matches.is_empty():
		var refused := _guest_event(EventKind.DELIVERY_REFUSED, g)
		var first: Item = held_items()[0]
		refused.item_kind = first.kind
		refused.recipe_id = first.id
		events.append(refused)
		return events
	var hated: bool = false
	for hand: int in HANDS:
		if not matches.has(hand):
			continue
		var item: Item = _hands[hand]
		var target: Bubble = matches[hand]
		_hands[hand] = null
		_unpromise(target)
		var event: Event
		if item.kind == ItemKind.PASTRY and item.jinxed:
			hated = _rng.randf() < _settings.jinx_hate_chance
		if not hated:
			target.state = BubbleState.SERVED
			event = _guest_event(EventKind.BUBBLE_SERVED, g)
			if item.kind == ItemKind.DRINK:
				event.obols = drink_price(target.id)
			elif item.jinxed:
				event.obols = jinx_love_price(item.id)
			else:
				event.obols = table_price(item.id)
			event.popularity_delta = _change_popularity(Popularity.win_amount(_settings))
			_summary.bubbles_served += 1
			if item.kind == ItemKind.DRINK:
				_summary.drinks_served += 1
		else:
			target.state = BubbleState.FAILED
			event = _guest_event(EventKind.BUBBLE_FAILED, g)
			event.popularity_delta = _change_popularity(-Popularity.fail_amount(_settings))
			_summary.bubbles_failed += 1
		event.hand = hand
		event.item_kind = target.kind
		event.recipe_id = target.id
		if item.kind == ItemKind.PASTRY:
			event.stock_id = item.id
			event.stock_taken = 1
			event.jinxed = item.jinxed
		_record(event)
		events.append(event)
		if hated:
			break
	if hated:
		# A hated jinxed pastry: the guest leaves at once, its other open bubbles unserved and unpaid.
		_leave(g, events)
	else:
		_check_guest_done(g, events)
	_check_natural_end(events)
	return events


## Ends the session now (Close shop, or the witch leaves; FR-12): no penalty. Held pastries return to their trays and
## drinks are dropped (PUT_BACK), guests still seated or in line leave (GUEST_LEFT), guests not arrived never
## come. Returns those events and SESSION_ENDED; nothing when already over.
func close() -> Array[Event]:
	var events: Array[Event] = []
	if is_ended():
		return events
	_close_with(EndReason.CLOSED, events)
	return events
#endregion


#region Rules
## What a pastry delivered at a table pays: its walk-in price times (1 + table_service_money_bonus), rounded down.
func table_price(recipe_id: StringName) -> int:
	var recipe: RecipeData = _recipe(recipe_id)
	if recipe == null:
		return 0
	return floori(float(recipe.walk_in_price) * (1.0 + _settings.table_service_money_bonus) + 0.000001)


## What a pastry sold at the counter pays: its walk-in price, no table bonus.
func counter_price(recipe_id: StringName) -> int:
	var recipe: RecipeData = _recipe(recipe_id)
	return maxi(recipe.walk_in_price, 0) if recipe != null else 0


## What a loved jinxed pastry pays: its walk-in price times jinx_love_price_multiplier, rounded down, no table bonus.
func jinx_love_price(recipe_id: StringName) -> int:
	var recipe: RecipeData = _recipe(recipe_id)
	if recipe == null:
		return 0
	return floori(float(recipe.walk_in_price) * _settings.jinx_love_price_multiplier + 0.000001)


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


## Drinks a guest sitting now may ask for: every unlocked drink of the session, menu order. Drinks are brewed on
## demand, so stock never limits them; popularity never does either.
func drink_candidates() -> Array[DrinkData]:
	return _drinks.duplicate()


## Recipes a guest sitting now may ask for: demand weight above 0 and a unit [method available], whatever its
## price. Book order.
func pastry_candidates() -> Array[RecipeData]:
	var out: Array[RecipeData] = []
	for recipe: RecipeData in _book.recipes:
		if recipe == null or recipe.id == &"" or recipe.demand_weight <= 0.0:
			continue
		if available(recipe.id) <= 0:
			continue
		out.append(recipe)
	return out


## True when a guest sitting now could ask for anything.
func can_serve_a_guest() -> bool:
	return not pastry_candidates().is_empty() or not drink_candidates().is_empty()
#endregion


func _new_guest(events: Array[Event]) -> Guest:
	var g := Guest.new()
	g.id = _next_guest_id
	_next_guest_id += 1
	g.customer_name = "Guest" if guest_names.is_empty() else guest_names[_rng.randi_range(0, guest_names.size() - 1)]
	g.customer_color = Color.WHITE if guest_colors.is_empty() \
			else guest_colors[_rng.randi_range(0, guest_colors.size() - 1)]
	_guests[g.id] = g
	events.append(_guest_event(EventKind.GUEST_ARRIVED, g))
	return g


## The next table guest comes in, orders and gets a random free chair. The guest count never passes the pastries on
## sale, so there is always something to order.
func _seat_next(events: Array[Event]) -> void:
	_table_arrived += 1
	var g: Guest = _new_guest(events)
	var bubbles: Array[Bubble] = _roll_bubbles()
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


## Once the tables have ordered: no more counter guests than plain pastries left for them. With plain and jinxed ones
## mixed the tables may have asked for plain ones that the count at the start left to the counter.
func _fit_counter_guests() -> void:
	var left: int = 0
	for recipe: RecipeData in _book.recipes:
		if recipe != null and recipe.id != &"" and recipe.demand_weight > 0.0:
			left += maxi(_plain_unpromised(recipe.id), 0)
	_guests_total = _table_total + mini(counter_guests_total(), left)


func _counter_guests_left() -> bool:
	return _counter_arrived < counter_guests_total()


## Runs the counter for [param delta] seconds: guests join the line and its front one is served, in order of time.
func _run_counter(delta: float, events: Array[Event]) -> void:
	var gap: float = Popularity.arrival_interval_for(_start_popularity, _settings)
	var serving: float = maxf(_settings.counter_serving_seconds, 0.0)
	if is_last_call() and (_counter_guests_left() or not _line.is_empty()):
		# Nobody at the tables needs what the witch holds any more: the familiar may sell it.
		_release_all(events)
		gap = minf(gap, maxf(_settings.counter_quick_seconds, 0.0))
		serving = minf(serving, maxf(_settings.counter_quick_seconds, 0.0))
		_counter_arrival_left = minf(_counter_arrival_left, gap)
		_counter_serving_left = minf(_counter_serving_left, serving)
	var left: float = delta
	# Every turn brings or serves one guest, so it ends.
	while _counter_guests_left() or not _line.is_empty():
		var next: float = INF
		if _counter_guests_left():
			next = _counter_arrival_left
		if not _line.is_empty():
			next = minf(next, _counter_serving_left)
		if next > left:
			_counter_arrival_left -= left
			_counter_serving_left -= left
			return
		left -= next
		_counter_arrival_left -= next
		_counter_serving_left -= next
		if not _line.is_empty() and _counter_serving_left <= 0.0:
			_serve_counter(events)
			_counter_serving_left = serving
		elif _counter_guests_left() and _counter_arrival_left <= 0.0:
			_counter_arrived += 1
			var g: Guest = _new_guest(events)
			_line.append(g)
			events.append(_guest_event(EventKind.COUNTER_QUEUED, g))
			_counter_arrival_left = gap
			if _line.size() == 1:
				_counter_serving_left = serving


## The familiar serves the front of the line: one pastry at its normal price, or nothing when none may be sold.
func _serve_counter(events: Array[Event]) -> void:
	var g: Guest = _line.pop_front()
	var recipe_id: StringName = counter_choice()
	g.state = GuestState.LEFT
	if recipe_id == &"":
		_summary.counter_unsold += 1
		events.append(_guest_event(EventKind.COUNTER_UNSOLD, g))
		return
	_take(_stock, recipe_id, 1)
	var event := _guest_event(EventKind.COUNTER_SOLD, g)
	event.recipe_id = recipe_id
	event.obols = counter_price(recipe_id)
	event.stock_id = recipe_id
	event.stock_taken = 1
	_summary.counter_sold += 1
	_summary.counter_obols += event.obols
	events.append(event)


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
	for bubble: Bubble in g.bubbles:
		if bubble.state == BubbleState.OPEN:
			_unpromise(bubble)
	g.state = GuestState.LEFT
	g.seat = -1
	events.append(event)


## Ends on its own once the cafe is done: no chairs, every guest arrived and gone, or nobody on a chair and nothing for
## the guests still to come (nothing to order, nothing to sell at the counter; the line leaves without buying).
func _check_natural_end(events: Array[Event]) -> void:
	if is_ended() or not _seats.is_empty():
		return
	var servable: bool = can_serve_a_guest()
	if is_last_call():
		# What the witch still holds goes back on its tray, so it counts.
		servable = (_counter_guests_left() or not _line.is_empty()) and (counter_choice() != &"" or _holds_sellable())
	if servable:
		return
	while not _line.is_empty():
		_summary.counter_unsold += 1
		var g: Guest = _line.pop_front()
		g.state = GuestState.LEFT
		events.append(_guest_event(EventKind.COUNTER_UNSOLD, g))
	_release_all(events)
	_end(EndReason.NATURAL, events)


## True when the witch holds a pastry the counter could sell once it is back on its tray.
func _holds_sellable() -> bool:
	for item: Item in _hands:
		if item != null and item.kind == ItemKind.PASTRY and not item.jinxed:
			var recipe: RecipeData = _recipe(item.id)
			if recipe != null and recipe.demand_weight > 0.0:
				return true
	return false


## Closes the shop for [param reason] (Close shop, the witch leaving, the clock): held items back, every guest still
## in leaves with no penalty, then SESSION_ENDED.
func _close_with(reason: EndReason, events: Array[Event]) -> void:
	_release_all(events)
	for g: Guest in seated_guests():
		_leave(g, events)
	while not _line.is_empty():
		_leave(_line.pop_front(), events)
	_end(reason, events)


func _end(reason: EndReason, events: Array[Event]) -> void:
	_phase = Phase.ENDED
	_end_reason = reason
	_summary.end_reason = reason
	var event := Event.new(EventKind.SESSION_ENDED)
	event.end_reason = reason
	events.append(event)


## Puts [param item] in the first free hand (right, then left); returns its PICKED_UP.
func _fill_hand(item: Item) -> Event:
	var hand: int = _hands.find(null)
	_hands[hand] = item
	_next_take += 1
	_taken_at[hand] = _next_take
	var event := Event.new(EventKind.PICKED_UP)
	event.item_kind = item.kind
	event.recipe_id = item.id
	event.jinxed = item.jinxed
	event.hand = hand
	return event


## The hand holding the latest taken item [param accept] says yes to, -1 for none.
func _last_hand(accept: Callable) -> int:
	var best: int = -1
	for hand: int in HANDS:
		var item: Item = _hands[hand]
		if item != null and accept.call(item) and (best < 0 or _taken_at[hand] > _taken_at[best]):
			best = hand
	return best


## The hand holding the latest taken [param recipe_id] pastry of the given stack, -1 for none.
func _held_pastry_hand(recipe_id: StringName, jinxed: bool) -> int:
	return _last_hand(func(item: Item) -> bool:
		return item.kind == ItemKind.PASTRY and item.id == recipe_id and item.jinxed == jinxed)


## Hand -> the open bubble of [param g] its item would serve, right hand first, each bubble at most once. Empty when
## nothing held fits (or the guest is walking).
func _matches_for(g: Guest) -> Dictionary[int, Bubble]:
	var out: Dictionary[int, Bubble] = {}
	if g == null or g.walking or g.state != GuestState.SEATED:
		return out
	var taken: Array[Bubble] = []
	for hand: int in HANDS:
		var item: Item = _hands[hand]
		if item == null:
			continue
		for bubble: Bubble in g.open_bubbles(item.kind):
			if not taken.has(bubble) and item_matches(bubble, item):
				out[hand] = bubble
				taken.append(bubble)
				break
	return out


## Empties [param hand]: a pastry returns to its tray, a drink is dropped (PUT_BACK).
func _release(hand: int, events: Array[Event]) -> void:
	var item: Item = _hands[hand]
	_hands[hand] = null
	if item.kind == ItemKind.PASTRY:
		var back: Dictionary[StringName, int] = _jinxed if item.jinxed else _stock
		back[item.id] = back.get(item.id, 0) + 1
	var event := Event.new(EventKind.PUT_BACK)
	event.item_kind = item.kind
	event.recipe_id = item.id
	event.jinxed = item.jinxed
	event.hand = hand
	events.append(event)


func _release_all(events: Array[Event]) -> void:
	for hand: int in HANDS:
		if _hands[hand] != null:
			_release(hand, events)


func _take(from: Dictionary[StringName, int], recipe_id: StringName, amount: int) -> void:
	var left: int = from.get(recipe_id, 0) - amount
	if left <= 0:
		from.erase(recipe_id)
	else:
		from[recipe_id] = left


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


## Adds an event's Obols to the summary.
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
