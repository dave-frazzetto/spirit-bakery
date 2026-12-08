extends GutTest
## OrderGenerator: the day's spirits' orders (PRD bakery-day-loop FR-4). In-memory recipes and configs only.

const K := preload("res://tests/support/night_shift_kit.gd")


func _recipe(id: StringName, slot_cost: int, base_yield: int, order_price: int) -> RecipeData:
	var r: RecipeData = K.recipe(id, {&"flour": 1}, slot_cost, base_yield)
	r.order_price = order_price
	r.walk_in_price = maxi(order_price / 2, 1)
	return r


func _book(recipes: Array[RecipeData]) -> RecipeBook:
	var b := RecipeBook.new()
	b.recipes = recipes
	return b


func _config(min_orders: int, max_orders: int, min_slots: int, max_slots: int) -> OrdersConfig:
	var c := OrdersConfig.new()
	c.min_orders = min_orders
	c.max_orders = max_orders
	c.min_slots_needed = min_slots
	c.max_slots_needed = max_slots
	c.customer_names = ["A", "B", "C", "D", "E"] as Array[String]
	c.customer_colors = [Color.RED, Color.BLUE] as Array[Color]
	return c


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _default_book() -> RecipeBook:
	return _book([_recipe(&"bun", 2, 4, 4), _recipe(&"tart", 3, 3, 6), _recipe(&"cake", 4, 2, 8)] as Array[RecipeData])


func test_counts_slots_and_quantities_stay_in_range_over_many_seeds() -> void:
	var config: OrdersConfig = _config(2, 4, 6, 12)
	for s: int in 200:
		var orders: Array[CustomerOrder] = OrderGenerator.generate(_default_book(), config, _rng(s))
		assert_between(orders.size(), config.min_orders, config.max_orders, "count in range (seed %d)" % s)
		var slots: int = OrderGenerator.total_slots(orders)
		assert_true(slots <= config.max_slots_needed, "slots %d within the max (seed %d)" % [slots, s])
		if orders.size() < config.max_orders:
			assert_true(slots >= config.min_slots_needed, "stopped early only once the min was reached (seed %d)" % s)
		var names: Dictionary = {}
		for order: CustomerOrder in orders:
			var y: int = order.recipe.base_yield
			assert_true(order.quantity >= 1 and (order.quantity <= y or order.quantity % y == 0),
					"quantity %d fits base yield %d" % [order.quantity, y])
			assert_true(order.batches_needed() <= config.max_batches_per_order)
			assert_true(order.slots_needed() <= config.max_slots_per_order,
					"one order needs %d slots, at most %d" % [order.slots_needed(), config.max_slots_per_order])
			assert_eq(order.reward, order.recipe.order_price * order.quantity)
			assert_true(config.customer_names.has(order.customer_name))
			names[order.customer_name] = true
		assert_eq(names.size(), orders.size(), "no customer twice in a day")


func test_same_seed_same_orders() -> void:
	var config: OrdersConfig = _config(2, 4, 6, 12)
	var book: RecipeBook = _default_book()
	var a: Array[CustomerOrder] = OrderGenerator.generate(book, config, _rng(42))
	var b: Array[CustomerOrder] = OrderGenerator.generate(book, config, _rng(42))
	assert_eq(a.size(), b.size())
	for i: int in a.size():
		assert_eq(a[i].recipe, b[i].recipe)
		assert_eq(a[i].quantity, b[i].quantity)
		assert_eq(a[i].customer_name, b[i].customer_name)


func test_recipes_without_an_order_price_are_never_ordered() -> void:
	var free: RecipeData = _recipe(&"free", 2, 4, 0)
	var book: RecipeBook = _book([free, _recipe(&"bun", 2, 4, 4)] as Array[RecipeData])
	for s: int in 50:
		for order: CustomerOrder in OrderGenerator.generate(book, _config(2, 4, 6, 12), _rng(s)):
			assert_ne(order.recipe, free)
	assert_eq(OrderGenerator.generate(_book([free] as Array[RecipeData]), _config(2, 4, 6, 12), _rng(1)).size(), 0,
			"nothing orderable, no orders")


func test_min_orders_are_kept_even_past_the_slot_max() -> void:
	var book: RecipeBook = _book([_recipe(&"cake", 4, 2, 8)] as Array[RecipeData])
	var orders: Array[CustomerOrder] = OrderGenerator.generate(book, _config(3, 4, 1, 4), _rng(7))
	assert_eq(orders.size(), 3, "min orders win over the slot max when nothing smaller fits")


func test_order_helpers() -> void:
	var r: RecipeData = K.recipe(&"bun", {&"flour": 2, &"sugar": 1}, 3, 4)
	r.order_price = 5
	var order := CustomerOrder.new(r, 6, "Pip", Color.RED)
	assert_eq(order.batches_needed(), 2, "ceil(6 / 4)")
	assert_eq(order.slots_needed(), 6)
	assert_eq(order.reward, 30)
	assert_eq(order.ingredients_needed(), {&"flour": 4, &"sugar": 2} as Dictionary[StringName, int])
