class_name ShopOpening
extends RefCounted
## Resolves a day's shop opening into an ordered list of customer events (PRD bakery-day-loop FR-7, FR-8,
## ADR day-cycle-rules-in-core-day). Node-free, never touches GameState: it works on a copy of the stock.
##
## Orders come first, in board order, all or nothing (enough pastries: filled for the full reward, else failed with
## no partial pay). Then each walk-in buys one remaining pastry picked at random weighted by
## [member RecipeData.popularity] (popularity 0 is never picked), paying [member RecipeData.walk_in_price]; when
## nothing pickable is left the walk-in leaves empty-handed. With [param drink_income] > 0 (cafe upgrades) every
## walk-in also buys a drink for that many Obols, pastry or not ([member ShopCustomer.drink_obols]).

const WALK_IN_NAME := "Walk-in spirit"


## [param names] / [param colors] dress the walk-ins (optional; a generic name and white otherwise).
static func resolve(orders: Array[CustomerOrder], stock: Dictionary[StringName, int], walk_ins: int,
		book: RecipeBook, rng: RandomNumberGenerator, names: Array[String] = [],
		colors: Array[Color] = [], drink_income: int = 0) -> Array[ShopCustomer]:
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
		else:
			event.missing = maxi(order.quantity - have, 0)
		events.append(event)
	for i: int in maxi(walk_ins, 0):
		var event := ShopCustomer.new()
		event.kind = ShopCustomer.Kind.WALK_IN
		event.customer_name = WALK_IN_NAME if names.is_empty() else names[rng.randi_range(0, names.size() - 1)]
		event.customer_color = Color.WHITE if colors.is_empty() else colors[rng.randi_range(0, colors.size() - 1)]
		event.drink_obols = maxi(drink_income, 0)
		var recipe: RecipeData = _pick_walk_in(book, working, rng)
		if recipe != null:
			event.success = true
			event.recipe_id = recipe.id
			event.quantity = 1
			event.obols = recipe.walk_in_price
			working[recipe.id] = working.get(recipe.id, 0) - 1
		events.append(event)
	return events


## Stock after every successful event of [param customers] took its pastries (empty entries erased).
static func remaining_stock(stock: Dictionary[StringName, int], customers: Array[ShopCustomer]) -> Dictionary[StringName, int]:
	var left: Dictionary[StringName, int] = stock.duplicate()
	for event: ShopCustomer in customers:
		if event == null or not event.success:
			continue
		left[event.recipe_id] = left.get(event.recipe_id, 0) - event.quantity
	for id: StringName in left.keys():
		if left[id] <= 0:
			left.erase(id)
	return left


## How many of [param orders] the stock would fill (board order, all or nothing).
static func orders_filled(orders: Array[CustomerOrder], stock: Dictionary[StringName, int]) -> int:
	var filled: int = 0
	for event: ShopCustomer in resolve(orders, stock, 0, null, null):
		if event.success:
			filled += 1
	return filled


## A book recipe still in stock, weighted by popularity (book order, so a seed always picks the same).
static func _pick_walk_in(book: RecipeBook, working: Dictionary[StringName, int], rng: RandomNumberGenerator) -> RecipeData:
	if book == null or rng == null:
		return null
	var candidates: Array[RecipeData] = []
	var total: float = 0.0
	for recipe: RecipeData in book.recipes:
		if recipe != null and recipe.popularity > 0.0 and working.get(recipe.id, 0) > 0:
			candidates.append(recipe)
			total += recipe.popularity
	if candidates.is_empty():
		return null
	var roll: float = rng.randf() * total
	for recipe: RecipeData in candidates:
		roll -= recipe.popularity
		if roll < 0.0:
			return recipe
	return candidates[candidates.size() - 1]
