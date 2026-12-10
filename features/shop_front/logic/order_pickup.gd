class_name OrderPickup
extends RefCounted
## The order spirits' visit (PRD cafe-and-popularity FR-12, ADR cafe-session-is-a-fixed-time-window): node-free, no
## GameState access. The first time the witch enters the shop front after Pastry Time, every order not collected yet
## comes at once. [method resolve] decides each one against the stock (board order, all or nothing, [ShopOpening])
## and returns, per order, ORDER_SPIRIT_ARRIVED then ORDER_COLLECTED (reward, + win popularity) or ORDER_FAILED
## (- fail popularity), as [CafeSession.Event]s the shop front animates and records with [method CafeBridge.apply_one].


## The events of today's order spirits: [param orders] (today's orders, null for collected ones, indices kept) against
## [param stock] (recipe id -> pastries; not changed), starting from [param popularity] (each delta clamped in turn).
static func resolve(orders: Array[CustomerOrder], stock: Dictionary[StringName, int], popularity: int,
		settings: BakerySettings = null) -> Array[CafeSession.Event]:
	var s: BakerySettings = settings if settings != null else BakerySettings.new()
	var events: Array[CafeSession.Event] = []
	var value: int = Popularity.clamp_value(popularity, s)
	for spirit: ShopCustomer in ShopOpening.resolve(orders, stock.duplicate()):
		var arrived := CafeSession.Event.new(CafeSession.EventKind.ORDER_SPIRIT_ARRIVED)
		_fill(arrived, spirit)
		events.append(arrived)
		var outcome := CafeSession.Event.new(CafeSession.EventKind.ORDER_COLLECTED if spirit.success
				else CafeSession.EventKind.ORDER_FAILED)
		_fill(outcome, spirit)
		var delta: int
		if spirit.success:
			outcome.obols = spirit.obols
			outcome.stock_id = spirit.taken_id
			outcome.stock_taken = spirit.taken
			delta = Popularity.win_amount(s)
		else:
			outcome.quantity_missing = spirit.missing
			delta = -Popularity.fail_amount(s)
		var before: int = value
		value = Popularity.clamp_value(value + delta, s)
		outcome.popularity_delta = value - before
		events.append(outcome)
	return events


static func _fill(event: CafeSession.Event, spirit: ShopCustomer) -> void:
	event.customer_name = spirit.customer_name
	event.customer_color = spirit.customer_color
	event.order_index = spirit.order_index
	event.recipe_id = spirit.recipe_id
	event.quantity = spirit.quantity
