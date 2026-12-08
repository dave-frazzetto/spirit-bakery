class_name OrderGenerator
extends RefCounted
## Picks the spirits' orders for a day (PRD bakery-day-loop FR-4, ADR day-cycle-rules-in-core-day).
##
## Node-free and deterministic for a given RNG seed. Orders are added until the night slots they need reach
## [member OrdersConfig.min_slots_needed] (with at least [member OrdersConfig.min_orders] orders) or the count hits
## [member OrdersConfig.max_orders]; an order never pushes the total past [member OrdersConfig.max_slots_needed] when a
## smaller one fits. A quantity is either a value 1..base_yield (one batch) or a multiple of base_yield (up to
## [member OrdersConfig.max_batches_per_order] batches), and one order never needs more than
## [member OrdersConfig.max_slots_per_order] night slots (so a single night can fill it). Recipes without an order
## price are never ordered.

const FALLBACK_NAME := "A spirit"


static func generate(book: RecipeBook, config: OrdersConfig, rng: RandomNumberGenerator) -> Array[CustomerOrder]:
	var orders: Array[CustomerOrder] = []
	if book == null or config == null or rng == null:
		return orders
	var eligible: Array[RecipeData] = orderable_recipes(book)
	if eligible.is_empty():
		return orders
	var min_orders: int = maxi(config.min_orders, 0)
	var max_orders: int = maxi(config.max_orders, min_orders)
	var unused_names: Array[String] = config.customer_names.duplicate()
	var cheapest_slots: int = _cheapest(eligible).slot_cost
	var total_slots: int = 0
	while orders.size() < max_orders:
		if orders.size() >= min_orders and total_slots >= config.min_slots_needed:
			break
		# Leave room for the orders still required by min_orders (one cheapest batch each).
		var still_required: int = maxi(min_orders - orders.size() - 1, 0)
		var budget: int = mini(config.max_slots_needed - total_slots - still_required * cheapest_slots,
				config.max_slots_per_order)
		var fitting: Array[RecipeData] = []
		for r: RecipeData in eligible:
			if r.slot_cost <= budget:
				fitting.append(r)
		if fitting.is_empty():
			if orders.size() >= min_orders:
				break
			fitting.append(_cheapest(eligible))  # min_orders forces an order: the smallest overshoot
		var recipe: RecipeData = fitting[rng.randi_range(0, fitting.size() - 1)]
		var max_batches: int = maxi(1, mini(maxi(config.max_batches_per_order, 1), budget / recipe.slot_cost))
		var batches: int = rng.randi_range(1, max_batches)
		var quantity: int = rng.randi_range(1, recipe.base_yield) if batches == 1 else batches * recipe.base_yield
		var order := CustomerOrder.new(recipe, quantity, _pick_name(unused_names, config, rng), _pick_color(config, rng))
		orders.append(order)
		total_slots += order.slots_needed()
	return orders


## Recipes a spirit may order: set, with an order price and a yield.
static func orderable_recipes(book: RecipeBook) -> Array[RecipeData]:
	var out: Array[RecipeData] = []
	if book == null:
		return out
	for recipe: RecipeData in book.recipes:
		if recipe != null and recipe.order_price > 0 and recipe.base_yield > 0 and recipe.slot_cost > 0:
			out.append(recipe)
	return out


## Night slots every order together needs.
static func total_slots(orders: Array[CustomerOrder]) -> int:
	var total: int = 0
	for order: CustomerOrder in orders:
		total += order.slots_needed()
	return total


static func _cheapest(recipes: Array[RecipeData]) -> RecipeData:
	var best: RecipeData = recipes[0]
	for recipe: RecipeData in recipes:
		if recipe.slot_cost < best.slot_cost:
			best = recipe
	return best


## A name not used yet today when possible.
static func _pick_name(unused: Array[String], config: OrdersConfig, rng: RandomNumberGenerator) -> String:
	if unused.is_empty():
		if config.customer_names.is_empty():
			return FALLBACK_NAME
		return config.customer_names[rng.randi_range(0, config.customer_names.size() - 1)]
	var i: int = rng.randi_range(0, unused.size() - 1)
	var picked: String = unused[i]
	unused.remove_at(i)
	return picked


static func _pick_color(config: OrdersConfig, rng: RandomNumberGenerator) -> Color:
	if config.customer_colors.is_empty():
		return Color.WHITE
	return config.customer_colors[rng.randi_range(0, config.customer_colors.size() - 1)]
