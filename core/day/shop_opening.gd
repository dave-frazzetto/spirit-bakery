class_name ShopOpening
extends RefCounted
## Resolves a day's orders against a stock (PRD bakery-day-loop FR-7, ADR
## live-cafe-session-replaces-the-pre-resolved-shop-opening): board order, all or nothing (enough pastries: filled for
## the full reward, else failed with no partial pay). Used when a shop session starts (the order spirits' pastries are
## reserved) and by Go to sleep (orders not collected are filled from stock). Node-free, never touches GameState: it
## works on a copy of the stock. Cafe guests are live, in [CafeSession] (features/shop_front).


## One ORDER entry per non-null order of [param orders] (null entries are skipped, their indices kept), each taking
## its pastries from a working copy of [param stock] when filled. Popularity is not set here.
static func resolve(orders: Array[CustomerOrder], stock: Dictionary[StringName, int]) -> Array[ShopCustomer]:
	var events: Array[ShopCustomer] = []
	var working: Dictionary[StringName, int] = stock.duplicate()
	for i: int in orders.size():
		var order: CustomerOrder = orders[i]
		if order == null:
			continue
		var event := ShopCustomer.new()
		event.kind = ShopCustomer.Kind.ORDER
		event.customer_name = order.customer_name
		event.customer_color = order.customer_color
		event.recipe_id = order.recipe_id()
		event.quantity = order.quantity
		event.order_index = i
		var have: int = working.get(event.recipe_id, 0)
		event.success = order.quantity > 0 and have >= order.quantity
		if event.success:
			working[event.recipe_id] = have - order.quantity
			event.obols = order.reward
			event.taken_id = event.recipe_id
			event.taken = order.quantity
		else:
			event.missing = maxi(order.quantity - have, 0)
		events.append(event)
	return events


## Stock after every entry of [param entries] took its pastries (empty entries erased).
static func remaining_stock(stock: Dictionary[StringName, int], entries: Array[ShopCustomer]) -> Dictionary[StringName, int]:
	var left: Dictionary[StringName, int] = stock.duplicate()
	for event: ShopCustomer in entries:
		if event == null or event.pastries_taken() <= 0:
			continue
		left[event.taken_id] = left.get(event.taken_id, 0) - event.pastries_taken()
	for id: StringName in left.keys():
		if left[id] <= 0:
			left.erase(id)
	return left


## How many of [param orders] the stock would fill (board order, all or nothing).
static func orders_filled(orders: Array[CustomerOrder], stock: Dictionary[StringName, int]) -> int:
	var filled: int = 0
	for event: ShopCustomer in resolve(orders, stock):
		if event.success:
			filled += 1
	return filled
